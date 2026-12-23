import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/management_repository.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _token = 'test-token';

void main() {
  late FakeSuplaCloud cloud;
  late SuplaCloudRestClient client;

  tearDown(() {
    client.close();
    return cloud.close();
  });

  Future<ManagementRepository> start({List<String>? scopes}) async {
    cloud = await FakeSuplaCloud.start(token: _token, scopes: scopes);
    client = SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token),
    );
    return client.management;
  }

  test('the six reads, with links that resolve across them', () async {
    final m = await start();
    final devices = await m.listDevices();
    final locations = await m.listLocations();
    final apps = await m.listClientApps();
    final accessIds = await m.listAccessIds();
    final notifications = await m.listNotifications();
    final account = await m.accountDetails();

    expect(account.email, 'owner@example.org');
    for (final list in [devices, locations, apps, accessIds, notifications]) {
      expect(list, isNotEmpty);
    }

    final deviceNames = {for (final d in devices) d.id: d.shownName};
    final locationIds = locations.map((l) => l.id).toSet();
    final appIds = apps.map((a) => a.id).toSet();
    final accessIdIds = accessIds.map((a) => a.id).toSet();

    for (final d in devices) {
      expect(locationIds, contains(d.location!.id));
    }
    final linkedDevices = [for (final l in locations) ...l.devices];
    expect(linkedDevices, isNotEmpty);
    for (final d in linkedDevices) {
      expect(deviceNames, containsPair(d.id, d.caption));
    }
    final linkedAccessIds = {
      for (final l in locations)
        for (final a in l.accessIds) a.id,
      for (final a in apps) ?a.accessId?.id,
      for (final n in notifications)
        for (final a in n.recipients) a.id,
    };
    final linkedLocations = {
      for (final a in accessIds)
        for (final l in a.locations) l.id,
    };
    final linkedApps = {
      for (final a in accessIds)
        for (final c in a.clientApps) c.id,
    };
    for (final (linked, ids) in [
      (linkedAccessIds, accessIdIds),
      (linkedLocations, locationIds),
      (linkedApps, appIds),
    ]) {
      expect(linked, isNotEmpty);
      expect(ids, containsAll(linked));
    }
    expect(devices.map((d) => d.wifiSignal).nonNulls, isNotEmpty);
  });

  test('a channel that inherits its location is listed under it', () async {
    final m = await start();
    final devices = await m.listDevices();
    final locations = await m.listLocations();
    final channels = await client.listChannels();

    // In its device's location, so the location's own answer leaves it out.
    final (device, channel) = [
      for (final d in devices)
        for (final c in d.channels)
          if (channels.any(
            (full) => full.id == c.id && full.location.id == d.location!.id,
          ))
            (d, c),
    ].first;
    final location = locations.firstWhere((l) => l.id == device.location!.id);
    expect(location.channels.map((c) => c.id), contains(channel.id));
  });

  test('a token without iodevices_r is Unauthorized', () async {
    final m = await start(scopes: ['channels_r', 'locations_r']);
    await expectLater(m.listDevices(), throwsA(isA<Unauthorized>()));
  });
}
