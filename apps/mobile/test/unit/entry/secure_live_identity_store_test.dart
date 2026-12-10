import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/entry/adapters/secure_live_identity_store.dart';

void main() {
  const storage = FlutterSecureStorage();
  late SecureLiveIdentityStore store;

  final guid = Uint8List.fromList(List.generate(16, (i) => i));
  final authKey = Uint8List.fromList(List.generate(16, (i) => 100 + i));
  final identity = LiveIdentity(
    host: 'svr1.supla.org',
    email: 'user@example.com',
    guid: guid,
    authKey: authKey,
  );

  Map<String, String> stored() => {
    'ostoja.live.host': 'svr1.supla.org',
    'ostoja.live.email': 'user@example.com',
    'ostoja.live.guid': base64.encode(guid),
    'ostoja.live.authKey': base64.encode(authKey),
  };

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    store = SecureLiveIdentityStore(storage);
  });

  test('loadIdentity returns null when nothing is stored', () async {
    expect(await store.loadIdentity(), isNull);
  });

  test('save then load round-trips', () async {
    await store.saveIdentity(identity);
    final loaded = await store.loadIdentity();
    expect(loaded!.host, 'svr1.supla.org');
    expect(loaded.email, 'user@example.com');
    expect(loaded.guid, guid);
    expect(loaded.authKey, authKey);
  });

  test(
    'save writes exactly the four keys, GUID and AuthKey in base64',
    () async {
      await store.saveIdentity(identity);
      expect(await storage.readAll(), stored());
    },
  );

  test('clear deletes all four keys', () async {
    await store.saveIdentity(identity);
    await store.clearIdentity();
    expect(await storage.readAll(), isEmpty);
    expect(await store.loadIdentity(), isNull);
  });

  for (final key in stored().keys) {
    test('load returns null when $key is missing', () async {
      FlutterSecureStorage.setMockInitialValues(stored()..remove(key));
      expect(await store.loadIdentity(), isNull);
    });
  }

  for (final key in ['ostoja.live.guid', 'ostoja.live.authKey']) {
    test('load returns null when $key is not 16 bytes', () async {
      FlutterSecureStorage.setMockInitialValues(
        stored()..[key] = base64.encode(Uint8List(15)),
      );
      expect(await store.loadIdentity(), isNull);
    });

    test('load returns null when $key is not base64', () async {
      FlutterSecureStorage.setMockInitialValues(stored()..[key] = '!!!');
      expect(await store.loadIdentity(), isNull);
    });
  }

  test('install id and token keys are untouched', () async {
    final others = {
      'ostoja.installId': 'abcd1234',
      'ostoja.baseUrl': 'https://svr1.supla.org',
      'ostoja.token': 'secret-token',
    };
    FlutterSecureStorage.setMockInitialValues(others);
    await store.saveIdentity(identity);
    await store.clearIdentity();
    expect(await storage.readAll(), others);
  });
}
