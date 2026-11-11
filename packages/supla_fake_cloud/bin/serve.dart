/// Runs the fake Supla Cloud as a standalone process for Patrol tests.
///
/// `dart run bin/serve.dart --port 8080 --advertise-url http://10.0.2.2:8080`
/// prints the only bearer token the server accepts.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:supla_fake_cloud/supla_fake_cloud.dart';

Future<void> main(List<String> args) async {
  String? option(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final advertise = option('advertise-url');
  final port = int.tryParse(option('port') ?? '');
  if (advertise == null || port == null) {
    stderr.writeln('usage: serve --port <p> --advertise-url <url>');
    exit(64);
  }
  final random = Random.secure();
  final bytes = List.generate(18, (_) => random.nextInt(256));
  final token =
      '${base64Url.encode(bytes).replaceAll('=', '')}.'
      '${base64Url.encode(utf8.encode(advertise)).replaceAll('=', '')}';
  final cloud = await FakeSuplaCloud.start(token: token, port: port);
  stdout.writeln('token: $token');
  stdout.writeln('listening: ${cloud.url}');
}
