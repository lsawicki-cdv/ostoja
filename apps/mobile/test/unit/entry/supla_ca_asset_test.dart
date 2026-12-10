import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const path = 'assets/certs/supla_org_ca.crt';

  test('the asset is the SUPLA.ORG CA, valid into 2042', () async {
    final r = await Process.run('openssl', [
      'x509',
      '-noout',
      '-subject',
      '-issuer',
      '-enddate',
      '-in',
      path,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final out = r.stdout as String;
    final lines = out.split('\n');
    expect(lines.firstWhere((l) => l.startsWith('subject')), contains('SUPLA.ORG CA'));
    expect(lines.firstWhere((l) => l.startsWith('issuer')), contains('SUPLA.ORG CA'));

    expect(
      lines.firstWhere((l) => l.startsWith('issuer')),
      contains('SUPLA.ORG CA'),
    );
    expect(out, matches(RegExp(r'notAfter=.* 2042 GMT')));
  });

  test('the asset loads into a context with no system roots', () {
    final bytes = Uint8List.fromList(File(path).readAsBytesSync());
    final context = SecurityContext(withTrustedRoots: false)
      ..setTrustedCertificatesBytes(bytes);
    expect(context, isNotNull);
  });
}
