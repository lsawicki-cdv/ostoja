import 'dart:convert';
import 'dart:io';

/// Thrown for a request the cloud would reject with [status].
class Rejected implements Exception {
  Rejected(this.status);
  final int status;
}

/// A personal access token created through the API.
class MintedToken {
  MintedToken(this.id, this.name, this.scope, this.token);
  final int id;
  final String name;
  final String scope;
  final String token;
}

/// In-memory copy of the fixtures; accepted actions change it.
class CloudState {
  CloudState(this._dir) {
    reset();
  }

  final String _dir;
  late List<Map<String, dynamic>> channels;
  late Map<int, Map<String, dynamic>> states;
  late List<Map<String, dynamic>> devices;
  late Map<String, dynamic> tokenInfo;
  late List<Map<String, dynamic>> userIcons;
  late List<Map<String, dynamic>> scenes;
  late List<Map<String, dynamic>> groups;
  late List<Map<String, dynamic>> schedules;

  // `management.json`; empty without the file.
  late Map<String, dynamic> _management;

  // When each running scene ends, on the server's clock.
  final Map<int, DateTime> _sceneEnds = {};

  /// Actions accepted since the last reset, oldest first.
  final List<Map<String, Object?>> actions = [];

  // Last level above 0 of each light, kept while TURN_OFF reports 0.
  final Map<int, Map<String, int>> _lastLevels = {};

  // Mode of each thermostat before TURN_OFF, restored by TURN_ON.
  final Map<int, Object?> _lastModes = {};

  /// Consecutive failed `webapp-auth` calls; 3 lock sign-in until reset.
  int authFailures = 0;

  /// Set by `/_control/account-disabled`.
  bool accountDisabled = false;

  /// Webapp tokens minted by `webapp-auth`.
  final Set<String> webappTokens = {};

  /// PATs created through the API, by id.
  final Map<int, MintedToken> personalTokens = {};
  int _nextPatId = 1;

  int nextPatId() => _nextPatId++;

  Object? _load(String name) =>
      jsonDecode(File('$_dir/$name').readAsStringSync());

  // A fixtures directory without the file has none of that kind.
  List<Map<String, dynamic>> _loadList(String name) =>
      File('$_dir/$name').existsSync()
      ? (_load(name) as List).cast<Map<String, dynamic>>()
      : [];

  void reset() {
    actions.clear();
    authFailures = 0;
    accountDisabled = false;
    webappTokens.clear();
    personalTokens.clear();
    _lastLevels.clear();
    _lastModes.clear();
    _sceneEnds.clear();
    channels = (_load('channels.json') as List).cast<Map<String, dynamic>>();
    final all = _load('states.json') as Map<String, dynamic>;
    final list = (all['states'] as List).cast<Map<String, dynamic>>();
    states = {for (final s in list) s['id'] as int: s};
    devices = (all['devices'] as List).cast<Map<String, dynamic>>();
    tokenInfo = _load('token_info.json') as Map<String, dynamic>;
    userIcons = (_load('user_icons.json') as List).cast<Map<String, dynamic>>();
    scenes = _loadList('scenes.json');
    groups = _loadList('channel_groups.json');
    schedules = _loadList('schedules.json');
    _management = File('$_dir/management.json').existsSync()
        ? _load('management.json') as Map<String, dynamic>
        : {};
    final now = DateTime.now();
    for (final s in scenes) {
      final ms = s['_runningMs'] as int?;
      if (ms != null && ms > 0) {
        _sceneEnds[s['id'] as int] = now.add(Duration(milliseconds: ms));
      }
    }
    // The channel list serves the state held in [states].
    for (final c in channels) {
      final s = c.remove('state');
      final id = c['id'] as int;
      if (s != null && !states.containsKey(id)) {
        states[id] = {
          'id': id,
          'iodeviceId': c['iodeviceId'],
          'state': s,
          'checksum': 'checksum-$id',
        };
      }
    }
  }

  List<Map<String, dynamic>> channelsWithState() => [
    for (final c in channels)
      {...c, if (states[c['id']] != null) 'state': states[c['id']]!['state']},
  ];

  static const _fakeOnly = ['_handmade', '_members', '_runningMs'];

  /// The scenes as the cloud lists them, running ones with their time left.
  List<Map<String, dynamic>> scenesWithState() {
    final now = DateTime.now();
    return [
      for (final s in scenes)
        {
          for (final e in s.entries)
            if (!_fakeOnly.contains(e.key)) e.key: e.value,
          'state': _sceneState(s['id'] as int, now),
        },
    ];
  }

  Map<String, dynamic> _sceneState(int id, DateTime now) {
    final left = _sceneEnds[id]?.difference(now).inMilliseconds ?? 0;
    return left > 0
        ? {'executing': true, 'millisecondsToEnd': left}
        : {'executing': false};
  }

  /// The groups as the cloud lists them; each state maps a member's id to
  /// that channel's current state.
  List<Map<String, dynamic>> groupsWithState() => [
    for (final g in groups)
      {
        for (final e in g.entries)
          if (!_fakeOnly.contains(e.key)) e.key: e.value,
        'state': {
          for (final id in _memberIds(g))
            if (states[id]?['state'] != null) '$id': states[id]!['state'],
        },
      },
  ];

  // A recorded group has no `_members`; it gets the hand-made channels of its
  // function.
  List<int> _memberIds(Map<String, dynamic> group) {
    final listed = group['_members'] as List?;
    if (listed != null) return listed.cast<int>();
    return [
      for (final c in channels)
        if (c['_handmade'] == true && c['functionId'] == group['functionId'])
          c['id'] as int,
    ];
  }

  Map<String, dynamic> _find(List<Map<String, dynamic>> list, int id) =>
      list.where((e) => e['id'] == id).firstOrNull ?? (throw Rejected(404));

  /// Runs or interrupts scene [id]; throws [Rejected].
  void sceneAction(int id, Map<String, dynamic> body) {
    final scene = _find(scenes, id);
    final action = body['action'];
    final allowed = (scene['possibleActions'] as List).map((a) => a['name']);
    if (!allowed.contains(action)) throw Rejected(400);
    final now = DateTime.now();
    if (action == 'EXECUTE') {
      if (_sceneState(id, now)['executing'] == true) throw Rejected(409);
      final ms = scene['estimatedExecutionTime'] as int? ?? 0;
      setSceneRunning(id, ms);
    } else {
      _sceneEnds.remove(id);
    }
    actions.add({'subject': 'scene', 'id': id, 'action': action});
  }

  /// Marks scene [id] running for [ms] milliseconds, or idle when 0.
  void setSceneRunning(int id, int ms) {
    _find(scenes, id);
    if (ms > 0) {
      _sceneEnds[id] = DateTime.now().add(Duration(milliseconds: ms));
    } else {
      _sceneEnds.remove(id);
    }
  }

  /// Applies [body] to the online members of group [id]; throws [Rejected]
  /// when the action is not one of the group's.
  void groupAction(int id, Map<String, dynamic> body) {
    final group = _find(groups, id);
    final action = body['action'];
    final allowed = (group['possibleActions'] as List).map((a) => a['name']);
    if (!allowed.contains(action)) throw Rejected(400);
    for (final m in _memberIds(group)) {
      final state = states[m]?['state'] as Map?;
      if (state?['connected'] == false) continue;
      applyToMember(m, body);
    }
    actions.add({'subject': 'group', 'id': id, 'action': action});
  }

  static const _scheduleFakeOnly = [
    '_handmade',
    '_past',
    '_noFutureRun',
    '_deviceDisabled',
    '_putRejected',
  ];

  /// The schedules as the cloud lists them. With [include], each has its
  /// target's current object and its closest runs: one an hour from now for a
  /// schedule that is on and has a future run.
  List<Map<String, dynamic>> schedulesView({required bool include}) {
    final now = DateTime.now();
    return [
      for (final s in schedules)
        {
          for (final e in s.entries)
            if (!_scheduleFakeOnly.contains(e.key)) e.key: e.value,
          if (include) 'subject': _subjectOf(s),
          if (include)
            'closestExecutions': {
              'future': [
                if (s['enabled'] == true && s['_noFutureRun'] != true)
                  {
                    'plannedTimestamp': now
                        .add(const Duration(hours: 1))
                        .toUtc()
                        .toIso8601String(),
                    'failed': false,
                  },
              ],
              'past': s['_past'] ?? [],
            },
        },
    ];
  }

  Map<String, dynamic>? _subjectOf(Map<String, dynamic> schedule) {
    final id = schedule['subjectId'];
    final list = switch (schedule['subjectType']) {
      'channel' => channelsWithState(),
      'channelGroup' => groupsWithState(),
      'scene' => scenesWithState(),
      _ => <Map<String, dynamic>>[],
    };
    return list.where((e) => e['id'] == id).firstOrNull;
  }

  /// The schedule [id] as served; throws [Rejected] when unknown.
  Map<String, dynamic> scheduleView(int id, {required bool include}) =>
      schedulesView(include: include)
          .firstWhere((s) => s['id'] == id, orElse: () => throw Rejected(404));

  /// Turns the listed schedules on; unknown ids are ignored. Nothing changes
  /// when one is refused by its disabled device.
  void enableSchedules(List<int> ids) {
    final chosen = [
      for (final s in schedules)
        if (ids.contains(s['id'])) s,
    ];
    if (chosen.any((s) => s['_deviceDisabled'] == true)) throw Rejected(400);
    for (final s in chosen) {
      if (s['_noFutureRun'] == true || s['enabled'] == true) continue;
      s['enabled'] = true;
      actions.add({'subject': 'schedule', 'id': s['id'], 'action': 'ENABLE'});
    }
  }

  /// Replaces schedule [id] as the cloud does; throws [Rejected].
  Map<String, dynamic> putSchedule(int id, Map<String, dynamic> body) {
    final s = _find(schedules, id);
    final config = body['config'];
    if (!body.containsKey('subjectType') ||
        !body.containsKey('subjectId') ||
        !body.containsKey('mode') ||
        config is! List ||
        config.isEmpty ||
        s['_putRejected'] == true) {
      throw Rejected(400);
    }
    s['caption'] = body['caption'];
    s['mode'] = body['mode'];
    s['config'] = config;
    s['dateStart'] =
        body['dateStart'] ?? DateTime.now().toUtc().toIso8601String();
    s['dateEnd'] = body['dateEnd'];
    s['retry'] = body['retry'] ?? true;
    if (body['enabled'] == false && s['enabled'] == true) {
      s['enabled'] = false;
      actions.add({'subject': 'schedule', 'id': id, 'action': 'DISABLE'});
    }
    return scheduleView(id, include: false);
  }

  List<Map<String, dynamic>> _managed(String key) =>
      (_management[key] as List? ?? []).cast<Map<String, dynamic>>();

  static Map<String, dynamic> _without(Map<String, dynamic> map, String key) =>
      {...map}..remove(key);

  // Devices with their location's id; built from the channels' ids, so that
  // details of ids a new recording renumbered are left out.
  List<Map<String, dynamic>> _devices() {
    if (_management.isEmpty) return [];
    final details = {for (final d in _managed('devices')) d['id']: d};
    final locationIds = {for (final c in channels) c['locationId']};
    final first = <Object?, Object?>{};
    for (final c in channels) {
      first.putIfAbsent(c['iodeviceId'], () => c['locationId']);
    }
    return [
      for (final MapEntry(key: id, value: fallback) in first.entries)
        {
          'id': id,
          ..._management['deviceDefaults'] as Map<String, dynamic>,
          ...?details[id],
          'locationId': locationIds.contains(details[id]?['locationId'])
              ? details[id]!['locationId']
              : fallback,
        },
    ];
  }

  List<Map<String, dynamic>> _locations() {
    if (_management.isEmpty) return [];
    final details = {for (final l in _managed('locations')) l['id']: l};
    final captions = {
      for (final c in channels)
        c['locationId']: (c['location'] as Map?)?['caption'],
    };
    return [
      for (final MapEntry(key: id, value: caption) in captions.entries)
        {'id': id, 'caption': caption, 'enabled': true, ...?details[id]},
    ];
  }

  Map<String, dynamic> _linkedChannel(
    Map<String, dynamic> c, {
    bool state = false,
  }) => {
    for (final k in ['id', 'caption', 'iodeviceId', 'locationId', 'functionId'])
      k: c[k],
    if (state && states[c['id']] != null) 'state': states[c['id']]!['state'],
  };

  Map<String, dynamic> _linkedLocation(Map<String, dynamic> l) =>
      _without(l, 'accessIds');

  Map<String, dynamic> _linkedClientApp(Map<String, dynamic> app) =>
      _without(app, 'connected');

  Map<String, dynamic> _linkedAccessId(Map<String, dynamic> a) =>
      _without(a, 'activeNow');

  bool _deviceConnected(Object? id) =>
      devices.any((d) => d['id'] == id && d['connected'] == true);

  List<Map<String, dynamic>> devicesView(Set<String> include) {
    final locations = _locations();
    return [
      for (final d in _devices())
        {
          ...d,
          if (include.contains('location'))
            'location': _linkedLocation(
              locations.firstWhere((l) => l['id'] == d['locationId']),
            ),
          if (include.contains('channels'))
            'channels': [
              for (final c in channels)
                if (c['iodeviceId'] == d['id'])
                  _linkedChannel(c, state: include.contains('state')),
            ],
          // A device that never connected is not connected now.
          if (include.contains('connected'))
            'connected':
                d['lastConnected'] != null && _deviceConnected(d['id']),
        },
    ];
  }

  /// As the cloud, `channels` holds only those not in their device's location.
  List<Map<String, dynamic>> locationsView(Set<String> include) {
    final devices = _devices();
    final own = {for (final d in devices) d['id']: d['locationId']};
    return [
      for (final l in _locations())
        {
          ..._linkedLocation(l),
          if (include.contains('iodevices'))
            'ioDevices': [
              for (final d in devices)
                if (d['locationId'] == l['id']) d,
            ],
          if (include.contains('channels'))
            'channels': [
              for (final c in channels)
                if (c['locationId'] == l['id'] &&
                    own[c['iodeviceId']] != l['id'])
                  _linkedChannel(c),
            ],
          if (include.contains('accessids'))
            'accessIds': [
              for (final a in _managed('accessIds'))
                if ((l['accessIds'] as List? ?? []).contains(a['id']))
                  _linkedAccessId(a),
            ],
        },
    ];
  }

  List<Map<String, dynamic>> clientAppsView(Set<String> include) => [
    for (final app in _managed('clientApps'))
      {
        ..._linkedClientApp(app),
        if (include.contains('accessId'))
          'accessId': _managed('accessIds')
              .where((a) => a['id'] == app['accessIdId'])
              .map(_linkedAccessId)
              .firstOrNull,
        if (include.contains('connected')) 'connected': app['connected'],
      },
  ];

  List<Map<String, dynamic>> accessIdsView(Set<String> include) => [
    for (final a in _managed('accessIds'))
      {
        ..._linkedAccessId(a),
        if (include.contains('locations'))
          'locations': [
            for (final l in _locations())
              if ((l['accessIds'] as List? ?? []).contains(a['id']))
                _linkedLocation(l),
          ],
        if (include.contains('clientApps'))
          'clientApps': [
            for (final app in _managed('clientApps'))
              if (app['accessIdId'] == a['id']) _linkedClientApp(app),
          ],
        if (include.contains('activeNow')) 'activeNow': a['activeNow'],
      },
  ];

  /// As the cloud, only notifications with a recipient.
  List<Map<String, dynamic>> notificationsView(Set<String> include) {
    final accessIds = _managed('accessIds');
    return [
      for (final n in _managed('notifications'))
        if (accessIds.any((a) => (n['accessIds'] as List).contains(a['id'])))
          {
            ..._without(n, 'accessIds'),
            if (include.contains('accessIds'))
              'accessIds': [
                for (final a in accessIds)
                  if ((n['accessIds'] as List).contains(a['id']))
                    _linkedAccessId(a),
              ],
          },
    ];
  }

  /// The account; throws [Rejected] without the fixture.
  Map<String, dynamic> account() =>
      _management['account'] as Map<String, dynamic>? ?? (throw Rejected(404));

  /// The icons named in [ids]; unknown ids are left out.
  List<Map<String, dynamic>> iconsFor(Set<int> ids, {required bool images}) => [
    for (final i in userIcons)
      if (ids.contains(i['id']))
        {
          'id': i['id'],
          'functionId': i['functionId'],
          if (images) 'images': i['images'],
          if (images) 'imagesDark': i['imagesDark'],
        },
  ];

  Map<String, dynamic> statesReply() => {
    'states': states.values.toList(),
    'devices': devices,
  };

  void setOffline(int deviceId) {
    for (final d in devices.where((d) => d['id'] == deviceId)) {
      d['connected'] = false;
    }
    for (final s in states.values.where((s) => s['iodeviceId'] == deviceId)) {
      (s['state'] as Map)
        ..['connected'] = false
        ..['connectedCode'] = 'DISCONNECTED';
    }
  }

  /// Validates [body] against the channel and applies it; throws [Rejected].
  void apply(int id, Map<String, dynamic> body) {
    final channel = channels.where((c) => c['id'] == id).firstOrNull;
    if (channel == null) throw Rejected(404);
    final allowed = (channel['possibleActions'] as List).map((a) => a['name']);
    if (!allowed.contains(body['action'])) throw Rejected(400);
    _change(channel, body, checkValve: true);
    actions.add({'channelId': id, 'action': body['action']});
  }

  /// The state part of [apply] for a group member: no check against the
  /// member's own actions, no valve 409, nothing logged.
  void applyToMember(int id, Map<String, dynamic> body) =>
      _change(_channel(id), body, checkValve: false);

  void _change(
    Map<String, dynamic> channel,
    Map<String, dynamic> body, {
    required bool checkValve,
  }) {
    final id = channel['id'] as int;
    final action = body['action'];
    final state = states[id]?['state'] as Map<String, dynamic>?;
    switch (action) {
      case 'TURN_ON' || 'TURN_OFF':
        if (state != null && _isThermostat(channel)) {
          _turnThermostat(id, state, action == 'TURN_ON');
        } else if (state != null) {
          _turn(id, state, action == 'TURN_ON');
        }
      case 'SWITCH_TO_PROGRAM_MODE' || 'SWITCH_TO_MANUAL_MODE':
        state?['manual'] = action == 'SWITCH_TO_MANUAL_MODE';
        state?['weeklyScheduleTemporalOverride'] = false;
      case 'SET_RGBW_PARAMETERS':
        _setLevels(id, state, body);
      case 'REVEAL':
        state?['shut'] = 0;
      case 'SHUT':
        state?['shut'] = 100;
        if (_hasTilt(channel)) state?['tiltPercent'] = 100;
      case 'SHUT_PARTIALLY':
        _shutPartially(channel, state, body);
      case 'OPEN' || 'CLOSE' || 'OPEN_CLOSE':
        if (body.length != 1) throw Rejected(400);
        _openClose(channel, state, action as String, checkValve);
      case 'HVAC_SET_TEMPERATURE':
        final t = body['temperature'];
        final c = (channel['config']?['temperatureConstraints']) as Map?;
        if (body.length != 2 || t is! num) throw Rejected(400);
        if (c != null && (t < c['roomMin'] || t > c['roomMax'])) {
          throw Rejected(400);
        }
        state?['temperatureHeat'] = t;
        _markOverride(state);
      case 'HVAC_SET_TEMPERATURES':
        _setTemperatures(channel, state, body);
    }
  }

  /// Sets the caption of channel [id]; throws [Rejected].
  Map<String, dynamic> rename(int id, Map<String, dynamic> body) {
    final channel = _channel(id);
    final caption = body['caption'];
    if (caption is! String || caption.runes.length > 100) throw Rejected(400);
    channel['caption'] = caption;
    return {...channel};
  }

  /// A `PUT` with `config` and optional `configBefore`, as the cloud merges
  /// them; throws [Rejected].
  Map<String, dynamic> writeConfig(int id, Map<String, dynamic> body) {
    final channel = _channel(id);
    final config = body['config'];
    final before = body['configBefore'];
    final stored = (channel['config'] as Map?)?['weeklySchedule'];
    if (config is! Map ||
        config.length != 1 ||
        !config.containsKey('weeklySchedule') ||
        stored == null ||
        (body.containsKey('configBefore') && before is! Map)) {
      throw Rejected(400);
    }
    final value = config['weeklySchedule'];
    _validateSchedule(channel['config'] as Map, value);
    final old = before is Map ? before['weeklySchedule'] : null;
    if (!_equal(value, stored) && !(old != null && _equal(value, old))) {
      if (old != null && !_equal(old, stored)) throw Rejected(409);
      (channel['config'] as Map)['weeklySchedule'] = value;
    }
    return {...channel};
  }

  /// Replaces the schedule of channel [id] as another client would.
  void setSchedule(int id, Map<String, dynamic> schedule) {
    final config = _channel(id)['config'] as Map?;
    if (config == null || !config.containsKey('weeklySchedule')) {
      throw ArgumentError.value(id, 'id', 'has no schedule');
    }
    config['weeklySchedule'] = schedule;
  }

  Map<String, dynamic> _channel(int id) =>
      channels.where((c) => c['id'] == id).firstOrNull ?? (throw Rejected(404));

  // As the cloud: 672 quarters, each 0 or a program; programs hold the
  // setpoints their mode uses within the default constraint, and HEAT_COOL
  // keeps the minimum gap.
  void _validateSchedule(Map config, Object? schedule) {
    if (schedule is! Map) throw Rejected(400);
    final quarters = schedule['quarters'];
    final programs = schedule['programSettings'];
    if (quarters is! List || quarters.length != 672 || programs is! Map) {
      throw Rejected(400);
    }
    final constraints = config['temperatureConstraints'] as Map?;
    final name = config['defaultTemperatureConstraintName'] ?? 'room';
    final min = constraints?['${name}Min'] as num?;
    final max = constraints?['${name}Max'] as num?;
    final offset = constraints?['heatCoolOffsetMin'] as num? ?? 0;
    for (final q in quarters) {
      if (q is! int || (q != 0 && !programs.containsKey('$q'))) {
        throw Rejected(400);
      }
    }
    for (final p in programs.values) {
      if (p is! Map ||
          p['mode'] is! String ||
          !p.containsKey('setpointTemperatureHeat') ||
          !p.containsKey('setpointTemperatureCool')) {
        throw Rejected(400);
      }
      final mode = p['mode'];
      final heat = p['setpointTemperatureHeat'];
      final cool = p['setpointTemperatureCool'];
      final usesHeat = mode == 'HEAT' || mode == 'HEAT_COOL';
      final usesCool = mode == 'COOL' || mode == 'HEAT_COOL';
      for (final (used, v) in [(usesHeat, heat), (usesCool, cool)]) {
        if (!used) continue;
        if (v is! num || (min != null && v < min) || (max != null && v > max)) {
          throw Rejected(400);
        }
      }
      if (mode == 'HEAT_COOL' && (heat as num) > (cool as num) - offset) {
        throw Rejected(400);
      }
    }
  }

  // Deep equality of decoded JSON; 21 equals 21.0.
  bool _equal(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every((k) => b.containsKey(k) && _equal(a[k], b[k]));
    }
    if (a is List && b is List) {
      return a.length == b.length &&
          [for (var i = 0; i < a.length; i++) _equal(a[i], b[i])]
              .every((e) => e);
    }
    return a == b;
  }

  bool _isThermostat(Map<String, dynamic> channel) =>
      channel['functionId'] == 420 || channel['functionId'] == 422;

  // A thermostat is off by its mode, not by an `on` key.
  void _turnThermostat(int id, Map<String, dynamic> state, bool on) {
    if (!on) {
      if (state['mode'] != 'OFF') _lastModes[id] = state['mode'];
      state['mode'] = 'OFF';
    } else if (state['mode'] == 'OFF') {
      state['mode'] = _lastModes[id] ?? 'HEAT';
    }
  }

  // Setting a target while the schedule runs overrides it for a while.
  void _markOverride(Map<String, dynamic>? state) {
    if (state != null && state['manual'] == false) {
      state['weeklyScheduleTemporalOverride'] = true;
    }
  }

  // As the cloud: 1 or 2 numeric targets within the room range; the gap
  // between heat and cool is checked only when both are sent.
  void _setTemperatures(
    Map<String, dynamic> channel,
    Map<String, dynamic>? state,
    Map<String, dynamic> body,
  ) {
    const names = ['temperatureHeat', 'temperatureCool'];
    final keys = body.keys.where((k) => k != 'action').toSet();
    if (keys.isEmpty || !names.toSet().containsAll(keys)) throw Rejected(400);
    final c = channel['config']?['temperatureConstraints'] as Map?;
    for (final k in keys) {
      final v = body[k];
      if (v is! num) throw Rejected(400);
      if (c != null && (v < c['roomMin'] || v > c['roomMax'])) {
        throw Rejected(400);
      }
    }
    final offset = c?['heatCoolOffsetMin'] as num? ?? 0;
    if (keys.length == 2 &&
        (body['temperatureHeat'] as num) >
            (body['temperatureCool'] as num) - offset) {
      throw Rejected(400);
    }
    for (final k in keys) {
      state?[k] = body[k];
    }
    _markOverride(state);
  }

  static const _levelKeys = [
    'brightness',
    'white_temperature',
    'hue',
    'color_brightness',
  ];

  static const _brightnessKeys = ['brightness', 'color_brightness'];

  // A level that was never above 0 is restored as 100.
  void _turn(int id, Map<String, dynamic> state, bool on) {
    final last = _lastLevels.putIfAbsent(id, () => {});
    for (final k in _brightnessKeys.where(state.containsKey)) {
      if (on) {
        if (state[k] == 0) state[k] = last[k] ?? 100;
      } else if (state[k] != 0) {
        last[k] = state[k] as int;
        state[k] = 0;
      }
    }
    state['on'] = on;
  }

  // As the cloud: 1 to 4 integer levels in range, stored where the light has
  // the part; the light is on while a brightness level is above 0.
  void _setLevels(int id, Map<String, dynamic>? state, Map body) {
    final keys = body.keys.where((k) => k != 'action').toSet();
    if (keys.isEmpty || !_levelKeys.toSet().containsAll(keys)) {
      throw Rejected(400);
    }
    for (final k in keys) {
      final v = body[k];
      if (v is! int || v < 0 || v > (k == 'hue' ? 359 : 100)) {
        throw Rejected(400);
      }
    }
    if (state == null) return;
    final last = _lastLevels.putIfAbsent(id, () => {});
    for (final k in keys.where(state.containsKey)) {
      state[k] = body[k];
      if (_brightnessKeys.contains(k) && body[k] > 0) {
        last[k] = body[k] as int;
      }
    }
    state['on'] =
        (state['brightness'] as int? ?? 0) > 0 ||
        (state['color_brightness'] as int? ?? 0) > 0;
  }

  // A gate or garage door with a sensor shows its movement in `hi` (true is
  // closed); locks never change; a valve opens only when no flag is set, as the cloud.
  void _openClose(
    Map<String, dynamic> channel,
    Map<String, dynamic>? state,
    String action,
    bool checkValve,
  ) {
    final function = channel['functionId'];
    if (function == 500) {
      if (action == 'OPEN') {
        if (checkValve &&
            (state?['flooding'] != false ||
                state?['manuallyClosed'] != false)) {
          throw Rejected(409);
        }
        state?['closed'] = false;
      } else if (action == 'CLOSE') {
        state?['closed'] = true;
      }
    } else if ((function == 20 || function == 30) && state?['hi'] is bool) {
      state!['hi'] = switch (action) {
        'OPEN' => false,
        'CLOSE' => true,
        _ => !(state['hi'] as bool),
      };
    }
  }

  bool _hasTilt(Map<String, dynamic> channel) =>
      channel['functionId'] == 900 || channel['functionId'] == 940;

  // As the cloud: tilt counts only on 900 and 940; a lone dropped tilt is 400.
  void _shutPartially(
    Map<String, dynamic> channel,
    Map<String, dynamic>? state,
    Map<String, dynamic> body,
  ) {
    final keys = body.keys.where((k) => k != 'action').toSet();
    if (keys.isEmpty || !{'percentage', 'tilt'}.containsAll(keys)) {
      throw Rejected(400);
    }
    for (final k in keys) {
      final v = body[k];
      if (v is! int || v < 0 || v > 100) throw Rejected(400);
    }
    final tilt = _hasTilt(channel);
    if (!tilt && keys.length == 1 && keys.single == 'tilt') {
      throw Rejected(400);
    }
    if (keys.contains('percentage')) state?['shut'] = body['percentage'];
    if (tilt && keys.contains('tilt')) state?['tiltPercent'] = body['tilt'];
  }
}
