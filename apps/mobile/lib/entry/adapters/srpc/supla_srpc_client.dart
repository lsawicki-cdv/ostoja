import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/live_coverage.dart';
import '../../../domain/entities/live_event.dart';
import '../../../domain/entities/live_identity.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/repositories/live_channel_source.dart';
import '../../../domain/repositories/live_registration.dart';
import '../../config/app_version.dart';
import 'srpc_frame.dart';
import 'srpc_proto.dart';
import 'srpc_values.dart';

/// SRPC client for Supla's live-data connection (design 5.3).
class SuplaSrpcClient implements LiveRegistration, LiveChannelSource {
  /// [context] is null when Supla's CA did not load: SRPC is then off.
  SuplaSrpcClient({
    required this.context,
    this.port = 2016,
    this.deadline = const Duration(seconds: 20),
    this.minActivityTimeout = const Duration(seconds: 10),
  });

  final SecurityContext? context;
  final int port;

  /// Covers connect, handshake and the register result.
  final Duration deadline;

  /// Floor for the server's activity timeout, so it cannot force fast pings.
  final Duration minActivityTimeout;

  /// A context that trusts only [caPem]; null when the bytes do not load.
  static SecurityContext? suplaContext(
    Uint8List caPem, {
    SecurityContext Function({bool withTrustedRoots}) contextFactory =
        SecurityContext.new,
  }) {
    try {
      return contextFactory(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(caPem);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> register(
    LiveIdentity identity,
    String password,
    String clientName,
  ) async {
    final context = this.context;
    if (context == null) throw const LiveProtocolError();
    // A password that does not fit is never sent truncated.
    if (utf8.encode(password).length > srpcPasswordSize - 1) {
      throw ArgumentError.value(
        password.length,
        'password',
        'too long for the live-data protocol',
      );
    }
    Socket? socket;
    var badCertificate = false;
    var timedOut = false;
    try {
      await (() async {
        final connected = await SecureSocket.connect(
          identity.host,
          port,
          context: context,
          onBadCertificate: (_) {
            badCertificate = true;
            return false;
          },
        );
        socket = connected;
        connected.done.ignore();
        // The deadline passed while connecting: close, send nothing.
        if (timedOut) {
          connected.destroy();
          throw const NotReachable('The live-data connection failed.');
        }
        final result = _firstFrame(connected, srpcCallRegisterResultD)
          // Observed below, unless the send fails first.
          ..ignore();
        await _sendRegister(connected, identity, password, clientName);
        final data = await result;
        if (data.length < srpcRegisterResultDSize) {
          throw const LiveProtocolError();
        }
        final code = ByteData.sublistView(Uint8List.fromList(data))
            .getInt32(srpcRegisterResultCode, Endian.little);
        if (code != srpcResultCodeTrue) throw LiveRefused(code);
      })().timeout(
        deadline,
        onTimeout: () {
          timedOut = true;
          socket?.destroy();
          throw TimeoutException(null);
        },
      );
    } on Object catch (e) {
      throw _failure(e, badCertificate);
    } finally {
      socket?.destroy();
    }
  }

  @override
  Stream<LiveEvent> watch(
    LiveIdentity identity,
    String clientName,
    Map<int, ChannelFunction> functions,
  ) {
    final context = this.context;
    if (context == null) {
      return Stream.value(const LiveStopped(LiveProtocolError(), retry: false));
    }
    final session = _LiveSession(
      client: this,
      context: context,
      identity: identity,
      clientName: clientName,
      functions: functions,
    );
    final controller = StreamController<LiveEvent>(
      onListen: session.start,
      onCancel: session.close,
    );
    session.controller = controller;
    return controller.stream;
  }

  /// The error a connect or register failure becomes. A handshake failure
  /// after a rejected certificate is a verification failure.
  static Object _failure(Object e, bool badCertificate) => switch (e) {
    LiveProtocolError() || LiveRefused() => e,
    HandshakeException() when badCertificate => const LiveProtocolError(),
    _ => const NotReachable('The live-data connection failed.'),
  };

  /// Waits for the first frame with [callId]; ends with an error if the
  /// socket closes first or a frame is bad.
  Future<List<int>> _firstFrame(Socket socket, int callId) {
    final decoder = SrpcFrameDecoder();
    final done = Completer<List<int>>();
    socket.listen(
      (chunk) {
        if (done.isCompleted) return;
        try {
          for (final f in decoder.add(chunk)) {
            if (f.callId == callId) {
              done.complete(f.data);
              return;
            }
          }
        } on LiveProtocolError catch (e) {
          done.completeError(e);
        }
      },
      onError: (Object e) {
        if (!done.isCompleted) done.completeError(e);
      },
      onDone: () {
        if (!done.isCompleted) {
          done.completeError(const NotReachable('The connection closed.'));
        }
      },
      cancelOnError: true,
    );
    return done.future;
  }

  Future<void> _sendRegister(
    Socket socket,
    LiveIdentity identity,
    String password,
    String clientName,
  ) async {
    final data = Uint8List(srpcRegisterClientDSize);
    // Copies at most size - 1 bytes, never cutting a UTF-8 character.
    void put(int offset, int size, List<int> bytes) {
      var n = bytes.length < size - 1 ? bytes.length : size - 1;
      while (n > 0 && n < bytes.length && (bytes[n] & 0xC0) == 0x80) {
        n--;
      }
      data.setRange(offset, offset + n, bytes);
    }

    final passwordBytes = utf8.encode(password);
    put(srpcRegisterClientDEmail, srpcEmailSize, utf8.encode(identity.email));
    put(srpcRegisterClientDPassword, srpcPasswordSize, passwordBytes);
    data
      ..setAll(srpcRegisterClientDAuthKey, identity.authKey)
      ..setAll(srpcRegisterClientDGuid, identity.guid);
    put(srpcRegisterClientDName, srpcClientNameSize, utf8.encode(clientName));
    put(
      srpcRegisterClientDSoftVer,
      srpcSoftVerSize,
      utf8.encode('Ostoja/$appVersion'),
    );
    put(
      srpcRegisterClientDServerName,
      srpcServerNameSize,
      utf8.encode(identity.host),
    );
    final frame = encodeSrpcFrame(
      SrpcFrame(rrId: 1, callId: srpcCallRegisterClientD, data: data),
    );
    try {
      socket.add(frame);
      await socket.flush();
    } finally {
      passwordBytes.fillRange(0, passwordBytes.length, 0);
      data.fillRange(0, data.length, 0);
      frame.fillRange(0, frame.length, 0);
    }
  }
}

/// `SUPLA_CHANNELPACK_MAXCOUNT` in proto.h.
const _maxPackCount = 20;

/// One live connection: connect, log in, read the packs and the pushes.
class _LiveSession {
  _LiveSession({
    required this.client,
    required this.context,
    required this.identity,
    required this.clientName,
    required this.functions,
  });

  final SuplaSrpcClient client;
  final SecurityContext context;
  final LiveIdentity identity;
  final String clientName;
  final Map<int, ChannelFunction> functions;
  late final StreamController<LiveEvent> controller;

  final _decoder = SrpcFrameDecoder();
  final _types = <int, int>{};
  Socket? _socket;
  Timer? _deadline;
  Timer? _ping;
  Timer? _dead;
  Duration _timeout = const Duration(seconds: 120);
  bool _registered = false;
  bool _closed = false;
  bool _badCertificate = false;
  int _rrId = 1;

  Future<void> start() async {
    _deadline = Timer(client.deadline, () {
      _stop(const NotReachable('The live-data connection failed.'));
    });
    try {
      final socket = await SecureSocket.connect(
        identity.host,
        client.port,
        context: context,
        onBadCertificate: (_) {
          _badCertificate = true;
          return false;
        },
      );
      if (_closed) {
        socket.destroy();
        return;
      }
      _socket = socket;
      // A broken pipe is reported through the listener; keep `done` quiet.
      socket.done.ignore();
      socket.listen(
        _onData,
        onError: (Object _) =>
            _stop(const NotReachable('The live-data connection failed.')),
        onDone: () => _stop(const NotReachable('The connection closed.')),
        cancelOnError: true,
      );
      await _sendRegister();
    } on Object catch (e) {
      _stop(SuplaSrpcClient._failure(e, _badCertificate));
    }
  }

  Future<void> _sendRegister() =>
      // No password: the client app is already registered.
      client._sendRegister(_socket!, identity, '', clientName);

  /// Stops without an event; used when the listener cancels.
  Future<void> close() async {
    _closed = true;
    _cleanup();
  }

  void _cleanup() {
    _deadline?.cancel();
    _ping?.cancel();
    _dead?.cancel();
    _socket?.destroy();
  }

  void _stop(Object error) {
    if (_closed) return;
    _closed = true;
    _cleanup();
    controller
      ..add(
        LiveStopped(
          error,
          retry: error is! LiveRefused && error is! LiveProtocolError,
        ),
      )
      ..close();
  }

  void _onData(List<int> chunk) {
    if (_closed) return;
    try {
      for (final f in _decoder.add(chunk)) {
        _handle(f);
        if (_closed) return;
      }
    } on Object catch (e) {
      _stop(e is LiveRefused ? e : const LiveProtocolError());
      return;
    }
    if (_registered) _armDead();
  }

  void _handle(SrpcFrame f) {
    final data = Uint8List.fromList(f.data);
    if (!_registered) {
      if (f.callId != srpcCallRegisterResultD) return;
      _onRegisterResult(data);
      return;
    }
    switch (f.callId) {
      // The server sends the next pack only after GET_NEXT; the value pack
      // is the last one.
      case srpcCallLocationPack:
        _readPack(data, _locationItem);
        _send(srpcCallGetNext, Uint8List(0));
      case srpcCallChannelPackE:
        _readPack(data, _channelItem);
        _send(srpcCallGetNext, Uint8List(0));
      case srpcCallValuePackB:
        // The value pack is the last; GET_NEXT only while more remain.
        if (_readPack(data, _valueItem) > 0) {
          _send(srpcCallGetNext, Uint8List(0));
        }
      case srpcCallValueUpdateB:
        _emit(_valueItem(data, 0));
    }
  }

  void _onRegisterResult(Uint8List data) {
    if (data.length < srpcRegisterResultDSize) throw const LiveProtocolError();
    final view = ByteData.sublistView(data);
    final code = view.getInt32(srpcRegisterResultCode, Endian.little);
    if (code != srpcResultCodeTrue) throw LiveRefused(code);
    final seconds = data[srpcRegisterResultActivityTimeout];
    if (seconds > 0) {
      final asked = Duration(seconds: seconds);
      _timeout = asked < client.minActivityTimeout
          ? client.minActivityTimeout
          : asked;
    }
    _registered = true;
    _deadline?.cancel();
    _armDead();
    _armPing();
    controller.add(const LiveConnected());
  }

  void _armDead() {
    _dead?.cancel();
    _dead = Timer(_timeout * 2, () {
      _stop(const NotReachable('The connection went quiet.'));
    });
  }

  void _armPing() {
    _ping?.cancel();
    _ping = Timer(_timeout ~/ 2, () {
      final now = DateTime.now().microsecondsSinceEpoch;
      _send(
        srpcCallPingServer,
        (ByteData(16)
              ..setInt64(0, now ~/ 1000000, Endian.little)
              ..setInt64(8, now % 1000000, Endian.little))
            .buffer
            .asUint8List(),
      );
    });
  }

  void _send(int callId, Uint8List data) {
    if (_closed) return;
    try {
      _socket!.add(
        encodeSrpcFrame(SrpcFrame(rrId: ++_rrId, callId: callId, data: data)),
      );
    } on Object {
      _stop(const NotReachable('The live-data connection failed.'));
      return;
    }
    _armPing();
  }

  /// Walks a pack's items with [item], which returns null for a truncated
  /// one. Emits the decoded values; returns the pack's `total_left`.
  int _readPack(Uint8List data, _Item? Function(Uint8List data, int at) item) {
    if (data.length < srpcPackHeaderSize) throw const LiveProtocolError();
    final view = ByteData.sublistView(data);
    final count = view.getInt32(srpcPackCount, Endian.little);
    final left = view.getInt32(srpcPackTotalLeft, Endian.little);
    if (count < 0 || count > _maxPackCount || count > data.length) {
      throw const LiveProtocolError();
    }
    final out = <int, ({ChannelState state, bool online})>{};
    var at = srpcPackHeaderSize;
    for (var i = 0; i < count; i++) {
      final it = item(data, at);
      if (it == null) throw const LiveProtocolError();
      final decoded = it.decoded;
      if (decoded != null) out[it.id] = decoded;
      at += it.size;
    }
    if (out.isNotEmpty) controller.add(LiveValues(out));
    return left;
  }

  _Item? _locationItem(Uint8List data, int at) {
    if (data.length - at < srpcLocationFixedSize) return null;
    final captionSize = ByteData.sublistView(data)
        .getUint32(at + srpcLocationCaptionSize, Endian.little);
    final size = srpcLocationFixedSize + captionSize;
    if (captionSize > srpcMaxDataSize || data.length - at < size) return null;
    return _Item(0, size, null);
  }

  _Item? _channelItem(Uint8List data, int at) {
    if (data.length - at < srpcChannelPackEFixedSize) return null;
    final view = ByteData.sublistView(data);
    final captionSize = view.getUint32(
      at + srpcChannelECaptionSize,
      Endian.little,
    );
    final size = srpcChannelPackEFixedSize + captionSize;
    if (captionSize > srpcMaxDataSize || data.length - at < size) return null;
    final id = view.getInt32(at + srpcChannelEId, Endian.little);
    // Only ids the app knows, so a hostile server cannot grow the map.
    if (functions.containsKey(id)) {
      _types[id] = view.getInt32(at + srpcChannelEType, Endian.little);
    }
    return _Item(
      id,
      size,
      _decode(
        id,
        data[at + srpcChannelEOnline],
        Uint8List.sublistView(
          data,
          at + srpcChannelEValue,
          at + srpcChannelEValue + srpcChannelValueSize,
        ),
      ),
    );
  }

  _Item? _valueItem(Uint8List data, int at) {
    if (data.length - at < srpcChannelValueBItemSize) return null;
    final id = ByteData.sublistView(data)
        .getInt32(at + srpcChannelValueBId, Endian.little);
    return _Item(
      id,
      srpcChannelValueBItemSize,
      _decode(
        id,
        data[at + srpcChannelValueBOnline],
        Uint8List.sublistView(
          data,
          at + srpcChannelValueBValue,
          at + srpcChannelValueBValue + srpcChannelValueSize,
        ),
      ),
    );
  }

  ({ChannelState state, bool online})? _decode(
    int id,
    int online,
    Uint8List value,
  ) {
    final function = functions[id];
    if (function == null || !isLiveCovered(function)) return null;
    final state = decodeSrpcValue(
      function: function,
      channelType: _types[id] ?? 0,
      value: value,
    );
    return state == null ? null : (state: state, online: srpcIsOnline(online));
  }

  void _emit(_Item? item) {
    if (item == null) throw const LiveProtocolError();
    final decoded = item.decoded;
    if (decoded != null) controller.add(LiveValues({item.id: decoded}));
  }
}

class _Item {
  const _Item(this.id, this.size, this.decoded);
  final int id;
  final int size;
  final ({ChannelState state, bool online})? decoded;
}
