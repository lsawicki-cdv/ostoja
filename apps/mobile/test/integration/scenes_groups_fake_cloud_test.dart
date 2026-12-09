import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/execute_group_action.dart';
import 'package:ostoja_mobile/use_cases/interrupt_scene.dart';
import 'package:ostoja_mobile/use_cases/run_scene.dart';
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

void main() {
  late FakeSuplaCloud cloud;

  tearDown(() => cloud.close());

  Future<SuplaCloudRestClient> start({List<String>? scopes}) async {
    cloud = await FakeSuplaCloud.start(token: _token, scopes: scopes);
    return SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token),
    );
  }

  Future<Scene> scene(SuplaCloudRestClient c, String caption) async =>
      (await c.scenes.listScenes()).firstWhere((s) => s.caption == caption);

  test('run, 409 while running, interrupt', () async {
    final client = await start();
    final scenes = await client.scenes.listScenes();
    expect(scenes.map((s) => s.caption), contains('Hand-made idle scene'));
    expect(
      scenes.map((s) => s.caption),
      isNot(contains('Hand-made hidden scene')),
    );

    var s = await scene(client, 'Hand-made idle scene');
    expect(s.state, isA<SceneIdle>());
    await RunScene(client.scenes)(s);

    s = await scene(client, 'Hand-made idle scene');
    expect(s.state, isA<SceneRunning>());
    await expectLater(
      client.scenes.execute(s.id),
      throwsA(
        isA<ActionRejected>().having(
          (e) => e.message,
          'message',
          'The scene is running or cannot run now.',
        ),
      ),
    );

    await InterruptScene(client.scenes)(s);
    expect(
      (await scene(client, 'Hand-made idle scene')).state,
      isA<SceneIdle>(),
    );
  });

  test('a group action turns on every member', () async {
    final client = await start();
    final groups = await client.groups.listGroups();
    expect(groups.map((g) => g.caption), contains('Hand-made switch group'));
    expect(
      groups.map((g) => g.caption),
      isNot(contains('Hand-made hidden group')),
    );

    var g = groups.firstWhere((g) => g.caption == 'Hand-made switch group');
    expect(g.members, hasLength(3));
    await ExecuteGroupAction(client.groups)(g, const TurnOn());

    g = (await client.groups.listGroups()).firstWhere(
      (x) => x.caption == 'Hand-made switch group',
    );
    expect(g.members.map((m) => (m.state as SwitchState).on), [
      true,
      true,
      true,
    ]);

    final channels = await client.listChannels();
    final functions = {for (final c in channels) c.id: c.function};
    final states = await client.channelStates(functions);
    for (final m in g.members) {
      expect((states[m.channelId]!.state as SwitchState).on, isTrue);
    }
  });

  test('a four-scope token is Unauthorized on the new routes', () async {
    final client = await start(
      scopes: ['channels_r', 'channels_rw', 'channels_ea', 'locations_r'],
    );
    await expectLater(client.scenes.listScenes(), throwsA(isA<Unauthorized>()));
    await expectLater(client.groups.listGroups(), throwsA(isA<Unauthorized>()));
    await expectLater(client.scenes.execute(1), throwsA(isA<Unauthorized>()));
    await expectLater(client.scenes.interrupt(1), throwsA(isA<Unauthorized>()));
    await expectLater(
      client.groups.execute(1, const TurnOn()),
      throwsA(isA<Unauthorized>()),
    );
  });

  test('a PAT minted by e-mail sign-in works on every route', () async {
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

    final channels = await client.listChannels();
    expect(channels, isNotEmpty);
    expect(
      await client.channelStates({for (final c in channels) c.id: c.function}),
      isNotEmpty,
    );
    expect(await client.scenes.listScenes(), isNotEmpty);
    final s = await scene(client, 'Hand-made idle scene');
    await client.scenes.execute(s.id);
    await client.scenes.interrupt(s.id);
    final g = (await client.groups.listGroups()).firstWhere(
      (g) => g.caption == 'Hand-made switch group',
    );
    await ExecuteGroupAction(client.groups)(g, const TurnOff());
  });
}
