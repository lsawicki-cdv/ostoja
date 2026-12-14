import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/entry/adapters/web/key_value_storage.dart';
import 'package:ostoja_mobile/entry/adapters/web/session_access_token_store.dart';

class _MemoryStorage implements KeyValueStorage {
  final values = <String, String>{};
  bool failRead = false;
  bool failWrite = false;

  @override
  String? read(String key) {
    if (failRead) throw StateError('blocked');
    return values[key];
  }

  @override
  void write(String key, String value) {
    if (failWrite) throw StateError('blocked');
    values[key] = value;
  }

  @override
  void delete(String key) => values.remove(key);
}

void main() {
  late _MemoryStorage session;
  late _MemoryStorage local;
  late SessionAccessTokenStore store;

  setUp(() {
    session = _MemoryStorage();
    local = _MemoryStorage();
    store = SessionAccessTokenStore(session, local);
  });

  final account = CloudAccount(
    baseUrl: Uri.parse('https://svr1.supla.org'),
    token: 'secret-token',
  );

  test('load returns null when nothing is stored', () async {
    expect(await store.load(), isNull);
  });

  test('save writes to the session storage only and load returns it', () async {
    await store.save(account);
    expect(session.values, {
      'ostoja.baseUrl': 'https://svr1.supla.org',
      'ostoja.token': 'secret-token',
    });
    expect(local.values, isEmpty);
    expect(await store.load(), account);
  });

  test('load returns null when only one value is stored', () async {
    session.values['ostoja.baseUrl'] = 'https://svr1.supla.org';
    expect(await store.load(), isNull);
  });

  test('clear deletes both and keeps the install id', () async {
    final id = await store.installId();
    await store.save(account);
    await store.clear();
    expect(session.values, isEmpty);
    expect(await store.load(), isNull);
    expect(local.values, {'ostoja.installId': id});
    expect(await store.installId(), id);
  });

  test('installId is 8 lowercase hex characters and stays the same', () async {
    final id = await store.installId();
    expect(id, matches(RegExp(r'^[0-9a-f]{8}$')));
    expect(await store.installId(), id);
    expect(session.values, isEmpty);
  });

  test('a storage that throws on write makes save throw', () async {
    session.failWrite = true;
    await expectLater(store.save(account), throwsStateError);
  });

  test('a storage that throws on read makes installId throw', () async {
    local.failRead = true;
    await expectLater(store.installId(), throwsStateError);
  });
}
