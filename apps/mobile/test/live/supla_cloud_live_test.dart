@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/entities/state_kind.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';
import 'package:ostoja_mobile/use_cases/sign_in_with_password.dart';
import 'package:ostoja_mobile/use_cases/unlock_management.dart';

// Plain test(), not testWidgets: the widget binding would answer HTTP with 400.
// Never print the token, host, captions or ids; failures show status/kind only.
void main() {
  final token = Platform.environment['OSTOJA_LIVE_TOKEN'];
  final safeId = int.tryParse(
    Platform.environment['OSTOJA_LIVE_SAFE_CHANNEL_ID'] ?? '',
  );

  final email = Platform.environment['OSTOJA_LIVE_EMAIL'];
  final password = Platform.environment['OSTOJA_LIVE_PASSWORD'];

  late SuplaCloudRestClient client;
  late CloudAccount account;

  setUpAll(() {
    // --run-skipped ignores the tag skip, so require the token here.
    if (token == null || token.isEmpty) fail('OSTOJA_LIVE_TOKEN is not set');
    account = const DecodeCloudAccount()(token);
    client = SuplaCloudRestClient(account);
  });

  test('token-info grants the fourteen required scopes', () async {
    final scopes = await client.verify(account);
    expect(requiredScopes.length, 14);
    expect(requiredScopes.difference(scopes).isEmpty, isTrue);
  });

  test('schedules parse, every target kind is known', () async {
    final schedules = await _view(
      'schedules',
      client.cloudSchedules.listSchedules,
    );
    final raw = await _view('raw schedules', () => _rawSchedules(account));
    // The adapter drops a spelling it does not know; the raw list shows it.
    const kinds = {'channel', 'channelGroup', 'scene'};
    final unknownKinds = raw.where((r) => !kinds.contains(r['subjectType']));
    expect(
      unknownKinds.length,
      0,
      reason: 'raw schedules with a subjectType the adapter does not know',
    );
    final rawIds = {
      for (final r in raw)
        if (r['id'] is int) r['id'] as int,
    };
    final parsedIds = {for (final s in schedules) s.id};
    expect(
      rawIds.difference(parsedIds).length,
      0,
      reason: 'raw schedules the adapter dropped',
    );
    expect(
      parsedIds.difference(rawIds).length,
      0,
      reason: 'parsed schedules missing from the raw list',
    );
    // An enabled schedule with a future run shows the timestamp format parses.
    final withFutureRun = _enabledWithFutureRun(raw);
    if (withFutureRun.isEmpty) {
      markTestSkipped('no schedule is on with a future run; format unchecked');
      return;
    }
    final parsed = {for (final s in schedules) s.id: s};
    expect(
      withFutureRun.every((id) => parsed[id]?.nextRun != null),
      isTrue,
      reason: 'an enabled schedule with a future run has no nextRun',
    );
  });

  test('an unknown schedule id is a gone schedule, not a sign-out', () async {
    await expectLater(
      client.cloudSchedules.schedule(0),
      throwsA(
        isA<ActionRejected>().having(
          (e) => e.message,
          'message',
          'This schedule no longer exists.',
        ),
      ),
    );
  });

  test('scenes parse and every state is idle or running; none run', () async {
    final scenes = await client.scenes.listScenes();
    final bad = scenes.where(
      (s) => s.state is! SceneIdle && s.state is! SceneRunning,
    );
    expect(bad.length, 0, reason: 'scenes with another state');
  });

  test('group members parse into the kind of the group function', () async {
    final groups = await client.groups.listGroups();
    final wrong = <String, int>{};
    for (final g in groups) {
      final kind = g.function.kind;
      if (kind == StateKind.unsupported) continue;
      for (final m in g.members) {
        if (!_isKind(m.state, kind)) _count(wrong, g.function);
      }
    }
    expect(wrong, isEmpty, reason: 'group members of the wrong kind');
  });

  test('channel list and states parse with the adapter', () async {
    final channels = await client.listChannels();
    expect(channels.isNotEmpty, isTrue);
    final states = await client.channelStates({
      for (final c in channels) c.id: c.function,
    });
    expect(states.isNotEmpty, isTrue);
  });

  test('every channel state parses into the kind of its function', () async {
    final channels = await client.listChannels();
    final states = await client.channelStates({
      for (final c in channels) c.id: c.function,
    });
    final fromList = <String, int>{};
    final fromStates = <String, int>{};
    for (final c in channels) {
      final kind = c.function.kind;
      if (!_isKind(c.state, kind)) _count(fromList, c.function);
      final s = states[c.id];
      if (s != null && !_isKind(s.state, kind)) _count(fromStates, c.function);
    }
    expect(fromList, isEmpty, reason: 'listChannels: wrong kind by function');
    expect(
      fromStates,
      isEmpty,
      reason: 'channelStates: wrong kind by function',
    );
  });

  test(
    'thermostats parse with a mode and a schedule; no action sent',
    () async {
      // Read-only: a thermostat heats a real home, so nothing is sent to one.
      final channels = await client.listChannels();
      final thermostats = channels
          .where(
            (c) =>
                c.function == ChannelFunction.thermostat ||
                c.function == ChannelFunction.thermostatHeatCool,
          )
          .toList();
      if (thermostats.isEmpty) {
        markTestSkipped('the account has no thermostat');
        return;
      }
      final states = await client.channelStates({
        for (final c in thermostats) c.id: c.function,
      });
      final parsed = states.values
          .map((s) => s.state)
          .whereType<ThermostatState>()
          .where((s) => s.mode != null && s.scheduleRunning != null);
      expect(parsed.length, greaterThan(0), reason: 'no state with mode');
      expect(
        thermostats.where((c) => c.schedule != null).length,
        greaterThan(0),
        reason: 'no thermostat with a parsed schedule',
      );
      // Strict parse passed above; count flags only, never print a value.
      final withHeating = states.values
          .map((s) => s.state)
          .whereType<ThermostatState>()
          .where((s) => s.heating != null)
          .length;
      // ignore: avoid_print
      print('thermostats reporting heating: $withHeating');
      expect(withHeating, greaterThan(0), reason: 'no heating key sent');
    },
  );

  test('user icons of the account pass validation', () async {
    final channels = await client.listChannels();
    final ids = {
      for (final c in channels)
        if (c.userIconId != null) c.userIconId!,
    };
    if (ids.isEmpty) {
      markTestSkipped('no channel of the account has a user icon');
      return;
    }
    final icons = await client.userIcons(ids);
    expect(icons.keys.toSet().difference(ids).isEmpty, isTrue);
    final bad = icons.values.where(
      (i) => i.images.isEmpty || i.images.any((b) => !_isPng(b)),
    );
    expect(bad.length, 0, reason: 'icons without valid PNG images');
  });

  test('measurement-logs of a thermometer and a meter parse', () async {
    final channels = await client.listChannels();
    final since =
        DateTime.now()
            .subtract(const Duration(hours: 1))
            .millisecondsSinceEpoch ~/
        1000;
    var checked = 0;
    for (final function in [
      ChannelFunction.thermometer,
      ChannelFunction.electricityMeter,
    ]) {
      final match = channels.where((c) => c.function == function);
      if (match.isEmpty) continue;
      // Only a ServerError would fail here; values are never printed.
      await client.measurementLogs(
        match.first.id,
        function,
        afterTimestamp: since,
      );
      checked++;
    }
    if (checked == 0) {
      markTestSkipped('the account has no thermometer or electricity meter');
    }
  });

  test(
    'the safe roller shutter offers reveal, shut, stop and shutPartially',
    () async {
      if (safeId == null) {
        markTestSkipped('OSTOJA_LIVE_SAFE_CHANNEL_ID is not set');
        return;
      }
      // Read-only: no action is sent.
      final channels = await client.listChannels();
      final safe = channels.where((c) => c.id == safeId).toList();
      expect(safe.length, 1, reason: 'safe channel not found in the list');
      expect(
        safe.single.actions,
        containsAll([
          ActionKind.reveal,
          ActionKind.shut,
          ActionKind.stop,
          ActionKind.shutPartially,
        ]),
      );
    },
  );

  test('a valve parses to a ValveState with its four flags', () async {
    // Read-only: nothing is sent to the valve, and nothing is printed.
    final channels = await client.listChannels();
    final valves = channels.where((c) => c.function == ChannelFunction.valve);
    if (valves.isEmpty) {
      markTestSkipped('the account has no valve');
      return;
    }
    final valve = valves.first;
    expect(valve.actions, containsAll([ActionKind.open, ActionKind.close]));
    final state = valve.state;
    expect(state, isA<ValveState>());
    state as ValveState;
    expect(state.closed, isA<bool>());
    expect(state.manuallyClosed, isA<bool>());
    expect(state.flooding, isA<bool>());
    expect(state.motorProblem, isA<bool>());
  });

  // Management views: GETs only. The data is personal, so a failure shows the
  // view, counts, our own key names or the error's type, never a value.
  // The keys are those of design §3; the cloud sends each one even when its
  // value is null.
  final lists = [
    (
      view: 'devices',
      path: 'iodevices?include=channels,location,connected,state',
      keys: [
        'lastConnected',
        'lastIpv4',
        'regDate',
        'regIpv4',
        'location',
        'connected',
        'channels',
      ],
      read: () async => (await client.management.listDevices()).length,
    ),
    (
      view: 'locations',
      path: 'locations?include=iodevices,accessids',
      keys: ['ioDevices', 'accessIds'],
      read: () async => (await client.management.listLocations()).length,
    ),
    (
      view: 'client apps',
      path: 'client-apps?include=accessId,connected',
      keys: [
        'lastAccessDate',
        'lastAccessIpv4',
        'regDate',
        'regIpv4',
        'accessId',
        'connected',
      ],
      read: () async => (await client.management.listClientApps()).length,
    ),
    (
      view: 'access identifiers',
      path: 'accessids?include=locations,clientApps,activeNow',
      keys: [
        'activeFrom',
        'activeTo',
        'activeHours',
        'activeNow',
        'locations',
        'clientApps',
      ],
      read: () async => (await client.management.listAccessIds()).length,
    ),
    (
      view: 'notifications',
      path: 'notifications?include=accessIds',
      keys: ['title', 'body', 'accessIds'],
      read: () async => (await client.management.listNotifications()).length,
    ),
  ];
  const channelKeys = ['id', 'caption', 'functionId'];
  for (final (:view, :path, :keys, :read) in lists) {
    test('management: the $view read drops no entry or key', () async {
      final parsed = await _view(view, read);
      final raw = await _view('raw $view', () => _rawList(account, path));
      expect(parsed, raw.length, reason: '$view: parsed and raw counts');
      expect(_missing(raw, keys), isEmpty, reason: '$view: keys missing');
      if (view == 'devices') {
        final channels = [
          for (final d in raw)
            if (d['channels'] case final List<Object?> list) ...list,
        ];
        expect(
          _missing(channels, channelKeys),
          isEmpty,
          reason: 'device channels: keys missing',
        );
      }
      if (view == 'locations') {
        final channels = await _view(
          'raw channels',
          () => _rawList(account, 'channels'),
        );
        expect(
          _missing(channels, [...channelKeys, 'locationId']),
          isEmpty,
          reason: 'channels: keys missing',
        );
      }
    });
  }

  test('management: the account read parses and has its keys', () async {
    await _view('account', client.management.accountDetails);
    final raw = await _view(
      'raw account',
      () => _raw(account, 'users/current'),
    );
    expect(
      _missing(
        [raw],
        [
          'email',
          'timezone',
          'locale',
          'ioDevicesRegistrationEnabled',
          'clientsRegistrationEnabled',
        ],
      ),
      isEmpty,
      reason: 'account: keys missing',
    );
  });

  test('management: every linked item is in its own list', () async {
    final m = client.management;
    final devices = await _view('devices', m.listDevices);
    final locations = await _view('locations', m.listLocations);
    final apps = await _view('client apps', m.listClientApps);
    final accessIds = await _view('access identifiers', m.listAccessIds);
    final notifications = await _view('notifications', m.listNotifications);

    int missing(Iterable<int> linked, Iterable<int> listed) =>
        linked.toSet().difference(listed.toSet()).length;

    expect(
      {
        'devices': missing([
          for (final l in locations)
            for (final d in l.devices) d.id,
        ], devices.map((d) => d.id)),
        'locations': missing([
          for (final d in devices) ?d.location?.id,
          for (final a in accessIds)
            for (final l in a.locations) l.id,
        ], locations.map((l) => l.id)),
        'client apps': missing([
          for (final a in accessIds)
            for (final c in a.clientApps) c.id,
        ], apps.map((a) => a.id)),
        'access identifiers': missing([
          for (final l in locations)
            for (final a in l.accessIds) a.id,
          for (final a in apps) ?a.accessId?.id,
          for (final n in notifications)
            for (final a in n.recipients) a.id,
        ], accessIds.map((a) => a.id)),
      },
      {'devices': 0, 'locations': 0, 'client apps': 0, 'access identifiers': 0},
      reason: 'linked ids missing from their own list',
    );
  });

  test('management: every device channel is under its location', () async {
    final locations = await _view('locations', client.management.listLocations);
    final devices = await _view(
      'raw devices',
      () => _rawList(account, 'iodevices?include=channels'),
    );
    final under = {
      for (final l in locations) l.id: {for (final c in l.channels) c.id},
    };
    var checked = 0;
    var misplaced = 0;
    for (final device in devices) {
      if (device case {'channels': final List<Object?> channels}) {
        for (final channel in channels) {
          checked++;
          final found = switch (channel) {
            {'id': final int id, 'locationId': final int at} =>
              under[at]?.contains(id) ?? false,
            _ => false,
          };
          if (!found) misplaced++;
        }
      }
    }
    expect(checked > 0, isTrue, reason: 'no channel in the raw devices');
    expect(misplaced, 0, reason: 'channels not under their location');
  });

  test('STOP sent to the safe roller shutter is accepted', () async {
    if (safeId == null) {
      markTestSkipped('OSTOJA_LIVE_SAFE_CHANNEL_ID is not set');
      return;
    }
    final channels = await client.listChannels();
    final safe = channels.where((c) => c.id == safeId).toList();
    expect(safe.length, 1, reason: 'safe channel not found in the list');
    expect(
      safe.single.function == ChannelFunction.rollerShutter,
      isTrue,
      reason: 'safe channel is not a roller shutter; nothing was sent',
    );
    // execute completes only on a 2xx answer; the cloud answers STOP with 202.
    await client.execute(safeId, const Stop());
  });

  test(
    'e-mail sign-in mints one PAT per install and replaces it; no action sent',
    () async {
      if (email == null ||
          email.isEmpty ||
          password == null ||
          password.isEmpty) {
        // --run-skipped ignores skip:, so skip from inside the test.
        markTestSkipped('OSTOJA_LIVE_EMAIL / OSTOJA_LIVE_PASSWORD not set');
        return;
      }
      // Own session, so a failure anywhere below still removes the PATs.
      addTearDown(() => _deleteLivePats(email, password));
      final store = _LiveStore();
      final signIn = SuplaPasswordSignInClient(allowCleartext: false);
      addTearDown(signIn.close);
      final useCase = SignInWithPassword(
        signIn,
        store,
        const DecodeCloudAccount(),
        SaveAccessToken(_PerAccountVerifier(), store),
      );

      // An exception text may hold a cloud host, so only its type is shown.
      try {
        final first = await useCase(suplaCloud, email, password);
        expect(
          requiredScopes.difference(await _scopes(first)).isEmpty,
          isTrue,
          reason: 'the minted token lacks required scopes',
        );
        await useCase(suplaCloud, email, password);

        final session = await signIn.signIn(suplaCloud, email, password);
        final mine = (await signIn.personalTokens(session))
            .where((t) => t.name == _livePatName)
            .toList();
        expect(mine.length, 1, reason: 'expected exactly one live-test PAT');
      } on TestFailure {
        rethrow;
      } catch (e) {
        fail('e-mail sign-in failed with ${e.runtimeType}');
      }
    },
  );

  test(
    'unlock gives a session of this account that revoke ends; no change made',
    () async {
      if (email == null ||
          email.isEmpty ||
          password == null ||
          password.isEmpty) {
        markTestSkipped('OSTOJA_LIVE_EMAIL / OSTOJA_LIVE_PASSWORD not set');
        return;
      }
      final signIn = SuplaPasswordSignInClient(allowCleartext: false);
      addTearDown(signIn.close);

      // An exception text may hold a cloud host, so only its type is shown.
      try {
        final session = await UnlockManagement(signIn, account)(
          email,
          password,
        );
        // Ends the session if a check below fails; a second revoke is refused.
        addTearDown(() => signIn.revoke(session).catchError((_) {}));
        await signIn.revoke(session);

        // A bool: a matcher on the call would print the account id.
        var refused = false;
        try {
          await signIn.accountId(session.baseUrl, session.token);
        } on Unauthorized {
          refused = true;
        }
        expect(refused, isTrue, reason: 'the revoked token still works');
      } on TestFailure {
        rethrow;
      } catch (e) {
        fail('unlock failed with ${e.runtimeType}');
      }
    },
  );
}

/// The raw schedules list; no data reaches a message.
Future<List<Map<Object?, Object?>>> _rawSchedules(CloudAccount account) =>
    _rawList(account, 'schedules?include=subject,closestExecutions');

/// A raw list, one read-only GET.
Future<List<Map<Object?, Object?>>> _rawList(
  CloudAccount account,
  String path,
) async =>
    // Eager, so a wrong entry throws here and not where the list is read.
    List<Map<Object?, Object?>>.from(await _raw(account, path) as List);

/// A raw answer, one read-only GET.
Future<Object?> _raw(CloudAccount account, String path) async {
  final base = account.baseUrl.toString().replaceFirst(RegExp(r'/+$'), '');
  final httpClient = http.Client();
  try {
    final response = await httpClient.get(
      Uri.parse('$base/api/3/$path'),
      headers: {
        'Authorization': 'Bearer ${account.token}',
        'Accept': 'application/json',
      },
    );
    final view = path.split('?').first;
    expect(response.statusCode, 200, reason: 'raw $view not 200');
    return jsonDecode(response.body);
  } finally {
    httpClient.close();
  }
}

/// Which of [keys] some entry lacks. Only these names of ours are returned,
/// never a key or a value of the answer.
List<String> _missing(List<Object?> entries, List<String> keys) => [
  for (final key in keys)
    if (entries.any((e) => e is! Map || !e.containsKey(key))) key,
];

/// A failure shows the view and the error's type only: its text may hold the
/// host or a part of the answer.
Future<T> _view<T>(String view, Future<T> Function() read) async {
  try {
    return await read();
  } on TestFailure {
    rethrow;
  } catch (e) {
    fail('$view failed with ${e.runtimeType}');
  }
}

/// Ids of enabled schedules whose raw entry has a future `plannedTimestamp`.
Set<int> _enabledWithFutureRun(List<Map<Object?, Object?>> raw) {
  final now = DateTime.now();
  bool future(Object? v) {
    final at = switch (v) {
      String() => DateTime.tryParse(v),
      num() => DateTime.fromMillisecondsSinceEpoch((v * 1000).round()),
      _ => null,
    };
    return at != null && at.isAfter(now);
  }

  return {
    for (final r in raw)
      if (r['enabled'] == true &&
          r['id'] is int &&
          r['closestExecutions'] is Map &&
          ((r['closestExecutions'] as Map)['future'] as List?)?.any(
                (e) => e is Map && future(e['plannedTimestamp']),
              ) ==
              true)
        r['id'] as int,
  };
}

const _livePatName = 'Ostoja · live-test';

Future<void> _deleteLivePats(String email, String password) async {
  final signIn = SuplaPasswordSignInClient(allowCleartext: false);
  try {
    final session = await signIn.signIn(suplaCloud, email, password);
    for (final t in await signIn.personalTokens(session)) {
      if (t.name == _livePatName) {
        await signIn.deletePersonalToken(session, t.id);
      }
    }
  } catch (_) {
    // Best effort; the error text is never shown.
  } finally {
    signIn.close();
  }
}

Future<Set<String>> _scopes(CloudAccount account) async {
  final c = SuplaCloudRestClient(account);
  try {
    return await c.verify(account);
  } finally {
    c.close();
  }
}

class _PerAccountVerifier implements CloudAccountVerifier {
  @override
  Future<Set<String>> verify(CloudAccount account) => _scopes(account);
}

class _LiveStore implements AccessTokenStore {
  CloudAccount? _account;

  @override
  Future<String> installId() async => 'live-test';

  @override
  Future<CloudAccount?> load() async => _account;

  @override
  Future<void> save(CloudAccount account) async => _account = account;

  @override
  Future<void> clear() async => _account = null;
}

void _count(Map<String, int> counts, ChannelFunction f) =>
    counts[f.name] = (counts[f.name] ?? 0) + 1;

bool _isPng(List<int> b) =>
    b.length > 8 &&
    const [
      137,
      80,
      78,
      71,
      13,
      10,
      26,
      10,
    ].indexed.every((e) => b[e.$1] == e.$2);

bool _isKind(ChannelState s, StateKind kind) => switch (kind) {
  StateKind.switchKind => s is SwitchState,
  StateKind.light => s is LightState,
  StateKind.shutter => s is ShutterState,
  StateKind.thermostat => s is ThermostatState,
  StateKind.climate => s is ClimateState,
  StateKind.scalar => s is ScalarState,
  StateKind.binary => s is BinaryState,
  StateKind.tank => s is TankState,
  StateKind.electricityMeter => s is ElectricityMeterState,
  StateKind.impulseCounter => s is ImpulseCounterState,
  StateKind.valve => s is ValveState,
  StateKind.unsupported => s is UnsupportedState,
};
