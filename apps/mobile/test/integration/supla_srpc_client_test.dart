import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/supla_srpc_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _token = 'fake-test-token.aHR0cDovL2xvY2FsaG9zdA';
const _email = 'srpc@ostoja.test';
const _password = 'correct horse';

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
}
