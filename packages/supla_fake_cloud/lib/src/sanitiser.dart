/// Turns recorded Supla Cloud replies into fixtures that hold no personal data.
///
/// Allow-list based: only known structural fields are copied; every other
/// field, and every string outside a fixed pattern, is dropped.
library;

const _scope = 'channels_r channels_ea locations_r';

// State fields the app and the fake cloud read.
const _stateKeys = {
  'connected',
  'connectedCode',
  'mode',
  'manual',
  'heating',
  'cooling',
  'temperatureHeat',
  'temperatureCool',
  'temperatureMain',
  'humidityMain',
  'on',
  'temperature',
  'humidity',
  'shut',
  'flooded',
  'closed',
};

final _enumValue = RegExp(r'^[A-Z_]{1,40}$');
final _constraintKey = RegExp(r'^[a-zA-Z]{1,24}(Min|Max)$');
final _constraintName = RegExp(r'^[a-z]{1,16}$');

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

  /// Appends one POWERSWITCH and one LIGHTSWITCH, which the account lacks.
  void addHandmade(
    List<Map<String, Object?>> channels,
    Map<String, Object?> states,
  ) {
    final location = _fresh('location');
    for (final (functionId, name) in [
      (130, 'POWERSWITCH'),
      (140, 'LIGHTSWITCH'),
    ]) {
      final id = _fresh('channel');
      final device = _fresh('iodevice');
      Map<String, Object?> state() => {
        'connected': true,
        'connectedCode': 'CONNECTED',
        'on': false,
      };
      channels.add({
        '_handmade': true,
        'id': id,
        'caption': 'Channel $id',
        'iodeviceId': device,
        'locationId': location,
        'location': {'id': location, 'caption': 'Location $location'},
        'functionId': functionId,
        'function': {'id': functionId, 'name': name},
        'type': {'id': 2900, 'name': 'RELAY'},
        'possibleActions': [
          {'id': 60, 'name': 'TURN_ON'},
          {'id': 70, 'name': 'TURN_OFF'},
        ],
        'state': state(),
      });
      (states['states']! as List).add({
        '_handmade': true,
        'id': id,
        'iodeviceId': device,
        'state': state(),
        'checksum': 'checksum-$id',
      });
      (states['devices']! as List).add({
        '_handmade': true,
        'id': device,
        'connected': true,
        'checksum': 'checksum-$device',
      });
    }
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
      if (v == null || v is bool || v is num) {
        out[key] = v;
      } else if (v is String && _enumValue.hasMatch(v)) {
        out[key] = v;
      }
    }
    return out;
  }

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
