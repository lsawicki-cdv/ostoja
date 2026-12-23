import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/adapters/file_history_store.dart';
import 'package:ostoja_mobile/entry/adapters/secure_access_token_store.dart';
import 'package:ostoja_mobile/entry/adapters/secure_live_identity_store.dart';
import 'package:ostoja_mobile/entry/adapters/secure_settings_store.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/supla_srpc_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/entry/config/app.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/settings_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/channel_card.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_dial.dart';
import 'package:patrol/patrol.dart';
import 'package:path_provider/path_provider.dart';

/// Passed by `just ux`: the fake cloud's token and its control URL as seen
/// from the emulator (`http://10.0.2.2:<port>`).
const _token = String.fromEnvironment('FAKE_CLOUD_TOKEN');
const _cloud = String.fromEnvironment('FAKE_CLOUD_CONTROL_URL');
const _email = String.fromEnvironment('FAKE_CLOUD_EMAIL');
const _password = String.fromEnvironment('FAKE_CLOUD_PASSWORD');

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

/// Jumps down the home list until [target] is on screen. `scrollTo` drags
/// and times out after 5 s, which the long list now exceeds.
Future<void> _reveal(PatrolIntegrationTester $, Finder target) async {
  final position = $.tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  for (var o = 0.0; o <= position.maxScrollExtent + 400; o += 400) {
    position.jumpTo(o.clamp(0, position.maxScrollExtent));
    await $.pump(const Duration(milliseconds: 300));
    if (target.hitTestable().evaluate().isNotEmpty) return;
  }
  fail('not found in the list: $target');
}

/// Jumps the home list back to the top; `scrollTo` only scrolls down.
Future<void> _toTop(PatrolIntegrationTester $) async {
  $.tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await $.pump(const Duration(milliseconds: 300));
}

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
  // The theme survives sign-out, so clear what the previous test left.
  await storage.delete(key: 'ostoja.settings.theme');
  final support = await getApplicationSupportDirectory();
  final ca = await rootBundle.load('assets/certs/supla_org_ca.crt');
  final suplaContext = SuplaSrpcClient.suplaContext(ca.buffer.asUint8List());
  await $.pumpWidgetAndSettle(
    OstojaApp(
      // A fresh key so no state survives from the previous test.
      key: UniqueKey(),
      store: store,
      settingsStore: SecureSettingsStore(storage),
      // The fake has no SRPC server: registration fails and the app polls.
      liveIdentityStore: SecureLiveIdentityStore(storage),
      liveRegistrationFactory: () => SuplaSrpcClient(context: suplaContext),
      liveSourceFactory: () => SuplaSrpcClient(context: suplaContext),
      clientFactory: restClientFactory,
      passwordSignInFactory: () =>
          SuplaPasswordSignInClient(allowCleartext: true),
      historyStoreFactory: () => FileHistoryStore(support),
      allowCleartext: true,
      defaultSignInServer: Uri.parse(_cloud),
    ),
  );
}

Future<void> _signIn(PatrolIntegrationTester $) async {
  await $('Sign in with an access token instead').tap();
  await $(TextField).first.enterText(_token);
  await $('Continue').tap();
  expect($('Sign in to 10.0.2.2?'), findsOneWidget);
  await $('Confirm and sign in').tap();
  await $('Channels').waitUntilVisible();
}

/// Selects a tab of the home navigation bar.
Future<void> _openTab(PatrolIntegrationTester $, String label) async {
  await $.tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await $.pump(const Duration(milliseconds: 500));
}

/// Signs in and opens the schedule editor of the heat-and-cool thermostat.
Future<void> _openSchedule(PatrolIntegrationTester $) async {
  await _launch($);
  await _signIn($);
  final channels = await _call('GET', '/api/3/channels') as List;
  final heatCool = channels.cast<Map<String, dynamic>>().firstWhere(
    (c) => c['function']['name'] == 'HVAC_THERMOSTAT_HEAT_COOL',
  );
  final card = Key('channel-card-${heatCool['id']}');
  await _reveal($, find.byKey(card));
  await $(card).tap();
  await $(const Key('thermostat-schedule')).tap();
  await $(const Key('schedule-grid-cells')).waitUntilVisible();
}

/// The semantics value of a day column of the editor, [day] being `Mon`...
String _dayValue(PatrolIntegrationTester $, String day) =>
    $.tester.getSemantics(find.bySemanticsLabel('$day schedule')).value;

void main() {
  patrolSetUp(() async {
    await _call('POST', '/_control/reset');
  });

  patrolTest('sign in, see list, toggle a switch', ($) async {
    await _launch($);
    await _signIn($);

    // A hand-made light (on) may come first, so use a power switch that is off.
    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final power = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'POWERSWITCH' && c['state']['on'] == false,
    );
    final card = find.byKey(Key('channel-card-${power['id']}'));
    final toggle = find.descendant(of: card, matching: find.byType(Switch));
    Switch current() => $.tester.widget<Switch>(toggle);

    final onBefore = await _countOn();
    await _reveal($, toggle);
    expect(current().value, isFalse);
    await $.tester.tap(toggle);
    await _until($, () => current().value);

    expect(await _countOn(), onBefore + 1);
  });

  patrolTest('sign in with e-mail and password, see list', ($) async {
    await _launch($);
    await $(TextField).at(0).enterText(_email);
    await $(TextField).at(1).enterText(_password);
    await $(FilledButton).$('Sign in').tap();
    await $('Channels').waitUntilVisible();
  });

  patrolTest('stop a shutter', ($) async {
    await _launch($);
    await _signIn($);

    // Every cover has a Stop; tap the one on the roller shutter's card.
    final channels = await _call('GET', '/api/3/channels') as List;
    final shutter = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'CONTROLLINGTHEROLLERSHUTTER',
    );
    final card = $(Key('channel-card-${shutter['id']}'));
    await card.scrollTo(step: 300, maxScrolls: 60);
    await card.$('Stop').tap();
    await $.pump(const Duration(seconds: 2));

    // STOP changes no state, so the cloud's record of accepted actions is
    // the proof that the tap reached it.
    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final stop = actions.single as Map<String, dynamic>;
    expect(stop['action'], 'STOP');
    expect(stop['channelId'], shutter['id']);
    expect($('pending'), findsNothing);
  });

  patrolTest('set a cover\'s position', ($) async {
    await _launch($);
    await _signIn($);

    final channels = await _call('GET', '/api/3/channels') as List;
    final blind = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'CONTROLLINGTHEFACADEBLIND',
    );
    final card = Key('channel-card-${blind['id']}');
    await _reveal($, find.byKey(card));
    await $(card).tap();
    await $(const Key('position-slider')).waitUntilVisible();

    await $.tester.drag(
      find.byKey(const Key('position-slider')),
      const Offset(120, 0),
    );
    await $.tester.drag(
      find.byKey(const Key('tilt-slider')),
      const Offset(60, 0),
    );
    await $.pump();
    await $(const Key('cover-set')).tap();
    await $.pump(const Duration(seconds: 2));

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'SHUT_PARTIALLY');
    expect(sent['channelId'], blind['id']);
    await _until($, () => find.text('pending').evaluate().isEmpty);
  });

  patrolTest('set a light\'s brightness', ($) async {
    await _launch($);
    await _signIn($);

    final channels = await _call('GET', '/api/3/channels') as List;
    final light = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'DIMMER_CCT_AND_RGB',
    );
    final card = Key('channel-card-${light['id']}');
    await _reveal($, find.byKey(card));
    await $(card).tap();
    await $(const Key('brightness-slider')).waitUntilVisible();

    await $.tester.drag(
      find.byKey(const Key('brightness-slider')),
      const Offset(-60, 0),
    );
    await $.pump(const Duration(seconds: 2));

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'SET_RGBW_PARAMETERS');
    expect(sent['channelId'], light['id']);
    await _until($, () => find.text('pending').evaluate().isEmpty);
  });

  patrolTest('switch a light off from its card', ($) async {
    await _launch($);
    await _signIn($);

    final channels = await _call('GET', '/api/3/channels') as List;
    final light = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'DIMMER',
    );
    final card = find.byKey(Key('channel-card-${light['id']}'));
    final toggle = find.descendant(of: card, matching: find.byType(Switch));
    Switch current() => $.tester.widget<Switch>(toggle);

    await _reveal($, toggle);
    expect(current().value, isTrue);
    await $.tester.tap(toggle);
    await _until($, () => !current().value);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'TURN_OFF');
    expect(sent['channelId'], light['id']);
    final state = (await _states()).firstWhere((s) => s['id'] == light['id']);
    expect(state['state']['on'], isFalse);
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

    await $(find.bySemanticsLabel(RegExp(r', target ')))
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
    expect(
      after[changed.single]! - before[changed.single]!,
      closeTo(0.1, 1e-9),
    );
  });

  patrolTest('set a thermostat target on the dial', ($) async {
    await _launch($);
    await _signIn($);

    await $(find.bySemanticsLabel(RegExp(r', target ')))
        .scrollTo(step: 300, maxScrolls: 60)
        .tap();
    final dial = find.byType(TemperatureDial);
    await $(dial).waitUntilVisible();

    // Tap the arc at 3 o'clock (about 26 °C) or, when the target is already
    // high, at 9 o'clock (about 9 °C), so the target always changes.
    final shown = $.tester
        .widgetList<Text>(
          find.descendant(of: dial, matching: find.byType(Text)),
        )
        .map((t) => t.data ?? '')
        .firstWhere((t) => t.startsWith('Target '));
    final target = double.parse(shown.split(' ')[1]);
    final box = $.tester.getRect(dial);
    final radius = box.shortestSide / 2 - 14;
    final point = box.center + Offset(target > 17.5 ? -radius : radius, 0);
    await $.tester.tapAt(point);
    await $.pump();
    final chosen = find.descendant(
      of: dial,
      matching: find.textContaining('Target '),
    );
    final newTarget = $.tester.widget<Text>(chosen.first).data!;
    expect(newTarget, isNot(shown));
    expect(await _call('GET', '/_control/actions'), isEmpty);

    // The fake cloud delays only the next request. Delay the action, then,
    // while it sleeps, the refresh after it, so "pending" shows in between.
    await _call('POST', '/_control/fail', body: {'delayMs': 1500});
    await $(const Key('target-confirm')).tap();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _call('POST', '/_control/fail', body: {'delayMs': 3000});
    await $(find.text('pending')).waitUntilVisible();
    await $.pump(const Duration(seconds: 4));

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'HVAC_SET_TEMPERATURE');
    await $(find.text(newTarget)).waitUntilVisible();
    expect(find.text('pending'), findsNothing);
  });

  patrolTest('switch a thermostat to schedule and back', ($) async {
    await _launch($);
    await _signIn($);

    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final thermostat = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'HVAC_THERMOSTAT' &&
          c['state']['manual'] == true,
    );
    final card = Key('channel-card-${thermostat['id']}');
    await _reveal($, find.byKey(card));
    await $(card).tap();
    final mode = find.byKey(const Key('thermostat-mode'));
    bool? selected() =>
        $.tester.widget<SegmentedButton<bool>>(mode).selected.singleOrNull;
    await $(mode).waitUntilVisible();
    expect(selected(), isFalse);

    await $('Schedule').first.tap();
    await _until($, () => selected() == true);
    await _until($, () => find.text('pending').evaluate().isEmpty);
    await $('Manual').tap();
    await _until($, () => selected() == false);
    await _until($, () => find.text('pending').evaluate().isEmpty);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions.map((a) => (a as Map)['action']).toList(), [
      'SWITCH_TO_PROGRAM_MODE',
      'SWITCH_TO_MANUAL_MODE',
    ]);
    expect(
      actions.every((a) => (a as Map)['channelId'] == thermostat['id']),
      isTrue,
    );
  });

  patrolTest('set both heat and cool targets', ($) async {
    await _launch($);
    await _signIn($);

    final channels = await _call('GET', '/api/3/channels') as List;
    final heatCool = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'HVAC_THERMOSTAT_HEAT_COOL',
    );
    final card = Key('channel-card-${heatCool['id']}');
    await _reveal($, find.byKey(card));
    await $(card).tap();
    await $(const Key('heat-up')).waitUntilVisible();

    await $(const Key('heat-down')).tap();
    await $(const Key('cool-up')).tap();
    await $(const Key('targets-confirm')).tap();
    await $.pump(const Duration(seconds: 2));

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'HVAC_SET_TEMPERATURES');
    expect(sent['channelId'], heatCool['id']);
    await _until($, () => find.text('pending').evaluate().isEmpty);
  });

  patrolTest('open a thermostat\'s schedule', ($) async {
    final semantics = $.tester.ensureSemantics();
    await _openSchedule($);
    expect(_dayValue($, 'Mon'), contains('00:00–06:00  Program 2 · 17.0 °C'));
    semantics.dispose();
  });

  patrolTest('rename a channel', ($) async {
    await _launch($);
    await _signIn($);

    final channels = await _call('GET', '/api/3/channels') as List;
    final power = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['function']['name'] == 'POWERSWITCH',
    );
    final card = find.byKey(Key('channel-card-${power['id']}'));
    await _reveal($, card);
    await $.tester.longPress(card);
    await $.pump(const Duration(milliseconds: 500));
    await $('Rename').tap();
    await $(TextField).enterText('Hall lamp');
    await $('Save').tap();

    await _until(
      $,
      () => find
          .descendant(of: card, matching: find.text('Hall lamp'))
          .evaluate()
          .isNotEmpty,
    );
    final after = await _call('GET', '/api/3/channels') as List;
    final renamed = after.cast<Map<String, dynamic>>().firstWhere(
      (c) => c['id'] == power['id'],
    );
    expect(renamed['caption'], 'Hall lamp');
  });

  patrolTest('edit a thermostat\'s schedule', ($) async {
    final semantics = $.tester.ensureSemantics();
    await _openSchedule($);
    final tuesday = _dayValue($, 'Tue');
    final thursday = _dayValue($, 'Thu');

    // Drag program 1 over Tuesday 01:00-02:00.
    await $(const Key('palette-1')).tap();
    final cells = find.byKey(const Key('schedule-grid-cells'));
    final top = $.tester.getTopLeft(cells);
    final size = $.tester.getSize(cells);
    Offset cell(int day, int quarter) => Offset(
      top.dx + (day + 0.5) * size.width / 7,
      top.dy + (quarter + 0.5) * size.height / 96,
    );
    final gesture = await $.tester.startGesture(cell(1, 4));
    for (var q = 5; q <= 7; q++) {
      await gesture.moveTo(cell(1, q));
    }
    await gesture.up();
    await $.pump();

    // Thursday 00:00-01:00 off, through "Set hours…".
    await $(const Key('schedule-set-hours')).tap();
    await $(const Key('hours-day-3')).tap();
    await $(const Key('hours-program-0')).tap();
    await $(const Key('hours-apply')).tap();

    await $(const Key('schedule-save')).tap();
    await $('Schedule saved').waitUntilVisible();

    await $(const Key('thermostat-schedule')).tap();
    await $(const Key('schedule-grid-cells')).waitUntilVisible();
    expect(
      _dayValue($, 'Tue'),
      startsWith(
        '00:00–01:00  Program 2 · 17.0 °C; 01:00–02:00  Program 1 · 21.0 °C',
      ),
    );
    expect(_dayValue($, 'Tue'), isNot(tuesday));
    expect(_dayValue($, 'Thu'), startsWith('00:00–01:00  off; 01:00–06:00'));
    expect(_dayValue($, 'Thu'), isNot(thursday));
    semantics.dispose();
  });

  patrolTest('the heat-and-cool thermostat card shows cooling', ($) async {
    // patrolSetUp resets the fake before every test, so the 422 is unchanged.
    await _launch($);
    await _signIn($);

    final semantics = $.tester.ensureSemantics();
    final card = find.byWidgetPredicate(
      (w) => w is ChannelCard,
      description: 'ChannelCard',
    );
    final label = find.bySemanticsLabel(RegExp(r', cooling$'));
    await _reveal($, label);
    expect(
      find.descendant(
        of: find.ancestor(of: label.first, matching: card).first,
        matching: find.byIcon(Icons.ac_unit),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  patrolTest('switch a thermostat off from its card', ($) async {
    await _launch($);
    await _signIn($);

    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final thermostat = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'HVAC_THERMOSTAT' &&
          c['state']['connected'] == true &&
          c['state']['mode'] == 'HEAT',
    );
    final card = find.byKey(Key('channel-card-${thermostat['id']}'));
    final toggle = find.descendant(of: card, matching: find.byType(Switch));
    Switch current() => $.tester.widget<Switch>(toggle);

    await _reveal($, toggle);
    expect(current().value, isTrue);
    await $.tester.tap(toggle);
    await _until($, () => !current().value);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'TURN_OFF');
    expect(sent['channelId'], thermostat['id']);
    expect(
      find.descendant(of: card, matching: find.textContaining('off')),
      findsWidgets,
    );
  });

  patrolTest('offline device disables its controls only', ($) async {
    await _launch($);
    await _signIn($);
    // The hand-made POWERSWITCH and LIGHTSWITCH sit on devices 2 and 3.
    await _call('POST', '/_control/devices/2/offline');

    // The cards are lazy: walk the list from the top, again until the next
    // poll (10 s) shows the change, and stop once all three are seen.
    var disabled = 0;
    var enabled = 0;
    var offline = 0;
    final end = DateTime.now().add(const Duration(seconds: 40));
    while ((disabled == 0 || enabled == 0 || offline == 0) &&
        DateTime.now().isBefore(end)) {
      disabled = enabled = offline = 0;
      await _toTop($);
      final position = $.tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      while (disabled == 0 || enabled == 0 || offline == 0) {
        for (final s in $.tester.widgetList<Switch>(find.byType(Switch))) {
          s.onChanged == null ? disabled++ : enabled++;
        }
        offline += find.text('offline').evaluate().length;
        if (position.pixels >= position.maxScrollExtent) break;
        await $.tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -300),
        );
        await $.pump(const Duration(milliseconds: 100));
      }
    }
    expect(disabled, greaterThan(0));
    expect(enabled, greaterThan(0));
    expect(offline, greaterThan(0));
  });

  patrolTest('revoked token returns to sign-in', ($) async {
    await _launch($);
    await _signIn($);
    await _call('POST', '/_control/revoke-token');

    await $('Sign in').waitUntilVisible(timeout: const Duration(seconds: 30));
    await $.pump(const Duration(seconds: 1));
    expect($('Channels'), findsNothing);
  });

  patrolTest('list shows sensor, tank and meter; meter opens its screen', (
    $,
  ) async {
    await _launch($);
    await _signIn($);

    // A flood sensor reads "OK" or "Alarm"; a tank shows its fill level.
    await _toTop($);
    await _reveal($, find.textContaining(RegExp(r'^(OK|Alarm)$')));
    await _toTop($);
    await _reveal(
      $,
      find.textContaining(RegExp(r'^\d+ %'), findRichText: true),
    );

    await _toTop($);
    final meter = $(find.bySemanticsLabel(RegExp(r' kWh, ')));
    await _reveal($, meter);
    expect(meter, findsWidgets);
    await meter.first.tap();
    await $(find.textContaining('Phase 1')).waitUntilVisible();
    expect(find.textContaining('Voltage '), findsWidgets);
    expect($('Channels'), findsNothing);
  });

  patrolTest('hand-made user icon shows as an image on its channel', ($) async {
    await _launch($);
    await _signIn($);

    // Built-in icons are Icon widgets, so an Image in a tile is a user icon.
    final userIcon = find.descendant(
      of: find.byType(ChannelCard),
      matching: find.byType(Image),
    );
    await _reveal($, userIcon);
    await _until($, () => userIcon.evaluate().isNotEmpty);
  });

  patrolTest('thermometer opens its history; 7 d keeps a summary', ($) async {
    await _launch($);
    await _signIn($);

    // Matches a label ending in one temperature: a thermometer without a signal
    // (a shown signal ends the label), never a thermostat.
    final tile = find.bySemanticsLabel(RegExp(r', -?\d+\.\d °C$'));
    await $(tile).scrollTo(step: 300, maxScrolls: 60);
    await $(tile).first.tap();
    await $(find.textContaining('Min ')).waitUntilVisible();
    expect(find.textContaining('Latest '), findsOneWidget);

    await $('7 d').tap();
    await $(find.textContaining('Min ')).waitUntilVisible();
    expect(find.textContaining('Max '), findsOneWidget);
  });

  patrolTest('meter opens its history with a total', ($) async {
    await _launch($);
    await _signIn($);

    await _toTop($);
    final meter = await $(find.bySemanticsLabel(RegExp(r' kWh, ')))
        .scrollTo(step: 300, maxScrolls: 60);
    await meter.first.tap();
    await $('History').tap();
    await $(find.textContaining('Total ')).waitUntilVisible();
    expect(find.textContaining(' kWh'), findsWidgets);
  });

  patrolTest('open a gate after confirming', ($) async {
    await _launch($);
    await _signIn($);

    // The hand-made gate with a sensor reports `hi`; it starts closed.
    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final gate = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'CONTROLLINGTHEGATE' &&
          (c['state'] as Map).containsKey('hi'),
    );
    final card = find.byKey(Key('channel-card-${gate['id']}'));
    final open = find.descendant(of: card, matching: find.text('Open'));
    final dialog = find.byType(AlertDialog);
    final confirm = find.descendant(of: dialog, matching: find.text('Open'));

    await _reveal($, open);
    await $.tester.tap(open);
    await $.pump(const Duration(milliseconds: 500));
    await $.tester.tap(
      find.descendant(of: dialog, matching: find.text('Cancel')),
    );
    await $.pump(const Duration(seconds: 1));
    expect(await _call('GET', '/_control/actions') as List, isEmpty);

    await $.tester.tap(open);
    await $.pump(const Duration(milliseconds: 500));
    await $.tester.tap(confirm);
    await $.pump(const Duration(seconds: 2));
    await _until($, () => find.text('pending').evaluate().isEmpty);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'OPEN');
    expect(sent['channelId'], gate['id']);
    await _until(
      $,
      () =>
          find
              .descendant(of: card, matching: find.text('Open'))
              .evaluate()
              .length >
          1,
    );
    expect(
      find.descendant(of: card, matching: find.text('Closed')),
      findsNothing,
    );
  });

  patrolTest('close a valve', ($) async {
    await _launch($);
    await _signIn($);

    // The recorded valve is open with no flag set.
    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final valve = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'VALVEOPENCLOSE' &&
          (c['state'] as Map)['closed'] == false,
    );
    final card = find.byKey(Key('channel-card-${valve['id']}'));
    final close = find.descendant(of: card, matching: find.text('Close'));

    await _reveal($, close);
    await $.tester.tap(close);
    await $.pump(const Duration(milliseconds: 500));
    await $.tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Close'),
      ),
    );
    await $.pump(const Duration(seconds: 2));
    await _until($, () => find.text('pending').evaluate().isEmpty);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['action'], 'CLOSE');
    expect(sent['channelId'], valve['id']);
    final state = (await _states()).firstWhere((s) => s['id'] == valve['id']);
    expect(state['state']['closed'], isTrue);
  });

  patrolTest('flooded valve cannot be opened', ($) async {
    await _launch($);
    await _signIn($);

    final channels =
        await _call('GET', '/api/3/channels?include=state') as List;
    final valve = channels.cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == 'VALVEOPENCLOSE' &&
          (c['state'] as Map)['flooding'] == true,
    );
    final card = find.byKey(Key('channel-card-${valve['id']}'));
    final open = find.descendant(
      of: card,
      matching: find.widgetWithText(TextButton, 'Open'),
    );

    await _reveal($, open);
    expect($.tester.widget<TextButton>(open).onPressed, isNull);
    expect(
      find.descendant(of: card, matching: find.text('Open it at the valve')),
      findsOneWidget,
    );
    expect(await _call('GET', '/_control/actions') as List, isEmpty);
  });

  patrolTest('run a scene after confirming, then stop it', ($) async {
    await _launch($);
    await _signIn($);

    final scenes = await _call('GET', '/api/3/scenes') as List;
    final scene = scenes.cast<Map<String, dynamic>>().firstWhere(
      (s) => s['caption'] == 'Hand-made idle scene',
    );
    await _openTab($, 'Scenes');
    final card = find.byKey(Key('scene-card-${scene['id']}'));
    await $(card).waitUntilVisible();
    final run = find.descendant(of: card, matching: find.text('Run'));
    final dialog = find.byType(AlertDialog);

    await $.tester.tap(run);
    await $.pump(const Duration(milliseconds: 500));
    expect(find.descendant(of: dialog, matching: find.text('Run')), findsOne);
    await $.tester.tap(find.descendant(of: dialog, matching: find.text('Run')));
    await $.pump(const Duration(seconds: 2));

    final running = find.descendant(
      of: card,
      matching: find.textContaining('Running'),
    );
    await _until($, () => running.evaluate().isNotEmpty);
    final stop = find.descendant(of: card, matching: find.text('Stop'));
    expect(stop, findsOneWidget);

    await $.tester.tap(stop);
    await $.pump(const Duration(seconds: 2));
    await _until($, () => running.evaluate().isEmpty);
    expect(run, findsOneWidget);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions.map((a) => (a as Map)['action']).toList(), [
      'EXECUTE',
      'INTERRUPT',
    ]);
    expect(actions.every((a) => (a as Map)['subject'] == 'scene'), isTrue);
  });

  patrolTest('turn on a switch group', ($) async {
    await _launch($);
    await _signIn($);

    final groups = await _call('GET', '/api/3/channel-groups') as List;
    final group = groups.cast<Map<String, dynamic>>().firstWhere(
      (g) => g['caption'] == 'Hand-made switch group',
    );
    await _openTab($, 'Groups');
    final card = find.byKey(Key('group-card-${group['id']}'));
    await $(card).waitUntilVisible();
    await $.tester.tap(
      find.descendant(of: card, matching: find.text('Turn on')),
    );
    await _until(
      $,
      () => find
          .descendant(of: card, matching: find.text('3 of 3 on'))
          .evaluate()
          .isNotEmpty,
    );
    await _until($, () => find.text('pending').evaluate().isEmpty);

    final actions = await _call('GET', '/_control/actions') as List;
    expect(actions, hasLength(1));
    final sent = actions.single as Map<String, dynamic>;
    expect(sent['subject'], 'group');
    expect(sent['action'], 'TURN_ON');
    expect(sent['id'], group['id']);
  });

  patrolTest('turn a schedule on after confirming, then off', ($) async {
    await _launch($);
    await _signIn($);

    final schedules = await _call('GET', '/api/3/schedules') as List;
    final schedule = schedules.cast<Map<String, dynamic>>().firstWhere(
      (s) => s['caption'] == 'Hand-made off schedule',
    );
    await _openTab($, 'Schedules');
    final card = find.byKey(Key('schedule-card-${schedule['id']}'));
    await $(card).waitUntilVisible();
    final toggle = find.descendant(of: card, matching: find.byType(Switch));
    final off = find.descendant(of: card, matching: find.textContaining('Off'));
    final dialog = find.byType(AlertDialog);
    expect(off, findsOneWidget);

    await $.tester.tap(toggle);
    await $.pump(const Duration(milliseconds: 500));
    await $.tester.tap(
      find.descendant(of: dialog, matching: find.text('Turn on')),
    );
    await _until($, () => off.evaluate().isEmpty);
    expect($.tester.widget<Switch>(toggle).value, isTrue);

    await $.tester.tap(toggle);
    await _until($, () => off.evaluate().isNotEmpty);
    expect($.tester.widget<Switch>(toggle).value, isFalse);
  });

  patrolTest('open a device and its location from Manage, then go back', (
    $,
  ) async {
    await _launch($);
    await _signIn($);

    final devices = (await _call(
      'GET',
      '/api/3/iodevices?include=location',
    ) as List).cast<Map<String, dynamic>>();
    String shown(Map<String, dynamic> d) {
      final comment = (d['comment'] as String?)?.trim() ?? '';
      return comment.isEmpty ? (d['name'] as String).trim() : comment;
    }

    final device = devices.firstWhere(
      (d) =>
          (d['location']?['caption'] as String? ?? '').trim().isNotEmpty &&
          devices.where((o) => shown(o) == shown(d)).length == 1,
    );
    final name = shown(device);
    final location = (device['location']['caption'] as String).trim();
    final deviceTile = find.widgetWithText(ListTile, name);

    await _openTab($, 'Manage');
    await $('Devices').tap();
    await $(ListTile).waitUntilVisible();
    await _reveal($, deviceTile);
    await $(deviceTile).tap();
    // Only the detail has this row; the name is a heading or the first row.
    await $('Last connected').waitUntilVisible();
    expect(find.text(name), findsWidgets);

    final locationTile = find.widgetWithText(ListTile, location);
    await _reveal($, locationTile);
    await $(locationTile.first).tap();
    await $(find.widgetWithText(AppBar, 'Locations')).waitUntilVisible();
    expect(find.text(location), findsWidgets);
    // The location links back to the device.
    await _reveal($, deviceTile);

    // Location, device, list.
    for (var i = 0; i < 3; i++) {
      await $.tester.pageBack();
      await $.pumpAndSettle();
    }
    expect(find.byType(ManageScreen).hitTestable(), findsOneWidget);
    expect(find.byType(NavigationBar).hitTestable(), findsOneWidget);
  });

  patrolTest('choose the dark theme in Settings', ($) async {
    // Back to the system theme, even after a failure.
    addTearDown(
      () => const FlutterSecureStorage().delete(key: 'ostoja.settings.theme'),
    );
    await _launch($);
    await _signIn($);

    await _openTab($, 'Manage');
    await $('Settings').tap();
    Brightness drawn(Type screen) =>
        Theme.of($.tester.element(find.byType(screen))).brightness;
    // On a dark system, go light first so that "Dark" changes something.
    if (drawn(SettingsScreen) == Brightness.dark) await $('Light').tap();
    expect(drawn(SettingsScreen), Brightness.light);

    await $('Dark').tap();
    expect(drawn(SettingsScreen), Brightness.dark);
    await $.tester.pageBack();
    await $.pumpAndSettle();
    expect(drawn(ManageScreen), Brightness.dark);
  });
}
