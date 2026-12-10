import 'dart:io';

/// PEM files made by [generateTestCerts]; paths, ready for a `SecurityContext`.
class TestCerts {
  const TestCerts({
    required this.caCert,
    required this.serverCert,
    required this.serverKey,
    required this.otherCaCert,
  });

  /// The CA a client trusts.
  final String caCert;

  /// A `localhost` certificate signed by [caCert].
  final String serverCert;
  final String serverKey;

  /// An unrelated CA, for tests that must refuse the server.
  final String otherCaCert;
}

/// Runs `openssl` to write a test CA, a `localhost` certificate it signs and
/// a second, unrelated CA into [dir].
Future<TestCerts> generateTestCerts(Directory dir) async {
  String path(String name) => '${dir.path}/$name';

  Future<void> openssl(List<String> args) async {
    final r = await Process.run('openssl', args, workingDirectory: dir.path);
    if (r.exitCode != 0) {
      throw StateError('openssl ${args.first} failed: ${r.stderr}');
    }
  }

  Future<void> ca(String name, String subject) => openssl([
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes', //
    '-keyout', path('$name.key'), '-out', path('$name.crt'),
    '-days', '30', '-subj', subject,
    '-addext', 'basicConstraints=critical,CA:TRUE',
    '-addext', 'keyUsage=critical,keyCertSign,cRLSign',
  ]);

  await ca('ca', '/CN=Ostoja Test CA');
  await ca('other-ca', '/CN=Ostoja Other Test CA');
  await File(path('server.ext')).writeAsString(
    'basicConstraints=CA:FALSE\n'
    'subjectAltName=DNS:localhost,IP:127.0.0.1\n',
  );
  await openssl([
    'req', '-new', '-newkey', 'rsa:2048', '-nodes', //
    '-keyout', path('server.key'), '-out', path('server.csr'),
    '-subj', '/CN=localhost',
  ]);
  await openssl([
    'x509', '-req', '-in', path('server.csr'), //
    '-CA', path('ca.crt'), '-CAkey', path('ca.key'), '-CAcreateserial',
    '-out', path('server.crt'), '-days', '30',
    '-extfile', path('server.ext'),
  ]);
  return TestCerts(
    caCert: path('ca.crt'),
    serverCert: path('server.crt'),
    serverKey: path('server.key'),
    otherCaCert: path('other-ca.crt'),
  );
}
