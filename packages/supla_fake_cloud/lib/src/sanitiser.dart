/// Turns recorded Supla Cloud replies into fixtures that hold no personal data.
///
/// Allow-list based: only known structural fields are copied; every other
/// field, and every string outside a fixed pattern, is dropped.
library;

const _scope =
    'channels_r channels_rw channels_ea locations_r scenes_r scenes_ea channelgroups_r channelgroups_ea schedules_r schedules_rw iodevices_r clientapps_r accessids_r account_r';

// State fields the app and the fake cloud read.
const _stateKeys = {
  'connected',
  'connectedCode',
  'mode',
  'manual',
  'weeklyScheduleTemporalOverride',
  'heating',
  'cooling',
  'temperatureHeat',
  'temperatureCool',
  'temperatureMain',
  'humidityMain',
  'on',
  'brightness',
  'white_temperature',
  'hue',
  'color_brightness',
  'temperature',
  'humidity',
  'shut',
  'tiltPercent',
  'notCalibrated',
  'closed',
  'manuallyClosed',
  'flooding',
  'motorProblem',
  'hi',
  'value',
  'depth',
  'distance',
  'fillLevel',
  'warningLevel',
  'alarmLevel',
  'invalidSensorState',
  'soundAlarmOn',
  'support',
  'phases',
  'totalCost',
  'pricePerUnit',
  'currency',
  'counter',
  'calculatedValue',
  'impulsesPerUnit',
  'unit',
  'extendedState',
};

// Meter readings are replaced by these values; zero stays zero.
const _meterValues = <String, num>{
  'voltage': 230.0,
  'current': 1.0,
  'powerActive': 100.0,
  'totalForwardActiveEnergy': 1000.0,
  'frequency': 50.0,
  'totalCost': 5.0,
  'pricePerUnit': 0.5,
  'calculatedValue': 10.0,
  'counter': 1000,
  'impulsesPerUnit': 1000,
};

const _defaultUnits = {'kWh', 'm³', 'GJ'};

final _currency = RegExp(r'^[A-Z]{3}$');
final _unit = RegExp(r'^[A-Za-z0-9³²/ ]{1,8}$');
final _enumValue = RegExp(r'^[A-Z_]{1,40}$');
final _constraintKey = RegExp(r'^[a-zA-Z]{1,24}(Min|Max)$');
final _constraintName = RegExp(r'^[a-z]{1,16}$');

class _Handmade {
  const _Handmade(
    this.id,
    this.name,
    this.type,
    this.actions,
    this.state, {
    this.config,
  });

  final int id;
  final String name;
  final Map<String, Object?> type;
  final List<Map<String, Object?>> actions;
  final Map<String, Object?> Function() state;
  final Map<String, Object?> Function()? config;
}

// A hand-made group: [members] channels, the i-th made by [member].
class _GroupKind {
  const _GroupKind(
    this.caption,
    this.members,
    this.member, {
    this.hidden = false,
  });

  final String caption;
  final int members;
  final _Handmade Function(int) member;
  final bool hidden;
}

class Sanitiser {
  final _ids = <String, Map<int, int>>{};

  Map<String, Object?> tokenInfo(Map<String, Object?> raw) => {
    'expiresAt': 0,
    'scope': _scope,
    'userShortUniqueId': 'user-placeholder',
  };

  List<Map<String, Object?>> channels(List<Object?> raw) => [
    for (final item in raw) _channel(item! as Map),
  ];

  Map<String, Object?> states(Map<String, Object?> raw) => {
    'states': [
      for (final s in (raw['states'] as List? ?? const []))
        _stateItem(s! as Map),
    ],
    'devices': [
      for (final d in (raw['devices'] as List? ?? const [])) _device(d! as Map),
    ],
  };

  /// Appends one channel per function the recording lacks, one switch with a
  /// user icon, and the cover, light, thermostat and open-close functions the
  /// account has none of. Meter values equal the sanitiser's fixed values.
  /// With [scenes] and [groups] it also appends the hand-made scenes and the
  /// groups, whose member channels go after the channels above. With
  /// [schedules] too it appends the hand-made schedules, aimed at the first
  /// hand-made power switch, the shutter group and the idle scene.
  void addHandmade(
    List<Map<String, Object?>> channels,
    Map<String, Object?> states, {
    List<Map<String, Object?>>? scenes,
    List<Map<String, Object?>>? groups,
    List<Map<String, Object?>>? schedules,
  }) {
    if (schedules != null && (scenes == null || groups == null)) {
      throw ArgumentError('schedules needs scenes and groups.');
    }
    final location = _fresh('location');
    final recorded = {for (final c in channels) c['functionId']};
    int add(_Handmade h, {int? userIconId}) {
      final id = _fresh('channel');
      final device = _fresh('iodevice');
      channels.add({
        '_handmade': true,
        'id': id,
        'caption': 'Channel $id',
        'iodeviceId': device,
        'locationId': location,
        'location': {'id': location, 'caption': 'Location $location'},
        'functionId': h.id,
        'function': {'id': h.id, 'name': h.name},
        'type': h.type,
        'possibleActions': h.actions,
        if (userIconId != null) 'userIconId': userIconId,
        if (h.config != null) 'config': h.config!(),
        'state': h.state(),
      });
      (states['states']! as List).add({
        '_handmade': true,
        'id': id,
        'iodeviceId': device,
        'state': h.state(),
        'checksum': 'checksum-$id',
      });
      (states['devices']! as List).add({
        '_handmade': true,
        'id': device,
        'connected': true,
        'checksum': 'checksum-$device',
      });
      return id;
    }

    final handmade = _handmade();
    int? power;
    for (final h in handmade) {
      if (!recorded.contains(h.id)) {
        final id = add(h);
        if (h.id == 130) power = id;
      }
    }
    final iconSwitch = add(handmade.first, userIconId: 1);
    power ??= iconSwitch;
    for (final h in [
      ..._covers(),
      ..._lights(),
      ..._thermostats(),
      ..._openClose(),
    ]) {
      add(h);
    }
    if (scenes != null) scenes.addAll(_handmadeScenes(location));
    if (groups != null) {
      final switches = <int>[];
      for (final g in _groupKinds()) {
        // The hidden group shares the switch group's first members.
        final members = g.hidden
            ? switches.take(g.members).toList()
            : [for (var i = 0; i < g.members; i++) add(g.member(i))];
        if (switches.isEmpty) switches.addAll(members);
        final id = _fresh('group');
        groups.add({
          '_handmade': true,
          'id': id,
          'caption': g.caption,
          'locationId': location,
          'location': {'id': location, 'caption': 'Location $location'},
          'functionId': g.member(0).id,
          'function': {'id': g.member(0).id, 'name': g.member(0).name},
          'hidden': g.hidden,
          'altIcon': 0,
          'possibleActions': g.member(0).actions,
          'userIconId': null,
          '_members': members,
        });
      }
      if (schedules != null) {
        schedules.addAll(_handmadeSchedules(power, groups, scenes!));
      }
    }
  }

  // Hand-made schedules. The fake serves `_past` as the closest executions and
  // reads the underscored flags; it never serves them.
  List<Map<String, Object?>> _handmadeSchedules(
    int power,
    List<Map<String, Object?>> groups,
    List<Map<String, Object?>> scenes,
  ) {
    int idOf(List<Map<String, Object?>> from, String caption) =>
        from.firstWhere((e) => e['caption'] == caption)['id']! as int;
    final shutterGroup = idOf(groups, 'Hand-made shutter group');
    final idleScene = idOf(scenes, 'Hand-made idle scene');
    Map<String, Object?> action(int id, [Object? param]) => {
      'id': id,
      'param': param,
    };
    Map<String, Object?> schedule(
      String caption, {
      required String subjectType,
      required int subjectId,
      required String mode,
      required List<Map<String, Object?>> config,
      required bool enabled,
      String? dateEnd,
      bool retry = true,
      List<Map<String, Object?>> past = const [],
      Map<String, Object?> flags = const {},
    }) => {
      '_handmade': true,
      'id': _fresh('schedule'),
      'caption': caption,
      'subjectType': subjectType,
      'subjectId': subjectId,
      'mode': mode,
      'config': config,
      'dateStart': '2026-01-01T00:00:00+00:00',
      'dateEnd': dateEnd,
      'enabled': enabled,
      'retry': retry,
      '_past': past,
      ...flags,
    };
    final turnOn = [
      {'crontab': '0 7 * * *', 'action': action(60)},
    ];
    return [
      schedule(
        'Hand-made daily schedule',
        subjectType: 'channel',
        subjectId: power,
        mode: 'daily',
        config: turnOn,
        enabled: true,
        past: [
          {'plannedTimestamp': '2026-12-07T07:00:00+00:00', 'failed': false},
        ],
      ),
      schedule(
        'Hand-made shutter schedule',
        subjectType: 'channelGroup',
        subjectId: shutterGroup,
        mode: 'crontab',
        config: [
          {
            'crontab': '*/30 8-18 * * 1-5',
            'action': action(51, {'percentage': 50}),
          },
          {'crontab': '0 20 * * *', 'action': action(30)},
        ],
        enabled: true,
        dateEnd: '2027-12-31T23:59:59+00:00',
        retry: false,
        past: [
          {'plannedTimestamp': '2026-12-07T20:00:00+00:00', 'failed': true},
          {'plannedTimestamp': '2026-12-07T18:00:00+00:00', 'failed': false},
        ],
      ),
      schedule(
        'Hand-made off schedule',
        subjectType: 'scene',
        subjectId: idleScene,
        mode: 'once',
        config: [
          {'crontab': '30 9 24 12 * 2027', 'action': action(3000)},
        ],
        enabled: false,
      ),
      schedule(
        'Hand-made expired schedule',
        subjectType: 'channel',
        subjectId: power,
        mode: 'daily',
        config: turnOn,
        enabled: false,
        flags: {'_noFutureRun': true},
      ),
      schedule(
        'Hand-made blocked schedule',
        subjectType: 'channel',
        subjectId: power,
        mode: 'daily',
        config: turnOn,
        enabled: false,
        flags: {'_deviceDisabled': true},
      ),
      schedule(
        'Hand-made rigid schedule',
        subjectType: 'channel',
        subjectId: power,
        mode: 'daily',
        config: turnOn,
        enabled: true,
        flags: {'_putRejected': true},
      ),
    ];
  }

  // Hand-made scenes; the running one is started by the fake (`_runningMs`).
  List<Map<String, Object?>> _handmadeScenes(int location) {
    const actions = [
      {'id': 3000, 'name': 'EXECUTE'},
      {'id': 3001, 'name': 'INTERRUPT'},
    ];
    Map<String, Object?> scene(
      String caption, {
      bool enabled = true,
      bool hidden = false,
      int? runningMs,
    }) {
      final id = _fresh('scene');
      return {
        '_handmade': true,
        'id': id,
        'caption': caption,
        'locationId': location,
        'location': {'id': location, 'caption': 'Location $location'},
        'enabled': enabled,
        'hidden': hidden,
        'altIcon': 0,
        'estimatedExecutionTime': 120000,
        'possibleActions': actions,
        'userIconId': null,
        if (runningMs != null) '_runningMs': runningMs,
      };
    }

    return [
      scene('Hand-made idle scene'),
      scene('Hand-made running scene', runningMs: 120000),
      scene('Hand-made disabled scene', enabled: false),
      scene('Hand-made hidden scene', hidden: true),
    ];
  }

  // The hand-made groups: a switch group of three, a shutter group and a
  // valve group of two, and a hidden group of the switch group's first two.
  List<_GroupKind> _groupKinds() {
    const relay = {'id': 2900, 'name': 'RELAY'};
    Map<String, Object?> Function() on(Map<String, Object?> extra) =>
        () => {'connected': true, 'connectedCode': 'CONNECTED', ...extra};
    const switchActions = [
      {'id': 60, 'name': 'TURN_ON'},
      {'id': 70, 'name': 'TURN_OFF'},
    ];
    const shutterActions = [
      {'id': 40, 'name': 'REVEAL'},
      {'id': 30, 'name': 'SHUT'},
      {'id': 100, 'name': 'STOP'},
    ];
    const valveActions = [
      {'id': 10, 'name': 'OPEN'},
      {'id': 20, 'name': 'CLOSE'},
    ];
    const valveType = {'id': 7000, 'name': 'VALVEOPENCLOSE'};
    _Handmade valve({required bool flooded}) => _Handmade(
      500,
      'VALVEOPENCLOSE',
      valveType,
      valveActions,
      on({
        'closed': flooded,
        'manuallyClosed': false,
        'flooding': flooded,
        'motorProblem': false,
      }),
    );
    final power = _Handmade(
      130,
      'POWERSWITCH',
      relay,
      switchActions,
      on({'on': false}),
    );
    final shutter = _Handmade(
      110,
      'CONTROLLINGTHEROLLERSHUTTER',
      relay,
      shutterActions,
      on({'shut': 0}),
    );
    return [
      _GroupKind('Hand-made switch group', 3, (_) => power),
      _GroupKind('Hand-made shutter group', 2, (_) => shutter),
      _GroupKind('Hand-made valve group', 2, (i) => valve(flooded: i == 0)),
      _GroupKind('Hand-made hidden group', 2, (_) => power, hidden: true),
    ];
  }

  // Gates, locks, valves and the roller garage door; always added, last.
  List<_Handmade> _openClose() {
    const relay = {'id': 2900, 'name': 'RELAY'};
    const open = {'id': 10, 'name': 'OPEN'};
    const close = {'id': 20, 'name': 'CLOSE'};
    const openClose = {'id': 90, 'name': 'OPEN_CLOSE'};
    const gateActions = [open, close, openClose];
    Map<String, Object?> Function() on(Map<String, Object?> extra) =>
        () => {'connected': true, 'connectedCode': 'CONNECTED', ...extra};
    _Handmade lock(int id, String name) =>
        _Handmade(id, name, relay, const [open], on({}));
    _Handmade gate(int id, String name, Map<String, Object?> extra) =>
        _Handmade(id, name, relay, gateActions, on(extra));
    return [
      lock(10, 'CONTROLLINGTHEGATEWAYLOCK'),
      lock(90, 'CONTROLLINGTHEDOORLOCK'),
      gate(20, 'CONTROLLINGTHEGATE', {'hi': true}),
      gate(20, 'CONTROLLINGTHEGATE', {}),
      gate(30, 'CONTROLLINGTHEGARAGEDOOR', {'hi': false}),
      _Handmade(
        500,
        'VALVEOPENCLOSE',
        const {'id': 7000, 'name': 'VALVEOPENCLOSE'},
        const [open, close],
        on({
          'closed': true,
          'manuallyClosed': false,
          'flooding': true,
          'motorProblem': false,
        }),
      ),
      _Handmade(950, 'ROLLER_GARAGE_DOOR', relay, const [
        {'id': 40, 'name': 'REVEAL'},
        {'id': 30, 'name': 'SHUT'},
        {'id': 50, 'name': 'REVEAL_PARTIALLY'},
        {'id': 51, 'name': 'SHUT_PARTIALLY'},
        {'id': 100, 'name': 'STOP'},
        {'id': 10100, 'name': 'COPY'},
      ], on({'shut': 100})),
    ];
  }

  // The heat/cool thermostat; always added, after the lights.
  List<_Handmade> _thermostats() => [
    _Handmade(
      422,
      'HVAC_THERMOSTAT_HEAT_COOL',
      const {'id': 6100, 'name': 'HVAC'},
      const [
        {'id': 60, 'name': 'TURN_ON'},
        {'id': 70, 'name': 'TURN_OFF'},
        {'id': 231, 'name': 'SWITCH_TO_PROGRAM_MODE'},
        {'id': 232, 'name': 'SWITCH_TO_MANUAL_MODE'},
        {'id': 233, 'name': 'HVAC_SET_TEMPERATURES'},
      ],
      () => {
        'connected': true,
        'connectedCode': 'CONNECTED',
        'mode': 'HEAT_COOL',
        'manual': true,
        'temperatureHeat': 20,
        'temperatureCool': 24,
        'temperatureMain': 22,
        'heating': false,
        'cooling': true,
      },
      config: () => {
        'temperatureConstraints': {
          'roomMin': 5,
          'roomMax': 30,
          'heatCoolOffsetMin': 2,
        },
        'defaultTemperatureConstraintName': 'room',
        'weeklySchedule': _madeUpSchedule(),
      },
    ),
  ];

  // A recorded schedule shows when the household is home, so it is replaced
  // by this one: program 1 (21 °C) on weekdays 06:00-08:00 and 16:00-22:00
  // and weekends 08:00-23:00, otherwise program 2 (17 °C).
  Map<String, Object?> _madeUpSchedule() {
    final quarters = <int>[];
    for (var day = 0; day < 7; day++) {
      final ranges = day < 5 ? const [(24, 32), (64, 88)] : const [(32, 92)];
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

  // Light functions no account channel has; always added, after the covers.
  List<_Handmade> _lights() {
    const type = {'id': 4020, 'name': 'DIMMERANDRGBLED'};
    const relay = {'id': 2900, 'name': 'RELAY'};
    const switchActions = [
      {'id': 60, 'name': 'TURN_ON'},
      {'id': 70, 'name': 'TURN_OFF'},
      {'id': 110, 'name': 'TOGGLE'},
      {'id': 10100, 'name': 'COPY'},
    ];
    const lightActions = [
      {'id': 80, 'name': 'SET_RGBW_PARAMETERS'},
      ...switchActions,
    ];
    _Handmade light(int id, String name, Map<String, Object?> levels) =>
        _Handmade(
          id,
          name,
          type,
          lightActions,
          () => {
            'connected': true,
            'connectedCode': 'CONNECTED',
            'on': true,
            ...levels,
          },
        );
    const brightness = {'brightness': 60};
    const cct = {'white_temperature': 50};
    const colour = {'hue': 120, 'color_brightness': 80};
    return [
      light(180, 'DIMMER', brightness),
      light(185, 'DIMMER_CCT', {...brightness, ...cct}),
      light(190, 'RGBLIGHTING', colour),
      light(200, 'DIMMERANDRGBLIGHTING', {...brightness, ...colour}),
      light(205, 'DIMMER_CCT_AND_RGB', {...brightness, ...cct, ...colour}),
      _Handmade(
        300,
        'STAIRCASETIMER',
        relay,
        switchActions,
        () => {'connected': true, 'connectedCode': 'CONNECTED', 'on': false},
      ),
    ];
  }

  // Cover functions no account channel has; always added, after the
  // user-icon switch.
  List<_Handmade> _covers() {
    const relay = {'id': 2900, 'name': 'RELAY'};
    const actions = [
      {'id': 40, 'name': 'REVEAL'},
      {'id': 30, 'name': 'SHUT'},
      {'id': 50, 'name': 'REVEAL_PARTIALLY'},
      {'id': 51, 'name': 'SHUT_PARTIALLY'},
      {'id': 100, 'name': 'STOP'},
      {'id': 10100, 'name': 'COPY'},
    ];
    _Handmade cover(int id, String name, {Map<String, Object?>? extra}) =>
        _Handmade(
          id,
          name,
          relay,
          actions,
          () => {
            'connected': true,
            'connectedCode': 'CONNECTED',
            'shut': 0,
            ...?extra,
          },
        );
    const tilt = {'tiltPercent': 0};
    return [
      cover(115, 'CONTROLLINGTHEROOFWINDOW'),
      cover(900, 'CONTROLLINGTHEFACADEBLIND', extra: tilt),
      cover(910, 'TERRACE_AWNING'),
      cover(920, 'PROJECTOR_SCREEN'),
      cover(930, 'CURTAIN'),
      cover(930, 'CURTAIN', extra: {'notCalibrated': true}),
      cover(940, 'VERTICAL_BLIND', extra: tilt),
    ];
  }

  List<_Handmade> _handmade() {
    const relay = {'id': 2900, 'name': 'RELAY'};
    const sensor = {'id': 1000, 'name': 'SENSORNO'};
    const none = <Map<String, Object?>>[];
    const switchActions = [
      {'id': 60, 'name': 'TURN_ON'},
      {'id': 70, 'name': 'TURN_OFF'},
    ];
    Map<String, Object?> Function() on(Map<String, Object?> extra) =>
        () => {'connected': true, 'connectedCode': 'CONNECTED', ...extra};
    _Handmade binary(int id, String name, {bool hi = true, Map? extra}) =>
        _Handmade(id, name, sensor, none, on({'hi': hi, ...?extra}));
    _Handmade scalar(int id, String name, Map<String, Object?> state) =>
        _Handmade(id, name, sensor, none, on(state));
    return [
      _Handmade(
        130,
        'POWERSWITCH',
        relay,
        switchActions,
        on({
          'on': false,
          'extendedState': {'wifiSignalStrength': 70, 'wifiRSSI': -62},
        }),
      ),
      _Handmade(140, 'LIGHTSWITCH', relay, switchActions, on({'on': false})),
      scalar(42, 'HUMIDITY', {'humidity': 42}),
      scalar(45, 'HUMIDITYANDTEMPERATURE', {
        'temperature': 21.5,
        'humidity': 42,
      }),
      scalar(210, 'DEPTHSENSOR', {'depth': 1.5}),
      scalar(250, 'WINDSENSOR', {'value': 3.5}),
      scalar(260, 'PRESSURESENSOR', {'value': 1013}),
      scalar(270, 'RAINSENSOR', {'value': 2.5}),
      scalar(280, 'WEIGHTSENSOR', {'value': 2500}),
      binary(
        100,
        'OPENINGSENSOR_DOOR',
        hi: false,
        extra: {
          'extendedState': {
            'batteryLevel': 80,
            'batteryPowered': true,
            'bridgeNodeSignalStrength': 55,
          },
        },
      ),
      binary(80, 'NOLIQUIDSENSOR'),
      binary(235, 'HOTELCARDSENSOR'),
      binary(236, 'ALARMARMAMENTSENSOR'),
      binary(240, 'MAILSENSOR'),
      binary(990, 'CONTAINER_LEVEL_SENSOR'),
      binary(1000, 'FLOODSENSOR', hi: false),
      binary(1010, 'MOTIONSENSOR'),
      binary(1020, 'BINARYSENSOR'),
      scalar(980, 'CONTAINER', {
        'fillLevel': 15,
        'warningLevel': true,
        'alarmLevel': false,
        'invalidSensorState': false,
      }),
      scalar(310, 'ELECTRICITYMETER', {
        'support': 0x10e,
        'totalCost': 5.0,
        'pricePerUnit': 0.5,
        'currency': 'PLN',
        'phases': [
          {
            'number': 1,
            'voltage': 230.0,
            'current': 1.0,
            'powerActive': 100.0,
            'totalForwardActiveEnergy': 1000.0,
            'frequency': 50.0,
          },
          for (final n in [2, 3])
            {
              'number': n,
              'voltage': 0,
              'current': 0,
              'powerActive': 0,
              'totalForwardActiveEnergy': 0,
            },
        ],
      }),
      scalar(320, 'IC_GASMETER', {
        'calculatedValue': 10.0,
        'unit': 'm³',
        'counter': 1000,
        'impulsesPerUnit': 1000,
        'totalCost': 5.0,
        'pricePerUnit': 0.5,
        'currency': 'PLN',
      }),
      scalar(290, 'DIGIGLASS_HORIZONTAL', {}),
    ];
  }

  List<Map<String, Object?>> scenes(List<Object?> raw) => [
    for (final item in raw) _scene(item! as Map),
  ];

  List<Map<String, Object?>> groups(List<Object?> raw) => [
    for (final item in raw) _group(item! as Map),
  ];

  Map<String, Object?> _scene(Map raw) {
    final id = _id('scene', raw['id']);
    return {
      'id': id,
      'caption': 'Scene $id',
      ..._listed(raw),
      if (raw['enabled'] is bool) 'enabled': raw['enabled'],
      if (raw['estimatedExecutionTime'] is int)
        'estimatedExecutionTime': raw['estimatedExecutionTime'],
      'userIconId': null,
    };
  }

  Map<String, Object?> _group(Map raw) {
    final id = _id('group', raw['id']);
    return {
      'id': id,
      'caption': 'Group $id',
      ..._listed(raw),
      if (raw['functionId'] is int) 'functionId': raw['functionId'],
      if (_named(raw['function']) case final function?) 'function': function,
      'userIconId': null,
    };
  }

  // Keys scenes and groups share.
  Map<String, Object?> _listed(Map raw) {
    final out = <String, Object?>{};
    if (raw['locationId'] != null) {
      out['locationId'] = _id('location', raw['locationId']);
    }
    final location = raw['location'];
    if (location is Map && location['id'] != null) {
      final locationId = _id('location', location['id']);
      out['location'] = {'id': locationId, 'caption': 'Location $locationId'};
    }
    if (raw['hidden'] is bool) out['hidden'] = raw['hidden'];
    if (raw['altIcon'] is int) out['altIcon'] = raw['altIcon'];
    out['possibleActions'] = [
      for (final a in (raw['possibleActions'] as List? ?? const []))
        if (_named(a) case final named?) named,
    ];
    return out;
  }

  Map<String, Object?> _channel(Map raw) {
    final id = _id('channel', raw['id']);
    final out = <String, Object?>{'id': id, 'caption': 'Channel $id'};
    if (raw['iodeviceId'] != null) {
      out['iodeviceId'] = _id('iodevice', raw['iodeviceId']);
    }
    if (raw['locationId'] != null) {
      out['locationId'] = _id('location', raw['locationId']);
    }
    final location = raw['location'];
    if (location is Map && location['id'] != null) {
      final locationId = _id('location', location['id']);
      out['location'] = {'id': locationId, 'caption': 'Location $locationId'};
    }
    if (raw['functionId'] is int) out['functionId'] = raw['functionId'];
    final function = _named(raw['function']);
    if (function != null) out['function'] = function;
    final type = raw['type'];
    if (type is int) {
      out['type'] = type;
    } else if (_named(type) case final named?) {
      out['type'] = named;
    }
    out['possibleActions'] = [
      for (final a in (raw['possibleActions'] as List? ?? const []))
        if (_named(a) case final named?) named,
    ];
    final config = _config(raw['config']);
    if (config != null) out['config'] = config;
    if (raw.containsKey('userIconId')) out['userIconId'] = null;
    if (raw['state'] is Map) out['state'] = _state(raw['state']! as Map);
    return out;
  }

  Map<String, Object?> _stateItem(Map raw) {
    final id = _id('channel', raw['id']);
    return {
      'id': id,
      'iodeviceId': _id('iodevice', raw['iodeviceId']),
      'state': _state(raw['state'] as Map? ?? const {}),
      'checksum': 'checksum-$id',
    };
  }

  Map<String, Object?> _device(Map raw) {
    final id = _id('iodevice', raw['id']);
    return {
      'id': id,
      'connected': raw['connected'] == true,
      'checksum': 'checksum-$id',
    };
  }

  Map<String, Object?> _state(Map raw) {
    final out = <String, Object?>{};
    for (final key in _stateKeys) {
      if (!raw.containsKey(key)) continue;
      final v = raw[key];
      if (key == 'phases') {
        if (v is List) {
          out[key] = [
            for (final p in v)
              if (p is Map) _phase(p),
          ];
        }
      } else if (key == 'extendedState') {
        final e = v is Map ? _extendedState(v) : const <String, Object?>{};
        if (e.isNotEmpty) out[key] = e;
      } else if (key == 'currency') {
        // Null and '' mean "no price set"; anything else must be a code.
        if (v == null || v == '' || (v is String && _currency.hasMatch(v))) {
          out[key] = v;
        }
      } else if (key == 'unit') {
        final ok =
            v is String && (_defaultUnits.contains(v) || _unit.hasMatch(v));
        out[key] = ok ? v : 'unit';
      } else if (_meterValues.containsKey(key)) {
        if (v == null || v is num) out[key] = _meter(key, v as num?);
      } else if (v == null || v is bool || v is num) {
        out[key] = v;
      } else if (v is String && _enumValue.hasMatch(v)) {
        out[key] = v;
      }
    }
    return out;
  }

  Map<String, Object?> _phase(Map raw) {
    final out = <String, Object?>{};
    final number = raw['number'];
    if (number is int) out['number'] = number;
    for (final key in const [
      'voltage',
      'current',
      'powerActive',
      'totalForwardActiveEnergy',
      'frequency',
    ]) {
      final v = raw[key];
      if (v == null || v is num) {
        if (raw.containsKey(key)) out[key] = _meter(key, v as num?);
      }
    }
    return out;
  }

  Map<String, Object?> _extendedState(Map raw) {
    final out = <String, Object?>{};
    for (final key in const [
      'batteryLevel',
      'wifiSignalStrength',
      'wifiRSSI',
      'bridgeNodeSignalStrength',
    ]) {
      if (raw[key] is int) out[key] = raw[key];
    }
    if (raw['batteryPowered'] is bool) {
      out['batteryPowered'] = raw['batteryPowered'];
    }
    return out;
  }

  num? _meter(String key, num? v) =>
      v == null || v == 0 ? v : _meterValues[key];

  Map<String, Object?>? _config(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, Object?>{};
    final constraints = raw['temperatureConstraints'];
    if (constraints is Map) {
      out['temperatureConstraints'] = {
        for (final e in constraints.entries)
          if (e.key is String &&
              _constraintKey.hasMatch(e.key as String) &&
              e.value is num)
            e.key: e.value,
      };
    }
    final name = raw['defaultTemperatureConstraintName'];
    if (name is String && _constraintName.hasMatch(name)) {
      out['defaultTemperatureConstraintName'] = name;
    }
    if (raw['weeklySchedule'] is Map) {
      out['weeklySchedule'] = _madeUpSchedule();
    }
    return out.isEmpty ? null : out;
  }

  // {id, name} of an object whose name is an upper-case enum value.
  Map<String, Object?>? _named(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! int || name is! String || !_enumValue.hasMatch(name)) {
      return null;
    }
    return {'id': id, 'name': name};
  }

  // Sequential placeholder by first appearance, the same in every file.
  int _id(String kind, Object? original) {
    final map = _ids.putIfAbsent(kind, () => {});
    if (original is! int) throw StateError('An id was not an integer.');
    return map.putIfAbsent(original, () => map.length + 1);
  }

  // Next placeholder for a hand-made entry; negative keys never match a real id.
  int _fresh(String kind) {
    final map = _ids.putIfAbsent(kind, () => {});
    final id = map.length + 1;
    map[-1000 - id] = id;
    return id;
  }
}
