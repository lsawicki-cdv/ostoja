// Raw TLS client with hand-written frames; sizes and offsets come from
// supla-common/proto.h, not from the server's code.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:supla_fake_cloud/supla_fake_cloud.dart';
import 'package:test/test.dart';

const _token = 'fake-test-token.aHR0cDovL2xvY2FsaG9zdA';
const _email = 'srpc@ostoja.test';
const _password = 'correct horse';

const _registerD = 87;
const _registerResultD = 96;
const _ping = 40;
const _pingResult = 50;
const _getNext = 180;
const _locationPack = 140;
const _channelPackE = 363;
const _valuePackB = 401;

const _resultTrue = 3;
const _resultBadCredentials = 5;
const _resultRegistrationDisabled = 17;

class _Frame {
  _Frame(this.callId, this.data);
  final int callId;
  final Uint8List data;
}

Uint8List _frame(int callId, List<int> data, {int rrId = 1}) {
  final b = BytesBuilder()
    ..add(ascii.encode('SUPLA'))
    ..addByte(19);
  final header = ByteData(12)
    ..setUint32(0, rrId, Endian.little)
    ..setUint32(4, callId, Endian.little)
    ..setUint32(8, data.length, Endian.little);
  b
    ..add(header.buffer.asUint8List())
    ..add(data)
    ..add(ascii.encode('SUPLA'));
  return b.toBytes();
}

// TCS_SuplaRegisterClient_D: 639 bytes.
Uint8List _registerBody({
  String email = _email,
  String? password,
  required List<int> guid,
  required List<int> authKey,
  String name = 'Test client',
}) {
  final d = Uint8List(639);
  void put(int offset, int max, List<int> bytes) =>
      d.setRange(offset, offset + bytes.length.clamp(0, max - 1), bytes);
  put(0, 256, utf8.encode(email));
  if (password != null) put(256, 64, utf8.encode(password));
  d.setRange(320, 336, authKey);
  d.setRange(336, 352, guid);
  put(352, 201, utf8.encode(name));
  put(553, 21, utf8.encode('test'));
  put(574, 65, utf8.encode('localhost'));
  return d;
}

class _Conn {
  _Conn(this.socket) {
    socket.done.ignore();
    socket.listen(
      (chunk) {
        _buf.add(chunk);
        _drain();
      },
      onDone: () {
        closed = true;
        _drain();
      },
      onError: (_) {},
    );
  }

  final SecureSocket socket;
  final _buf = BytesBuilder();
  final _waiting = <Completer<_Frame?>>[];
  final _ready = <_Frame>[];
  bool closed = false;

  static Future<_Conn> open(FakeSuplaCloud cloud) async {
    final context = SecurityContext(withTrustedRoots: false)
      ..setTrustedCertificates(cloud.srpcCerts!.caCert);
    return _Conn(
      await SecureSocket.connect(
        'localhost',
        cloud.srpcPort!,
        context: context,
      ),
    );
  }

  void _drain() {
    var bytes = _buf.takeBytes();
    while (bytes.length >= 18) {
      final size = ByteData.sublistView(bytes).getUint32(14, Endian.little);
      final total = 18 + size + 5;
      if (bytes.length < total) break;
      expect(ascii.decode(bytes.sublist(0, 5)), 'SUPLA');
      expect(ascii.decode(bytes.sublist(total - 5, total)), 'SUPLA');
      final call = ByteData.sublistView(bytes).getUint32(10, Endian.little);
      _ready.add(
        _Frame(call, Uint8List.fromList(bytes.sublist(18, 18 + size))),
      );
      bytes = bytes.sublist(total);
    }
    _buf.add(bytes);
    while (_waiting.isNotEmpty && (_ready.isNotEmpty || closed)) {
      _waiting.removeAt(0).complete(_ready.isEmpty ? null : _ready.removeAt(0));
    }
  }

  void send(int callId, List<int> data) => socket.add(_frame(callId, data));

  /// The next frame, or null when the server closed the connection.
  Future<_Frame?> next() {
    final c = Completer<_Frame?>();
    _waiting.add(c);
    _drain();
    return c.future.timeout(const Duration(seconds: 5));
  }

  Future<_Frame> expectCall(int callId) async {
    final f = await next();
    expect(f, isNotNull, reason: 'connection closed');
    expect(f!.callId, callId);
    return f;
  }

  Future<void> close() async => socket.destroy();
}

int _i32(Uint8List d, int at) =>
    ByteData.sublistView(d).getInt32(at, Endian.little);

Uint8List _guid(int n) => Uint8List.fromList(List.filled(16, n));

void main() {
  late FakeSuplaCloud cloud;
  late HttpClient http;
  final conns = <_Conn>[];

  Future<FakeSuplaCloud> start({
    Duration activity = const Duration(seconds: 120),
    Duration unregistered = const Duration(seconds: 10),
    Duration hold = Duration.zero,
  }) => FakeSuplaCloud.start(
    token: _token,
    email: _email,
    password: _password,
    srpc: true,
    srpcActivityTimeout: activity,
    srpcUnregisteredTimeout: unregistered,
    srpcRefusalHold: hold,
  );

  Future<_Conn> connect() async {
    final c = await _Conn.open(cloud);
    conns.add(c);
    return c;
  }

  Future<Uint8List> register(
    _Conn c, {
    String? password,
    required int guid,
    int authKey = 7,
    String email = _email,
  }) async {
    c.send(
      _registerD,
      _registerBody(
        email: email,
        password: password,
        guid: _guid(guid),
        authKey: _guid(authKey),
      ),
    );
    return (await c.expectCall(_registerResultD)).data;
  }

  setUp(() async {
    cloud = await start();
    http = HttpClient();
  });

  tearDown(() async {
    for (final c in conns) {
      await c.close();
    }
    conns.clear();
    http.close(force: true);
    await cloud.close();
  });

  group('register', () {
    test('a new GUID with the password succeeds', () async {
      final c = await connect();
      final r = await register(c, password: _password, guid: 1);
      expect(r.length, 27);
      expect(_i32(r, 0), _resultTrue);
      expect(r[20], 120, reason: 'activity timeout in seconds');
      expect(
        ByteData.sublistView(r).getInt16(8, Endian.little),
        greaterThan(0),
        reason: 'location count',
      );
      expect(
        ByteData.sublistView(r).getInt16(10, Endian.little),
        greaterThan(0),
        reason: 'channel count',
      );
    });

    test('a wrong password gives bad credentials', () async {
      final c = await connect();
      final r = await register(c, password: 'nope', guid: 2);
      expect(_i32(r, 0), _resultBadCredentials);
    });

    test('a wrong e-mail gives bad credentials', () async {
      final c = await connect();
      final r = await register(
        c,
        password: _password,
        guid: 2,
        email: 'other@ostoja.test',
      );
      expect(_i32(r, 0), _resultBadCredentials);
    });

    test('a new GUID without a password is refused while closed', () async {
      final c = await connect();
      final r = await register(c, guid: 3);
      expect(_i32(r, 0), _resultRegistrationDisabled);
    });

    test('a known GUID with its AuthKey needs no password', () async {
      final first = await connect();
      await register(first, password: _password, guid: 4, authKey: 9);
      final again = await connect();
      expect(_i32(await register(again, guid: 4, authKey: 9), 0), _resultTrue);
    });

    test('a known GUID with another AuthKey is refused', () async {
      final first = await connect();
      await register(first, password: _password, guid: 5, authKey: 9);
      final again = await connect();
      expect(
        _i32(await register(again, guid: 5, authKey: 10), 0),
        _resultBadCredentials,
      );
    });

    test('a refusal is answered after the hold', () async {
      await cloud.close();
      cloud = await start(hold: const Duration(milliseconds: 400));
      final c = await connect();
      final watch = Stopwatch()..start();
      final r = await register(c, password: 'nope', guid: 6);
      expect(_i32(r, 0), _resultBadCredentials);
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(350));
    });
  });

  group('packs', () {
    Future<List<Map<String, dynamic>>> restChannels() async {
      final req = await http.getUrl(
        Uri.parse('${cloud.url}/api/3/channels?include=state'),
      );
      req.headers.set('authorization', 'Bearer $_token');
      final res = await req.close();
      return (jsonDecode(await res.transform(utf8.decoder).join()) as List)
          .cast<Map<String, dynamic>>();
    }

    test('are sent in order, one per GET_NEXT, from the REST state', () async {
      final c = await connect();
      await register(c, password: _password, guid: 10);

      final locations = await c.expectCall(_locationPack);
      c.send(_getNext, const []);
      final locCount = _i32(locations.data, 0);
      expect(locCount, greaterThan(0));
      expect(_i32(locations.data, 4), 0, reason: 'total_left');

      // Channel packs: item = 68 bytes + caption.
      final channels = <int, Map<String, int>>{};
      var left = 1;
      var lastEol = 0;
      while (left > 0) {
        final p = (await c.expectCall(_channelPackE)).data;
        c.send(_getNext, const []);
        final count = _i32(p, 0);
        left = _i32(p, 4);
        expect(count, lessThanOrEqualTo(20));
        var at = 8;
        for (var i = 0; i < count; i++) {
          final bd = ByteData.sublistView(p);
          lastEol = p[at];
          final id = bd.getInt32(at + 1, Endian.little);
          final captionSize = bd.getUint32(at + 64, Endian.little);
          channels[id] = {
            'type': bd.getInt32(at + 13, Endian.little),
            'func': bd.getInt32(at + 17, Endian.little),
            'online': p[at + 46],
          };
          at += 68 + captionSize;
        }
        expect(at, p.length);
      }
      expect(lastEol, 1, reason: 'EOL on the last item of the list');

      final rest = await restChannels();
      expect(channels.keys.toSet(), {for (final c in rest) c['id'] as int});
      final thermo = rest.firstWhere((c) => c['functionId'] == 40);
      expect(channels[thermo['id']]!['type'], 3034);
      expect(channels[thermo['id']]!['online'], 1);

      // Value packs: item = 23 bytes.
      final values = <int, Uint8List>{};
      final online = <int, int>{};
      left = 1;
      while (left > 0) {
        final p = (await c.expectCall(_valuePackB)).data;
        c.send(_getNext, const []);
        final count = _i32(p, 0);
        left = _i32(p, 4);
        expect(p.length, 8 + 23 * count);
        for (var i = 0; i < count; i++) {
          final at = 8 + 23 * i;
          final id = _i32(p, at + 1);
          online[id] = p[at + 5];
          values[id] = Uint8List.fromList(p.sublist(at + 6, at + 14));
        }
      }
      expect(values.keys.toSet(), channels.keys.toSet());

      Map<String, dynamic> byFunction(int f) =>
          rest.firstWhere((c) => c['functionId'] == f);
      final t = byFunction(40);
      expect(
        ByteData.sublistView(values[t['id']]!).getFloat64(0, Endian.little),
        t['state']['temperature'],
      );
      final th = byFunction(45);
      final thv = ByteData.sublistView(values[th['id']]!);
      expect(thv.getInt32(0, Endian.little), 21500);
      expect(thv.getInt32(4, Endian.little), 42000);
      expect(channels[th['id']]!['type'], 3038);
      expect(channels[byFunction(42)['id']]!['type'], 3036);
      final shutter = byFunction(110);
      expect(values[shutter['id']]![0], shutter['state']['shut']);
      final relay = byFunction(130);
      expect(values[relay['id']]![0], relay['state']['on'] == true ? 1 : 0);
      final dimmer = byFunction(180);
      expect(values[dimmer['id']]![0], dimmer['state']['brightness']);
      expect(values[dimmer['id']]![5], dimmer['state']['on'] == true ? 1 : 0);
      for (final c in rest) {
        final connected = c['state']['connected'] == true ? 1 : 0;
        expect(online[c['id']], connected, reason: 'value pack online');
        expect(channels[c['id']]!['online'], connected, reason: 'channel pack');
      }
    });

    test('an offline device shows offline in the packs', () async {
      final rest = await restChannels();
      final thermo = rest.firstWhere((c) => c['functionId'] == 40);
      final req = await http.postUrl(
        Uri.parse(
          '${cloud.url}/_control/devices/${thermo['iodeviceId']}/offline',
        ),
      );
      await (await req.close()).drain<void>();

      final c = await connect();
      await register(c, password: _password, guid: 11);
      await c.expectCall(_locationPack);
      var offline = 0;
      var left = 1;
      while (left > 0) {
        c.send(_getNext, const []);
        final p = (await c.expectCall(_channelPackE)).data;
        left = _i32(p, 4);
        var at = 8;
        for (var i = 0; i < _i32(p, 0); i++) {
          if (_i32(p, at + 1) == thermo['id']) offline = p[at + 46];
          at += 68 + ByteData.sublistView(p).getUint32(at + 64, Endian.little);
        }
      }
      expect(offline, 0);
    });
  });

  test('a ping is answered', () async {
    final c = await connect();
    await register(c, password: _password, guid: 12);
    c.send(_ping, const []);
    // The first pack may arrive before the answer.
    _Frame? f;
    do {
      f = await c.next();
    } while (f != null && f.callId != _pingResult);
    expect(f, isNotNull);
    expect(f!.data.length, 16, reason: 'TSDC_SuplaPingServerResult');
  });

  test('srpcPingsReceived counts pings', () async {
    final c = await connect();
    await register(c, password: _password, guid: 14);
    expect(cloud.srpcPingsReceived, 0);
    c.send(_ping, const []);
    _Frame? f;
    do {
      f = await c.next();
    } while (f != null && f.callId != _pingResult);
    expect(cloud.srpcPingsReceived, 1);
  });

  test('sendRawSrpc sends an empty frame with that call id', () async {
    final c = await connect();
    await register(c, password: _password, guid: 15);
    cloud.sendRawSrpc(9999);
    _Frame? f;
    do {
      f = await c.next();
    } while (f != null && f.callId != 9999);
    expect(f, isNotNull);
    expect(f!.data, isEmpty);
  });

  test('an unregistered connection is closed', () async {
    await cloud.close();
    cloud = await start(unregistered: const Duration(milliseconds: 300));
    final c = await connect();
    expect(await c.next(), isNull);
  });

  test(
    'a registered connection is closed after the activity timeout',
    () async {
      await cloud.close();
      cloud = await start(activity: const Duration(seconds: 1));
      final c = await connect();
      final r = await register(c, password: _password, guid: 13);
      expect(r[20], 1);
      _Frame? f;
      do {
        f = await c.next();
      } while (f != null);
      expect(c.closed, isTrue);
    },
  );

  group('controls', () {
    Future<(int, String)> call(
      String method,
      String path, [
      Object? body,
    ]) async {
      final req = await http.openUrl(method, Uri.parse('${cloud.url}$path'));
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final res = await req.close();
      return (res.statusCode, await res.transform(utf8.decoder).join());
    }

    Future<Map<String, dynamic>> channel(int function) async {
      final req = await http.getUrl(
        Uri.parse('${cloud.url}/api/3/channels?include=state'),
      );
      req.headers.set('authorization', 'Bearer $_token');
      final res = await req.close();
      return (jsonDecode(await res.transform(utf8.decoder).join()) as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((c) => c['functionId'] == function);
    }

    Future<Map<String, dynamic>> restState(int id) async {
      final req = await http.getUrl(
        Uri.parse('${cloud.url}/api/3/channels/states'),
      );
      req.headers.set('authorization', 'Bearer $_token');
      final res = await req.close();
      final body = jsonDecode(await res.transform(utf8.decoder).join()) as Map;
      return ((body['states'] as List).firstWhere((s) => s['id'] == id)
              as Map)['state']
          as Map<String, dynamic>;
    }

    Future<_Frame> nextCall(_Conn c, int callId) async {
      for (;;) {
        final f = await c.next();
        expect(f, isNotNull, reason: 'connection closed');
        if (f!.callId == callId) return f;
        if (f.callId != _getNext) c.send(_getNext, const []);
      }
    }

    test('value pushes a value update and changes the REST state', () async {
      final c = await connect();
      await register(c, password: _password, guid: 20);
      final shutter = await channel(110);
      final id = shutter['id'] as int;
      final (status, _) = await call('POST', '/_control/srpc/value', {
        'channelId': id,
        'state': {'shut': 40},
      });
      expect(status, 204);
      final f = await nextCall(c, 171);
      expect(f.data.length, 23);
      expect(_i32(f.data, 1), id);
      expect(f.data[5], 1, reason: 'online');
      expect(f.data[6], 40);
      expect((await restState(id))['shut'], 40);
    });

    test('value with a relay state encodes on', () async {
      final c = await connect();
      await register(c, password: _password, guid: 21);
      final id = (await channel(130))['id'] as int;
      await call('POST', '/_control/srpc/value', {
        'channelId': id,
        'state': {'on': true},
      });
      final f = await nextCall(c, 171);
      expect(_i32(f.data, 1), id);
      expect(f.data[6], 1);
      expect((await restState(id))['on'], true);
    });

    test('value for an unknown channel is 404', () async {
      final (status, _) = await call('POST', '/_control/srpc/value', {
        'channelId': 999999,
        'state': {'on': true},
      });
      expect(status, 404);
    });

    test('drop closes every SRPC connection', () async {
      final a = await connect();
      await register(a, password: _password, guid: 22);
      final b = await connect();
      await register(b, password: _password, guid: 23);
      final (status, _) = await call('POST', '/_control/srpc/drop');
      expect(status, 204);
      for (final c in [a, b]) {
        _Frame? f;
        do {
          f = await c.next();
        } while (f != null);
        expect(c.closed, isTrue);
      }
    });

    test('refuse makes the next register answer the code', () async {
      await call('POST', '/_control/srpc/refuse', {'code': 9});
      final c = await connect();
      expect(_i32(await register(c, password: _password, guid: 24), 0), 9);
      final d = await connect();
      expect(
        _i32(await register(d, password: _password, guid: 24), 0),
        _resultTrue,
      );
    });

    test('registration open lets a new GUID in without a password', () async {
      await call('POST', '/_control/srpc/registration', {'open': true});
      final c = await connect();
      expect(_i32(await register(c, guid: 25), 0), _resultTrue);
    });

    test('clients lists the registered names', () async {
      final c = await connect();
      await register(c, password: _password, guid: 26);
      final (status, body) = await call('GET', '/_control/srpc/clients');
      expect(status, 200);
      expect(jsonDecode(body), ['Test client']);
    });

    test('reset clears the controls and the clients', () async {
      await call('POST', '/_control/srpc/refuse', {'code': 9});
      await call('POST', '/_control/srpc/registration', {'open': true});
      final first = await connect();
      await register(first, password: _password, guid: 27); // takes the refusal
      await call('POST', '/_control/srpc/refuse', {'code': 9});
      await call('POST', '/_control/reset');
      final c = await connect();
      expect(_i32(await register(c, guid: 28), 0), _resultRegistrationDisabled);
      final d = await connect();
      expect(
        _i32(await register(d, password: _password, guid: 29), 0),
        _resultTrue,
      );
      final (_, body) = await call('GET', '/_control/srpc/clients');
      expect(jsonDecode(body), ['Test client']);
    });
  });

  group('generateTestCerts', () {
    test('makes files a SecurityContext loads', () async {
      final dir = await Directory.systemTemp.createTemp('certs_test');
      addTearDown(() => dir.delete(recursive: true));
      final certs = await generateTestCerts(dir);
      SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificates(certs.caCert)
        ..setTrustedCertificates(certs.otherCaCert);
      SecurityContext()
        ..useCertificateChain(certs.serverCert)
        ..usePrivateKey(certs.serverKey);
    });
  });
}
