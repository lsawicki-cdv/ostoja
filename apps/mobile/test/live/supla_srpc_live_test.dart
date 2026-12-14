@Tags(['live'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/live_coverage.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/supla_srpc_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';

const _clientName = 'Ostoja · live-test';
const _caAsset = 'assets/certs/supla_org_ca.crt';

// Plain test(), not testWidgets: the widget binding would answer HTTP with 400.
// Opt-in: needs OSTOJA_LIVE_EMAIL and OSTOJA_LIVE_PASSWORD. The first run
// registers a client app (Supla sends one e-mail); later runs reuse the file.
// Failures name only the function and the field, never an id, caption or host.
// It sends no action and no SET_VALUE.
void main() {
  final env = Platform.environment;
  final token = env['OSTOJA_LIVE_TOKEN'];
  final email = env['OSTOJA_LIVE_EMAIL'];
  final password = env['OSTOJA_LIVE_PASSWORD'];
  final enabled =
      (email?.isNotEmpty ?? false) && (password?.isNotEmpty ?? false);

  test('SRPC values of covered channels agree with REST', () async {
    // --run-skipped ignores a `skip:` argument, so skip here.
    if (!enabled) {
      markTestSkipped('OSTOJA_LIVE_EMAIL and OSTOJA_LIVE_PASSWORD are not set');
      return;
    }
    if (token == null || token.isEmpty) fail('OSTOJA_LIVE_TOKEN is not set');
    final account = const DecodeCloudAccount()(token);
    final context = SuplaSrpcClient.suplaContext(
      Uint8List.fromList(File(_caAsset).readAsBytesSync()),
    );
    expect(context, isNotNull, reason: 'the bundled CA did not load');
    final srpc = SuplaSrpcClient(context: context);

    final identity = await _identity(
      srpc,
      host: account.baseUrl.host,
      email: email!,
      password: password!,
    );

    final rest = SuplaCloudRestClient(account);
    addTearDown(rest.close);
    final channels = await rest.listChannels();
    final functions = {for (final c in channels) c.id: c.function};
    final states = await rest.channelStates(functions);
    final wanted = {
      for (final c in channels)
        if (isLiveCovered(c.function) && (states[c.id]?.online ?? false)) c.id,
    };
    expect(wanted, isNotEmpty, reason: 'no online covered channel to check');

    final live = await _firstFullSet(
      srpc.watch(identity, _clientName, functions),
      wanted,
    );

    final mismatches = <String>{};
    for (final id in wanted) {
      final function = functions[id]!;
      final fields = _differences(live[id]!.state, states[id]!.state);
      for (final field in fields) {
        mismatches.add('${function.name}.$field');
      }
    }
    expect(
      mismatches,
      isEmpty,
      reason: 'SRPC disagrees with REST (design 5.4 row to drop)',
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}

/// The saved identity, or a new one registered with [password].
Future<LiveIdentity> _identity(
  SuplaSrpcClient srpc, {
  required String host,
  required String email,
  required String password,
}) async {
  final home = Platform.environment['HOME'];
  if (home == null || home.isEmpty) fail('HOME is not set');
  final file = File('$home/.config/ostoja-live-srpc.json');
  if (file.existsSync()) {
    // Fixed texts only: a parse error could carry the GUID or AuthKey.
    LiveIdentity? saved;
    try {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      saved = LiveIdentity(
        host: json['host'] as String,
        email: json['email'] as String,
        guid: base64Decode(json['guid'] as String),
        authKey: base64Decode(json['authKey'] as String),
      );
    } catch (_) {
      saved = null;
    }
    if (saved == null) fail('identity file is unreadable; delete it');
    if (saved.host != host || saved.email != email) {
      fail(
        'identity file is for another host or e-mail; delete it to register '
        'again (Supla sends an e-mail for each new client app)',
      );
    }
    return saved;
  }
  final random = Random.secure();
  Uint8List bytes() =>
      Uint8List.fromList(List.generate(16, (_) => random.nextInt(256)));
  final identity = LiveIdentity(
    host: host,
    email: email,
    guid: bytes(),
    authKey: bytes(),
  );
  // Created empty and restricted before registering, so a secret never
  // lands in a readable file.
  file
    ..createSync(recursive: true)
    ..writeAsStringSync('');
  final chmod = await Process.run('chmod', ['600', file.path]);
  if (chmod.exitCode != 0) {
    file.deleteSync();
    fail('chmod of the identity file failed');
  }
  try {
    await srpc.register(identity, password, _clientName);
  } catch (_) {
    file.deleteSync();
    rethrow;
  }
  file.writeAsStringSync(
    jsonEncode({
      'host': identity.host,
      'email': identity.email,
      'guid': base64Encode(identity.guid),
      'authKey': base64Encode(identity.authKey),
    }),
  );
  return identity;
}

/// Collects values until every id in [wanted] has one, or 30 s pass.
Future<Map<int, ({ChannelState state, bool online})>> _firstFullSet(
  Stream<LiveEvent> events,
  Set<int> wanted,
) async {
  final got = <int, ({ChannelState state, bool online})>{};
  final done = Completer<void>();
  final sub = events.listen(
    (e) {
      if (done.isCompleted) return;
      switch (e) {
        case LiveValues(:final values):
          got.addAll(values);
          if (got.keys.toSet().containsAll(wanted)) done.complete();
        case LiveStopped(:final error):
          done.completeError(
            StateError('the live stream stopped: ${error.runtimeType}'),
          );
        case LiveConnected():
          break;
      }
    },
    onError: (Object e) {
      if (!done.isCompleted) {
        done.completeError(StateError('live stream error: ${e.runtimeType}'));
      }
    },
  );
  try {
    await done.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw StateError(
        'no full set of live values within 30 s '
        '(${got.keys.toSet().intersection(wanted).length} of ${wanted.length})',
      ),
    );
  } finally {
    await sub.cancel();
  }
  return got;
}

const _temperatureEpsilon = 0.002;

/// The §5.4 fields where [live] and [rest] differ, each with both values
/// (`temperature rest=null srpc=18.9`). Only values: no id or caption.
List<String> _differences(ChannelState live, ChannelState rest) {
  bool near(double? a, double? b) =>
      a == null || b == null ? a == b : (a - b).abs() <= _temperatureEpsilon;
  String diff(String field, Object? srpc, Object? restValue) =>
      '$field rest=$restValue srpc=$srpc';
  return switch ((live, rest)) {
    (final SwitchState a, final SwitchState b) => [
      if (a.on != b.on) diff('on', a.on, b.on),
    ],
    (final ShutterState a, final ShutterState b) => [
      if (a.shutPercent != b.shutPercent)
        diff('shutPercent', a.shutPercent, b.shutPercent),
    ],
    (final ClimateState a, final ClimateState b) => [
      if (!near(a.temperature, b.temperature))
        diff('temperature', a.temperature, b.temperature),
      if (!near(a.humidity, b.humidity))
        diff('humidity', a.humidity, b.humidity),
    ],
    (final LightState a, final LightState b) => [
      if (a.on != b.on) diff('on', a.on, b.on),
      if (a.brightness != b.brightness)
        diff('brightness', a.brightness, b.brightness),
    ],
    _ => ['kind rest=${rest.runtimeType} srpc=${live.runtimeType}'],
  };
}
