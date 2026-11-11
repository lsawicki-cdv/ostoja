import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/use_cases/sign_out.dart';

class _Store implements AccessTokenStore {
  CloudAccount? saved = CloudAccount(
    baseUrl: Uri.parse('https://cloud.example'),
    token: 'test-token',
  );

  @override
  Future<CloudAccount?> load() async => saved;
  @override
  Future<void> save(CloudAccount account) async => saved = account;
  @override
  Future<void> clear() async => saved = null;
}

void main() {
  test('clears the store', () async {
    final store = _Store();
    await SignOut(store)();
    expect(store.saved, isNull);
  });
}
