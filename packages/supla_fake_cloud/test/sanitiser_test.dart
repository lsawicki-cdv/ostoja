import 'dart:convert';

import 'package:supla_fake_cloud/src/sanitiser.dart';
import 'package:test/test.dart';

const _guid = '3f2a9c1e-77b0-4d5e-9a41-0c8d2b6e5f13';
const _email = 'jan.kowalski@example.com';
const _authKey = 'not-a-real-key-0000';

List<Object?> _rawChannels() => [
  {
    'id': 4711,
    'caption': 'Salon grzejnik Kowalski',
    'comment': 'private note',
    'altIcon': 3,
    'userIcon': {'id': 9, 'uuid': _guid},
    'iodeviceId': 900,
    'locationId': 77,
    'location': {'id': 77, 'caption': 'Dom Kowalskich', 'password': 'x'},
    'functionId': 420,
    'function': {
      'id': 420,
      'name': 'HVAC_THERMOSTAT',
      'caption': 'Termostat',
      'output': true,
    },
    'type': {'id': 7000, 'name': 'HVAC', 'caption': 'HVAC'},
    'possibleActions': [
      {
        'id': 10000,
        'name': 'HVAC_SET_TEMPERATURE',
        'nameSlug': 'x',
        'caption': 'Ustaw',
      },
      {'id': 60, 'name': 'TURN_ON', 'nameSlug': 'y', 'caption': 'Wlacz'},
    ],
    'config': {
      'temperatureConstraints': {'roomMin': 5, 'roomMax': 35, 'note': _email},
      'defaultTemperatureConstraintName': 'room',
      'userConfig': {'who': _email},
    },
    'state': {
      'connected': true,
      'connectedCode': 'CONNECTED',
      'mode': 'HEAT',
      'temperatureHeat': 21.5,
      'temperatureCool': null,
      'temperatureMain': 20.1,
      'extendedState': {'text': _authKey},
      'ownerEmail': _email,
    },
    'regIp': '192.168.1.20',
    'authKey': _authKey,
    'guid': _guid,
  },
  {
    'id': 4712,
    'caption': 'Taras',
    'iodeviceId': 901,
    'locationId': 77,
    'location': {'id': 77, 'caption': 'Dom Kowalskich'},
    'functionId': 40,
    'function': {'id': 40, 'name': 'THERMOMETER'},
    'possibleActions': <Object?>[],
    'state': {'connected': true, 'temperature': 12.3},
  },
];

Map<String, Object?> _rawStates() => {
  'states': [
    {
      'id': 4712,
      'iodeviceId': 901,
      'state': {'connected': true, 'temperature': 12.3},
      'checksum': 'abcdef0123456789abcdef0123456789',
    },
    {
      'id': 4711,
      'iodeviceId': 900,
      'state': {'connected': true, 'temperatureHeat': 21.5, 'mode': 'HEAT'},
      'checksum': 'fedcba9876543210fedcba9876543210',
    },
  ],
  'devices': [
    {'id': 900, 'connected': true, 'checksum': 'aaaaaaaaaaaaaaaaaaaa'},
    {'id': 901, 'connected': false, 'checksum': 'bbbbbbbbbbbbbbbbbbbb'},
  ],
};

void main() {
  late Sanitiser sanitiser;
  late List<Map<String, Object?>> channels;
  late Map<String, Object?> states;

  setUp(() {
    sanitiser = Sanitiser();
    channels = sanitiser.channels(_rawChannels());
    states = sanitiser.states(_rawStates());
  });

  test('replaces captions with placeholders', () {
    expect(channels[0]['caption'], 'Channel 1');
    expect(channels[1]['caption'], 'Channel 2');
    final location = channels[0]['location']! as Map;
    expect(location['caption'], 'Location 1');
  });

  test('leaves no identifying value in any file', () {
    final all = jsonEncode([channels, states]);
    for (final secret in [
      'Kowalsk',
      'Salon',
      'Taras',
      'private',
      _email,
      _guid,
      _authKey,
      '192.168',
      'abcdef0123',
      '4711',
      '4712',
    ]) {
      expect(all, isNot(contains(secret)), reason: secret);
    }
  });

  test('maps each original id to the same placeholder in every file', () {
    expect(channels.map((c) => c['id']), [1, 2]);
    expect(channels.map((c) => c['iodeviceId']), [1, 2]);
    expect(channels.map((c) => c['locationId']), [1, 1]);
    final items = (states['states']! as List).cast<Map>();
    expect(items.map((s) => [s['id'], s['iodeviceId']]), [
      [2, 2],
      [1, 1],
    ]);
    final devices = (states['devices']! as List).cast<Map>();
    expect(devices.map((d) => d['id']), [1, 2]);
  });

  test('replaces checksums with short placeholders', () {
    final items = (states['states']! as List).cast<Map>();
    expect(items[0]['checksum'], 'checksum-2');
  });

  test('keeps function, possibleActions, config and state fields', () {
    final c = channels[0];
    expect(c['function'], {'id': 420, 'name': 'HVAC_THERMOSTAT'});
    expect(c['functionId'], 420);
    expect(c['possibleActions'], [
      {'id': 10000, 'name': 'HVAC_SET_TEMPERATURE'},
      {'id': 60, 'name': 'TURN_ON'},
    ]);
    expect(c['config'], {
      'temperatureConstraints': {'roomMin': 5, 'roomMax': 35},
      'defaultTemperatureConstraintName': 'room',
    });
    expect(c['state'], {
      'connected': true,
      'connectedCode': 'CONNECTED',
      'mode': 'HEAT',
      'temperatureHeat': 21.5,
      'temperatureCool': null,
      'temperatureMain': 20.1,
    });
    expect(channels[1]['possibleActions'], isEmpty);
    expect((states['devices']! as List)[1], containsPair('connected', false));
  });

  test('token info keeps only the scope and placeholders', () {
    final info = sanitiser.tokenInfo({
      'expiresAt': 1893456000,
      'scope': 'account_r channels_r',
      'userShortUniqueId': _guid,
      'extra': _email,
    });
    expect(info, {
      'expiresAt': 0,
      'scope': 'channels_r channels_ea locations_r',
      'userShortUniqueId': 'user-placeholder',
    });
  });

  test('adds hand-made switches marked and consistent across files', () {
    sanitiser.addHandmade(channels, states);
    final made = channels.where((c) => c['_handmade'] == true).toList();
    expect(made.map((c) => (c['function']! as Map)['name']), [
      'POWERSWITCH',
      'LIGHTSWITCH',
    ]);
    expect(made.map((c) => c['functionId']), [130, 140]);
    expect(
      made.map((c) => c['type']),
      everyElement({'id': 2900, 'name': 'RELAY'}),
    );
    for (final c in made) {
      expect((c['possibleActions']! as List).map((a) => (a as Map)['name']), [
        'TURN_ON',
        'TURN_OFF',
      ]);
      expect((c['state']! as Map).containsKey('on'), isTrue);
    }
    final ids = channels.map((c) => c['id']).toSet();
    expect(ids, hasLength(4));
    final stateIds = (states['states']! as List).map((s) => (s as Map)['id']);
    expect(stateIds.toSet(), ids);
    final deviceIds = (states['devices']! as List).map((d) => (d as Map)['id']);
    expect(deviceIds.toSet(), channels.map((c) => c['iodeviceId']).toSet());
  });

  test('throws a value-free StateError for a non-integer id', () {
    expect(
      () => Sanitiser().channels([
        {'id': 'secret-id'},
      ]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          isNot(contains('secret')),
        ),
      ),
    );
  });
}
