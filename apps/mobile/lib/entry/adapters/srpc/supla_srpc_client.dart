import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/live_event.dart';
import '../../../domain/entities/live_identity.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/repositories/live_channel_source.dart';
import '../../../domain/repositories/live_registration.dart';
import '../../config/app_version.dart';
import 'srpc_frame.dart';
import 'srpc_proto.dart';

/// SRPC client for Supla's live-data connection (design 5.3).
class SuplaSrpcClient implements LiveRegistration, LiveChannelSource {
  /// [context] is null when Supla's CA did not load: SRPC is then off.
  SuplaSrpcClient({
    required this.context,
    this.port = 2016,
    this.deadline = const Duration(seconds: 20),
  });

  final SecurityContext? context;
  final int port;

  /// Covers connect, handshake and the register result.
  final Duration deadline;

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
    } on LiveProtocolError {
      rethrow;
    } on LiveRefused {
      rethrow;
    } on HandshakeException {
      throw badCertificate
          ? const LiveProtocolError()
          : const NotReachable('The live-data connection failed.');
    } on Object {
      throw const NotReachable('The live-data connection failed.');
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
    if (context == null) {
      return Stream.value(const LiveStopped(LiveProtocolError(), retry: false));
    }
    throw UnimplementedError('watch is part of T12');
  }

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
