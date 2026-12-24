import contextlib
import datetime
import io
import json
import os
import pathlib
import re
import shutil
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
import types
import unittest
from unittest import mock

import watch

HERE = pathlib.Path(__file__).resolve().parent
NOW = 1_800_000_000.0
DAY = 86400
# Another domain and disk than the other tests', so a value written into the code fails.
SETTINGS = ('REGION=eu-west-1\nDATA_VOLUME_ID=vol-watched\nADDRESS_ID=eipalloc-fixed\n'
            'MAIL_PARAMETER=/ostoja/mail\nDOMAIN=supla2.example.org\n')


def ago(hours):
    return datetime.datetime.fromtimestamp(NOW - hours * 3600, datetime.timezone.utc)


def container(service, state='running', health='healthy'):
    return {'Service': service, 'State': state, 'Health': health}


# Caddy has no health check.
ALL_UP = [container('caddy', health=''), container('supla-cloud'), container('supla-db'), container('supla-server')]


def snapshot(hours, state='completed'):
    return {'State': state, 'StartTime': ago(hours)}


class Refusal(Exception):
    """What boto3 raises, as far as watch.py reads it."""

    def __init__(self, code):
        super().__init__('made-up message with account details')
        self.response = {'Error': {'Code': code}}


class FakeAws:
    """The data disk, its snapshots in pages of one, and the metrics that were written."""

    def __init__(self, snapshots=(), disk_age=1000, refuse=()):
        self.snapshots, self.disk_age, self.refuse = list(snapshots), disk_age, refuse
        self.calls, self.written = [], []

    def _call(self, name, arguments):
        self.calls.append((name, arguments))
        if name in self.refuse:
            raise Refusal('UnauthorizedOperation')

    def describe_snapshots(self, **arguments):
        self._call('describe_snapshots', arguments)
        page = int(arguments.get('NextToken', 0))
        more = {'NextToken': str(page + 1)} if page + 1 < len(self.snapshots) else {}
        return {'Snapshots': self.snapshots[page:page + 1], **more}

    def describe_volumes(self, **arguments):
        self._call('describe_volumes', arguments)
        return {'Volumes': [{'CreateTime': ago(self.disk_age)}]}

    def put_metric_data(self, **arguments):
        self._call('put_metric_data', arguments)
        self.written.append(arguments)


class DecideTest(unittest.TestCase):

    def values(self, services=ALL_UP, disks=((100, 10, 90), (100, 20, 80)), expires=NOW + 60 * DAY,
               backup=((snapshot(5),), ago(1000))):
        return watch.decide(services=services, disks=disks, expires=expires, backup=backup, now=NOW)

    def test_all_is_well(self):
        self.assertEqual(self.values(), {'Problems': 0, 'DiskUsedPercent': 20, 'CertificateDaysLeft': 60,
                                         'SnapshotAgeHours': 5})

    def test_a_service_that_is_not_up_is_a_problem(self):
        for name, services, problems in (
                ('missing', ALL_UP[1:], 1),
                ('stopped', ALL_UP[1:] + [container('caddy', 'exited', '')], 1),
                ('restarting', ALL_UP[1:] + [container('caddy', 'restarting', '')], 1),
                ('unhealthy', ALL_UP[:3] + [container('supla-server', health='unhealthy')], 1),
                # A crash loop is mostly seen so: Docker resets the health at each restart.
                ('starting', ALL_UP[:3] + [container('supla-server', health='starting')], 1),
                ('two at once', ALL_UP[:2], 2),
                ('a finished one-off beside the service', ALL_UP + [container('supla-cloud', 'exited', '')], 0),
                ('none at all', [], 4)):
            with self.subTest(name):
                self.assertEqual(self.values(services=services)['Problems'], problems)

    def test_no_answer_from_docker_counts_every_service(self):
        self.assertEqual(self.values(services=None)['Problems'], 4)

    def test_the_fuller_disk_counts(self):
        self.assertEqual(self.values(disks=((100, 85, 15), (100, 20, 80)))['DiskUsedPercent'], 85)
        self.assertEqual(self.values(disks=((100, 20, 80), (100, 90, 10)))['DiskUsedPercent'], 90)
        # As df: blocks reserved for root are neither used nor free.
        self.assertEqual(self.values(disks=((100, 45, 5),))['DiskUsedPercent'], 90)

    def test_certificate(self):
        for name, expires, days in (('valid', NOW + 13.5 * DAY, 13.5), ('expired', NOW - DAY, 0),
                                    ('unreadable', None, 0)):
            with self.subTest(name):
                values = self.values(expires=expires)
                self.assertEqual((values['CertificateDaysLeft'], values['Problems']), (days, 0))

    def test_snapshot_age(self):
        for name, snapshots, hours in (
                ('the newest one', (snapshot(50), snapshot(7), snapshot(26)), 7),
                ('an unfinished one does not count', (snapshot(1, 'pending'), snapshot(33), snapshot(2, 'error')), 33),
                ('none: the age of the disk', (), 1000),
                ('none finished: the age of the disk', (snapshot(1, 'pending'),), 1000)):
            with self.subTest(name):
                self.assertEqual(self.values(backup=(snapshots, ago(1000)))['SnapshotAgeHours'], hours)

    def test_a_failed_disk_or_snapshot_reading_is_a_problem_without_a_value(self):
        for reading, metric in (('disks', 'DiskUsedPercent'), ('backup', 'SnapshotAgeHours')):
            with self.subTest(reading):
                values = self.values(**{reading: None})
                self.assertEqual(values['Problems'], 1)
                self.assertNotIn(metric, values)
                self.assertEqual(len(values), 3)
        self.assertEqual(self.values(services=None, disks=None, backup=None)['Problems'], 6)


class RunTest(unittest.TestCase):
    """main with stand-ins for docker, the disks, the certificate and AWS."""

    def run_watch(self, aws, containers=ALL_UP, docker_fails=None, unmounted=(), disk_fails=False,
                  certificate_fails=False):
        self.commands, self.asked = [], []

        def run(command, **options):
            self.commands.append((command, options))
            if docker_fails:
                raise docker_fails
            return subprocess.CompletedProcess(command, 0, ''.join(json.dumps(c) + '\n' for c in containers), '')

        def usage(path):
            if disk_fails:
                raise OSError
            return {'/': (100, 30, 70), '/srv/ostoja': (100, 40, 60)}[path]

        def certificate(domain):
            self.asked.append(domain)
            if certificate_fails:
                raise ssl.SSLError
            return NOW + 30 * DAY

        def client(service, region):
            self.assertEqual(region, 'eu-west-1')
            self.assertIn(service, ('ec2', 'cloudwatch'))
            return aws

        with tempfile.TemporaryDirectory() as directory:
            settings = os.path.join(directory, 'server.env')
            with open(settings, 'w') as file:
                file.write(SETTINGS)
            err = io.StringIO()
            with contextlib.redirect_stderr(err):
                status = watch.main(settings=settings, client=client, run=run, usage=usage,
                                    ismount=lambda path: path not in unmounted, certificate=certificate,
                                    now=lambda: NOW)
        self.log = err.getvalue()
        return status

    def written(self, aws):
        self.assertEqual(len(aws.written), 1)
        self.assertEqual(set(aws.written[0]), {'Namespace', 'MetricData'})
        for datum in aws.written[0]['MetricData']:
            self.assertEqual(set(datum), {'MetricName', 'Value'})
        return {datum['MetricName']: datum['Value'] for datum in aws.written[0]['MetricData']}

    def test_writes_the_four_values(self):
        aws = FakeAws(snapshots=[snapshot(20), snapshot(9)])

        self.assertEqual(self.run_watch(aws), 0)

        self.assertEqual(self.written(aws), {'Problems': 0, 'DiskUsedPercent': 40, 'CertificateDaysLeft': 30,
                                             'SnapshotAgeHours': 9})
        self.assertEqual(self.log, '')
        self.assertEqual(self.asked, ['supla2.example.org'])
        [(command, options)] = self.commands
        self.assertEqual(command, ['docker', 'compose', '-f', '/opt/ostoja/server/stack/compose.yml',
                                   'ps', '-a', '--format', 'json'])
        self.assertEqual((options['timeout'], options['check']), (60, True))
        self.assertIn(('describe_snapshots', {'OwnerIds': ['self'],
                                              'Filters': [{'Name': 'volume-id', 'Values': ['vol-watched']}]}),
                      aws.calls)
        self.assertIn(('describe_volumes', {'VolumeIds': ['vol-watched']}), aws.calls)

    def test_one_failed_reading_does_not_stop_the_others(self):
        complete = {'Problems': 0, 'DiskUsedPercent': 40, 'CertificateDaysLeft': 30, 'SnapshotAgeHours': 9}
        no_disk = {name: value for name, value in complete.items() if name != 'DiskUsedPercent'} | {'Problems': 1}
        no_backup = {name: value for name, value in complete.items() if name != 'SnapshotAgeHours'} | {'Problems': 1}
        for name, options, refuse, expected in (
                ('docker hangs', {'docker_fails': subprocess.TimeoutExpired('docker', 60)}, (),
                 complete | {'Problems': 4}),
                ('docker refuses', {'docker_fails': subprocess.CalledProcessError(1, 'docker')}, (),
                 complete | {'Problems': 4}),
                ('no docker', {'docker_fails': FileNotFoundError()}, (), complete | {'Problems': 4}),
                ('disk', {'disk_fails': True}, (), no_disk),
                ('data disk not mounted', {'unmounted': ('/srv/ostoja',)}, (), no_disk),
                ('certificate', {'certificate_fails': True}, (), complete | {'CertificateDaysLeft': 0}),
                ('snapshots', {}, ('describe_snapshots',), no_backup),
                ('volumes', {}, ('describe_volumes',), no_backup)):
            with self.subTest(name):
                aws = FakeAws(snapshots=[snapshot(9)], refuse=refuse)

                self.assertEqual(self.run_watch(aws, **options), 0)

                self.assertEqual(self.written(aws), expected)
                self.assertEqual(len(self.log.splitlines()), 1)
                self.assertNotIn('account details', self.log)

    def test_refused_metrics_end_with_the_refusal_named(self):
        aws = FakeAws(snapshots=[snapshot(9)], refuse=('put_metric_data',))

        self.assertEqual(self.run_watch(aws), 1)

        self.assertIn('UnauthorizedOperation', self.log)
        self.assertNotIn('account details', self.log)


class ErrorNameTest(unittest.TestCase):

    def test_an_error_whose_response_is_none_is_named_by_its_type(self):
        class ConnectionLost(Exception):
            response = None  # As botocore's connection and timeout errors.

        self.assertEqual(watch.error_name(ConnectionLost()), 'ConnectionLost')


class AwsClientTest(unittest.TestCase):

    def test_every_call_to_aws_has_a_time_limit(self):
        boto3 = types.SimpleNamespace(client=mock.Mock())
        config = types.SimpleNamespace(Config=dict)
        modules = {'boto3': boto3, 'botocore': types.SimpleNamespace(config=config), 'botocore.config': config}

        with mock.patch.dict(sys.modules, modules):
            watch.aws_client('ec2', 'eu-west-1')

        boto3.client.assert_called_once_with('ec2', region_name='eu-west-1', config={
            'connect_timeout': 5, 'read_timeout': 10, 'retries': {'total_max_attempts': 2}})


@unittest.skipUnless(shutil.which('openssl'), 'needs openssl')
class CertificateTest(unittest.TestCase):
    """read_certificate against a local TLS server."""

    def expiry(self, days, name='localhost', trusted=True):
        with tempfile.TemporaryDirectory() as directory:
            key, certificate = os.path.join(directory, 'key'), os.path.join(directory, 'cert')
            subprocess.run(['openssl', 'req', '-x509', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1',
                            '-nodes', '-keyout', key, '-out', certificate, '-days', str(days),
                            '-subj', '/CN=localhost', '-addext', 'subjectAltName=DNS:localhost'],
                           check=True, capture_output=True)
            server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            server.load_cert_chain(certificate, key)
            context = ssl.create_default_context(cafile=certificate if trusted else None)
            listener = socket.create_server(('127.0.0.1', 0))

            def serve():
                with contextlib.suppress(OSError), listener.accept()[0] as peer:
                    with server.wrap_socket(peer, server_side=True) as tls:
                        tls.recv(1)

            thread = threading.Thread(target=serve, daemon=True)
            thread.start()
            try:
                port = listener.getsockname()[1]
                real = socket.create_connection
                # The name stays the one that is checked; only the way there is local.
                with mock.patch.object(socket, 'create_connection',
                                       lambda address, timeout: real(('127.0.0.1', port), timeout)):
                    return watch.read_certificate(name, context=context)
            finally:
                thread.join(5)
                listener.close()

    def test_gives_the_time_the_certificate_ends(self):
        left = self.expiry(days=40) - datetime.datetime.now(datetime.timezone.utc).timestamp()

        self.assertAlmostEqual(left / DAY, 40, delta=0.1)

    def test_a_certificate_that_is_not_trusted_or_of_another_name_is_not_read(self):
        for name, options in (('not trusted', {'trusted': False}), ('another name', {'name': 'supla.example.org'})):
            with self.subTest(name), self.assertRaises(ssl.SSLCertVerificationError):
                self.expiry(days=40, **options)

    def test_asks_the_public_name_on_443_with_a_time_limit(self):
        with mock.patch.object(socket, 'create_connection', side_effect=TimeoutError) as connect:
            with self.assertRaises(TimeoutError):
                watch.read_certificate('supla2.example.org')

        connect.assert_called_once_with(('supla2.example.org', 443), timeout=10)


class NamesTest(unittest.TestCase):

    def test_the_alarms_use_the_same_namespace_and_metrics_without_dimensions(self):
        terraform = (HERE.parent / 'warnings.tf').read_text()
        metrics = re.findall(r'^\s*metric\s*=\s*"(\w+)"', terraform, re.MULTILINE)
        values = watch.decide(services=[], disks=((1, 0, 1),), expires=None, backup=((), ago(0)), now=NOW)

        self.assertEqual(sorted(metrics), sorted(values))
        self.assertEqual(len(metrics), 4)
        self.assertEqual(re.findall(r'^\s*namespace\s*=\s*"(\w+)"', terraform, re.MULTILINE), [watch.NAMESPACE])
        self.assertNotIn('dimensions', terraform)

    def test_the_services_are_those_of_the_stack(self):
        compose = (HERE.parent.parent / 'stack' / 'compose.yml').read_text()
        block = re.search(r'^services:\n(.*?)^\S', compose, re.MULTILINE | re.DOTALL).group(1)

        self.assertEqual(sorted(watch.SERVICES), sorted(re.findall(r'^  ([\w-]+):$', block, re.MULTILINE)))


class UnitsTest(unittest.TestCase):

    def test_lines(self):
        for unit, lines in (
                ('ostoja-watch.service', ('Type=oneshot', 'TimeoutStartSec=240',
                                          'ExecStart=/usr/bin/python3 /opt/ostoja/server/aws/host/watch.py')),
                ('ostoja-watch.timer', ('OnCalendar=*:0/5', 'WantedBy=timers.target'))):
            written = (HERE / unit).read_text().splitlines()
            for line in lines:
                self.assertIn(line, written, unit)

    def test_systemd_accepts_them(self):
        with tempfile.TemporaryDirectory() as directory:
            copies = []
            for unit in ('ostoja-watch.service', 'ostoja-watch.timer'):
                # A copy, whose program exists here. An unknown key is only a warning, so any word about it fails.
                text = re.sub(r'^ExecStart=.*', 'ExecStart=/bin/true', (HERE / unit).read_text(), flags=re.MULTILINE)
                copy = pathlib.Path(directory, unit)
                copy.write_text(text)
                copies.append(str(copy))
            said = subprocess.run(['systemd-analyze', 'verify', *copies], capture_output=True, text=True)

        self.assertEqual(said.returncode, 0, said.stderr)
        self.assertNotIn('ostoja', said.stdout + said.stderr)


if __name__ == '__main__':
    unittest.main()
