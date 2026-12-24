#!/usr/bin/env python3
"""Writes the server's state to CloudWatch: four values, whose alarms are in warnings.tf."""
import json
import os
import shutil
import socket
import ssl
import subprocess
import sys
import time

SETTINGS = '/etc/ostoja/server.env'
NAMESPACE = 'Ostoja'
# The services of server/stack/compose.yml.
SERVICES = ('caddy', 'supla-cloud', 'supla-db', 'supla-server')
COMPOSE = ['docker', 'compose', '-f', '/opt/ostoja/server/stack/compose.yml', 'ps', '-a', '--format', 'json']
# The system disk and the data disk.
DISKS = ('/', '/srv/ostoja')
# Every reading has its own limit; together they stay below the service's TimeoutStartSec.
DOCKER_SECONDS = 60
HTTPS_SECONDS = 10


def read_services(run) -> list:
    """The stack's containers, as compose lists them."""
    out = run(COMPOSE, capture_output=True, text=True, check=True, timeout=DOCKER_SECONDS).stdout
    return [json.loads(line) for line in out.splitlines()]


def read_disks(usage, ismount) -> list:
    """Total, used and free of each disk."""
    # Unmounted, the directory would answer for the system disk.
    if not all(map(ismount, DISKS)):
        raise OSError('not mounted')
    return [usage(path) for path in DISKS]


def read_certificate(domain: str, context: ssl.SSLContext | None = None) -> float:
    """When the website's certificate ends; raises for one that a client would not accept."""
    context = context or ssl.create_default_context()
    with socket.create_connection((domain, 443), timeout=HTTPS_SECONDS) as connection:
        with context.wrap_socket(connection, server_hostname=domain) as tls:
            return ssl.cert_time_to_seconds(tls.getpeercert()['notAfter'])


def read_backup(ec2, volume: str) -> tuple:
    """The data disk's snapshots, and when the disk was created."""
    query = {'OwnerIds': ['self'], 'Filters': [{'Name': 'volume-id', 'Values': [volume]}]}
    snapshots = []
    while True:
        page = ec2.describe_snapshots(**query)
        snapshots += page['Snapshots']
        if not page.get('NextToken'):
            break
        query['NextToken'] = page['NextToken']
    return snapshots, ec2.describe_volumes(VolumeIds=[volume])['Volumes'][0]['CreateTime']


def decide(services, disks, expires, backup, now: float) -> dict:
    """The values by metric name, from the readings; a reading that failed is None."""
    # "starting" is not up: Docker resets the health at each restart, so a crash loop mostly shows it.
    # A service without a health check has '' there.
    up = {c['Service'] for c in services or () if c['State'] == 'running' and c['Health'] in ('healthy', '')}
    # A certificate that cannot be read is no problem: a closed server has none.
    values = {'Problems': len(set(SERVICES) - up) + (disks is None) + (backup is None),
              'CertificateDaysLeft': 0 if expires is None else max(0, (expires - now) / 86400)}
    if disks is not None:
        # As df counts, without the blocks reserved for root.
        values['DiskUsedPercent'] = max(100 * used / (used + free) for _, used, free in disks)
    if backup is not None:
        snapshots, created = backup
        finished = [s['StartTime'] for s in snapshots if s['State'] == 'completed']
        values['SnapshotAgeHours'] = (now - max(finished, default=created).timestamp()) / 3600
    return values


def error_name(error: Exception) -> str:
    """AWS's name of a refusal, else the error's type: messages can carry account details."""
    # botocore's connection and timeout errors have the attribute, set to None.
    return (getattr(error, 'response', None) or {}).get('Error', {}).get('Code') or type(error).__name__


def attempt(what: str, read, *arguments):
    """The reading, or None when it fails, so that the others are still made."""
    try:
        return read(*arguments)
    except Exception as error:
        print(f'watch.py: {what}: {error_name(error)}', file=sys.stderr)
        return None


def aws_client(service: str, region: str):
    """A boto3 client; imported here, so that the tests need nothing installed."""
    import boto3
    from botocore.config import Config
    limits = Config(connect_timeout=5, read_timeout=10, retries={'total_max_attempts': 2})
    return boto3.client(service, region_name=region, config=limits)


def main(settings=SETTINGS, client=aws_client, run=subprocess.run, usage=shutil.disk_usage, ismount=os.path.ismount,
         certificate=read_certificate, now=time.time) -> int:
    """Reads, decides and writes once; returns the exit status."""
    with open(settings) as file:
        config = dict(line.rstrip('\n').split('=', 1) for line in file if '=' in line)
    ec2 = client('ec2', config['REGION'])
    values = decide(services=attempt('services', read_services, run),
                    disks=attempt('disks', read_disks, usage, ismount),
                    expires=attempt('certificate', certificate, config['DOMAIN']),
                    backup=attempt('snapshots', read_backup, ec2, config['DATA_VOLUME_ID']),
                    now=now())
    try:
        client('cloudwatch', config['REGION']).put_metric_data(
            Namespace=NAMESPACE, MetricData=[{'MetricName': name, 'Value': value} for name, value in values.items()])
    except Exception as error:
        print(f'watch.py: metrics not written: {error_name(error)}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
