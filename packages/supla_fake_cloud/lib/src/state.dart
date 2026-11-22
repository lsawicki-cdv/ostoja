import 'dart:convert';
import 'dart:io';

/// Thrown for a request the cloud would reject with [status].
class Rejected implements Exception {
  Rejected(this.status);
  final int status;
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

  /// Actions accepted since the last reset, oldest first.
  final List<Map<String, Object?>> actions = [];

  Object? _load(String name) =>
      jsonDecode(File('$_dir/$name').readAsStringSync());

  void reset() {
    actions.clear();
    channels = (_load('channels.json') as List).cast<Map<String, dynamic>>();
    final all = _load('states.json') as Map<String, dynamic>;
    final list = (all['states'] as List).cast<Map<String, dynamic>>();
    states = {for (final s in list) s['id'] as int: s};
    devices = (all['devices'] as List).cast<Map<String, dynamic>>();
    tokenInfo = _load('token_info.json') as Map<String, dynamic>;
    userIcons = (_load('user_icons.json') as List).cast<Map<String, dynamic>>();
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
    final action = body['action'];
    final allowed = (channel['possibleActions'] as List).map((a) => a['name']);
    if (!allowed.contains(action)) throw Rejected(400);
    final state = states[id]?['state'] as Map<String, dynamic>?;
    switch (action) {
      case 'TURN_ON' || 'TURN_OFF':
        state?['on'] = action == 'TURN_ON';
      case 'REVEAL':
        state?['shut'] = 0;
      case 'SHUT':
        state?['shut'] = 100;
      case 'HVAC_SET_TEMPERATURE':
        final t = body['temperature'];
        final c = (channel['config']?['temperatureConstraints']) as Map?;
        if (body.length != 2 || t is! num) throw Rejected(400);
        if (c != null && (t < c['roomMin'] || t > c['roomMax'])) {
          throw Rejected(400);
        }
        state?['temperatureHeat'] = t;
    }
    actions.add({'channelId': id, 'action': action});
  }
}
