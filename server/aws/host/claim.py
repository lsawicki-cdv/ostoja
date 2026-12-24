#!/usr/bin/env python3
"""Attaches the data disk and takes the fixed address (claim), or prints the mail settings (parameter)."""
import sys
import time
import urllib.request
from collections.abc import Callable

SETTINGS = '/etc/ostoja/server.env'
METADATA = 'http://169.254.169.254/latest'
# Refusals that end by themselves: the old server still holds the disk, or the disk or this server is not ready.
TRANSIENT = {'VolumeInUse', 'IncorrectState', 'IncorrectInstanceState'}
WAIT_SECONDS = 10


def error_code(error: Exception) -> str | None:
    """AWS's name of a refusal, or None for any other error."""
    # botocore's connection and timeout errors have the attribute, set to None.
    return (getattr(error, 'response', None) or {}).get('Error', {}).get('Code')


def reporter() -> Callable[[str], None]:
    """A log that leaves out a line equal to the one before it, so a long wait fills no journal."""
    last = None

    def report(line: str) -> None:
        nonlocal last
        if line != last:
            print(line, file=sys.stderr, flush=True)
            last = line

    return report


def claim_disk(ec2, volume: str, instance: str, sleep) -> None:
    """Returns once the disk is attached to this server, however long another one holds it."""
    report = reporter()
    while True:
        attachments = ec2.describe_volumes(VolumeIds=[volume])['Volumes'][0]['Attachments']
        state = next((a['State'] for a in attachments if a['InstanceId'] == instance), None)
        if state == 'attached':
            break
        if state is None:
            try:
                # The system renames the device, so the disk is found by its id, not by this name.
                ec2.attach_volume(VolumeId=volume, InstanceId=instance, Device='/dev/sdf')
                state = 'attaching'
            except Exception as error:
                state = error_code(error)
                if state not in TRANSIENT:
                    raise
        report(f'disk: waiting, {state}')
        sleep(WAIT_SECONDS)
    report('disk: held by this server')


def claim_address(ec2, allocation: str, instance: str, sleep) -> None:
    """Returns once the address is this server's, taking it from an old server that still has it."""
    report = reporter()
    while ec2.describe_addresses(AllocationIds=[allocation])['Addresses'][0].get('InstanceId') != instance:
        try:
            ec2.associate_address(AllocationId=allocation, InstanceId=instance, AllowReassociation=True)
            break
        except Exception as error:
            code = error_code(error)
            if code not in TRANSIENT:
                raise
        report(f'address: waiting, {code}')
        sleep(WAIT_SECONDS)
    report('address: held by this server')


def instance_id(urlopen=None) -> str:
    """This server's id, from the metadata service (IMDSv2)."""
    # Without proxies: one named in the environment would get the token.
    urlopen = urlopen or urllib.request.build_opener(urllib.request.ProxyHandler({})).open

    def ask(method: str, path: str, headers: dict) -> str:
        request = urllib.request.Request(f'{METADATA}/{path}', headers=headers, method=method)
        with urlopen(request, timeout=10) as response:
            return response.read().decode()

    token = ask('PUT', 'api/token', {'X-aws-ec2-metadata-token-ttl-seconds': '60'})
    return ask('GET', 'meta-data/instance-id', {'X-aws-ec2-metadata-token': token})


def aws_client(service: str, region: str):
    """A boto3 client; imported here, so that the tests need nothing installed."""
    import boto3
    return boto3.client(service, region_name=region)


def main(arguments: list, settings=SETTINGS, client=aws_client, instance=instance_id, sleep=time.sleep) -> int:
    """Runs one of the two calls; returns the exit status."""
    if arguments not in (['claim'], ['parameter']):
        print('usage: claim.py claim|parameter', file=sys.stderr)
        return 2
    with open(settings) as file:
        values = dict(line.rstrip('\n').split('=', 1) for line in file if '=' in line)
    try:
        if arguments == ['parameter']:
            ssm = client('ssm', values['REGION'])
            print(ssm.get_parameter(Name=values['MAIL_PARAMETER'], WithDecryption=True)['Parameter']['Value'])
        else:
            ec2 = client('ec2', values['REGION'])
            server = instance()
            claim_disk(ec2, values['DATA_VOLUME_ID'], server, sleep)
            claim_address(ec2, values['ADDRESS_ID'], server, sleep)
    except Exception as error:
        code = error_code(error)
        if code is None:
            raise
        # The name only: AWS's messages can carry account details.
        print(f'claim.py: AWS refused {error.operation_name}: {code}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
