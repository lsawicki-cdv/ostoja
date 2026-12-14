import 'dart:io';

import 'package:ostoja_proxy/entry/adapters/proxy_server.dart';
import 'package:ostoja_proxy/entry/config/proxy_config.dart';

Future<void> main(List<String> args) async {
  final ProxyConfig config;
  try {
    config = ProxyConfig.parse(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
    return;
  }
  final webDir = config.webDir;
  if (webDir != null && !Directory(webDir).existsSync()) {
    stderr.writeln('web dir not found: $webDir; build the web app first');
    exitCode = 1;
    return;
  }
  final ProxyServer server;
  try {
    server = await ProxyServer.start(
      port: config.port,
      webDir: webDir,
      devUpstream: config.devUpstream,
    );
  } on SocketException {
    stderr.writeln('cannot listen on port ${config.port}');
    exitCode = 1;
    return;
  }
  stdout.writeln('listening: http://127.0.0.1:${server.port}');
  if (webDir != null) stdout.writeln('serving: $webDir');
  final up = config.devUpstream;
  if (up != null) stdout.writeln('dev-upstream: $up');
}
