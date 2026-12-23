import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/client_app.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/managed_location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/list_access_ids.dart';
import 'package:ostoja_mobile/use_cases/list_client_apps.dart';
import 'package:ostoja_mobile/use_cases/list_devices.dart';
import 'package:ostoja_mobile/use_cases/list_locations.dart';
import 'package:ostoja_mobile/use_cases/list_notifications.dart';
import 'package:ostoja_mobile/use_cases/read_account_details.dart';

import 'fake_management_repository.dart';

/// Out of order: a case difference, a tie on the name and two without one.
const _items = <(int, String?)>[
  (6, null),
  (5, 'beta'),
  (4, 'Gamma'),
  (3, ' '),
  (2, 'Beta'),
  (1, 'alpha'),
];

const _sorted = [1, 2, 5, 4, 3, 6];

void main() {
  late FakeManagementRepository repo;
  setUp(() => repo = FakeManagementRepository());

  final lists = <String, Future<List<int>> Function()>{
    'ListDevices': () async {
      repo.devices = [
        for (final (id, name) in _items)
          Device(id: id, name: name, enabled: true),
      ];
      return [for (final d in await ListDevices(repo)()) d.id];
    },
    'ListLocations': () async {
      repo.locations = [
        for (final (id, name) in _items)
          ManagedLocation(id: id, caption: name, enabled: true),
      ];
      return [for (final l in await ListLocations(repo)()) l.id];
    },
    'ListClientApps': () async {
      repo.clientApps = [
        for (final (id, name) in _items)
          ClientApp(id: id, caption: name, enabled: true),
      ];
      return [for (final c in await ListClientApps(repo)()) c.id];
    },
    'ListAccessIds': () async {
      repo.accessIds = [
        for (final (id, name) in _items)
          AccessId(id: id, caption: name, enabled: true),
      ];
      return [for (final a in await ListAccessIds(repo)()) a.id];
    },
    'ListNotifications': () async {
      repo.notifications = [
        for (final (id, name) in _items) CloudNotification(id: id, title: name),
      ];
      return [for (final n in await ListNotifications(repo)()) n.id];
    },
  };

  for (final MapEntry(key: useCase, value: ids) in lists.entries) {
    group(useCase, () {
      test('sorts by the shown name ignoring case, then by id', () async {
        expect(await ids(), _sorted);
        expect(repo.calls, 1);
      });

      test('passes an error of the port on', () async {
        repo.error = const NotReachable('x');
        await expectLater(ids(), throwsA(isA<NotReachable>()));
      });
    });
  }

  group('ReadAccountDetails', () {
    test("returns the port's answer", () async {
      repo.account = const AccountDetails(email: 'a@example.test');
      expect(await ReadAccountDetails(repo)(), same(repo.account));
      expect(repo.calls, 1);
    });

    test('passes an error of the port on', () async {
      repo.error = const NotReachable('x');
      await expectLater(
        ReadAccountDetails(repo)(),
        throwsA(isA<NotReachable>()),
      );
    });
  });
}
