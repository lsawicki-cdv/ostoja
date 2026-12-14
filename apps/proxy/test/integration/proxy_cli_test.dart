import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('proxy_cli_');
    File('${dir.path}/index.html').writeAsStringSync('<h1>hi</h1>');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<Process> run(List<String> args) => Process.start(
    Platform.resolvedExecutable,
    ['run', 'bin/proxy.dart', ...args],
  );

  Future<ProcessResult> runToEnd(List<String> args) => Process.run(
    Platform.resolvedExecutable,
    ['run', 'bin/proxy.dart', ...args],
  );

  test('prints its lines and serves the web dir', () async {
    final p = await run([
      '--port',
      '0',
      '--web-dir',
      dir.path,
      '--dev-upstream',
      'http://127.0.0.1:9',
    ]);
    addTearDown(p.kill);
    final lines = p.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    final got = <String>[];
    final done = Completer<void>();
    lines.listen((l) {
      got.add(l);
      if (got.length == 3) done.complete();
    });
    await done.future.timeout(const Duration(seconds: 60));
    expect(got[0], startsWith('listening: http://127.0.0.1:'));
    expect(got[1], 'serving: ${dir.path}');
    expect(got[2], 'dev-upstream: http://127.0.0.1:9');
    final port = int.parse(got[0].split(':').last);
    final http = HttpClient();
    addTearDown(() => http.close(force: true));
    final req = await http.get('127.0.0.1', port, '/');
    final res = await req.close();
    expect(res.statusCode, 200);
    expect(await res.transform(utf8.decoder).join(), '<h1>hi</h1>');
  });

  test('a refused flag exits non-zero with a message', () async {
    final r = await runToEnd(['--port', 'abc']);
    expect(r.exitCode, isNot(0));
    expect(r.stderr, contains('port'));
  });

  test('a web dir that does not exist exits non-zero', () async {
    final missing = '${dir.path}/missing';
    final r = await runToEnd(['--port', '0', '--web-dir', missing]);
    expect(r.exitCode, isNot(0));
    expect(
      r.stderr,
      contains('web dir not found: $missing; build the web app first'),
    );
  });

  test('a port in use exits non-zero', () async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(s.close);
    final r = await runToEnd(['--port', '${s.port}']);
    expect(r.exitCode, isNot(0));
    expect(r.stderr, contains('cannot listen on port ${s.port}'));
  });
}
