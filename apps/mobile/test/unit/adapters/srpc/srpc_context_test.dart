import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/supla_srpc_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

void main() {
  late Directory dir;
  late Uint8List caPem;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('srpc_ctx');
    final certs = await generateTestCerts(dir);
    caPem = await File(certs.caCert).readAsBytes();
  });

  tearDownAll(() => dir.delete(recursive: true));

  LiveIdentity identity() => LiveIdentity(
    host: 'localhost',
    email: 'a@b.example',
    guid: Uint8List(16),
    authKey: Uint8List(16),
  );

  test('builds the context without the system roots and loads the PEM', () {
    final asked = <bool>[];
    final context = SuplaSrpcClient.suplaContext(
      caPem,
      contextFactory: ({bool withTrustedRoots = true}) {
        asked.add(withTrustedRoots);
        return SecurityContext(withTrustedRoots: withTrustedRoots);
      },
    );
    expect(asked, [false]);
    expect(context, isNotNull);
  });

  test('garbage bytes give a null context without throwing', () {
    expect(SuplaSrpcClient.suplaContext(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('a null context ends register and watch with LiveProtocolError', () {
    final client = SuplaSrpcClient(context: null);
    expect(
      client.register(identity(), 'pw', 'name'),
      throwsA(isA<LiveProtocolError>()),
    );
    expect(
      client.watch(identity(), 'name', {}),
      emits(
        isA<LiveStopped>()
            .having((e) => e.error, 'error', isA<LiveProtocolError>())
            .having((e) => e.retry, 'retry', false),
      ),
    );
  });
}
