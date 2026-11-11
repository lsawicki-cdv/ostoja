import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/adapters/secure_access_token_store.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/config/app.dart';
import 'package:patrol/patrol.dart';

/// Passed by `just ux`: the fake cloud's token and its control URL as seen
/// from the emulator (`http://10.0.2.2:<port>`).
const _token = String.fromEnvironment('FAKE_CLOUD_TOKEN');
const _cloud = String.fromEnvironment('FAKE_CLOUD_CONTROL_URL');

/// Calls the fake cloud: `/_control/*` sets state, `/api/3/*` reads it back.
Future<Object?> _call(
  String method,
  String path, {
  Map<String, Object?>? body,
}) async {
  final client = HttpClient();
  try {
    final req = await client.openUrl(method, Uri.parse('$_cloud$path'));
    req.headers.set('authorization', 'Bearer $_token');
    if (body != null) req.write(jsonEncode(body));
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    return text.isEmpty ? null : jsonDecode(text);
  } finally {
    client.close();
  }
}

Future<Map<String, dynamic>> _stateReply() async =>
    await _call('GET', '/api/3/channels/states') as Map<String, dynamic>;

Future<List<Map<String, dynamic>>> _states() async => [
  for (final s in (await _stateReply())['states'] as List)
    s as Map<String, dynamic>,
];

Future<int> _countOn() async =>
    (await _states()).where((s) => s['state']['on'] == true).length;

Switch _firstSwitch(PatrolIntegrationTester $) =>
    $.tester.widget<Switch>(find.byType(Switch).first);

/// Pumps until [done] holds; the app polls the cloud every 10 s.
Future<void> _until(
  PatrolIntegrationTester $,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('condition not met in $timeout');
    await $.pump(const Duration(milliseconds: 500));
  }
}

Future<void> _launch(PatrolIntegrationTester $) async {
  const storage = FlutterSecureStorage();
  final store = SecureAccessTokenStore(storage);
  await store.clear();
  await $.pumpWidgetAndSettle(
    OstojaApp(
      // A fresh key so no state survives from the previous test.
      key: UniqueKey(),
      store: store,
      clientFactory: (account) {
        final client = SuplaCloudRestClient(account);
        return (repository: client, verifier: client);
      },
      allowCleartext: true,
    ),
  );
}

Future<void> _signIn(PatrolIntegrationTester $) async {
  await $(TextField).first.enterText(_token);
  await $('Continue').tap();
  expect($('Sign in to 10.0.2.2?'), findsOneWidget);
  await $('Confirm and sign in').tap();
  await $('Channels').waitUntilVisible();
}

void main() {
  patrolSetUp(() async {
    await _call('POST', '/_control/reset');
  });

  patrolTest('sign in, see list, toggle a switch', ($) async {
    await _launch($);
    await _signIn($);

    final onBefore = await _countOn();
    await $(Switch).scrollTo(step: 300, maxScrolls: 60);
    expect(_firstSwitch($).value, isFalse);
    await $(Switch).tap();
    await _until($, () => _firstSwitch($).value);

    expect(await _countOn(), onBefore + 1);
  });

  patrolTest('stop a shutter', ($) async {
    await _launch($);
    await _signIn($);

    await $('Stop').scrollTo(step: 300, maxScrolls: 60).tap();
    await $.pump(const Duration(seconds: 2));

    expect($('pending'), findsNothing);
    expect($('Channels'), findsOneWidget);
  });

  patrolTest('change a thermostat target', ($) async {
    await _launch($);
    await _signIn($);
    Map<int, num?> targets(List<Map<String, dynamic>> states) => {
      for (final s in states)
        if ((s['state'] as Map).containsKey('temperatureHeat'))
          s['id'] as int: (s['state'] as Map)['temperatureHeat'] as num?,
    };
    final before = targets(await _states());

    await $(find.textContaining(', target '))
        .scrollTo(step: 300, maxScrolls: 60)
        .tap();
    await $(const Key('target-up')).tap();
    await $(const Key('target-confirm')).tap();
    await $.pump(const Duration(seconds: 2));

    final after = targets(await _states());
    final changed = [
      for (final id in after.keys)
        if (after[id] != before[id]) id,
    ];
    expect(changed, hasLength(1));
    expect(after[changed.single]! - before[changed.single]!, 0.5);
  });

  patrolTest('offline device disables controls', ($) async {
    await _launch($);
    await _signIn($);
    for (final d in (await _stateReply())['devices'] as List) {
      await _call('POST', '/_control/devices/${d['id']}/offline');
    }

    await $(Switch).scrollTo(step: 300, maxScrolls: 60);
    // The next poll (10 s) picks the change up.
    await _until(
      $,
      () => $.tester
          .widgetList<Switch>(find.byType(Switch))
          .every((s) => s.onChanged == null),
    );
    expect($('offline'), findsWidgets);
  });

  patrolTest('revoked token returns to sign-in', ($) async {
    await _launch($);
    await _signIn($);
    await _call('POST', '/_control/revoke-token');

    await $('Sign in').waitUntilVisible(timeout: const Duration(seconds: 30));
    await $.pump(const Duration(seconds: 1));
    expect($('Channels'), findsNothing);
  });
}
