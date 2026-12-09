import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/entry/adapters/secure_access_token_store.dart';

void main() {
  late SecureAccessTokenStore store;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    store = SecureAccessTokenStore(const FlutterSecureStorage());
  });

  final account = CloudAccount(
    baseUrl: Uri.parse('https://svr1.supla.org'),
    token: 'secret-token',
  );

  test('load returns null when nothing is stored', () async {
    expect(await store.load(), isNull);
  });

  test('save then load returns the same account', () async {
    await store.save(account);
    expect(await store.load(), account);
  });

  test('clear removes the account', () async {
    await store.save(account);
    await store.clear();
    expect(await store.load(), isNull);
  });

  test('load returns null when only one value is stored', () async {
    FlutterSecureStorage.setMockInitialValues({
      'ostoja.baseUrl': 'https://svr1.supla.org',
    });
    expect(await store.load(), isNull);
  });

  test('installId is 8 lowercase hex characters and stays the same', () async {
    final id = await store.installId();
    expect(id, matches(RegExp(r'^[0-9a-f]{8}$')));
    expect(await store.installId(), id);
  });

  test(
    'installId is stored under ostoja.installId and survives clear',
    () async {
      final id = await store.installId();
      expect(
        await const FlutterSecureStorage().read(key: 'ostoja.installId'),
        id,
      );
      await store.save(account);
      await store.clear();
      expect(await store.installId(), id);
    },
  );
}
