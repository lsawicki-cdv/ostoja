import 'dart:convert';
import 'dart:io';

import 'package:supla_fake_cloud/src/sanitiser.dart';
import 'package:test/test.dart';

const _guid = '3f2a9c1e-77b0-4d5e-9a41-0c8d2b6e5f13';
const _email = 'jan.kowalski@example.com';
const _authKey = 'not-a-real-key-0000';

// The made-up schedule of design 5.7: program 1 on weekdays 06:00-08:00 and
// 16:00-22:00 and weekends 08:00-23:00, otherwise program 2.
Map<String, Object?> get _madeUpSchedule {
  final quarters = <int>[];
  for (var day = 0; day < 7; day++) {
    final ranges = day < 5 ? [(24, 32), (64, 88)] : [(32, 92)];
    for (var q = 0; q < 96; q++) {
      quarters.add(ranges.any((r) => q >= r.$1 && q < r.$2) ? 1 : 2);
    }
  }
  return {
    'quarters': quarters,
    'programSettings': {
      '1': {'mode': 'HEAT', 'setpointTemperatureHeat': 21},
      '2': {'mode': 'HEAT', 'setpointTemperatureHeat': 17},
    },
  };
}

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
      'scope': 'channels_r channels_rw channels_ea locations_r scenes_r scenes_ea channelgroups_r channelgroups_ea schedules_r schedules_rw iodevices_r clientapps_r accessids_r account_r',
      'userShortUniqueId': 'user-placeholder',
    });
  });

  group('weekly schedule', () {
    Map<String, Object?> configOf(Map<String, Object?> config) =>
        Sanitiser().channels([
              {
                'id': 1,
                'iodeviceId': 1,
                'locationId': 1,
                'functionId': 420,
                'config': config,
              },
            ]).single['config']!
            as Map<String, Object?>;

    test('a recorded schedule becomes the made-up one', () {
      final out = configOf({
        'temperatureConstraints': {'roomMin': 5, 'roomMax': 35},
        'weeklySchedule': {
          'quarters': List.filled(672, 3),
          'programSettings': {
            '3': {'mode': 'COOL', 'setpointTemperatureCool': 99},
          },
          'note': _email,
        },
      });
      expect(out['weeklySchedule'], _madeUpSchedule);
      expect(jsonEncode(out), isNot(contains(_email)));
    });

    test('the made-up schedule has 672 quarters of programs 1 and 2', () {
      final s = _madeUpSchedule;
      final quarters = (s['quarters']! as List).cast<int>();
      expect(quarters, hasLength(672));
      expect(quarters.toSet(), {1, 2});
      // Monday 06:00-08:00 and 16:00-22:00; Saturday 08:00-23:00.
      expect(quarters.sublist(24, 32), everyElement(1));
      expect(quarters.sublist(32, 64), everyElement(2));
      expect(quarters.sublist(64, 88), everyElement(1));
      expect(quarters.sublist(5 * 96 + 32, 5 * 96 + 92), everyElement(1));
      expect(quarters.sublist(5 * 96, 5 * 96 + 32), everyElement(2));
    });

    test('a config without a schedule gets none', () {
      final out = configOf({
        'temperatureConstraints': {'roomMin': 5, 'roomMax': 35},
      });
      expect(out.containsKey('weeklySchedule'), isFalse);
    });
  });

  test('the state allow-list keeps weeklyScheduleTemporalOverride', () {
    final out = Sanitiser().states({
      'states': [
        {
          'id': 1,
          'iodeviceId': 1,
          'state': {'weeklyScheduleTemporalOverride': true, 'zzz': 1},
        },
      ],
      'devices': [],
    });
    expect(((out['states']! as List).single as Map)['state'], {
      'weeklyScheduleTemporalOverride': true,
    });
  });

  group('hand-made entries', () {
    late List<Map<String, Object?>> made;
    late List<Map<String, Object?>> all;
    late List<Map<String, Object?>> scenes;
    late List<Map<String, Object?>> groups;
    Map<String, Object?> byFunction(int id) =>
        made.firstWhere((c) => c['functionId'] == id);
    Map<String, Object?> stateOf(int id) =>
        byFunction(id)['state']! as Map<String, Object?>;

    setUp(() {
      scenes = [];
      groups = [];
      sanitiser.addHandmade(channels, states, scenes: scenes, groups: groups);
      all = channels.where((c) => c['_handmade'] == true).toList();
      final memberIds = {for (final g in groups) ...(g['_members']! as List)};
      // The group members come last; the tests below look at the others.
      made = all.where((c) => !memberIds.contains(c['id'])).toList();
    });

    test('cover every kind the recording lacks, marked and consistent', () {
      expect(
        made.map((c) => c['functionId']).toSet(),
        containsAll([
          130,
          140,
          42,
          45,
          210,
          250,
          260,
          270,
          280, // switches, climate, scalar
          100, 80, 235, 236, 240, 990, 1000, 1010, 1020, // binary
          980, 310, 320, 290, // tank, meters, unsupported
        ]),
      );
      expect(made.map((c) => c['functionId']), isNot(contains(420)));
      expect(made.map((c) => c['functionId']), isNot(contains(40)));
      for (final c in made) {
        final function = c['function']! as Map;
        expect(function['id'], c['functionId']);
        expect(function['name'], matches(RegExp(r'^[A-Z_]{1,40}$')));
        expect(c['state'], containsPair('connected', true));
      }
      final ids = channels.map((c) => c['id']).toList();
      expect(ids.toSet(), hasLength(ids.length));
      final stateIds = (states['states']! as List).map((s) => (s as Map)['id']);
      expect(stateIds.toSet(), ids.toSet());
      final stateItems = (states['states']! as List).cast<Map>();
      for (final c in made) {
        final item = stateItems.firstWhere((s) => s['id'] == c['id']);
        expect(item['state'], c['state']);
      }
      final deviceIds = (states['devices']! as List).map(
        (d) => (d as Map)['id'],
      );
      expect(deviceIds.toSet(), channels.map((c) => c['iodeviceId']).toSet());
    });

    test('switches keep their actions', () {
      for (final id in [130, 140]) {
        expect(
          (byFunction(id)['possibleActions']! as List).map(
            (a) => (a as Map)['name'],
          ),
          ['TURN_ON', 'TURN_OFF'],
        );
        expect(stateOf(id).containsKey('on'), isTrue);
      }
    });

    test('hold sensor values', () {
      expect(stateOf(42)['humidity'], 42);
      expect(stateOf(45), containsPair('humidity', 42));
      for (final id in [250, 260, 270, 280]) {
        expect(stateOf(id)['value'], isA<num>());
      }
      expect(stateOf(210)['depth'], isA<num>());
      expect(stateOf(100)['hi'], isA<bool>());
      expect(stateOf(980), containsPair('warningLevel', true));
      expect(stateOf(980)['fillLevel'], isA<int>());
    });

    test('hold meters with the sanitiser fixed values', () {
      final em = stateOf(310);
      expect(em['support'], 0x10e);
      expect(em['totalCost'], 5.0);
      expect(em['pricePerUnit'], 0.5);
      expect(em['currency'], 'PLN');
      final phases = (em['phases']! as List).cast<Map>();
      expect(phases, hasLength(3));
      expect(phases[0], {
        'number': 1,
        'voltage': 230.0,
        'current': 1.0,
        'powerActive': 100.0,
        'totalForwardActiveEnergy': 1000.0,
        'frequency': 50.0,
      });
      for (final p in phases.skip(1)) {
        expect(p['voltage'], 0);
        expect(p['powerActive'], 0);
      }
      final ic = stateOf(320);
      expect(ic['unit'], 'm³');
      expect(ic['calculatedValue'], 10.0);
      expect(ic['counter'], 1000);
      expect(ic['impulsesPerUnit'], 1000);
      expect(ic['pricePerUnit'], 0.5);
      expect(ic['currency'], 'PLN');
    });

    test('one channel has a battery level, one a user icon id', () {
      expect(
        made.where((c) => (c['state']! as Map)['extendedState'] is Map),
        isNotEmpty,
      );
      final withIcon = made.where((c) => c['userIconId'] != null).toList();
      expect(withIcon, hasLength(1));
      expect(withIcon.single['userIconId'], 1);
    });

    test('the switch has a Wi-Fi signal, the door sensor a bridge one', () {
      Map<Object?, Object?> extended(Map<String, Object?> c) =>
          (c['state']! as Map)['extendedState'] as Map? ?? const {};
      final wifi = made.where(
        (c) => extended(c).containsKey('wifiSignalStrength'),
      );
      // The switch and the user-icon switch come from the same entry.
      expect(wifi.map((c) => c['functionId']), [130, 130]);
      for (final c in wifi) {
        expect(extended(c), {'wifiSignalStrength': 70, 'wifiRSSI': -62});
      }
      final bridged = made.where(
        (c) => extended(c).containsKey('bridgeNodeSignalStrength'),
      );
      expect(bridged.map((c) => c['functionId']), [100]);
      expect(extended(bridged.single)['bridgeNodeSignalStrength'], 55);
      expect(extended(bridged.single), isNot(contains('wifiRSSI')));
    });

    test('add the seven covers after the user-icon switch', () {
      final covers = made.sublist(made.length - 21, made.length - 14);
      expect(made[made.length - 22]['userIconId'], 1);
      expect(covers.map((c) => c['functionId']), [
        115,
        900,
        910,
        920,
        930,
        930,
        940,
      ]);
      for (final c in covers) {
        expect((c['possibleActions']! as List).map((a) => (a as Map)['name']), [
          'REVEAL',
          'SHUT',
          'REVEAL_PARTIALLY',
          'SHUT_PARTIALLY',
          'STOP',
          'COPY',
        ]);
        expect(c['type'], {'id': 2900, 'name': 'RELAY'});
        expect(c['locationId'], made.first['locationId']);
        expect(c['caption'], 'Channel ${c['id']}');
      }
      expect(covers.map((c) => (c['function']! as Map)['name']), [
        'CONTROLLINGTHEROOFWINDOW',
        'CONTROLLINGTHEFACADEBLIND',
        'TERRACE_AWNING',
        'PROJECTOR_SCREEN',
        'CURTAIN',
        'CURTAIN',
        'VERTICAL_BLIND',
      ]);
      expect(covers.map((c) => c['state']), [
        containsPair('shut', 0),
        allOf(containsPair('shut', 0), containsPair('tiltPercent', 0)),
        containsPair('shut', 0),
        containsPair('shut', 0),
        containsPair('shut', 0),
        allOf(containsPair('shut', 0), containsPair('notCalibrated', true)),
        allOf(containsPair('shut', 0), containsPair('tiltPercent', 0)),
      ]);
    });

    test('add six lights after the covers', () {
      final lights = made.sublist(made.length - 14, made.length - 8);
      expect(lights.map((c) => c['functionId']), [
        180,
        185,
        190,
        200,
        205,
        300,
      ]);
      expect(made[made.length - 15]['functionId'], 940);
      expect(lights.map((c) => (c['function']! as Map)['name']), [
        'DIMMER',
        'DIMMER_CCT',
        'RGBLIGHTING',
        'DIMMERANDRGBLIGHTING',
        'DIMMER_CCT_AND_RGB',
        'STAIRCASETIMER',
      ]);
      const common = {'connected': true, 'connectedCode': 'CONNECTED'};
      expect(lights.map((c) => c['state']), [
        {...common, 'on': true, 'brightness': 60},
        {...common, 'on': true, 'brightness': 60, 'white_temperature': 50},
        {...common, 'on': true, 'hue': 120, 'color_brightness': 80},
        {
          ...common,
          'on': true,
          'brightness': 60,
          'hue': 120,
          'color_brightness': 80,
        },
        {
          ...common,
          'on': true,
          'brightness': 60,
          'white_temperature': 50,
          'hue': 120,
          'color_brightness': 80,
        },
        {...common, 'on': false},
      ]);
      for (final c in lights.take(5)) {
        expect((c['possibleActions']! as List).map((a) => (a as Map)['name']), [
          'SET_RGBW_PARAMETERS',
          'TURN_ON',
          'TURN_OFF',
          'TOGGLE',
          'COPY',
        ]);
        expect(c['type'], {'id': 4020, 'name': 'DIMMERANDRGBLED'});
      }
      expect(
        (lights.last['possibleActions']! as List).map(
          (a) => (a as Map)['name'],
        ),
        ['TURN_ON', 'TURN_OFF', 'TOGGLE', 'COPY'],
      );
      expect(lights.last['type'], {'id': 2900, 'name': 'RELAY'});
    });

    test('add the heat/cool thermostat after the lights', () {
      final t = made[made.length - 8];
      expect(t['functionId'], 422);
      expect(t['function'], {'id': 422, 'name': 'HVAC_THERMOSTAT_HEAT_COOL'});
      expect(t['type'], {'id': 6100, 'name': 'HVAC'});
      expect(made[made.length - 9]['functionId'], 300);
      expect(t['possibleActions'], [
        {'id': 60, 'name': 'TURN_ON'},
        {'id': 70, 'name': 'TURN_OFF'},
        {'id': 231, 'name': 'SWITCH_TO_PROGRAM_MODE'},
        {'id': 232, 'name': 'SWITCH_TO_MANUAL_MODE'},
        {'id': 233, 'name': 'HVAC_SET_TEMPERATURES'},
      ]);
      expect(t['state'], {
        'connected': true,
        'connectedCode': 'CONNECTED',
        'mode': 'HEAT_COOL',
        'manual': true,
        'temperatureHeat': 20,
        'temperatureCool': 24,
        'temperatureMain': 22,
        'heating': false,
        'cooling': true,
      });
      final config = t['config']! as Map;
      expect(config['temperatureConstraints'], {
        'roomMin': 5,
        'roomMax': 30,
        'heatCoolOffsetMin': 2,
      });
      expect(config['defaultTemperatureConstraintName'], 'room');
      expect(config['weeklySchedule'], _madeUpSchedule);
    });

    test('add the covers even when the recording has the functions', () {
      final again = Sanitiser();
      final recorded = again.channels([
        {
          'id': 1,
          'iodeviceId': 1,
          'locationId': 1,
          'functionId': 900,
          'function': {'id': 900, 'name': 'CONTROLLINGTHEFACADEBLIND'},
        },
      ]);
      again.addHandmade(recorded, {'states': [], 'devices': []});
      expect(recorded.where((c) => c['functionId'] == 900), hasLength(2));
    });

    test('the committed fixtures hold the same hand-made entries', () {
      // Ids differ; the tests find channels by function.
      Object? read(String name) =>
          jsonDecode(File('fixtures/$name').readAsStringSync());
      final fileChannels = (read('channels.json')! as List)
          .cast<Map<String, Object?>>()
          .where((c) => c['_handmade'] == true)
          .toList();
      final fileStates = {
        for (final s in (read('states.json')! as Map)['states'] as List)
          (s as Map)['id']: s['state'],
      };
      List<String> shapes(
        List<Map<String, Object?>> list,
        Object? Function(Map<String, Object?>) stateOf,
      ) => [
        for (final c in list)
          jsonEncode([c['functionId'], c['possibleActions'], stateOf(c)]),
      ];
      final inFiles = shapes(fileChannels, (c) => fileStates[c['id']]);
      // The channel list's own state equals the states file's.
      expect(inFiles, shapes(fileChannels, (c) => c['state']));
      // The recording may already have some functions; the covers are never
      // skipped, so the file holds all of them.
      final covers = shapes(
        made.sublist(made.length - 21, made.length - 14),
        (c) => c['state'],
      );
      expect(inFiles, containsAll(covers));
      expect(inFiles.where(covers.contains), hasLength(covers.length));
      final lights = shapes(
        made.sublist(made.length - 14, made.length - 8),
        (c) => c['state'],
      );
      expect(inFiles, containsAll(lights));
      final thermostat = shapes(
        made.sublist(made.length - 8, made.length - 7),
        (c) => c['state'],
      );
      expect(inFiles, containsAll(thermostat));
      final openClose = shapes(
        made.sublist(made.length - 7),
        (c) => c['state'],
      );
      expect(inFiles, containsAll(openClose));
      // The valve group's flooded member has the same shape as the valve.
      expect(
        inFiles.where(openClose.contains),
        hasLength(openClose.length + 1),
      );
      final fileThermostat = fileChannels.where((c) => c['functionId'] == 422);
      expect(fileThermostat, hasLength(1));
      expect(fileThermostat.single['config'], made[made.length - 8]['config']);
      expect(shapes(all, (c) => c['state']), containsAll(inFiles));
    });

    test('the committed files equal the output of addHandmade', () {
      Object? read(String name) =>
          jsonDecode(File('fixtures/$name').readAsStringSync());
      bool recorded(Object? e) => (e! as Map)['_handmade'] != true;
      final fileStates = (read('states.json')! as Map).cast<String, Object?>();
      // Recorded entries go through a fresh sanitiser, so ids line up.
      final again = Sanitiser();
      final rebuilt = again.channels(
        (read('channels.json')! as List).where(recorded).toList(),
      );
      final rebuiltStates = again.states({
        'states': (fileStates['states']! as List).where(recorded).toList(),
        'devices': (fileStates['devices']! as List).where(recorded).toList(),
      });
      final rebuiltScenes = <Map<String, Object?>>[];
      final rebuiltGroups = <Map<String, Object?>>[];
      final rebuiltSchedules = <Map<String, Object?>>[];
      again.addHandmade(
        rebuilt,
        rebuiltStates,
        scenes: rebuiltScenes,
        groups: rebuiltGroups,
        schedules: rebuiltSchedules,
      );
      Object? json(Object? v) => jsonDecode(jsonEncode(v));
      expect(read('channels.json'), json(rebuilt));
      expect(read('states.json'), json(rebuiltStates));
      expect(read('scenes.json'), json(rebuiltScenes));
      expect(read('channel_groups.json'), json(rebuiltGroups));
      expect(read('schedules.json'), json(rebuiltSchedules));
    });

    test('hand-made schedules', () {
      final again = <Map<String, Object?>>[];
      final cs = <Map<String, Object?>>[];
      final ss = <Map<String, Object?>>[];
      final gs = <Map<String, Object?>>[];
      Sanitiser().addHandmade(
        cs,
        {'states': [], 'devices': []},
        scenes: ss,
        groups: gs,
        schedules: again,
      );
      Map<String, Object?> named(String caption) =>
          again.firstWhere((s) => s['caption'] == caption);
      expect(again.map((s) => s['caption']), [
        'Hand-made daily schedule',
        'Hand-made shutter schedule',
        'Hand-made off schedule',
        'Hand-made expired schedule',
        'Hand-made blocked schedule',
        'Hand-made rigid schedule',
      ]);
      expect(again, hasLength(6));
      for (final s in again) {
        expect(s['_handmade'], isTrue);
        for (final k in [
          'subjectType',
          'subjectId',
          'mode',
          'config',
          'dateStart',
          'dateEnd',
          'enabled',
          'retry',
          '_past',
        ]) {
          expect(s.containsKey(k), isTrue, reason: k);
        }
      }
      final powerId = cs.firstWhere((c) => c['functionId'] == 130)['id'];
      final shutterGroup = gs.firstWhere(
        (g) => g['caption'] == 'Hand-made shutter group',
      );
      final idle = ss.firstWhere((s) => s['caption'] == 'Hand-made idle scene');
      final daily = named('Hand-made daily schedule');
      expect(daily['enabled'], isTrue);
      expect(daily['mode'], 'daily');
      expect(daily['subjectType'], 'channel');
      expect(daily['subjectId'], powerId);
      final action =
          ((daily['config']! as List).single as Map)['action']! as Map;
      expect(action['param'], isNull);
      final shutter = named('Hand-made shutter schedule');
      expect(shutter['mode'], 'crontab');
      expect(shutter['subjectType'], 'channelGroup');
      expect(shutter['subjectId'], shutterGroup['id']);
      expect(shutter['config'], hasLength(2));
      expect(
        (shutter['config']! as List).any(
          (e) => ((e as Map)['action'] as Map)['param'] != null,
        ),
        isTrue,
      );
      expect(shutter['dateEnd'], isNotNull);
      expect(shutter['retry'], isFalse);
      expect(((shutter['_past']! as List).first as Map)['failed'], isTrue);
      final off = named('Hand-made off schedule');
      expect(off['enabled'], isFalse);
      expect(off['mode'], 'once');
      expect(off['subjectType'], 'scene');
      expect(off['subjectId'], idle['id']);
      final expired = named('Hand-made expired schedule');
      expect(expired['enabled'], isFalse);
      expect(expired['subjectId'], powerId);
      expect(expired['_noFutureRun'], isTrue);
      final blocked = named('Hand-made blocked schedule');
      expect(blocked['enabled'], isFalse);
      expect(blocked['subjectId'], powerId);
      expect(blocked['_deviceDisabled'], isTrue);
      final rigid = named('Hand-made rigid schedule');
      expect(rigid['enabled'], isTrue);
      expect(rigid['subjectId'], powerId);
      expect(rigid['_putRejected'], isTrue);
    });

    test('schedules without scenes and groups is refused', () {
      expect(
        () => Sanitiser().addHandmade([], {
          'states': [],
          'devices': [],
        }, schedules: []),
        throwsArgumentError,
      );
      expect(
        () => Sanitiser().addHandmade(
          [],
          {'states': [], 'devices': []},
          scenes: [],
          schedules: [],
        ),
        throwsArgumentError,
      );
    });

    test('hand-made scenes', () {
      expect(scenes, hasLength(4));
      expect(scenes.map((s) => s['caption']), [
        'Hand-made idle scene',
        'Hand-made running scene',
        'Hand-made disabled scene',
        'Hand-made hidden scene',
      ]);
      for (final s in scenes) {
        expect(s['_handmade'], isTrue);
        expect(s['estimatedExecutionTime'], 120000);
        expect((s['possibleActions']! as List).map((a) => (a as Map)['name']), [
          'EXECUTE',
          'INTERRUPT',
        ]);
        expect(s['locationId'], all.first['locationId']);
        expect(s['userIconId'], isNull);
      }
      expect(scenes.map((s) => s['_runningMs']), [null, 120000, null, null]);
      expect(scenes.map((s) => s['enabled']), [true, true, false, true]);
      expect(scenes.map((s) => s['hidden']), [false, false, false, true]);
    });

    test('hand-made groups hold hand-made members of their function', () {
      expect(groups, hasLength(4));
      expect(groups.map((g) => (g['_members']! as List).length), [3, 2, 2, 2]);
      expect(groups.map((g) => g['functionId']), [130, 110, 500, 130]);
      expect(groups.map((g) => g['hidden']), [false, false, false, true]);
      final actions = [
        ['TURN_ON', 'TURN_OFF'],
        ['REVEAL', 'SHUT', 'STOP'],
        ['OPEN', 'CLOSE'],
        ['TURN_ON', 'TURN_OFF'],
      ];
      expect(groups.map((g) => g['caption']), [
        'Hand-made switch group',
        'Hand-made shutter group',
        'Hand-made valve group',
        'Hand-made hidden group',
      ]);
      for (var i = 0; i < groups.length; i++) {
        final g = groups[i];
        expect(g['_handmade'], isTrue);
        expect(g['userIconId'], isNull);
        expect(
          (g['possibleActions']! as List).map((a) => (a as Map)['name']),
          actions[i],
        );
        for (final id in g['_members']! as List) {
          final m = all.singleWhere((c) => c['id'] == id);
          expect(m['functionId'], g['functionId']);
        }
      }
      Map<String, Object?> state(Object? id) =>
          all.singleWhere((c) => c['id'] == id)['state']!
              as Map<String, Object?>;
      final switchMembers = groups[0]['_members']! as List;
      expect(switchMembers.map((id) => state(id)['on']), [false, false, false]);
      expect((groups[1]['_members']! as List).map((id) => state(id)['shut']), [
        0,
        0,
      ]);
      final valves = (groups[2]['_members']! as List).map(state).toList();
      expect([valves[0]['flooding'], valves[0]['closed']], [true, true]);
      expect([valves[1]['flooding'], valves[1]['closed']], [false, false]);
    });

    test('only hand-made entries carry _members or _runningMs', () {
      final recorded = Sanitiser();
      final rs = recorded.scenes([
        {'id': 5, 'enabled': true},
      ]);
      final rg = recorded.groups([
        {'id': 6, 'functionId': 130},
      ]);
      recorded.addHandmade(
        [],
        {'states': [], 'devices': []},
        scenes: rs,
        groups: rg,
      );
      for (final e in [rs.first, rg.first]) {
        expect(e.containsKey('_members'), isFalse);
        expect(e.containsKey('_runningMs'), isFalse);
        expect(e.containsKey('_handmade'), isFalse);
      }
    });

    test('skip functions the recording already has', () {
      final again = Sanitiser();
      final recorded = again.channels([
        {
          'id': 1,
          'iodeviceId': 1,
          'locationId': 1,
          'functionId': 310,
          'function': {'id': 310, 'name': 'ELECTRICITYMETER'},
          'state': <String, Object?>{},
        },
      ]);
      again.addHandmade(recorded, {'states': [], 'devices': []});
      expect(recorded.where((c) => c['functionId'] == 310), hasLength(1));
    });
  });

  group('scenes and groups', () {
    final rawLocation = {'id': 77, 'caption': 'Dom Kowalskich', 'x': _email};

    test('_scene keeps only the allowed keys', () {
      final out = Sanitiser().scenes([
        {
          'id': 4711,
          'caption': 'Wieczor Kowalski',
          'userIconId': 12,
          'locationId': 77,
          'location': rawLocation,
          'enabled': true,
          'hidden': false,
          'altIcon': 2,
          'estimatedExecutionTime': 5000,
          'possibleActions': [
            {'id': 3000, 'name': 'EXECUTE', 'caption': 'Run'},
          ],
          'operations': [
            {'subjectId': 9, 'actionId': 60},
          ],
          'activityConditions': {'from': 'x'},
          'initiatorId': 8,
          'initiatorNameForLog': _email,
          'state': {'executing': true},
        },
      ]).single;
      expect(out, {
        'id': 1,
        'caption': 'Scene 1',
        'locationId': 1,
        'location': {'id': 1, 'caption': 'Location 1'},
        'enabled': true,
        'hidden': false,
        'altIcon': 2,
        'estimatedExecutionTime': 5000,
        'possibleActions': [
          {'id': 3000, 'name': 'EXECUTE'},
        ],
        'userIconId': null,
      });
      expect(jsonEncode(out), isNot(contains('Kowalsk')));
    });

    test('_group keeps only the allowed keys', () {
      final out = Sanitiser().groups([
        {
          'id': 4711,
          'caption': 'Swiatla Kowalski',
          'userIconId': 12,
          'locationId': 77,
          'location': rawLocation,
          'functionId': 130,
          'function': {'id': 130, 'name': 'POWERSWITCH', 'caption': 'x'},
          'hidden': true,
          'altIcon': 1,
          'possibleActions': [
            {'id': 60, 'name': 'TURN_ON'},
          ],
          'channelIds': [1, 2],
          'state': {'on': true},
        },
      ]).single;
      expect(out, {
        'id': 1,
        'caption': 'Group 1',
        'locationId': 1,
        'location': {'id': 1, 'caption': 'Location 1'},
        'functionId': 130,
        'function': {'id': 130, 'name': 'POWERSWITCH'},
        'hidden': true,
        'altIcon': 1,
        'possibleActions': [
          {'id': 60, 'name': 'TURN_ON'},
        ],
        'userIconId': null,
      });
      expect(jsonEncode(out), isNot(contains('Kowalsk')));
    });
  });

  test('the state allow-list keeps tiltPercent and notCalibrated', () {
    final out = Sanitiser().states({
      'states': [
        {
          'id': 1,
          'iodeviceId': 1,
          'state': {'shut': 40, 'tiltPercent': 20, 'notCalibrated': true},
        },
      ],
      'devices': [],
    });
    expect(((out['states']! as List).single as Map)['state'], {
      'shut': 40,
      'tiltPercent': 20,
      'notCalibrated': true,
    });
  });

  test('the state allow-list keeps the valve flags', () {
    final out = Sanitiser().states({
      'states': [
        {
          'id': 1,
          'iodeviceId': 1,
          'state': {
            'closed': true,
            'manuallyClosed': false,
            'flooding': true,
            'motorProblem': false,
          },
        },
      ],
      'devices': [],
    });
    expect(((out['states']! as List).single as Map)['state'], {
      'closed': true,
      'manuallyClosed': false,
      'flooding': true,
      'motorProblem': false,
    });
  });

  test('the state allow-list keeps the light levels', () {
    final out = Sanitiser().states({
      'states': [
        {
          'id': 1,
          'iodeviceId': 1,
          'state': {
            'brightness': 60,
            'white_temperature': 50,
            'hue': 120,
            'color_brightness': 80,
          },
        },
      ],
      'devices': [],
    });
    expect(((out['states']! as List).single as Map)['state'], {
      'brightness': 60,
      'white_temperature': 50,
      'hue': 120,
      'color_brightness': 80,
    });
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

  group('sensor and meter states', () {
    Map<String, Object?> sanitised(Map<String, Object?> state) {
      final out = Sanitiser().channels([
        {'id': 1, 'userIconId': 55, 'state': state},
      ]);
      return out.single;
    }

    test('keeps the new scalar keys and drops flooded', () {
      final state =
          sanitised({
                'hi': true,
                'value': 3.5,
                'depth': 1.5,
                'distance': 2.5,
                'fillLevel': 40,
                'warningLevel': 20,
                'alarmLevel': 10,
                'invalidSensorState': false,
                'soundAlarmOn': true,
                'flooded': true,
              })['state']!
              as Map;
      expect(state, {
        'hi': true,
        'value': 3.5,
        'depth': 1.5,
        'distance': 2.5,
        'fillLevel': 40,
        'warningLevel': 20,
        'alarmLevel': 10,
        'invalidSensorState': false,
        'soundAlarmOn': true,
      });
    });

    test('limits extendedState and clears userIconId', () {
      final c = sanitised({
        'extendedState': {
          'batteryLevel': 80,
          'batteryPowered': true,
          'mac': 'AA:BB:CC:DD:EE:FF',
          'ipv4': 12345,
        },
      });
      expect((c['state']! as Map)['extendedState'], {
        'batteryLevel': 80,
        'batteryPowered': true,
      });
      expect(c.containsKey('userIconId'), isTrue);
      expect(c['userIconId'], isNull);

      Object? extendedState(Map<String, Object?> raw) =>
          (sanitised({'extendedState': raw})['state']! as Map)['extendedState'];
      const signal = {
        'wifiSignalStrength': 70,
        'wifiRSSI': -62,
        'bridgeNodeSignalStrength': 55,
      };
      expect(
        extendedState({...signal, 'mac': 'AA:BB:CC:DD:EE:FF', 'ipv4': 12345}),
        signal,
      );
      for (final other in <Object?>['70', 70.5, true, null, <Object?>[]]) {
        expect(extendedState({for (final k in signal.keys) k: other}), isNull);
      }
    });

    test('replaces meter numbers, keeps keys, zeros and support', () {
      final state =
          sanitised({
                'support': 0x10e,
                'currency': 'PLN',
                'pricePerUnit': 0.8123,
                'totalCost': 1234.56,
                'phases': [
                  {
                    'number': 1,
                    'voltage': 231.7,
                    'current': 3.456,
                    'powerActive': 789.1,
                    'totalForwardActiveEnergy': 4321.987,
                    'frequency': 49.97,
                    'secret': 1,
                  },
                  {
                    'number': 2,
                    'voltage': 0,
                    'current': 0,
                    'powerActive': 0,
                    'totalForwardActiveEnergy': 0,
                  },
                ],
              })['state']!
              as Map;
      expect(state['support'], 0x10e);
      expect(state['currency'], 'PLN');
      expect(state['pricePerUnit'], 0.5);
      expect(state['totalCost'], 5.0);
      expect(state['phases'], [
        {
          'number': 1,
          'voltage': 230.0,
          'current': 1.0,
          'powerActive': 100.0,
          'totalForwardActiveEnergy': 1000.0,
          'frequency': 50.0,
        },
        {
          'number': 2,
          'voltage': 0,
          'current': 0,
          'powerActive': 0,
          'totalForwardActiveEnergy': 0,
        },
      ]);
      final all = jsonEncode(state);
      for (final recorded in [
        '231.7',
        '3.456',
        '789.1',
        '4321',
        '49.97',
        '0.8123',
        '1234.56',
      ]) {
        expect(all, isNot(contains(recorded)));
      }
    });

    test('replaces impulse counter numbers', () {
      final state =
          sanitised({
                'counter': 987654,
                'calculatedValue': 98.7654,
                'impulsesPerUnit': 800,
                'unit': 'kWh',
                'totalCost': 0,
                'pricePerUnit': 0.31,
                'currency': 'EUR',
              })['state']!
              as Map;
      expect(state, {
        'counter': 1000,
        'calculatedValue': 10.0,
        'impulsesPerUnit': 1000,
        'unit': 'kWh',
        'totalCost': 0,
        'pricePerUnit': 0.5,
        'currency': 'EUR',
      });
    });

    test('applies the currency and unit patterns', () {
      Map state(Object? currency, Object? unit) =>
          sanitised({'currency': currency, 'unit': unit})['state']! as Map;
      expect(state(null, 'm³'), containsPair('currency', null));
      expect(state('', 'm³')['currency'], '');
      expect(state('EUR', 'm³')['currency'], 'EUR');
      expect(state('pln', 'm³').containsKey('currency'), isFalse);
      expect(state('PLNX', 'GJ').containsKey('currency'), isFalse);
      expect(state('Jan Kowalski', 'GJ').containsKey('currency'), isFalse);
      expect(state('PLN', 'm³')['unit'], 'm³');
      expect(state('PLN', 'GJ')['unit'], 'GJ');
      expect(state('PLN', 'kg/m²')['unit'], 'kg/m²');
      expect(state('PLN', 'Jan Kowalski house')['unit'], 'unit');
      expect(state('PLN', 'a@b.pl')['unit'], 'unit');
    });

    test('state items hide meter numbers too', () {
      final out = Sanitiser().states({
        'states': [
          {
            'id': 1,
            'iodeviceId': 2,
            'state': {
              'phases': [
                {'number': 1, 'voltage': 232.2},
              ],
              'counter': 5551,
            },
          },
        ],
        'devices': <Object?>[],
      });
      final state = ((out['states']! as List).single as Map)['state'] as Map;
      expect(state['counter'], 1000);
      expect(((state['phases']! as List).single as Map)['voltage'], 230.0);
    });
  });
}
