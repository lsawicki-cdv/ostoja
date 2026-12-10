import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/srpc_frame.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/supla_srpc_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _token = 'fake-test-token.aHR0cDovL2xvY2FsaG9zdA';
const _email = 'srpc@ostoja.test';
const _password = 'correct horse';

/// Collects a stream's events and waits for one that matches.
class _Events {
  _Events(Stream<LiveEvent> stream) {
    sub = stream.listen(list.add, onDone: () => done = true);
  }

  late final StreamSubscription<LiveEvent> sub;
  final list = <LiveEvent>[];
  bool done = false;

  Future<void> until(bool Function() test) async {
    final end = DateTime.now().add(const Duration(seconds: 8));
    while (!test()) {
      if (DateTime.now().isAfter(end)) fail('timed out; got $list');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<LiveStopped> stopped() async {
    await until(() => list.any((e) => e is LiveStopped));
    return list.whereType<LiveStopped>().single;
  }

  /// Every value seen so far, the latest per channel id.
  Map<int, ({ChannelState state, bool online})> get latest => {
    for (final e in list.whereType<LiveValues>()) ...e.values,
  };
}

void main() {
  late FakeSuplaCloud cloud;
  final http = HttpClient();
  final guid = Uint8List.fromList(List.generate(16, (i) => 0xA0 + i));
  final authKey = Uint8List.fromList(List.generate(16, (i) => 0xB0 + i));

  LiveIdentity identity({String host = 'localhost'}) =>
      LiveIdentity(host: host, email: _email, guid: guid, authKey: authKey);

  SecurityContext trusting(String caPath) =>
      SecurityContext(withTrustedRoots: false)..setTrustedCertificates(caPath);

  SuplaSrpcClient client({
    String? ca,
    int? port,
    Duration deadline = const Duration(seconds: 5),
  }) => SuplaSrpcClient(
    context: trusting(ca ?? cloud.srpcCerts!.caCert),
    port: port ?? cloud.srpcPort!,
    deadline: deadline,
  );

  Future<void> control(String path, Object body) async {
    final req = await http.postUrl(Uri.parse('${cloud.url}/_control$path'));
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(body));
    await (await req.close()).drain<void>();
  }

  Future<List<dynamic>> clients() async {
    final req = await http.getUrl(
      Uri.parse('${cloud.url}/_control/srpc/clients'),
    );
    final res = await req.close();
    return jsonDecode(await res.transform(utf8.decoder).join()) as List;
  }

  setUp(() async {
    cloud = await FakeSuplaCloud.start(
      token: _token,
      email: _email,
      password: _password,
      srpc: true,
      srpcRefusalHold: Duration.zero,
    );
  });

  tearDown(() => cloud.close());

  test('register with the password succeeds and adds the client', () async {
    await client().register(identity(), _password, 'Ostoja · test');
    expect(await clients(), ['Ostoja · test']);
  });

  test('a refused register gives LiveRefused with the code', () async {
    await control('/srpc/refuse', {'code': 9});
    await expectLater(
      client().register(identity(), _password, 'n'),
      throwsA(isA<LiveRefused>().having((e) => e.code, 'code', 9)),
    );
  });

  test('a certificate from another CA gives LiveProtocolError', () async {
    await expectLater(
      client(ca: cloud.srpcCerts!.otherCaCert)
          .register(identity(), _password, 'n'),
      throwsA(isA<LiveProtocolError>()),
    );
    expect(await clients(), isEmpty);
  });

  test('a host-name mismatch gives LiveProtocolError', () async {
    await expectLater(
      client().register(identity(host: '127.0.0.1'), _password, 'n'),
      throwsA(isA<LiveProtocolError>()),
    );
    expect(await clients(), isEmpty);
  });

  test('a server that never answers gives NotReachable', () async {
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add);
    addTearDown(() async {
      for (final s in held) {
        s.destroy();
      }
      await silent.close();
    });
    await expectLater(
      client(
        port: silent.port,
        deadline: const Duration(milliseconds: 300),
      ).register(identity(host: '127.0.0.1'), _password, 'n'),
      throwsA(isA<NotReachable>()),
    );
  });

  test('a handshake that finishes after the deadline sends nothing', () async {
    final stall = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    final upstreams = <Socket>[];
    stall.listen(held.add);
    addTearDown(() async {
      for (final s in [...held, ...upstreams]) {
        s.destroy();
      }
      await stall.close();
    });
    await expectLater(
      client(
        port: stall.port,
        deadline: const Duration(milliseconds: 300),
      ).register(identity(), _password, 'late'),
      throwsA(isA<NotReachable>()),
    );
    // Let the handshake go on to the real server after the deadline.
    final up = await Socket.connect(
      InternetAddress.loopbackIPv4,
      cloud.srpcPort!,
    );
    upstreams.add(up);
    final late = held.single;
    late.listen(up.add, onError: (_) {});
    up.listen(late.add, onError: (_) {});
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(await clients(), isEmpty);
  });

  test('a password over 63 bytes is refused before connecting', () async {
    final long = 'ż' * 32; // 64 bytes
    await expectLater(
      client(port: 1).register(identity(), long, 'n'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('a long client name is cut on a character boundary', () async {
    final name = '${'a' * 199}żż'; // 200 usable bytes: ż would be cut in half
    await client().register(identity(), _password, name);
    final got = (await clients()).single as String;
    expect(got, 'a' * 199);
  });

  test('a failed send leaves no unobserved error', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((s) => s.destroy());
    final errors = <Object>[];
    await runZonedGuarded(() async {
      try {
        await client(port: server.port).register(identity(), _password, 'n');
      } on Object {
        // expected
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }, (e, _) => errors.add(e));
    expect(errors, isEmpty);
  });

  test('a closed port gives NotReachable', () async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = s.port;
    await s.close();
    await expectLater(
      client(port: port).register(identity(), _password, 'n'),
      throwsA(isA<NotReachable>()),
    );
  });

  test('no error text holds a secret', () async {
    final errors = <Object>[];
    Future<void> attempt(SuplaSrpcClient c, [LiveIdentity? id]) async {
      try {
        await c.register(id ?? identity(), _password, 'n');
      } catch (e) {
        errors.add(e);
      }
    }

    await control('/srpc/refuse', {'code': 9});
    await attempt(client());
    await attempt(client(ca: cloud.srpcCerts!.otherCaCert));
    await attempt(client(), identity(host: '127.0.0.1'));
    await attempt(client(port: 1));
    expect(errors, hasLength(4));
    final secrets = [
      _email,
      _password,
      guid.map((b) => b.toRadixString(16)).join(),
      authKey.map((b) => b.toRadixString(16)).join(),
      base64.encode(guid),
      base64.encode(authKey),
    ];
    for (final e in errors) {
      for (final s in secrets) {
        expect(e.toString(), isNot(contains(s)));
      }
    }
  });

  group('watch', () {
    late List<Map<String, dynamic>> rest;
    late Map<int, ChannelFunction> functions;

    Future<void> loadRest() async {
      final req = await http.getUrl(
        Uri.parse('${cloud.url}/api/3/channels?include=state'),
      );
      req.headers.set('authorization', 'Bearer $_token');
      final res = await req.close();
      rest = (jsonDecode(await res.transform(utf8.decoder).join()) as List)
          .cast<Map<String, dynamic>>();
      functions = {
        for (final c in rest)
          c['id'] as int: ChannelFunction.fromId(c['functionId'] as int),
      };
    }

    // A registered identity, as sign-in leaves it.
    Future<void> registered() async {
      await client().register(identity(), _password, 'Ostoja · test');
    }

    Future<void> startCloud({
      Duration activity = const Duration(seconds: 120),
    }) async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        email: _email,
        password: _password,
        srpc: true,
        srpcRefusalHold: Duration.zero,
        srpcActivityTimeout: activity,
      );
    }

    _Events watch([SuplaSrpcClient? c]) {
      final e = _Events(
        (c ?? client()).watch(identity(), 'Ostoja · test', functions),
      );
      addTearDown(e.sub.cancel);
      return e;
    }

    int idOf(int function) =>
        rest.firstWhere((c) => c['functionId'] == function)['id'] as int;

    setUp(() async {
      await registered();
      await loadRest();
    });

    test(
      'first events: connected, then covered values equal the fixture',
      () async {
        final e = watch();
        await e.until(() => e.latest.length >= 10);
        expect(e.list.first, isA<LiveConnected>());
        final covered = {
          for (final c in rest)
            if ([
              40,
              42,
              45,
              110,
              130,
              140,
              180,
              300,
              950,
            ].contains(c['functionId']))
              c['id'] as int,
        };
        final got = e.latest;
        expect(got.keys.toSet(), covered);
        for (final c in rest.where((c) => covered.contains(c['id']))) {
          final id = c['id'] as int;
          final s = c['state'] as Map<String, dynamic>;
          final v = got[id]!;
          expect(v.online, s['connected'] == true, reason: 'online of $id');
          if (s['connected'] != true) continue;
          switch (v.state) {
            case SwitchState(:final on):
              expect(on, s['on']);
            case ShutterState(:final shutPercent):
              expect(shutPercent, s['shut']);
            case LightState(:final on, :final brightness):
              expect(on, s['on']);
              expect(brightness, s['brightness']);
            case ClimateState(:final temperature, :final humidity):
              expect(temperature, (s['temperature'] as num?)?.toDouble());
              expect(humidity, (s['humidity'] as num?)?.toDouble());
            default:
              fail('unexpected kind for $id');
          }
        }
      },
    );

    test(
      'a push for a covered switch gives a LiveValues; uncovered none',
      () async {
        final e = watch();
        await e.until(() => e.latest.length >= 10);
        final uncovered = idOf(420);
        await control('/srpc/value', {
          'channelId': uncovered,
          'state': {'temperatureHeat': 22},
        });
        final id = idOf(130);
        await control('/srpc/value', {
          'channelId': id,
          'state': {'on': true},
        });
        await e.until(() => (e.latest[id]!.state as SwitchState).on == true);
        expect(e.latest.containsKey(uncovered), isFalse);
      },
    );

    test('a drop ends the stream with NotReachable, retry', () async {
      final e = watch();
      await e.until(() => e.list.isNotEmpty);
      await control('/srpc/drop', {});
      final stop = await e.stopped();
      expect(stop.error, isA<NotReachable>());
      expect(stop.retry, isTrue);
      await e.until(() => e.done);
    });

    test('a refused login ends with LiveRefused, no retry', () async {
      await control('/srpc/refuse', {'code': 9});
      final e = watch();
      final stop = await e.stopped();
      expect(stop.error, isA<LiveRefused>());
      expect(stop.retry, isFalse);
      expect(e.list.whereType<LiveConnected>(), isEmpty);
    });

    test('a certificate from another CA ends with LiveProtocolError', () async {
      final e = watch(client(ca: cloud.srpcCerts!.otherCaCert));
      final stop = await e.stopped();
      expect(stop.error, isA<LiveProtocolError>());
      expect(stop.retry, isFalse);
    });

    test('a ping goes out after half the activity timeout', () async {
      await startCloud(activity: const Duration(seconds: 2));
      await registered();
      final e = watch();
      await e.until(() => e.list.isNotEmpty);
      await e.until(() => cloud.srpcPingsReceived > 0);
      expect(e.list.whereType<LiveStopped>(), isEmpty);
    });

    test('an unknown call id is skipped and the session goes on', () async {
      final e = watch();
      await e.until(() => e.latest.length >= 10);
      cloud.sendRawSrpc(9999);
      final id = idOf(140);
      await control('/srpc/value', {
        'channelId': id,
        'state': {'on': true},
      });
      await e.until(() => (e.latest[id]!.state as SwitchState).on == true);
      expect(e.list.whereType<LiveStopped>(), isEmpty);
    });

    group('against a server that goes quiet', () {
      late SecureServerSocket server;
      final sockets = <Socket>[];
      var closedByClient = Completer<void>();

      setUp(() async {
        sockets.clear();
        closedByClient = Completer<void>();
        server = await SecureServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
          SecurityContext()
            ..useCertificateChain(cloud.srpcCerts!.serverCert)
            ..usePrivateKey(cloud.srpcCerts!.serverKey),
        );
        server.listen((s) {
          sockets.add(s);
          var answered = false;
          s.listen(
            (_) {
              if (answered) return;
              answered = true;
              final result = Uint8List(27);
              ByteData.sublistView(result)
                ..setInt32(0, 3, Endian.little)
                ..setUint8(20, 1) // activity timeout, seconds
                ..setUint8(21, 23);
              s.add(
                encodeSrpcFrame(SrpcFrame(rrId: 1, callId: 96, data: result)),
              );
            },
            onDone: closedByClient.complete,
            onError: (_) {},
          );
        });
        addTearDown(() async {
          for (final s in sockets) {
            s.destroy();
          }
          await server.close();
        });
      });

      test('silence over twice the timeout ends with NotReachable', () async {
        final e = watch(client(port: server.port));
        await e.until(() => e.list.isNotEmpty);
        expect(e.list.first, isA<LiveConnected>());
        final started = DateTime.now();
        final stop = await e.stopped();
        final took = DateTime.now().difference(started);
        expect(stop.error, isA<NotReachable>());
        expect(stop.retry, isTrue);
        expect(took, greaterThan(const Duration(milliseconds: 1500)));
      });

      test('cancelling the subscription closes the socket', () async {
        final e = watch(client(port: server.port));
        await e.until(() => e.list.isNotEmpty);
        await e.sub.cancel();
        await closedByClient.future.timeout(const Duration(seconds: 3));
      });
    });
  });
}
