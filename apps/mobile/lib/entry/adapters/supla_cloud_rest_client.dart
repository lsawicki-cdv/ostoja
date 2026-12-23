import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/entities/access_id.dart';
import '../../domain/entities/account_details.dart';
import '../../domain/entities/action_kind.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/channel_action.dart';
import '../../domain/entities/channel_function.dart';
import '../../domain/entities/channel_group.dart';
import '../../domain/entities/channel_state.dart';
import '../../domain/entities/client_app.dart';
import '../../domain/entities/cloud_account.dart';
import '../../domain/entities/cloud_notification.dart';
import '../../domain/entities/cloud_schedule.dart';
import '../../domain/entities/device.dart';
import '../../domain/entities/history.dart';
import '../../domain/entities/location.dart';
import '../../domain/entities/managed_location.dart';
import '../../domain/entities/scene.dart';
import '../../domain/entities/state_kind.dart';
import '../../domain/entities/user_icon.dart';
import '../../domain/entities/weekly_schedule.dart';
import '../../domain/errors/errors.dart';
import '../../domain/repositories/channel_group_repository.dart';
import '../../domain/repositories/channel_repository.dart';
import '../../domain/repositories/cloud_account_verifier.dart';
import '../../domain/repositories/cloud_schedule_repository.dart';
import '../../domain/repositories/management_repository.dart';
import '../../domain/repositories/measurement_log_repository.dart';
import '../../domain/repositories/scene_repository.dart';
import '../../domain/repositories/user_icon_repository.dart';
import 'http_errors.dart';
import 'management_parsing.dart';

/// Supla Cloud REST API v3 client, authenticated with a bearer token.
class SuplaCloudRestClient
    implements
        ChannelRepository,
        CloudAccountVerifier,
        UserIconRepository,
        MeasurementLogRepository {
  SuplaCloudRestClient(
    this._account, {
    this.timeout = const Duration(seconds: 10),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final CloudAccount _account;
  final Duration timeout;
  final http.Client _http;

  /// Releases the HTTP connections; the client is unusable afterwards.
  void close() => _http.close();

  @override
  Future<Set<String>> verify(CloudAccount account) async {
    return _read('token-info', account: account, (info) {
      final scope = (info as Map<String, dynamic>)['scope'] as String;
      return scope.split(' ').where((s) => s.isNotEmpty).toSet();
    });
  }

  @override
  Future<List<Channel>> listChannels() async {
    return _read(
      'channels?include=location,state',
      (list) => [
        for (final c in (list as List).cast<Map<String, dynamic>>())
          _channel(c),
      ],
    );
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    return _read('channels/states', (json) {
      final reply = json as Map<String, dynamic>;
      final connected = {
        for (final d in (reply['devices'] as List).cast<Map<String, dynamic>>())
          d['id'] as int: d['connected'] as bool? ?? false,
      };
      return {
        for (final s in (reply['states'] as List).cast<Map<String, dynamic>>())
          if (functions[s['id'] as int] case final function?)
            s['id'] as int: (
              state: _state(
                function,
                s['state'] as Map<String, dynamic>? ?? const {},
              ),
              online: connected[s['iodeviceId']] ?? false,
            ),
      };
    });
  }

  @override
  Future<void> execute(int channelId, ChannelAction action) async {
    await _send(
      'PATCH',
      'channels/$channelId',
      body: _actionBody(action),
      isAction: true,
    );
  }

  Map<String, Object> _actionBody(ChannelAction action) {
    return <String, Object>{
      'action': switch (action) {
        TurnOn() => 'TURN_ON',
        TurnOff() => 'TURN_OFF',
        Reveal() => 'REVEAL',
        Shut() => 'SHUT',
        Stop() => 'STOP',
        ShutPartially() => 'SHUT_PARTIALLY',
        SetTemperature() => 'HVAC_SET_TEMPERATURE',
        SwitchToProgram() => 'SWITCH_TO_PROGRAM_MODE',
        SwitchToManual() => 'SWITCH_TO_MANUAL_MODE',
        SetTemperatures() => 'HVAC_SET_TEMPERATURES',
        SetLight() => 'SET_RGBW_PARAMETERS',
        Open() => 'OPEN',
        Close() => 'CLOSE',
        OpenClose() => 'OPEN_CLOSE',
      },
      if (action is SetTemperatures) ...{
        'temperatureHeat': ?action.heat,
        'temperatureCool': ?action.cool,
      },
      if (action is SetTemperature) 'temperature': action.celsius,
      if (action case ShutPartially(:final percent, :final tilt)) ...{
        'percentage': ?percent,
        'tilt': ?tilt,
      },
      if (action is SetLight) ...{
        'brightness': ?action.brightness,
        'white_temperature': ?action.whiteTemperature,
        'hue': ?action.hue,
        'color_brightness': ?action.colorBrightness,
      },
    };
  }

  /// The scene routes as a [SceneRepository]; Dart cannot overload `execute`.
  SceneRepository get scenes => _Scenes(this);

  /// The group routes as a [ChannelGroupRepository].
  ChannelGroupRepository get groups => _Groups(this);

  /// The schedule routes as a [CloudScheduleRepository].
  CloudScheduleRepository get cloudSchedules => _CloudSchedules(this);

  /// The management reads as a [ManagementRepository].
  ManagementRepository get management => _Management(this);

  /// GETs a list, dropping the entries that [parse] refuses.
  Future<List<T>> _readList<T extends Object>(
    String path,
    T? Function(Object? raw) parse,
  ) => _read(path, (list) => [for (final raw in (list as List)) ?parse(raw)]);

  Future<List<ManagedLocation>> _listLocations() async {
    final locations = await _read(
      'locations?include=iodevices,accessids',
      (list) => list as List,
    );
    final channels = await _read(
      'channels',
      (list) => channelsByLocation(list as List),
    );
    return [for (final raw in locations) ?locationFrom(raw, channels)];
  }

  static const _scheduleInclude = 'include=subject,closestExecutions';
  static const _scheduleGone = 'This schedule no longer exists.';
  static const _scheduleModes = {
    'once': CloudScheduleMode.once,
    'minutely': CloudScheduleMode.minutely,
    'daily': CloudScheduleMode.daily,
    'crontab': CloudScheduleMode.crontab,
  };
  static const _scheduleKinds = {
    'channel': ScheduleTargetKind.channel,
    'channelGroup': ScheduleTargetKind.group,
    'scene': ScheduleTargetKind.scene,
  };

  Future<List<CloudSchedule>> _listSchedules() => _read(
    'schedules?$_scheduleInclude',
    (list) => [for (final raw in (list as List)) ?_cloudSchedule(raw)],
  );

  Future<CloudSchedule> _oneSchedule(int id) => _read(
    'schedules/$id?$_scheduleInclude',
    (json) => _cloudSchedule(json)!,
    notFoundMessage: _scheduleGone,
  );

  Future<void> _enableSchedule(int id) async {
    await _send(
      'PATCH',
      'schedules',
      body: {
        'enable': [id],
      },
      isAction: true,
      actionMessage: 'The cloud refused to turn it on.',
    );
  }

  /// Reads the schedule, then PUTs back the keys the cloud reads, unchanged,
  /// with `enabled` false. A schedule already off is left alone.
  Future<void> _disableSchedule(int id) async {
    final read = await _read(
      'schedules/$id',
      (json) => Map<String, Object?>.from(json as Map),
      notFoundMessage: _scheduleGone,
    );
    if (read['enabled'] == false) return;
    const required = ['subjectType', 'subjectId', 'mode', 'config'];
    if (required.any((key) => read[key] == null)) {
      throw const ServerError('Unexpected answer from the cloud.');
    }
    await _send(
      'PUT',
      'schedules/$id',
      body: {
        for (final key in [
          ...required,
          'dateStart',
          'dateEnd',
          'caption',
          'retry',
        ])
          key: read[key],
        'enabled': false,
      },
      notFoundMessage: _scheduleGone,
      putMessage:
          'The cloud refused to change this schedule. '
          'Turn it off in Supla Cloud.',
    );
  }

  /// Null for a malformed entry or an unknown target kind; it is dropped.
  CloudSchedule? _cloudSchedule(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final enabled = raw['enabled'];
    final subjectId = raw['subjectId'];
    final kind = _scheduleKinds[raw['subjectType']];
    if (id is! int || enabled is! bool || subjectId is! int || kind == null) {
      return null;
    }
    final subject = raw['subject'];
    final executions = raw['closestExecutions'];
    final future = executions is Map ? executions['future'] : null;
    final past = executions is Map ? executions['past'] : null;
    final now = DateTime.now();
    DateTime? next;
    if (future is List) {
      for (final row in future) {
        final at = row is Map ? _plannedAt(row['plannedTimestamp']) : null;
        if (at == null || at.isBefore(now)) continue;
        if (next == null || at.isBefore(next)) next = at;
      }
    }
    DateTime? newest;
    var lastFailed = false;
    if (past is List) {
      for (final row in past) {
        final at = row is Map ? _plannedAt(row['plannedTimestamp']) : null;
        if (at == null || (newest != null && !at.isAfter(newest))) continue;
        newest = at;
        lastFailed = (row as Map)['failed'] == true;
      }
    }
    return CloudSchedule(
      id: id,
      caption: raw['caption'] as String?,
      target: ScheduleTarget(
        kind: kind,
        id: subjectId,
        caption: subject is Map ? subject['caption'] as String? : null,
        function:
            kind == ScheduleTargetKind.scene ||
                subject is! Map ||
                subject['functionId'] is! int
            ? null
            : ChannelFunction.fromId(subject['functionId'] as int),
      ),
      mode: _scheduleModes[raw['mode']] ?? CloudScheduleMode.unknown,
      enabled: enabled,
      nextRun: next,
      lastRunFailed: lastFailed,
    );
  }

  /// An ISO-8601 date-time or Unix seconds; null for anything else.
  DateTime? _plannedAt(Object? v) {
    if (v is String) return DateTime.tryParse(v);
    if (v is num) {
      return DateTime.fromMillisecondsSinceEpoch((v * 1000).round());
    }
    return null;
  }

  Future<List<Scene>> _listScenes() => _read(
    'scenes?include=location,state',
    (list) => [for (final raw in (list as List)) ?_scene(raw)],
  );

  Future<void> _sceneAction(int sceneId, String name) async {
    await _send(
      'PATCH',
      'scenes/$sceneId',
      body: {'action': name},
      isAction: true,
      conflictMessage: 'The scene is running or cannot run now.',
    );
  }

  static const _maxSceneLeft = Duration(hours: 24);
  static const _sceneActionNames = {
    'EXECUTE': SceneActionKind.execute,
    'INTERRUPT': SceneActionKind.interrupt,
  };

  /// Null for a hidden or malformed entry; it is dropped.
  Scene? _scene(Object? raw) {
    if (raw is! Map || raw['hidden'] == true) return null;
    final id = raw['id'];
    final location = _location(raw);
    if (id is! int || location == null) return null;
    final state = raw['state'];
    final executing = state is Map && state['executing'] == true;
    final ms = state is Map ? state['millisecondsToEnd'] : null;
    return Scene(
      id: id,
      caption: raw['caption'] as String? ?? '',
      location: location,
      enabled: raw['enabled'] as bool? ?? false,
      userIconId: raw['userIconId'] as int?,
      altIcon: raw['altIcon'] as int? ?? 0,
      actions: {
        if (raw['possibleActions'] case final List list)
          for (final item in list)
            if (item is Map && item['name'] is String)
              ?_sceneActionNames[item['name']],
      },
      state: !executing
          ? const SceneIdle()
          : SceneRunning(
              left: ms is! num || ms == 0
                  ? null
                  : Duration(
                      milliseconds: ms.toInt().clamp(
                        0,
                        _maxSceneLeft.inMilliseconds,
                      ),
                    ),
            ),
    );
  }

  /// The location, or null when the entry names none.
  Location? _location(Map raw) {
    final location = raw['location'];
    final id = (location is Map ? location['id'] : null) ?? raw['locationId'];
    if (id is! int) return null;
    return Location(
      id: id,
      caption: (location is Map ? location['caption'] as String? : null) ?? '',
    );
  }

  Future<List<ChannelGroup>> _listGroups() => _read(
    'channel-groups?include=location,state',
    (list) => [for (final raw in (list as List)) ?_group(raw)],
  );

  Future<void> _groupAction(int groupId, ChannelAction action) async {
    await _send(
      'PATCH',
      'channel-groups/$groupId',
      body: _actionBody(action),
      isAction: true,
    );
  }

  /// Null for a hidden or malformed entry; it is dropped.
  ChannelGroup? _group(Object? raw) {
    if (raw is! Map || raw['hidden'] == true) return null;
    final id = raw['id'];
    final location = _location(raw);
    if (id is! int || location == null) return null;
    final function = ChannelFunction.fromId(raw['functionId'] as int? ?? -1);
    final state = raw['state'];
    return ChannelGroup(
      id: id,
      caption: raw['caption'] as String? ?? '',
      location: location,
      function: function,
      userIconId: raw['userIconId'] as int?,
      altIcon: raw['altIcon'] as int? ?? 0,
      actions: function == ChannelFunction.unsupported
          ? const {}
          : _actions(raw['possibleActions']),
      members: [
        if (state is Map)
          for (final MapEntry(:key, :value) in state.entries)
            if (key is String && int.tryParse(key) != null && value is Map)
              GroupMember(
                channelId: int.parse(key),
                online: value['connected'] as bool? ?? false,
                state: _state(function, Map<String, dynamic>.from(value)),
              ),
      ],
    );
  }

  @override
  Future<void> rename(int channelId, String caption) =>
      _send('PUT', 'channels/$channelId', body: {'caption': caption});

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async {
    final source = schedule.source;
    if (source is! Map<String, dynamic>) {
      throw StateError('The schedule was not loaded from the cloud.');
    }
    final settings = source['programSettings'] as Map<String, dynamic>;
    final edited = <String, Object?>{
      ...source,
      'quarters': schedule.quarters,
      'programSettings': {
        for (final MapEntry(:key, :value) in settings.entries)
          key: {
            ...(value as Map<String, dynamic>),
            if (schedule.programs[int.parse(key)] case final p?) ...{
              'setpointTemperatureHeat': _setpoint(
                value['setpointTemperatureHeat'],
                p.heat,
              ),
              'setpointTemperatureCool': _setpoint(
                value['setpointTemperatureCool'],
                p.cool,
              ),
            },
          },
      },
    };
    await _send(
      'PUT',
      'channels/$channelId',
      body: {
        'config': {'weeklySchedule': edited},
        'configBefore': {'weeklySchedule': source},
      },
    );
  }

  /// The loaded value when the edit left it equal, so `21` is not sent as
  /// `21.0`.
  Object? _setpoint(Object? loaded, double? edited) =>
      loaded is num && loaded == edited ? loaded : edited;

  @override
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  }) async {
    final kind = function.historyKind;
    if (kind == null) {
      throw ArgumentError.value(function, 'function', 'has no history');
    }
    return _read(
      'channels/$channelId/measurement-logs'
      '?afterTimestamp=$afterTimestamp&order=ASC&limit=10000',
      (list) => [
        for (final row in (list as List))
          ?_sample(kind, row as Map<String, dynamic>),
      ],
    );
  }

  /// Null for a row without any value. A wrongly typed field throws; `_read`
  /// turns that into a [ServerError] without any body content.
  HistorySample? _sample(HistoryKind kind, Map<String, dynamic> row) {
    final at = row['date_timestamp'] as int;
    final temperature = switch (kind) {
      HistoryKind.temperature ||
      HistoryKind.climate => _temperature(row['temperature'] as num?),
      _ => null,
    };
    final humidity = switch (kind) {
      HistoryKind.humidity ||
      HistoryKind.climate => _humidity(row['humidity'] as num?),
      _ => null,
    };
    final total = switch (kind) {
      HistoryKind.energy => _energyTotal(row),
      HistoryKind.counter => (row['calculated_value'] as num?)?.toDouble(),
      _ => null,
    };
    if (temperature == null && humidity == null && total == null) return null;
    return HistorySample(
      at: at,
      temperature: temperature,
      humidity: humidity,
      total: total,
    );
  }

  /// Sum of the non-null forward active energy of the phases, in kWh.
  double? _energyTotal(Map<String, dynamic> row) {
    num? sum;
    for (final key in const ['phase1_fae', 'phase2_fae', 'phase3_fae']) {
      final v = row[key] as num?;
      if (v != null) sum = (sum ?? 0) + v;
    }
    return sum == null ? null : sum / 100000;
  }

  static const _iconIdsPerRequest = 50;
  static const _maxIconImages = 4;
  static const _maxIconBytes = 256 * 1024;
  static const _maxIconPixels = 1024;
  static const _pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async {
    final sorted = ids.toList()..sort();
    final icons = <int, UserIcon>{};
    for (var i = 0; i < sorted.length; i += _iconIdsPerRequest) {
      final batch = sorted.skip(i).take(_iconIdsPerRequest).join(',');
      icons.addAll(
        await _read('user-icons?ids=$batch&include=images', (list) {
          final found = <int, UserIcon>{};
          for (final raw in (list as List)) {
            final icon = _userIcon(raw);
            if (icon != null) found[icon.id] = icon;
          }
          return found;
        }),
      );
    }
    return icons;
  }

  /// Null for an icon that is invalid or oversized; it is dropped.
  UserIcon? _userIcon(Object? raw) {
    if (raw is! Map || raw['id'] is! int) return null;
    final images = raw['images'];
    if (images is! List || images.isEmpty || images.length > _maxIconImages) {
      return null;
    }
    final decoded = <Uint8List>[];
    for (final image in images) {
      final png = _pngImage(image);
      if (png == null) return null;
      decoded.add(png);
    }
    return UserIcon(id: raw['id'] as int, images: decoded);
  }

  Uint8List? _pngImage(Object? image) {
    // Checked before decoding so a huge string is never decoded.
    if (image is! String || image.length > _maxIconBytes * 4 ~/ 3 + 4) {
      return null;
    }
    final Uint8List bytes;
    try {
      bytes = base64Decode(image);
    } on FormatException {
      return null;
    }
    if (bytes.length > _maxIconBytes || bytes.length < 24) return null;
    for (var i = 0; i < _pngSignature.length; i++) {
      if (bytes[i] != _pngSignature[i]) return null;
    }
    final header = ByteData.sublistView(bytes);
    final width = header.getUint32(16);
    final height = header.getUint32(20);
    if (width > _maxIconPixels || height > _maxIconPixels) return null;
    return bytes;
  }

  static const _actionNames = {
    'TURN_ON': ActionKind.turnOn,
    'TURN_OFF': ActionKind.turnOff,
    'REVEAL': ActionKind.reveal,
    'SHUT': ActionKind.shut,
    'STOP': ActionKind.stop,
    'SHUT_PARTIALLY': ActionKind.shutPartially,
    'HVAC_SET_TEMPERATURE': ActionKind.setTemperature,
    'HVAC_SET_TEMPERATURES': ActionKind.setTemperatures,
    'SWITCH_TO_PROGRAM_MODE': ActionKind.switchToProgram,
    'SWITCH_TO_MANUAL_MODE': ActionKind.switchToManual,
    'SET_RGBW_PARAMETERS': ActionKind.setLight,
    'OPEN': ActionKind.open,
    'CLOSE': ActionKind.close,
    'OPEN_CLOSE': ActionKind.openClose,
  };

  /// Tolerant on purpose: a bad list means no controls, not a failed load.
  Set<ActionKind> _actions(Object? raw) => {
    if (raw is List)
      for (final item in raw)
        if (item is Map && item['name'] is String) ?_actionNames[item['name']],
  };

  Channel _channel(Map<String, dynamic> c) {
    final state = c['state'] as Map<String, dynamic>? ?? const {};
    final function = ChannelFunction.fromId(c['functionId'] as int? ?? -1);
    final location = c['location'] as Map<String, dynamic>? ?? const {};
    return Channel(
      id: c['id'] as int,
      caption: c['caption'] as String? ?? '',
      location: Location(
        id: location['id'] as int? ?? c['locationId'] as int? ?? 0,
        caption: location['caption'] as String? ?? '',
      ),
      function: function,
      state: _state(function, state),
      online: state['connected'] as bool? ?? false,
      actions: _actions(c['possibleActions']),
      temperatureRange: _range(c['config'] as Map<String, dynamic>?),
      schedule: _schedule(
        (c['config'] as Map<String, dynamic>?)?['weeklySchedule'],
      ),
      heatCoolOffset: _heatCoolOffset(c['config'] as Map<String, dynamic>?),
      userIconId: c['userIconId'] as int?,
    );
  }

  ({double min, double max})? _range(Map<String, dynamic>? config) {
    final constraints =
        config?['temperatureConstraints'] as Map<String, dynamic>?;
    if (constraints == null) return null;
    final name =
        config?['defaultTemperatureConstraintName'] as String? ?? 'room';
    final min = constraints['${name}Min'];
    final max = constraints['${name}Max'];
    if (min is! num || max is! num) return null;
    return (min: min.toDouble(), max: max.toDouble());
  }

  double? _heatCoolOffset(Map<String, dynamic>? config) {
    final constraints = config?['temperatureConstraints'];
    final offset = constraints is Map ? constraints['heatCoolOffsetMin'] : null;
    return offset is num ? offset.toDouble() : null;
  }

  /// Tolerant on purpose: a bad schedule means none is shown, not a failed
  /// load.
  WeeklySchedule? _schedule(Object? raw) {
    if (raw is! Map) return null;
    final quarters = raw['quarters'];
    final settings = raw['programSettings'];
    if (quarters is! List || quarters.length != 672 || settings is! Map) {
      return null;
    }
    final programs = <int, Program>{};
    for (final MapEntry(:key, :value) in settings.entries) {
      final id = key is String ? int.tryParse(key) : null;
      final mode = value is Map && value['mode'] is String
          ? _modes[value['mode']]
          : null;
      if (id == null || mode == null) return null;
      double? setpoint(String name) {
        final v = (value as Map)[name];
        return v is num ? v.toDouble() : null;
      }

      programs[id] = Program(
        mode: mode,
        heat: setpoint('setpointTemperatureHeat'),
        cool: setpoint('setpointTemperatureCool'),
      );
    }
    final ints = <int>[];
    for (final q in quarters) {
      if (q is! int || (q != 0 && !programs.containsKey(q))) return null;
      ints.add(q);
    }
    return WeeklySchedule(
      quarters: ints,
      programs: programs,
      source: Map<String, dynamic>.from(raw),
    );
  }

  ChannelState _state(ChannelFunction function, Map<String, dynamic> s) {
    final battery = _battery(s['extendedState']);
    final signal = signalOf(s['extendedState']);
    return switch (function.kind) {
      StateKind.switchKind => SwitchState(
        on: s['on'] as bool?,
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.light => _light(function, s, battery, signal),
      StateKind.shutter => _shutter(function, s, battery, signal),
      StateKind.thermostat => _thermostat(function, s, battery, signal),
      StateKind.climate => ClimateState(
        temperature: _temperature(s['temperatureMain'] ?? s['temperature']),
        humidity: _humidity(s['humidityMain'] ?? s['humidity']),
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.scalar => ScalarState(
        value:
            (s[switch (function) {
                      ChannelFunction.depthSensor => 'depth',
                      ChannelFunction.distanceSensor => 'distance',
                      _ => 'value',
                    }]
                    as num?)
                ?.toDouble(),
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.binary => BinaryState(
        hi: s['hi'] as bool?,
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.valve => ValveState(
        closed: s['closed'] as bool?,
        manuallyClosed: s['manuallyClosed'] as bool?,
        flooding: s['flooding'] as bool?,
        motorProblem: s['motorProblem'] as bool?,
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.tank => TankState(
        fillLevel: (s['fillLevel'] as num?)?.toInt(),
        warning: s['warningLevel'] as bool?,
        alarm: s['alarmLevel'] as bool?,
        invalidSensor: s['invalidSensorState'] as bool?,
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.electricityMeter => ElectricityMeterState(
        phases: _phases(s['phases'], kilowatts: _inKilowatts(s['support'])),
        totalCost: (s['totalCost'] as num?)?.toDouble(),
        pricePerUnit: (s['pricePerUnit'] as num?)?.toDouble(),
        currency: _currency(s['currency']),
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.impulseCounter => ImpulseCounterState(
        calculatedValue: (s['calculatedValue'] as num?)?.toDouble(),
        unit: s['unit'] as String?,
        counter: (s['counter'] as num?)?.toInt(),
        totalCost: (s['totalCost'] as num?)?.toDouble(),
        pricePerUnit: (s['pricePerUnit'] as num?)?.toDouble(),
        currency: _currency(s['currency']),
        batteryLevel: battery,
        signalStrength: signal,
      ),
      StateKind.unsupported => UnsupportedState(
        batteryLevel: battery,
        signalStrength: signal,
      ),
    };
  }

  /// The devices' "no reading" values come through as −273 °C or lower.
  double? _temperature(Object? v) {
    final t = (v as num?)?.toDouble();
    return t == null || t <= -273 ? null : t;
  }

  double? _humidity(Object? v) {
    final h = (v as num?)?.toDouble();
    return h == null || h < 0 ? null : h;
  }

  LightState _light(
    ChannelFunction function,
    Map<String, dynamic> s,
    int? battery,
    int? signal,
  ) {
    int? level(String key, int max) {
      final v = (s[key] as num?)?.toInt();
      return v != null && v >= 0 && v <= max ? v : null;
    }

    return LightState(
      on: s['on'] as bool?,
      brightness: function.hasDimmer ? level('brightness', 100) : null,
      whiteTemperature: function.hasCct
          ? level('white_temperature', 100)
          : null,
      hue: function.hasRgb ? level('hue', 359) : null,
      colorBrightness: function.hasRgb ? level('color_brightness', 100) : null,
      batteryLevel: battery,
      signalStrength: signal,
    );
  }

  static const _modes = {
    'OFF': ThermostatMode.off,
    'HEAT': ThermostatMode.heat,
    'COOL': ThermostatMode.cool,
    'HEAT_COOL': ThermostatMode.heatCool,
    'NOT_SET': ThermostatMode.notSet,
  };

  ThermostatState _thermostat(
    ChannelFunction function,
    Map<String, dynamic> s,
    int? battery,
    int? signal,
  ) {
    final manual = s['manual'] as bool?;
    return ThermostatState(
      temperature: _temperature(s['temperatureMain'] ?? s['temperature']),
      targetTemperature: (s['temperatureHeat'] as num?)?.toDouble(),
      mode: _modes[s['mode'] as String?],
      scheduleRunning: manual == null ? null : !manual,
      temporaryChange: s['weeklyScheduleTemporalOverride'] as bool? ?? false,
      heating: s['heating'] as bool?,
      cooling: s['cooling'] as bool?,
      targetCool: function == ChannelFunction.thermostatHeatCool
          ? (s['temperatureCool'] as num?)?.toDouble()
          : null,
      batteryLevel: battery,
      signalStrength: signal,
    );
  }

  ShutterState _shutter(
    ChannelFunction function,
    Map<String, dynamic> s,
    int? battery,
    int? signal,
  ) {
    final notCalibrated = s['notCalibrated'] as bool? ?? false;
    final shut = (s['shut'] as num?)?.toInt();
    final tilt = function.hasTilt ? (s['tiltPercent'] as num?)?.toInt() : null;
    return ShutterState(
      shutPercent: notCalibrated ? null : percentOf(shut),
      tiltPercent: percentOf(tilt),
      notCalibrated: notCalibrated,
      batteryLevel: battery,
      signalStrength: signal,
    );
  }

  /// Free-form device data: anything but an int 0-100 is null, never an error.
  int? _battery(Object? extendedState) =>
      extendedState is Map ? percentOf(extendedState['batteryLevel']) : null;

  static const _powerActiveKw = 0x100000;

  bool _inKilowatts(Object? support) =>
      ((support as int?) ?? 0) & _powerActiveKw != 0;

  /// Keeps the phases with at least one non-zero value.
  List<ElectricityMeterPhase> _phases(Object? list, {required bool kilowatts}) {
    if (list == null) return const [];
    final phases = <ElectricityMeterPhase>[];
    for (final p in (list as List).cast<Map<String, dynamic>>()) {
      final power = (p['powerActive'] as num?)?.toDouble();
      final phase = ElectricityMeterPhase(
        number: p['number'] as int,
        voltage: (p['voltage'] as num?)?.toDouble(),
        current: (p['current'] as num?)?.toDouble(),
        powerActive: kilowatts && power != null ? power * 1000 : power,
        totalForwardActiveEnergy: (p['totalForwardActiveEnergy'] as num?)
            ?.toDouble(),
      );
      final values = [
        phase.voltage,
        phase.current,
        phase.powerActive,
        phase.totalForwardActiveEnergy,
      ];
      if (values.any((v) => v != null && v != 0)) phases.add(phase);
    }
    return phases;
  }

  /// An empty currency means no price is set.
  String? _currency(Object? v) {
    final currency = v as String?;
    return currency == null || currency.isEmpty ? null : currency;
  }

  /// GETs [path] and parses the JSON body; an unparseable or wrongly shaped
  /// answer becomes [ServerError].
  Future<T> _read<T>(
    String path,
    T Function(Object? json) parse, {
    CloudAccount? account,
    String? notFoundMessage,
  }) async {
    final bytes = await _send(
      'GET',
      path,
      account: account,
      notFoundMessage: notFoundMessage,
    );
    try {
      return parse(jsonDecode(utf8.decode(bytes)));
    } on Object {
      // Any decode or parse failure, e.g. UnsupportedError from Infinity.
      throw const ServerError('Unexpected answer from the cloud.');
    }
  }

  Future<List<int>> _send(
    String method,
    String path, {
    CloudAccount? account,
    Map<String, Object?>? body,
    bool isAction = false,
    String? conflictMessage,
    String? actionMessage,
    String? notFoundMessage,
    String? putMessage,
  }) async {
    final acct = account ?? _account;
    final base = acct.baseUrl.toString().replaceFirst(RegExp(r'/+$'), '');
    final request = http.Request(method, Uri.parse('$base/api/3/$path'))
      ..headers['Authorization'] = 'Bearer ${acct.token}'
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await sendMapped(_http, request, timeout);
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw Unauthorized('The cloud refused the token (HTTP $status).');
    }
    if (status == 404 && notFoundMessage != null) {
      throw ActionRejected(notFoundMessage);
    }
    if (putMessage != null && status >= 400 && status < 500) {
      throw ActionRejected(putMessage);
    }
    if (method == 'PUT') {
      if (status == 409) throw const Conflict('Changed elsewhere.');
      if (status >= 400 && status < 500) {
        throw const ActionRejected('The cloud rejected the change.');
      }
    }
    if (status >= 500) throw ServerError('The cloud failed (HTTP $status).');
    if (status >= 400) {
      if (isAction && status == 409 && conflictMessage != null) {
        throw ActionRejected(conflictMessage);
      }
      if (isAction) {
        throw ActionRejected(actionMessage ?? 'The cloud rejected the action.');
      }
      throw ServerError('Unexpected answer from the cloud (HTTP $status).');
    }
    return response.bodyBytes;
  }
}

class _Scenes implements SceneRepository {
  const _Scenes(this._client);

  final SuplaCloudRestClient _client;

  @override
  Future<List<Scene>> listScenes() => _client._listScenes();

  @override
  Future<void> execute(int sceneId) => _client._sceneAction(sceneId, 'EXECUTE');

  @override
  Future<void> interrupt(int sceneId) =>
      _client._sceneAction(sceneId, 'INTERRUPT');
}

class _Groups implements ChannelGroupRepository {
  const _Groups(this._client);

  final SuplaCloudRestClient _client;

  @override
  Future<List<ChannelGroup>> listGroups() => _client._listGroups();

  @override
  Future<void> execute(int groupId, ChannelAction action) =>
      _client._groupAction(groupId, action);
}

class _CloudSchedules implements CloudScheduleRepository {
  const _CloudSchedules(this._client);

  final SuplaCloudRestClient _client;

  @override
  Future<List<CloudSchedule>> listSchedules() => _client._listSchedules();

  @override
  Future<CloudSchedule> schedule(int id) => _client._oneSchedule(id);

  @override
  Future<void> enable(int id) => _client._enableSchedule(id);

  @override
  Future<void> disable(int id) => _client._disableSchedule(id);
}

class _Management implements ManagementRepository {
  const _Management(this._client);

  final SuplaCloudRestClient _client;

  @override
  Future<List<Device>> listDevices() => _client._readList(
    'iodevices?include=channels,location,connected,state',
    deviceFrom,
  );

  @override
  Future<List<ManagedLocation>> listLocations() => _client._listLocations();

  @override
  Future<List<ClientApp>> listClientApps() => _client._readList(
    'client-apps?include=accessId,connected',
    clientAppFrom,
  );

  @override
  Future<List<AccessId>> listAccessIds() => _client._readList(
    'accessids?include=locations,clientApps,activeNow',
    accessIdFrom,
  );

  @override
  Future<List<CloudNotification>> listNotifications() =>
      _client._readList('notifications?include=accessIds', notificationFrom);

  @override
  Future<AccountDetails> accountDetails() =>
      _client._read('users/current', accountFrom);
}
