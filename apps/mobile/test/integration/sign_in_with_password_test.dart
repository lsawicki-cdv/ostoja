import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';
import 'package:ostoja_mobile/use_cases/sign_in_with_password.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _email = 'user@example.test';
const _password = 'correct horse';
const _installId = 'abcd1234';

class _Store implements AccessTokenStore {
  CloudAccount? account;

  @override
  Future<CloudAccount?> load() async => account;

  @override
  Future<void> save(CloudAccount a) async => account = a;

  @override
  Future<void> clear() async => account = null;

  @override
  Future<String> installId() async => _installId;
}

void main() {
  late FakeSuplaCloud cloud;
  late _Store store;
  late SuplaPasswordSignInClient client;

  setUp(() async {
    cloud = await FakeSuplaCloud.start(
      token: 'test-token',
      email: _email,
      password: _password,
    );
    store = _Store();
    client = SuplaPasswordSignInClient(allowCleartext: true);
  });

  tearDown(() async {
    client.close();
    await cloud.close();
  });

  Future<CloudAccount> signIn([String password = _password]) {
    final verifier = SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: 'unused'),
    );
    return SignInWithPassword(
      client,
      store,
      const DecodeCloudAccount(allowCleartext: true),
      SaveAccessToken(verifier, store),
    )(Uri.parse(cloud.url), _email, password);
  }

  Future<List<dynamic>> tokens() async {
    final r = await http.get(
      Uri.parse('${cloud.url}/_control/personal-tokens'),
    );
    return jsonDecode(r.body) as List<dynamic>;
  }

  Matcher refusal(SignInRefusal reason) =>
      throwsA(isA<SignInRefused>().having((e) => e.reason, 'reason', reason));

  test('full sign-in saves a PAT that lists channels', () async {
    final account = await signIn();

    expect(store.account, account);
    final channels = await SuplaCloudRestClient(account).listChannels();
    expect(channels, isNotEmpty);
    final list = await tokens();
    expect(list, hasLength(1));
    expect((list.single as Map)['name'], 'Ostoja · $_installId');
    final granted = await SuplaCloudRestClient(account).verify(account);
    expect(granted, requiredScopes);
    expect(granted, hasLength(14));
  });

  test('a token with the ten old scopes is refused and not stored', () async {
    final old = await FakeSuplaCloud.start(
      token: 'old-token',
      scopes: [
        'channels_r',
        'channels_rw',
        'channels_ea',
        'locations_r',
        'scenes_r',
        'scenes_ea',
        'channelgroups_r',
        'channelgroups_ea',
        'schedules_r',
        'schedules_rw',
      ],
    );
    addTearDown(old.close);
    final account = CloudAccount(
      baseUrl: Uri.parse(old.url),
      token: 'old-token',
    );

    await expectLater(
      SaveAccessToken(SuplaCloudRestClient(account), store)(account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'iodevices_r',
          'clientapps_r',
          'accessids_r',
          'account_r',
        }),
      ),
    );
    expect(store.account, isNull);
  });

  test('a second sign-in leaves one PAT and revokes the first', () async {
    final first = await signIn();
    final firstId = ((await tokens()).single as Map)['id'];

    final second = await signIn();

    final list = await tokens();
    expect(list, hasLength(1));
    expect((list.single as Map)['id'], isNot(firstId));
    await expectLater(
      SuplaCloudRestClient(first).listChannels(),
      throwsA(isA<Unauthorized>()),
    );
    expect(await SuplaCloudRestClient(second).listChannels(), isNotEmpty);
  });

  test('three wrong passwords lock the sign-in', () async {
    await expectLater(signIn('bad'), refusal(SignInRefusal.wrongCredentials));
    await expectLater(signIn('bad'), refusal(SignInRefusal.wrongCredentials));
    await expectLater(signIn('bad'), refusal(SignInRefusal.locked));
  });

  test('a disabled account is not confirmed', () async {
    final r = await http.post(
      Uri.parse('${cloud.url}/_control/account-disabled'),
    );
    expect(r.statusCode, 204);

    await expectLater(signIn(), refusal(SignInRefusal.notConfirmed));
  });
}
