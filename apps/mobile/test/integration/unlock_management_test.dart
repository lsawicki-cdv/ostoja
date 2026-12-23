import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/adapters/supla_password_sign_in_client.dart';
import 'package:ostoja_mobile/use_cases/unlock_management.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _email = 'user@example.test';
const _password = 'correct horse';

void main() {
  late FakeSuplaCloud cloud;
  late SuplaPasswordSignInClient client;
  late UnlockManagement unlock;

  setUp(() async {
    cloud = await FakeSuplaCloud.start(
      token: 'test-token',
      email: _email,
      password: _password,
    );
    client = SuplaPasswordSignInClient(allowCleartext: true);
    unlock = UnlockManagement(
      client,
      CloudAccount(baseUrl: Uri.parse(cloud.url), token: 'test-token'),
    );
  });

  tearDown(() async {
    client.close();
    await cloud.close();
  });

  test("the account's credentials unlock", () async {
    final session = await unlock(_email, _password);

    expect(session.token, isNot('test-token'));
    expect(session.expiresIn, const Duration(seconds: 1200));
  });

  test('a wrong password is refused', () async {
    await expectLater(
      unlock(_email, 'bad'),
      throwsA(
        isA<SignInRefused>().having(
          (e) => e.reason,
          'reason',
          SignInRefusal.wrongCredentials,
        ),
      ),
    );
  });
}
