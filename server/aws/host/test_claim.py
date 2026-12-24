import contextlib
import io
import os
import tempfile
import unittest
import urllib.request
import urllib.response
from unittest import mock

import claim

SELF, OTHER = 'i-self', 'i-old'
SECRET = 'MAILER_DSN=smtp://made-up:made-up@mail.example.org:465\nSUPLA_MAILER_FROM=supla@supla.example.org'
SETTINGS = ('REGION=eu-north-1\nDATA_VOLUME_ID=vol-data\nADDRESS_ID=eipalloc-fixed\n'
            'MAIL_PARAMETER=/ostoja/mail\nDOMAIN=supla.example.org\n')


class Refusal(Exception):
    """What boto3 raises, as far as claim.py reads it."""

    def __init__(self, code, operation):
        super().__init__(code)
        self.response = {'Error': {'Code': code}}
        self.operation_name = operation


class FakeAws:
    """One disk, one address and one parameter; it has no call to detach."""

    def __init__(self, holder=None, state='attached', address_holder=None):
        self.holder, self.state, self.address_holder = holder, state, address_holder
        self.calls, self.refusals = [], {}

    def _call(self, call, /, **arguments):
        self.calls.append((call, arguments))
        if self.refusals.get(call):
            raise Refusal(self.refusals[call].pop(0), call)

    def describe_volumes(self, **arguments):
        self._call('describe_volumes', **arguments)
        attachments = [{'InstanceId': self.holder, 'State': self.state}] if self.holder else []
        return {'Volumes': [{'Attachments': attachments}]}

    def attach_volume(self, **arguments):
        self._call('attach_volume', **arguments)
        if self.holder:
            raise Refusal('VolumeInUse', 'AttachVolume')
        self.holder, self.state = arguments['InstanceId'], 'attaching'

    def describe_addresses(self, **arguments):
        self._call('describe_addresses', **arguments)
        return {'Addresses': [{'InstanceId': self.address_holder} if self.address_holder else {}]}

    def associate_address(self, **arguments):
        self._call('associate_address', **arguments)
        self.address_holder = arguments['InstanceId']

    def get_parameter(self, **arguments):
        self._call('get_parameter', **arguments)
        return {'Parameter': {'Value': SECRET}}

    def names(self):
        return [name for name, _ in self.calls]


class ClaimTest(unittest.TestCase):

    def run_claim(self, aws, command='claim', on_sleep=lambda count: None):
        """Runs claim.py; on_sleep is the clock: what happens by the n-th wait."""
        sleeps = []

        def sleep(seconds):
            sleeps.append(seconds)
            self.assertLess(len(sleeps), 50, 'waits for ever')
            on_sleep(len(sleeps))

        def client(service, region):
            self.assertEqual(region, 'eu-north-1')
            return aws

        with tempfile.TemporaryDirectory() as directory:
            settings = os.path.join(directory, 'server.env')
            with open(settings, 'w') as file:
                file.write(SETTINGS)
            out, err = io.StringIO(), io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                status = claim.main([command], settings=settings, client=client, instance=lambda: SELF, sleep=sleep)
        return status, out.getvalue(), err.getvalue(), len(sleeps)

    def test_disk_of_another_server_is_tried_until_free(self):
        aws = FakeAws(holder=OTHER)
        aws.refusals['attach_volume'] = ['IncorrectState']

        def clock(count):
            if count == 3:
                aws.holder = None
            if count == 5:
                aws.state = 'attached'

        status, _, log, sleeps = self.run_claim(aws, on_sleep=clock)

        self.assertEqual((status, sleeps), (0, 5))
        self.assertEqual(aws.names().count('attach_volume'), 4)
        self.assertEqual(set(aws.names()),
                         {'describe_volumes', 'attach_volume', 'describe_addresses', 'associate_address'})
        self.assertIn(('attach_volume', {'VolumeId': 'vol-data', 'InstanceId': SELF, 'Device': '/dev/sdf'}), aws.calls)
        self.assertEqual(log.splitlines(), ['disk: waiting, IncorrectState', 'disk: waiting, VolumeInUse',
                                            'disk: waiting, attaching', 'disk: held by this server',
                                            'address: held by this server'])

    def test_address_only_once_the_disk_is_held(self):
        aws = FakeAws(address_holder=OTHER)

        def clock(count):
            self.assertNotIn('associate_address', aws.names())
            self.assertNotIn('describe_addresses', aws.names())
            if count == 3:
                aws.state = 'attached'

        status, _, _, sleeps = self.run_claim(aws, on_sleep=clock)

        self.assertEqual((status, sleeps), (0, 3))
        self.assertEqual(aws.calls[-1], ('associate_address', {'AllocationId': 'eipalloc-fixed', 'InstanceId': SELF,
                                                              'AllowReassociation': True}))

    def test_address_is_asked_for_again_after_a_refusal(self):
        aws = FakeAws(holder=SELF)
        aws.refusals['associate_address'] = ['IncorrectInstanceState', 'IncorrectInstanceState']

        status, _, log, sleeps = self.run_claim(aws)

        self.assertEqual((status, sleeps), (0, 2))
        self.assertEqual(aws.names().count('associate_address'), 3)
        self.assertEqual(log.count('address: waiting, IncorrectInstanceState'), 1)

    def test_disk_and_address_already_held_are_done(self):
        aws = FakeAws(holder=SELF, address_holder=SELF)

        status, _, _, sleeps = self.run_claim(aws)

        self.assertEqual((status, sleeps), (0, 0))
        self.assertEqual(aws.calls, [('describe_volumes', {'VolumeIds': ['vol-data']}),
                                     ('describe_addresses', {'AllocationIds': ['eipalloc-fixed']})])

    def test_a_refusal_that_stays_ends_with_its_name(self):
        for call, code in (('describe_volumes', 'InvalidVolume.NotFound'),
                           ('attach_volume', 'InvalidVolume.ZoneMismatch'),
                           ('associate_address', 'UnauthorizedOperation')):
            with self.subTest(call):
                aws = FakeAws()
                if call == 'associate_address':
                    aws.holder = SELF
                aws.refusals[call] = [code]

                status, _, log, sleeps = self.run_claim(aws)

                self.assertEqual((status, sleeps), (1, 0))
                self.assertIn(f'AWS refused {call}: {code}', log)
                self.assertEqual(aws.names()[-1], call)

    def test_an_error_that_is_not_a_refusal_is_not_swallowed(self):
        aws = FakeAws()
        aws.describe_volumes = lambda **arguments: {}

        with self.assertRaises(KeyError):
            self.run_claim(aws)

    def test_an_error_without_a_response_is_raised_as_it_is(self):
        # botocore's connection and timeout errors carry response = None.
        class ReadTimeout(Exception):
            response = None

        def time_out(**arguments):
            raise ReadTimeout

        for call, holder in (('describe_volumes', None), ('attach_volume', None), ('associate_address', SELF)):
            with self.subTest(call):
                aws = FakeAws(holder=holder)
                setattr(aws, call, time_out)

                with self.assertRaises(ReadTimeout):
                    self.run_claim(aws)

    def test_parameter_prints_the_value_and_logs_nothing_of_it(self):
        aws = FakeAws()

        status, out, log, _ = self.run_claim(aws, command='parameter')

        self.assertEqual((status, out, log), (0, SECRET + '\n', ''))
        self.assertEqual(aws.calls, [('get_parameter', {'Name': '/ostoja/mail', 'WithDecryption': True})])

    def test_a_refused_parameter_prints_no_value(self):
        aws = FakeAws()
        aws.refusals['get_parameter'] = ['ParameterNotFound']

        status, out, log, _ = self.run_claim(aws, command='parameter')

        self.assertEqual((status, out), (1, ''))
        self.assertIn('AWS refused get_parameter: ParameterNotFound', log)


class InstanceIdTest(unittest.TestCase):

    def test_asks_the_metadata_service_with_a_token(self):
        requests = []

        def urlopen(request, timeout):
            requests.append((request.get_method(), request.full_url, dict(request.header_items())))
            return io.BytesIO(b'made-up-token' if request.get_method() == 'PUT' else SELF.encode())

        self.assertEqual(claim.instance_id(urlopen), SELF)
        base = 'http://169.254.169.254/latest/'
        self.assertEqual(requests, [
            ('PUT', base + 'api/token', {'X-aws-ec2-metadata-token-ttl-seconds': '60'}),
            ('GET', base + 'meta-data/instance-id', {'X-aws-ec2-metadata-token': 'made-up-token'}),
        ])

    def test_the_token_never_goes_to_a_proxy(self):
        hosts = []

        def do_open(handler, connection, request):
            """In place of the connection: notes where it would go."""
            hosts.append(request.host)
            response = urllib.response.addinfourl(io.BytesIO(b'made-up'), {}, request.full_url, 200)
            response.msg = 'OK'
            return response

        with mock.patch.dict(os.environ, {'http_proxy': 'http://proxy.example.org:3128'}, clear=True), \
                mock.patch.object(urllib.request, '_opener', None), \
                mock.patch.object(urllib.request.AbstractHTTPHandler, 'do_open', do_open):
            claim.instance_id()

        self.assertEqual(hosts, ['169.254.169.254', '169.254.169.254'])


if __name__ == '__main__':
    unittest.main()
