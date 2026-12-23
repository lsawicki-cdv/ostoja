import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/client_app.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/linked_item.dart';
import 'package:ostoja_mobile/domain/entities/managed_location.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_views.dart';

const _hoursLabel = "Active hours (account's time zone)";

ManageRow _row(String label, String value) => (label: label, value: value);

/// Sections as comparable text: title, then "kind id caption" per link.
List<String> _sections(List<ManageSection> sections) => [
  for (final section in sections) ...[
    section.title,
    for (final link in section.links)
      '${link.kind?.name} ${link.id} ${link.caption}',
  ],
];

String? _hours(Map<int, List<int>> week) => accessIdsView
    .rows(AccessId(id: 1, enabled: true, activeHours: week))
    .where((row) => row.label == _hoursLabel)
    .firstOrNull
    ?.value;

void main() {
  test('each view has a title and a sentence for an empty list', () {
    expect(
      [
        devicesView.title,
        locationsView.title,
        clientAppsView.title,
        accessIdsView.title,
        notificationsView.title,
        accountView.title,
      ],
      [
        'Devices',
        'Locations',
        'Client apps',
        'Access identifiers',
        'Notifications',
        'Account',
      ],
    );
    expect(devicesView.emptyText, 'No devices in the account.');
    expect(locationsView.emptyText, 'No locations in the account.');
    expect(clientAppsView.emptyText, 'No client apps in the account.');
    expect(accessIdsView.emptyText, 'No access identifiers in the account.');
    expect(notificationsView.emptyText, 'No notifications in the account.');
  });

  group('names', () {
    test('device: comment, else name, else unnamed', () {
      String name({String? comment, String? name}) => devicesView.name(
        Device(id: 4, enabled: true, comment: comment, name: name),
      );

      expect(name(comment: 'Boiler', name: 'SONOFF'), 'Boiler');
      expect(name(comment: ' ', name: 'SONOFF'), 'SONOFF');
      expect(name(), 'Unnamed device');
      expect(devicesView.id(const Device(id: 4, enabled: true)), 4);
    });

    test('client app: caption, else name, else unnamed', () {
      String name({String? caption, String? name}) => clientAppsView.name(
        ClientApp(id: 5, enabled: true, caption: caption, name: name),
      );

      expect(name(caption: 'My phone', name: 'Pixel'), 'My phone');
      expect(name(name: 'Pixel'), 'Pixel');
      expect(name(), 'Unnamed client app');
      expect(clientAppsView.id(const ClientApp(id: 5, enabled: true)), 5);
    });

    test('location and access identifier: caption, else unnamed', () {
      const location = ManagedLocation(id: 2, enabled: true);
      const accessId = AccessId(id: 3, enabled: true);

      expect(locationsView.name(location), 'Unnamed location');
      expect(accessIdsView.name(accessId), 'Unnamed access identifier');
      expect(
        locationsView.name(
          const ManagedLocation(id: 2, enabled: true, caption: 'Home'),
        ),
        'Home',
      );
      expect(
        accessIdsView.name(
          const AccessId(id: 3, enabled: true, caption: 'Family'),
        ),
        'Family',
      );
      expect((locationsView.id(location), accessIdsView.id(accessId)), (2, 3));
    });

    test('notification: title, else body, else unnamed', () {
      String name({String? title, String? body}) => notificationsView.name(
        CloudNotification(id: 6, title: title, body: body),
      );

      expect(name(title: 'Door', body: 'Opened'), 'Door');
      expect(name(title: '', body: 'Opened'), 'Opened');
      expect(name(), 'Unnamed notification');
      expect(notificationsView.id(const CloudNotification(id: 6)), 6);
    });
  });

  group('status', () {
    test('device and client app: off, connected, not connected, unknown', () {
      for (final (enabled, connected, expected) in const [
        (false, true, 'Off in Supla'),
        (false, null, 'Off in Supla'),
        (true, true, 'Connected'),
        (true, false, 'Not connected'),
        (true, null, null),
      ]) {
        final device = Device(id: 1, enabled: enabled, connected: connected);
        final app = ClientApp(id: 1, enabled: enabled, connected: connected);

        expect(devicesView.status(device), expected);
        expect(clientAppsView.status(app), expected);
      }
    });

    test('access identifier: off, active, not active, unknown', () {
      for (final (enabled, activeNow, expected) in const [
        (false, true, 'Off in Supla'),
        (true, true, 'Active now'),
        (true, false, 'Not active now'),
        (true, null, null),
      ]) {
        final accessId = AccessId(
          id: 1,
          enabled: enabled,
          activeNow: activeNow,
        );

        expect(accessIdsView.status(accessId), expected);
      }
    });

    test('location: off, else the number of devices and channels', () {
      const device = LinkedItem(id: 1);
      const channel = LinkedChannel(id: 1, function: ChannelFunction.gate);

      expect(
        locationsView.status(const ManagedLocation(id: 1, enabled: false)),
        'Off in Supla',
      );
      expect(
        locationsView.status(const ManagedLocation(id: 1, enabled: true)),
        '0 devices · 0 channels',
      );
      expect(
        locationsView.status(
          const ManagedLocation(
            id: 1,
            enabled: true,
            devices: [device],
            channels: [channel],
          ),
        ),
        '1 device · 1 channel',
      );
      expect(
        locationsView.status(
          const ManagedLocation(
            id: 1,
            enabled: true,
            devices: [device, device],
            channels: [channel, channel],
          ),
        ),
        '2 devices · 2 channels',
      );
    });

    test('notification: the body; account: none', () {
      expect(
        notificationsView.status(
          const CloudNotification(id: 1, title: 'Door', body: 'Opened'),
        ),
        'Opened',
      );
      expect(
        notificationsView.status(const CloudNotification(id: 1, body: ' ')),
        isNull,
      );
      expect(accountView.status(const AccountDetails()), isNull);
    });

    test('notification without a title: the body shows once, as name', () {
      for (final title in [null, ' ']) {
        final notification = CloudNotification(
          id: 1,
          title: title,
          body: 'Opened',
        );

        expect(notificationsView.name(notification), 'Opened');
        expect(notificationsView.status(notification), isNull);
        expect(notificationsView.rows(notification), [
          _row('Message', 'Opened'),
        ]);
      }
    });
  });

  group('device rows', () {
    final full = Device(
      id: 1,
      enabled: true,
      connected: true,
      name: 'SONOFF',
      comment: 'Boiler',
      softwareVersion: '2.8',
      lastConnected: DateTime(2026, 12, 23, 7, 30),
      lastIp: '192.0.2.1',
      registered: DateTime(2025, 1, 2, 3, 4).toUtc(),
      registrationIp: '192.0.2.2',
      wifiSignal: 72,
      wifiRssi: -61,
    );

    test('every field that has a value', () {
      expect(devicesView.rows(full), [
        _row('Status', 'Connected'),
        _row('Device name', 'SONOFF'),
        _row('Software version', '2.8'),
        _row('Wi-Fi signal', '72 % (-61 dBm)'),
        _row('Last connected', '23 Dec 2026 07:30'),
        _row('IP address', '192.0.2.1'),
        _row('Registered', '2 Jan 2025 03:04'),
        _row('Registration IP address', '192.0.2.2'),
      ]);
    });

    test('a field without a value has no row, except last connected', () {
      expect(devicesView.rows(const Device(id: 1, enabled: true)), [
        _row('Last connected', 'never'),
      ]);
    });

    test('a disabled device says so', () {
      expect(
        devicesView.rows(const Device(id: 1, enabled: false)),
        contains(_row('Status', 'Off in Supla')),
      );
    });

    test('the Wi-Fi signal shows without the RSSI', () {
      expect(
        devicesView.rows(
          const Device(id: 1, enabled: true, connected: true, wifiSignal: 72),
        ),
        contains(_row('Wi-Fi signal', '72 %')),
      );
    });

    test('no Wi-Fi signal unless the device is connected', () {
      for (final connected in [false, null]) {
        final rows = devicesView.rows(
          Device(
            id: 1,
            enabled: true,
            connected: connected,
            wifiSignal: 72,
            wifiRssi: -61,
          ),
        );

        expect(rows.map((row) => row.label), isNot(contains('Wi-Fi signal')));
      }
    });
  });

  group('client app rows', () {
    test('every field that has a value', () {
      final app = ClientApp(
        id: 1,
        enabled: false,
        name: 'Pixel',
        caption: 'My phone',
        softwareVersion: '23.1',
        lastAccess: DateTime(2026, 12, 23, 7, 30),
        lastIp: '192.0.2.1',
        registered: DateTime(2025, 1, 2, 3, 4),
        registrationIp: '192.0.2.2',
      );

      expect(clientAppsView.rows(app), [
        _row('Status', 'Off in Supla'),
        _row('App name', 'Pixel'),
        _row('Software version', '23.1'),
        _row('Last access', '23 Dec 2026 07:30'),
        _row('IP address', '192.0.2.1'),
        _row('Registered', '2 Jan 2025 03:04'),
        _row('Registration IP address', '192.0.2.2'),
      ]);
    });

    test('no values, no rows', () {
      expect(
        clientAppsView.rows(const ClientApp(id: 1, enabled: true)),
        isEmpty,
      );
    });
  });

  group('location rows', () {
    test('only the disabled state', () {
      expect(
        locationsView.rows(const ManagedLocation(id: 1, enabled: true)),
        isEmpty,
      );
      expect(locationsView.rows(const ManagedLocation(id: 1, enabled: false)), [
        _row('Status', 'Off in Supla'),
      ]);
    });
  });

  group('access identifier rows', () {
    test('status, period and active hours', () {
      final accessId = AccessId(
        id: 1,
        enabled: true,
        activeNow: false,
        activeFrom: DateTime(2026, 12, 23, 7, 30),
        activeTo: DateTime(2027, 1, 5, 22, 0).toUtc(),
        activeHours: const {
          1: [8],
        },
      );

      expect(accessIdsView.rows(accessId), [
        _row('Status', 'Not active now'),
        _row('Active from', '23 Dec 2026 07:30'),
        _row('Active until', '5 Jan 2027 22:00'),
        _row(_hoursLabel, 'Mon 08:00-09:00'),
      ]);
    });

    test('a disabled one says so; no values, no rows', () {
      expect(accessIdsView.rows(const AccessId(id: 1, enabled: false)), [
        _row('Status', 'Off in Supla'),
      ]);
      expect(accessIdsView.rows(const AccessId(id: 1, enabled: true)), isEmpty);
    });

    test('hours merge into ranges, one line per weekday in week order', () {
      expect(
        _hours({
          7: [23, 22],
          1: [15, 8, 9, 10, 11, 14, 14],
          2: [],
        }),
        'Mon 08:00-12:00, 14:00-16:00\nSun 22:00-24:00',
      );
      expect(
        _hours({
          3: [for (var hour = 0; hour < 24; hour++) hour],
        }),
        'Wed 00:00-24:00',
      );
    });

    test('a week without hours has no row', () {
      expect(_hours({}), isNull);
      expect(_hours({1: []}), isNull);
    });
  });

  group('notification and account rows', () {
    test('title and message', () {
      expect(
        notificationsView.rows(
          const CloudNotification(id: 1, title: 'Door', body: 'Opened'),
        ),
        [_row('Title', 'Door'), _row('Message', 'Opened')],
      );
      expect(notificationsView.rows(const CloudNotification(id: 1)), isEmpty);
    });

    test('the account with adding on', () {
      final account = AccountDetails(
        email: 'jan@example.com',
        timezone: 'Europe/Warsaw',
        locale: 'pl',
        devicesRegistrationUntil: DateTime(2026, 12, 23, 7, 30),
        clientAppsRegistrationUntil: DateTime(2026, 12, 24, 8, 0).toUtc(),
      );

      expect(accountView.name(account), 'jan@example.com');
      expect(accountView.rows(account), [
        _row('Email', 'jan@example.com'),
        _row('Time zone', 'Europe/Warsaw'),
        _row('Language', 'pl'),
        _row('Adding devices', 'on until 23 Dec 2026 07:30'),
        _row('Adding client apps', 'on until 24 Dec 2026 08:00'),
      ]);
      expect(accountView.sections(account), isEmpty);
    });

    test('the account with adding off and no values', () {
      expect(accountView.name(const AccountDetails()), 'Unnamed account');
      expect(accountView.rows(const AccountDetails()), [
        _row('Adding devices', 'off'),
        _row('Adding client apps', 'off'),
      ]);
    });
  });

  group('sections', () {
    test('device: its location and channels', () {
      const device = Device(
        id: 1,
        enabled: true,
        location: LinkedItem(id: 2),
        channels: [
          LinkedChannel(id: 3, caption: 'Gate', function: ChannelFunction.gate),
          LinkedChannel(id: 4, function: ChannelFunction.valve),
        ],
      );

      final sections = devicesView.sections(device);

      expect(_sections(sections), [
        'Location',
        'location 2 Unnamed location',
        'Channels',
        'null 3 Gate',
        'null 4 Unnamed channel',
      ]);
      expect(sections.first.links.single.icon, locationsView.icon);
      expect(sections.last.links.map((link) => link.icon), [
        builtInIcon(ChannelFunction.gate),
        builtInIcon(ChannelFunction.valve),
      ]);
    });

    test('location: devices, access identifiers and channels', () {
      const location = ManagedLocation(
        id: 1,
        enabled: true,
        devices: [LinkedItem(id: 2)],
        accessIds: [LinkedItem(id: 3)],
        channels: [LinkedChannel(id: 4, function: ChannelFunction.gate)],
      );

      final sections = locationsView.sections(location);

      expect(_sections(sections), [
        'Devices',
        'device 2 Unnamed device',
        'Access identifiers',
        'accessId 3 Unnamed access identifier',
        'Channels',
        'null 4 Unnamed channel',
      ]);
      expect(sections[0].links.single.icon, devicesView.icon);
      expect(sections[1].links.single.icon, accessIdsView.icon);
    });

    test('client app: its access identifier', () {
      const app = ClientApp(
        id: 1,
        enabled: true,
        accessId: LinkedItem(id: 2, caption: 'Family'),
      );

      expect(_sections(clientAppsView.sections(app)), [
        'Access identifier',
        'accessId 2 Family',
      ]);
    });

    test('access identifier: locations and client apps', () {
      const accessId = AccessId(
        id: 1,
        enabled: true,
        locations: [LinkedItem(id: 2)],
        clientApps: [LinkedItem(id: 3)],
      );

      final sections = accessIdsView.sections(accessId);

      expect(_sections(sections), [
        'Locations',
        'location 2 Unnamed location',
        'Client apps',
        'clientApp 3 Unnamed client app',
      ]);
      expect(sections.last.links.single.icon, clientAppsView.icon);
    });

    test('notification: its recipients', () {
      const notification = CloudNotification(
        id: 1,
        recipients: [LinkedItem(id: 2, caption: 'Family')],
      );

      expect(_sections(notificationsView.sections(notification)), [
        'Recipients',
        'accessId 2 Family',
      ]);
    });

    test('nothing related, no section', () {
      expect(devicesView.sections(const Device(id: 1, enabled: true)), isEmpty);
      expect(
        locationsView.sections(const ManagedLocation(id: 1, enabled: true)),
        isEmpty,
      );
      expect(
        clientAppsView.sections(const ClientApp(id: 1, enabled: true)),
        isEmpty,
      );
      expect(
        accessIdsView.sections(const AccessId(id: 1, enabled: true)),
        isEmpty,
      );
      expect(
        notificationsView.sections(const CloudNotification(id: 1)),
        isEmpty,
      );
    });
  });
}
