import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/disable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/enable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/list_cloud_schedules.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';
import 'package:ostoja_mobile/use_cases/sign_in_with_password.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _token = 'test-token';
const _email = 'user@example.test';
const _password = 'correct horse';

class _Store implements AccessTokenStore {
  CloudAccount? account;

  @override
  Future<CloudAccount?> load() async => account;

  @override
  Future<void> save(CloudAccount a) async => account = a;

  @override
  Future<void> clear() async => account = null;

  @override
  Future<String> installId() async => 'abcd1234';
}

Matcher _rejected(String message) =>
    throwsA(isA<ActionRejected>().having((e) => e.message, 'message', message));

void main() {
  late FakeSuplaCloud cloud;

  tearDown(() => cloud.close());

  Future<SuplaCloudRestClient> start({List<String>? scopes}) async {
    cloud = await FakeSuplaCloud.start(token: _token, scopes: scopes);
    return SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token),
    );
  }

  Future<CloudSchedule> find(SuplaCloudRestClient c, String caption) async =>
      (await ListCloudSchedules(
        c.cloudSchedules,
      )()).firstWhere((s) => s.caption == caption);

  Future<Map<String, Object?>> raw(int id) async {
    final r = await http.get(
      Uri.parse('${cloud.url}/api/3/schedules/$id'),
      headers: {'Authorization': 'Bearer $_token'},
    );
    return jsonDecode(r.body) as Map<String, Object?>;
  }

  test('lists the hand-made schedules with their targets', () async {
    final client = await start();
    final list = await ListCloudSchedules(client.cloudSchedules)();
    final byCaption = {for (final s in list) s.caption: s};

    expect(
      byCaption.keys,
      containsAll([
        'Hand-made daily schedule',
        'Hand-made shutter schedule',
        'Hand-made off schedule',
        'Hand-made expired schedule',
        'Hand-made blocked schedule',
        'Hand-made rigid schedule',
      ]),
    );
    final daily = byCaption['Hand-made daily schedule']!;
    expect(daily.enabled, isTrue);
    expect(daily.mode, CloudScheduleMode.daily);
    expect(daily.target.kind, ScheduleTargetKind.channel);
    expect(daily.nextRun, isNotNull);
    final shutter = byCaption['Hand-made shutter schedule']!;
    expect(shutter.target.kind, ScheduleTargetKind.group);
    expect(shutter.lastRunFailed, isTrue);
    final off = byCaption['Hand-made off schedule']!;
    expect(off.enabled, isFalse);
    expect(off.target.kind, ScheduleTargetKind.scene);
    expect(off.target.caption, 'Hand-made idle scene');
    expect(off.nextRun, isNull);
  });

  test('turn on shows a next run, turn off turns it off', () async {
    final client = await start();
    var s = await find(client, 'Hand-made off schedule');
    await EnableCloudSchedule(client.cloudSchedules)(s);

    s = await find(client, 'Hand-made off schedule');
    expect(s.enabled, isTrue);
    expect(s.nextRun, isNotNull);

    await DisableCloudSchedule(client.cloudSchedules)(s);
    s = await find(client, 'Hand-made off schedule');
    expect(s.enabled, isFalse);
    expect(s.nextRun, isNull);
  });

  test('turning off the shutter schedule changes nothing else', () async {
    final client = await start();
    final s = await find(client, 'Hand-made shutter schedule');
    final before = await raw(s.id);

    await DisableCloudSchedule(client.cloudSchedules)(s);

    final after = await raw(s.id);
    expect(after['enabled'], isFalse);
    for (final k in [
      'caption',
      'mode',
      'config',
      'dateStart',
      'dateEnd',
      'retry',
    ]) {
      expect(after[k], before[k], reason: k);
    }
    expect(before['dateEnd'], isNotNull);
  });

  test('expired, blocked and rigid schedules say why', () async {
    final client = await start();
    final enable = EnableCloudSchedule(client.cloudSchedules);

    final expired = await find(client, 'Hand-made expired schedule');
    await expectLater(
      enable(expired),
      _rejected('The cloud left it off: it has no future run.'),
    );
    expect((await find(client, 'Hand-made expired schedule')).enabled, isFalse);

    await expectLater(
      enable(await find(client, 'Hand-made blocked schedule')),
      _rejected('The cloud refused to turn it on.'),
    );

    await expectLater(
      DisableCloudSchedule(client.cloudSchedules)(
        await find(client, 'Hand-made rigid schedule'),
      ),
      _rejected(
        'The cloud refused to change this schedule. '
        'Turn it off in Supla Cloud.',
      ),
    );
    expect((await find(client, 'Hand-made rigid schedule')).enabled, isTrue);
  });

  test('an unknown id no longer exists', () async {
    final client = await start();
    const gone = 987654;
    CloudSchedule schedule({required bool enabled}) => CloudSchedule(
      id: gone,
      target: const ScheduleTarget(kind: ScheduleTargetKind.scene, id: 1),
      mode: CloudScheduleMode.once,
      enabled: enabled,
      lastRunFailed: false,
    );
    const message = 'This schedule no longer exists.';

    await expectLater(
      EnableCloudSchedule(client.cloudSchedules)(schedule(enabled: false)),
      _rejected(message),
    );
    await expectLater(
      DisableCloudSchedule(client.cloudSchedules)(schedule(enabled: true)),
      _rejected(message),
    );
  });

  test('a token with the eight old scopes is Unauthorized', () async {
    final client = await start(
      scopes: [
        'channels_r',
        'channels_rw',
        'channels_ea',
        'locations_r',
        'scenes_r',
        'scenes_ea',
        'channelgroups_r',
        'channelgroups_ea',
      ],
    );
    await expectLater(
      client.cloudSchedules.listSchedules(),
      throwsA(isA<Unauthorized>()),
    );
    await expectLater(
      client.cloudSchedules.enable(1),
      throwsA(isA<Unauthorized>()),
    );
    await expectLater(
      client.cloudSchedules.disable(1),
      throwsA(isA<Unauthorized>()),
    );
  });

  test('a PAT minted by e-mail sign-in works on the schedules', () async {
    cloud = await FakeSuplaCloud.start(
      token: _token,
      email: _email,
      password: _password,
    );
    final store = _Store();
    final signInClient = SuplaPasswordSignInClient(allowCleartext: true);
    addTearDown(signInClient.close);
    final verifier = SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: 'unused'),
    );
    final account = await SignInWithPassword(
      signInClient,
      store,
      const DecodeCloudAccount(allowCleartext: true),
      SaveAccessToken(verifier, store),
    )(Uri.parse(cloud.url), _email, _password);
    final client = SuplaCloudRestClient(account);

    var s = await find(client, 'Hand-made off schedule');
    await EnableCloudSchedule(client.cloudSchedules)(s);
    s = await find(client, 'Hand-made off schedule');
    expect(s.enabled, isTrue);
    await DisableCloudSchedule(client.cloudSchedules)(s);
  });
}
