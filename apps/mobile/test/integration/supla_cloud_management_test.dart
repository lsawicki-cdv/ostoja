import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/management_repository.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';

const _base = 'https://cloud.test/api/3/';
const _devicesPath = 'iodevices?include=channels,location,connected,state';
const _locationsPath = 'locations?include=iodevices,accessids';
const _clientAppsPath = 'client-apps?include=accessId,connected';
const _accessIdsPath = 'accessids?include=locations,clientApps,activeNow';
const _notificationsPath = 'notifications?include=accessIds';
const _accountPath = 'users/current';

final _calls = <String, Future<Object?> Function(ManagementRepository)>{
  'listDevices': (m) => m.listDevices(),
  'listLocations': (m) => m.listLocations(),
  'listClientApps': (m) => m.listClientApps(),
  'listAccessIds': (m) => m.listAccessIds(),
  'listNotifications': (m) => m.listNotifications(),
  'accountDetails': (m) => m.accountDetails(),
};

void main() {
  late List<http.BaseRequest> seen;

  /// [replies] are by path under the API base; a missing one is `[]`.
  ManagementRepository repo(
    Map<String, Object?> replies, {
    Map<String, int> statuses = const {},
    Object? error,
  }) {
    seen = [];
    return SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse('https://cloud.test'), token: 'sekret'),
      httpClient: MockClient((request) async {
        seen.add(request);
        if (error != null) throw error;
        final path = request.url.toString().substring(_base.length);
        final reply = replies.containsKey(path) ? replies[path] : const [];
        return http.Response(
          reply is String ? reply : jsonEncode(reply),
          statuses[path] ?? 200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ).management;
  }

  group('requests', () {
    final expected = {
      'listDevices': [_devicesPath],
      'listLocations': [_locationsPath, 'channels'],
      'listClientApps': [_clientAppsPath],
      'listAccessIds': [_accessIdsPath],
      'listNotifications': [_notificationsPath],
      'accountDetails': [_accountPath],
    };

    for (final MapEntry(key: name, value: paths) in expected.entries) {
      test('$name sends only its GETs', () async {
        final m = repo({
          _accountPath: {'email': 'a@example.org'},
        });
        await _calls[name]!(m);
        expect(seen.map((r) => r.method), everyElement('GET'));
        expect(
          seen.map((r) => r.url.toString()),
          unorderedEquals([for (final p in paths) '$_base$p']),
        );
        for (final r in seen) {
          expect(r.url.toString(), isNot(contains('password')));
        }
      });
    }
  });

  group('fields', () {
    test('a device', () async {
      final d = (await repo({
        _devicesPath: [
          {
            'id': 1,
            'name': 'HUB',
            'comment': 'Hall',
            'enabled': true,
            'connected': false,
            'softwareVersion': '2.8',
            'lastConnected': '2026-02-11T06:40:00+00:00',
            'lastIpv4': '192.0.2.11',
            'regDate': '2025-03-02T09:15:00+00:00',
            'regIpv4': '192.0.2.10',
            'location': {'id': 4, 'caption': 'Ground floor'},
            'channels': [
              {'id': 8, 'caption': 'Lamp', 'functionId': 140},
            ],
          },
        ],
      }).listDevices()).single;
      expect(d.id, 1);
      expect(d.name, 'HUB');
      expect(d.comment, 'Hall');
      expect(d.enabled, isTrue);
      expect(d.connected, isFalse);
      expect(d.softwareVersion, '2.8');
      expect(d.lastConnected, DateTime.utc(2026, 2, 11, 6, 40));
      expect(d.lastIp, '192.0.2.11');
      expect(d.registered, DateTime.utc(2025, 3, 2, 9, 15));
      expect(d.registrationIp, '192.0.2.10');
      expect(d.location!.id, 4);
      expect(d.location!.caption, 'Ground floor');
      expect(d.channels.single.id, 8);
      expect(d.channels.single.caption, 'Lamp');
      expect(d.channels.single.function, ChannelFunction.lightSwitch);
    });

    test('a location', () async {
      final l = (await repo({
        _locationsPath: [
          {
            'id': 4,
            'caption': 'Ground floor',
            'enabled': true,
            'ioDevices': [
              {'id': 1, 'name': 'HUB'},
            ],
            'accessIds': [
              {'id': 2, 'caption': 'Family'},
            ],
          },
        ],
        'channels': [
          {'id': 8, 'caption': 'Lamp', 'functionId': 140, 'locationId': 4},
        ],
      }).listLocations()).single;
      expect(l.id, 4);
      expect(l.caption, 'Ground floor');
      expect(l.enabled, isTrue);
      expect(l.devices.single.id, 1);
      expect(l.accessIds.single.id, 2);
      expect(l.accessIds.single.caption, 'Family');
      expect(l.channels.single.id, 8);
      expect(l.channels.single.caption, 'Lamp');
      expect(l.channels.single.function, ChannelFunction.lightSwitch);
    });

    test('a client app', () async {
      final a = (await repo({
        _clientAppsPath: [
          {
            'id': 3,
            'name': 'Phone',
            'caption': 'Mine',
            'enabled': true,
            'connected': true,
            'softwareVersion': '23.11',
            'lastAccessDate': '2026-02-11T07:05:00+00:00',
            'lastAccessIpv4': '192.0.2.31',
            'regDate': '2025-05-01T08:00:00+00:00',
            'regIpv4': '192.0.2.30',
            'accessId': {'id': 2, 'caption': 'Family'},
          },
        ],
      }).listClientApps()).single;
      expect(a.id, 3);
      expect(a.name, 'Phone');
      expect(a.caption, 'Mine');
      expect(a.enabled, isTrue);
      expect(a.connected, isTrue);
      expect(a.softwareVersion, '23.11');
      expect(a.lastAccess, DateTime.utc(2026, 2, 11, 7, 5));
      expect(a.lastIp, '192.0.2.31');
      expect(a.registered, DateTime.utc(2025, 5, 1, 8));
      expect(a.registrationIp, '192.0.2.30');
      expect(a.accessId!.id, 2);
      expect(a.accessId!.caption, 'Family');
    });

    test('an access identifier', () async {
      final a = (await repo({
        _accessIdsPath: [
          {
            'id': 2,
            'caption': 'Family',
            'enabled': true,
            'activeNow': false,
            'activeFrom': '2026-01-01T00:00:00+00:00',
            'activeTo': '2030-12-31T23:00:00+00:00',
            'activeHours': {
              '1': [7, 8],
              '7': [0, 23],
            },
            'locations': [
              {'id': 4, 'caption': 'Ground floor'},
            ],
            'clientApps': [
              {'id': 3, 'name': 'Phone'},
            ],
          },
        ],
      }).listAccessIds()).single;
      expect(a.id, 2);
      expect(a.caption, 'Family');
      expect(a.enabled, isTrue);
      expect(a.activeNow, isFalse);
      expect(a.activeFrom, DateTime.utc(2026));
      expect(a.activeTo, DateTime.utc(2030, 12, 31, 23));
      expect(a.activeHours, {
        1: [7, 8],
        7: [0, 23],
      });
      expect(a.locations.single.id, 4);
      expect(a.clientApps.single.id, 3);
    });

    test('a notification', () async {
      final n = (await repo({
        _notificationsPath: [
          {
            'id': 5,
            'title': 'Gate',
            'body': 'Left open',
            'accessIds': [
              {'id': 2, 'caption': 'Family'},
            ],
          },
        ],
      }).listNotifications()).single;
      expect(n.id, 5);
      expect(n.title, 'Gate');
      expect(n.body, 'Left open');
      expect(n.recipients.single.id, 2);
      expect(n.recipients.single.caption, 'Family');
    });

    test('the account', () async {
      final a = await repo({
        _accountPath: {
          'email': 'owner@example.org',
          'timezone': 'Europe/Warsaw',
          'locale': 'en',
          'ioDevicesRegistrationEnabled': '2026-02-17T12:00:00+00:00',
          'clientsRegistrationEnabled': '2026-02-18T12:00:00+00:00',
        },
      }).accountDetails();
      expect(a.email, 'owner@example.org');
      expect(a.timezone, 'Europe/Warsaw');
      expect(a.locale, 'en');
      expect(a.devicesRegistrationUntil, DateTime.utc(2026, 2, 17, 12));
      expect(a.clientAppsRegistrationUntil, DateTime.utc(2026, 2, 18, 12));
    });

    test('a blank caption or comment is null', () async {
      final device = (await repo({
        _devicesPath: [
          {
            'id': 1,
            'comment': '  ',
            'channels': [
              {'id': 8, 'caption': ''},
            ],
          },
        ],
      }).listDevices()).single;
      expect(device.comment, isNull);
      expect(device.channels.single.caption, isNull);

      final location = (await repo({
        _locationsPath: [
          {'id': 4, 'caption': ' '},
        ],
      }).listLocations()).single;
      expect(location.caption, isNull);

      final app = (await repo({
        _clientAppsPath: [
          {'id': 3, 'caption': ''},
        ],
      }).listClientApps()).single;
      expect(app.caption, isNull);

      final accessId = (await repo({
        _accessIdsPath: [
          {'id': 2, 'caption': ''},
        ],
      }).listAccessIds()).single;
      expect(accessId.caption, isNull);
    });
  });

  group('linked names', () {
    const items = [
      {'id': 1, 'comment': 'Comment', 'name': 'Name', 'caption': 'Caption'},
      {'id': 2, 'comment': ' ', 'name': 'Name', 'caption': ''},
      {'id': 3, 'comment': 7, 'name': ' ', 'caption': null},
    ];

    test('a device is named by its comment, else its name', () async {
      final l = (await repo({
        _locationsPath: [
          {'id': 4, 'ioDevices': items},
        ],
      }).listLocations()).single;
      expect(l.devices.map((d) => d.caption), ['Comment', 'Name', null]);
    });

    test('a client app is named by its caption, else its name', () async {
      final a = (await repo({
        _accessIdsPath: [
          {'id': 2, 'clientApps': items},
        ],
      }).listAccessIds()).single;
      expect(a.clientApps.map((c) => c.caption), ['Caption', 'Name', null]);
    });

    test('other items are named by their caption', () async {
      final a = (await repo({
        _accessIdsPath: [
          {'id': 2, 'locations': items},
        ],
      }).listAccessIds()).single;
      expect(a.locations.map((l) => l.caption), ['Caption', null, null]);
    });
  });

  group('bad values', () {
    const badEntries = [
      null,
      'text',
      7,
      <String, Object?>{},
      {'id': '1'},
      {'id': 1.5},
    ];

    test('an entry without an integer id is dropped', () async {
      const list = [
        ...badEntries,
        {'id': 9},
      ];
      final m = repo({
        _devicesPath: list,
        _locationsPath: list,
        _clientAppsPath: list,
        _accessIdsPath: list,
        _notificationsPath: list,
      });
      expect((await m.listDevices()).map((e) => e.id), [9]);
      expect((await m.listLocations()).map((e) => e.id), [9]);
      expect((await m.listClientApps()).map((e) => e.id), [9]);
      expect((await m.listAccessIds()).map((e) => e.id), [9]);
      expect((await m.listNotifications()).map((e) => e.id), [9]);
    });

    test('also among linked items', () async {
      const linked = [
        ...badEntries,
        {'id': 9},
      ];
      final device = (await repo({
        _devicesPath: [
          {'id': 1, 'channels': linked, 'location': <String, Object?>{}},
        ],
      }).listDevices()).single;
      expect(device.channels.map((c) => c.id), [9]);
      expect(device.channels.single.function, ChannelFunction.unsupported);
      expect(device.location, isNull);
      final accessId = (await repo({
        _accessIdsPath: [
          {'id': 2, 'locations': linked, 'clientApps': linked},
        ],
      }).listAccessIds()).single;
      expect(accessId.locations.map((e) => e.id), [9]);
      expect(accessId.clientApps.map((e) => e.id), [9]);
    });

    /// Every key wrongly typed.
    Map<String, Object?> wrong(List<String> keys) => {
      'id': 1,
      for (final k in keys) k: 12,
    };

    test('a wrongly typed or missing field gives nothing', () async {
      for (final entry in [
        wrong([
          'name',
          'comment',
          'enabled',
          'connected',
          'softwareVersion',
          'lastConnected',
          'lastIpv4',
          'regDate',
          'regIpv4',
          'location',
          'channels',
        ]),
        {'id': 1},
      ]) {
        final d = (await repo({
          _devicesPath: [entry],
        }).listDevices()).single;
        expect([
          d.name,
          d.comment,
          d.connected,
          d.softwareVersion,
          d.lastConnected,
          d.lastIp,
          d.registered,
          d.registrationIp,
          d.location,
          d.wifiSignal,
          d.wifiRssi,
        ], everyElement(isNull));
        expect(d.enabled, isFalse);
        expect(d.channels, isEmpty);
      }

      final l = (await repo({
        _locationsPath: [
          wrong(['caption', 'enabled', 'ioDevices', 'accessIds']),
        ],
      }).listLocations()).single;
      expect(l.caption, isNull);
      expect(l.enabled, isFalse);
      expect(l.devices, isEmpty);
      expect(l.accessIds, isEmpty);
      expect(l.channels, isEmpty);

      final a = (await repo({
        _clientAppsPath: [
          wrong([
            'name',
            'caption',
            'enabled',
            'connected',
            'softwareVersion',
            'lastAccessDate',
            'lastAccessIpv4',
            'regDate',
            'regIpv4',
            'accessId',
          ]),
        ],
      }).listClientApps()).single;
      expect([
        a.name,
        a.caption,
        a.connected,
        a.softwareVersion,
        a.lastAccess,
        a.lastIp,
        a.registered,
        a.registrationIp,
        a.accessId,
      ], everyElement(isNull));
      expect(a.enabled, isFalse);

      final i = (await repo({
        _accessIdsPath: [
          wrong([
            'caption',
            'enabled',
            'activeNow',
            'activeFrom',
            'activeTo',
            'activeHours',
            'locations',
            'clientApps',
          ]),
        ],
      }).listAccessIds()).single;
      expect([
        i.caption,
        i.activeNow,
        i.activeFrom,
        i.activeTo,
        i.activeHours,
      ], everyElement(isNull));
      expect(i.enabled, isFalse);
      expect(i.locations, isEmpty);
      expect(i.clientApps, isEmpty);

      final n = (await repo({
        _notificationsPath: [
          wrong(['title', 'body', 'accessIds']),
        ],
      }).listNotifications()).single;
      expect([n.title, n.body], everyElement(isNull));
      expect(n.recipients, isEmpty);

      final account = await repo({
        _accountPath: {
          'email': 'a@example.org',
          'timezone': 1,
          'locale': [],
          'ioDevicesRegistrationEnabled': true,
        },
      }).accountDetails();
      expect([
        account.timezone,
        account.locale,
        account.devicesRegistrationUntil,
        account.clientAppsRegistrationUntil,
      ], everyElement(isNull));
    });

    test('a list body that is not a list is a ServerError', () async {
      for (final body in <Object?>[<String, Object?>{}, null, 'x', '<html>']) {
        for (final (call, path) in [
          ('listDevices', _devicesPath),
          ('listLocations', _locationsPath),
          ('listLocations', 'channels'),
          ('listClientApps', _clientAppsPath),
          ('listAccessIds', _accessIdsPath),
          ('listNotifications', _notificationsPath),
        ]) {
          await expectLater(
            _calls[call]!(repo({path: body})),
            throwsA(isA<ServerError>()),
            reason: '$path $body',
          );
        }
      }
    });

    test('an account without a string email is a ServerError', () async {
      for (final body in <Object?>[
        [],
        null,
        <String, Object?>{},
        {'email': 1},
      ]) {
        await expectLater(
          repo({_accountPath: body}).accountDetails(),
          throwsA(isA<ServerError>()),
          reason: '$body',
        );
      }
    });
  });

  test('an IP address that is not one is null', () async {
    for (final ip in <Object?>[
      3232235777,
      'host.example.org',
      'not an address',
      '256.0.0.1',
      '192.0.2',
      '',
    ]) {
      final d = (await repo({
        _devicesPath: [
          {'id': 1, 'lastIpv4': ip, 'regIpv4': ip},
        ],
      }).listDevices()).single;
      expect([d.lastIp, d.registrationIp], everyElement(isNull), reason: '$ip');
    }
  });

  test('a date that does not parse is null', () async {
    for (final date in <Object?>[1700000000, 'yesterday', '']) {
      final a = (await repo({
        _accessIdsPath: [
          {'id': 1, 'activeFrom': date, 'activeTo': date},
        ],
      }).listAccessIds()).single;
      expect([a.activeFrom, a.activeTo], everyElement(isNull), reason: '$date');
    }
  });

  test('weekdays and hours out of range are dropped', () async {
    final list = await repo({
      _accessIdsPath: [
        {
          'id': 1,
          'activeHours': {
            '0': [1],
            '1': [-1, 0, 23, 24, '5', 1.5],
            '7': [12],
            '8': [1],
            'x': [1],
            '2': 'all',
          },
        },
        {'id': 2, 'activeHours': null},
      ],
    }).listAccessIds();
    expect(list.first.activeHours, {
      1: [0, 23],
      7: [12],
    });
    expect(list.last.activeHours, isNull);
  });

  group('locations', () {
    test('a channel lands under the location of its locationId', () async {
      final list = await repo({
        _locationsPath: [
          {'id': 1, 'channels': []},
          {'id': 2},
        ],
        'channels': [
          {'id': 10, 'locationId': 2},
          {'id': 11, 'locationId': 1},
          {'id': 12, 'locationId': 2},
          {'id': 13, 'locationId': 99},
          {'id': 14},
          {'locationId': 1},
          'text',
        ],
      }).listLocations();
      expect(list.first.channels.map((c) => c.id), [11]);
      expect(list.last.channels.map((c) => c.id), [10, 12]);
    });

    for (final path in [_locationsPath, 'channels']) {
      test('a failure of $path fails the whole list', () async {
        await expectLater(
          repo({}, statuses: {path: 500}).listLocations(),
          throwsA(isA<ServerError>()),
        );
        await expectLater(
          repo({}, statuses: {path: 403}).listLocations(),
          throwsA(isA<Unauthorized>()),
        );
      });
    }

    test('both requests failing gives one error', () async {
      await expectLater(
        repo(
          {},
          statuses: {_locationsPath: 401, 'channels': 500},
        ).listLocations(),
        throwsA(isA<DomainError>()),
      );
    });
  });

  test('device signal is of the first channel with a usable one', () async {
    Map<String, Object?> channel(Map<String, Object?> extended) => {
      'id': 1,
      'state': {'extendedState': extended},
    };
    final list = await repo({
      _devicesPath: [
        {
          'id': 1,
          'channels': [
            {'id': 1},
            channel({'bridgeNodeSignalStrength': 90, 'wifiRSSI': -10}),
            channel({'wifiSignalStrength': 101, 'wifiRSSI': -20}),
            channel({'wifiSignalStrength': 60, 'wifiRSSI': -70}),
            channel({'wifiSignalStrength': 80, 'wifiRSSI': -40}),
          ],
        },
        {
          'id': 2,
          'channels': [
            channel({'wifiSignalStrength': 0, 'wifiRSSI': 'weak'}),
          ],
        },
        {
          'id': 3,
          'channels': [
            channel({'wifiRSSI': -50}),
          ],
        },
      ],
    }).listDevices();
    expect(list.map((d) => (d.wifiSignal, d.wifiRssi)), [
      (60, -70),
      (0, null),
      (null, null),
    ]);
  });

  group('errors', () {
    Matcher clean<T extends DomainError>() => throwsA(
      isA<T>().having(
        (e) => e.message,
        'message',
        allOf(
          isNot(contains('sekret')),
          isNot(contains('cloud.test')),
          isNot(contains('BODY')),
        ),
      ),
    );

    for (final MapEntry(key: name, value: call) in _calls.entries) {
      test(name, () async {
        Map<String, int> all(int status) => {
          for (final p in [
            _devicesPath,
            _locationsPath,
            'channels',
            _clientAppsPath,
            _accessIdsPath,
            _notificationsPath,
            _accountPath,
          ])
            p: status,
        };
        final replies = {
          for (final p in all(200).keys) p: 'BODY sekret cloud.test',
        };
        for (final status in [401, 403]) {
          await expectLater(
            call(repo(replies, statuses: all(status))),
            clean<Unauthorized>(),
          );
        }
        await expectLater(
          call(repo(replies, statuses: all(500))),
          clean<ServerError>(),
        );
        await expectLater(call(repo(replies)), clean<ServerError>());
        await expectLater(
          call(
            repo(
              replies,
              error: http.ClientException('BODY sekret cloud.test'),
            ),
          ),
          clean<NotReachable>(),
        );
      });
    }
  });
}
