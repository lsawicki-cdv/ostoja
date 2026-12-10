// SRPC server of the fake cloud. Layouts follow supla-common/proto.h and are
// written here on their own: nothing is shared with the app's codec.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'state.dart';

const _tag = [0x53, 0x55, 0x50, 0x4c, 0x41]; // "SUPLA"
const _headerSize = 18; // tag 5, version 1, rr_id 4, call_id 4, data_size 4
const _maxDataSize = 10240;
const _protoVersion = 28;

const _callPing = 40;
const _callPingResult = 50;
const _callRegisterD = 87;
const _callRegisterResultD = 96;
const _callValueUpdateB = 171;
const _callLocationPack = 140;
const _callGetNext = 180;
const _callChannelPackE = 363;
const _callValuePackB = 401;

const _resultTrue = 3;
const _resultBadCredentials = 5;
const _resultRegistrationDisabled = 17;

const _registerDSize = 639;
const _packMax = 20;
const _captionMax = 400;

/// Real values of the two timers; tests inject shorter ones.
const srpcRealActivityTimeout = Duration(seconds: 120);
const srpcRealUnregisteredTimeout = Duration(seconds: 10);
const srpcRealRefusalHold = Duration(seconds: 2);

class _Client {
  _Client(this.authKey, this.name);
  final List<int> authKey;
  final String name;
}

/// Listens on a TLS socket and speaks the part of SRPC the app uses.
class SrpcServer {
  SrpcServer._(
    this._socket,
    this._state,
    this._email,
    this._password,
    this._activityTimeout,
    this._unregisteredTimeout,
    this._refusalHold,
  ) {
    _socket.listen(_accept, onError: (Object _) {});
  }

  final SecureServerSocket _socket;
  final CloudState _state;
  final String? _email;
  final String? _password;
  final Duration _activityTimeout;
  final Duration _unregisteredTimeout;
  final Duration _refusalHold;
  final _connections = <_Connection>{};

  // Registered clients by GUID, as hex.
  final _clients = <String, _Client>{};

  /// Whether a new GUID may register without the password.
  bool registrationOpen = false;

  /// The result code of the next register, once; null for the normal answer.
  int? refuseNext;

  /// Pings received from registered clients since the start or [reset].
  int pingsReceived = 0;

  /// Names of the registered clients.
  List<String> get clientNames => [for (final c in _clients.values) c.name];

  /// Closes every connection.
  void drop() {
    for (final c in _connections.toList()) {
      c.destroy();
    }
  }

  /// Back to the start: no clients, registration closed, no pending refusal.
  void reset() {
    _clients.clear();
    registrationOpen = false;
    refuseNext = null;
    pingsReceived = 0;
  }

  /// Sends a frame with [callId] and an empty body to every registered client.
  void sendRaw(int callId) {
    for (final conn in _connections) {
      conn.push(callId, Uint8List(0));
    }
  }

  /// Sends the current value of channel [id] to every registered client.
  void pushValue(int id) {
    final c = _channels().firstWhere((c) => c['id'] == id);
    final item = _valueItem(c, true);
    for (final conn in _connections) {
      conn.push(_callValueUpdateB, item);
    }
  }

  static Future<SrpcServer> start({
    required CloudState state,
    required SecurityContext context,
    String? email,
    String? password,
    Duration activityTimeout = srpcRealActivityTimeout,
    Duration unregisteredTimeout = srpcRealUnregisteredTimeout,
    Duration refusalHold = srpcRealRefusalHold,
  }) async => SrpcServer._(
    await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, context),
    state,
    email,
    password,
    activityTimeout,
    unregisteredTimeout,
    refusalHold,
  );

  int get port => _socket.port;

  Future<void> close() async {
    await _socket.close();
    for (final c in _connections.toList()) {
      c.destroy();
    }
  }

  void _accept(SecureSocket socket) {
    final c = _Connection(this, socket);
    _connections.add(c);
    socket.done.whenComplete(() => _connections.remove(c)).ignore();
  }

  _RegisterOutcome _register(Uint8List d) {
    String text(int at, int max) {
      final end = d.indexOf(0, at);
      final stop = end < 0 || end > at + max ? at + max : end;
      return utf8.decode(d.sublist(at, stop), allowMalformed: true);
    }

    final refusal = refuseNext;
    if (refusal != null) {
      refuseNext = null;
      return _RegisterOutcome(refusal);
    }
    final email = text(0, 256);
    final password = text(256, 64);
    final authKey = d.sublist(320, 336);
    final guid = d
        .sublist(336, 352)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final name = text(352, 201);

    if (_email == null || email != _email) {
      return const _RegisterOutcome(_resultBadCredentials);
    }
    final known = _clients[guid];
    if (known != null) {
      final same =
          known.authKey.length == authKey.length &&
          Iterable<int>.generate(authKey.length)
              .every((i) => known.authKey[i] == authKey[i]);
      return _RegisterOutcome(same ? _resultTrue : _resultBadCredentials);
    }
    if (password.isEmpty) {
      return _RegisterOutcome(
        registrationOpen ? _resultTrue : _resultRegistrationDisabled,
        newClient: registrationOpen
            ? () => _clients[guid] = _Client(authKey, name)
            : null,
      );
    }
    if (password != _password) {
      return const _RegisterOutcome(_resultBadCredentials);
    }
    return _RegisterOutcome(
      _resultTrue,
      newClient: () => _clients[guid] = _Client(authKey, name),
    );
  }

  // --- packs, built from the state the REST routes serve ---

  List<Map<String, dynamic>> _channels() => _state.channelsWithState();

  List<Map<String, dynamic>> _locations() {
    final byId = <int, String>{};
    for (final c in _channels()) {
      final l = c['location'];
      if (l is Map) byId[l['id'] as int] = (l['caption'] as String?) ?? '';
    }
    return [
      for (final id in byId.keys.toList()..sort())
        {'id': id, 'caption': byId[id]},
    ];
  }

  /// Packs in the order the server sends them: locations, channels, values.
  List<(int, Uint8List)> buildPacks() => [
    ..._pack(_callLocationPack, _locations(), _locationItem),
    ..._pack(_callChannelPackE, _channels(), _channelItem),
    ..._pack(_callValuePackB, _channels(), _valueItem),
  ];

  List<(int, Uint8List)> _pack<T>(
    int call,
    List<T> items,
    Uint8List Function(T item, bool eol) encode,
  ) {
    final packs = <(int, Uint8List)>[];
    for (var at = 0; at < items.length; at += _packMax) {
      final end = min(at + _packMax, items.length);
      final b = BytesBuilder();
      b.add(_i32(end - at));
      b.add(_i32(items.length - end));
      for (var i = at; i < end; i++) {
        b.add(encode(items[i], i == items.length - 1));
      }
      packs.add((call, b.toBytes()));
    }
    return packs;
  }

  static Uint8List _locationItem(Map<String, dynamic> l, bool eol) {
    final caption = _caption(l['caption'] as String);
    return (BytesBuilder()
          ..addByte(eol ? 1 : 0)
          ..add(_i32(l['id'] as int))
          ..add(_u32(caption.length))
          ..add(caption))
        .toBytes();
  }

  static Uint8List _channelItem(Map<String, dynamic> c, bool eol) {
    final caption = _caption((c['caption'] as String?) ?? '');
    final b = BytesBuilder()
      ..addByte(eol ? 1 : 0)
      ..add(_i32(c['id'] as int))
      ..add(_i32(c['iodeviceId'] as int))
      ..add(_i32((c['locationId'] as int?) ?? 0))
      ..add(_i32(_type(c)))
      ..add(_i32(c['functionId'] as int))
      ..add(_i32(0)) // AltIcon
      ..add(_i32(0)) // UserIcon
      ..add(_i16(0)) // ManufacturerID
      ..add(_i16(0)) // ProductID
      ..add(_u32(0)) // DefaultConfigCRC32
      ..add(Uint8List(8)) // Flags
      ..addByte(_protoVersion)
      ..addByte(_online(c))
      ..add(_value(c))
      ..add(_u32(caption.length))
      ..add(caption);
    return b.toBytes();
  }

  static Uint8List _valueItem(Map<String, dynamic> c, bool eol) =>
      (BytesBuilder()
            ..addByte(eol ? 1 : 0)
            ..add(_i32(c['id'] as int))
            ..addByte(_online(c))
            ..add(_value(c)))
          .toBytes();

  // Caption bytes with the terminating null.
  static Uint8List _caption(String text) {
    var bytes = utf8.encode(text);
    if (bytes.length > _captionMax) bytes = bytes.sublist(0, _captionMax);
    return Uint8List.fromList([...bytes, 0]);
  }

  // The REST fixture gives the generic type to sensors; SRPC names it.
  static int _type(Map<String, dynamic> c) {
    switch (c['functionId'] as int) {
      case 40:
        return 3034;
      case 42:
        return 3036;
      case 45:
        return 3038;
    }
    final t = c['type'];
    return (t is Map ? t['id'] : t) as int;
  }

  static int _online(Map<String, dynamic> c) =>
      (c['state'] as Map?)?['connected'] == true ? 1 : 0;

  /// TSuplaChannelValue_B: value 8, sub_value 8, sub_value_type 1.
  static Uint8List _value(Map<String, dynamic> c) {
    final out = Uint8List(17);
    final bd = ByteData.sublistView(out);
    final s = (c['state'] as Map?)?.cast<String, dynamic>() ?? const {};
    num? number(String key) => s[key] as num?;
    switch (c['functionId'] as int) {
      case 40:
        bd.setFloat64(
          0,
          (number('temperature') ?? -273).toDouble(),
          Endian.little,
        );
      case 42 || 45:
        bd.setInt32(
          0,
          (((number('temperature') ?? -273) * 1000)).round(),
          Endian.little,
        );
        bd.setInt32(
          4,
          (((number('humidity') ?? -1) * 1000)).round(),
          Endian.little,
        );
      case 60 || 130 || 140 || 300 || 960 || 970:
        out[0] = s['on'] == true ? 1 : 0;
      case 110 || 115 || 900 || 910 || 920 || 930 || 940 || 950:
        out[0] = (number('shut') ?? 0).round();
      case 180 || 185 || 190 || 200 || 205:
        out[0] = (number('brightness') ?? 0).round();
        out[1] = (number('color_brightness') ?? 0).round();
        out[5] = s['on'] == true ? 1 : 0;
    }
    return out;
  }

  static Uint8List _i32(int v) =>
      (ByteData(4)..setInt32(0, v, Endian.little)).buffer.asUint8List();
  static Uint8List _u32(int v) =>
      (ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List();
  static Uint8List _i16(int v) =>
      (ByteData(2)..setInt16(0, v, Endian.little)).buffer.asUint8List();
}

class _RegisterOutcome {
  const _RegisterOutcome(this.code, {this.newClient});
  final int code;
  final void Function()? newClient;
}

class _Connection {
  _Connection(this._server, this._socket) {
    _unregistered = Timer(_server._unregisteredTimeout, destroy);
    _socket.listen(_onData, onDone: destroy, onError: (Object _) => destroy());
  }

  final SrpcServer _server;
  final SecureSocket _socket;
  final _buffer = BytesBuilder();
  Timer? _unregistered;
  Timer? _activity;
  bool _registered = false;
  bool _closed = false;
  int _version = _protoVersion;
  List<(int, Uint8List)> _queue = [];
  Future<void> _chain = Future.value();

  void destroy() {
    if (_closed) return;
    _closed = true;
    _unregistered?.cancel();
    _activity?.cancel();
    _socket.destroy();
  }

  void _onData(List<int> chunk) {
    _buffer.add(chunk);
    var bytes = _buffer.takeBytes();
    while (bytes.length >= _headerSize) {
      final bd = ByteData.sublistView(bytes);
      final size = bd.getUint32(14, Endian.little);
      if (!_hasTag(bytes, 0) || size > _maxDataSize) return destroy();
      final total = _headerSize + size + 5;
      if (bytes.length < total) break;
      if (!_hasTag(bytes, total - 5)) return destroy();
      final call = bd.getUint32(10, Endian.little);
      final data = Uint8List.fromList(bytes.sublist(_headerSize, total - 5));
      _version = min(bytes[5], _protoVersion);
      final rr = bd.getUint32(6, Endian.little);
      _chain = _chain.then((_) => _handle(call, rr, data));
      bytes = bytes.sublist(total);
    }
    _buffer.add(bytes);
    if (_registered) _armActivity();
  }

  static bool _hasTag(Uint8List b, int at) {
    for (var i = 0; i < 5; i++) {
      if (b[at + i] != _tag[i]) return false;
    }
    return true;
  }

  void _armActivity() {
    _activity?.cancel();
    _activity = Timer(_server._activityTimeout, destroy);
  }

  Future<void> _handle(int call, int rr, Uint8List data) async {
    if (_closed) return;
    switch (call) {
      case _callRegisterD:
        if (data.length != _registerDSize || _registered) return;
        await _registerClient(rr, data);
      case _callPing when _registered:
        _server.pingsReceived++;
        final now = DateTime.now().microsecondsSinceEpoch;
        final bd = ByteData(16)
          ..setInt64(0, now ~/ 1000000, Endian.little)
          ..setInt64(8, now % 1000000, Endian.little);
        _send(_callPingResult, rr, bd.buffer.asUint8List());
      case _callGetNext when _registered:
        if (_queue.isNotEmpty) {
          final (c, d) = _queue.removeAt(0);
          _send(c, 0, d);
        }
    }
  }

  Future<void> _registerClient(int rr, Uint8List data) async {
    final outcome = _server._register(data);
    final ok = outcome.code == _resultTrue;
    if (!ok) await Future<void>.delayed(_server._refusalHold);
    if (_closed) return;
    final packs = ok ? _server.buildPacks() : <(int, Uint8List)>[];
    int count(int call) => packs
        .where((p) => p.$1 == call)
        .fold(
          0,
          (n, p) => n + ByteData.sublistView(p.$2).getInt32(0, Endian.little),
        );
    final timeout = _server._activityTimeout.inSeconds.clamp(1, 255);
    final r = ByteData(27)
      ..setInt32(0, outcome.code, Endian.little)
      ..setInt32(4, ok ? 1 : 0, Endian.little) // ClientID
      ..setInt16(8, count(_callLocationPack), Endian.little)
      ..setInt16(10, count(_callChannelPackE), Endian.little)
      ..setUint8(20, ok ? timeout : 0)
      ..setUint8(21, _protoVersion)
      ..setUint8(22, 1)
      ..setUint32(
        23,
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        Endian.little,
      );
    if (ok) {
      outcome.newClient?.call();
      _registered = true;
      _unregistered?.cancel();
      _armActivity();
      _queue = packs;
    }
    _send(_callRegisterResultD, rr, r.buffer.asUint8List());
    if (ok && _queue.isNotEmpty) {
      final (c, d) = _queue.removeAt(0);
      _send(c, 0, d);
    }
  }

  void push(int call, Uint8List data) {
    if (_registered) _send(call, 0, data);
  }

  void _send(int call, int rr, Uint8List data) {
    if (_closed) return;
    final head = ByteData(13)
      ..setUint8(0, _version)
      ..setUint32(1, rr, Endian.little)
      ..setUint32(5, call, Endian.little)
      ..setUint32(9, data.length, Endian.little);
    _socket.add([..._tag, ...head.buffer.asUint8List(), ...data, ..._tag]);
  }
}
