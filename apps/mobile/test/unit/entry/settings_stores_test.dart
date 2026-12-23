import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/domain/repositories/settings_store.dart';
import 'package:ostoja_mobile/entry/adapters/secure_settings_store.dart';
import 'package:ostoja_mobile/entry/adapters/web/key_value_storage.dart';
import 'package:ostoja_mobile/entry/adapters/web/web_settings_store.dart';

class _MemoryStorage implements KeyValueStorage {
  final values = <String, String>{};

  @override
  String? read(String key) => values[key];

  @override
  void write(String key, String value) => values[key] = value;

  @override
  void delete(String key) => values.remove(key);
}

const _key = 'ostoja.settings.theme';

void main() {
  const secure = FlutterSecureStorage();
  final web = _MemoryStorage();

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    web.values.clear();
  });

  final stores =
      <
        (
          String,
          SettingsStore,
          Future<Map<String, String>> Function(),
          Future<void> Function(String),
        )
      >[
        (
          'SecureSettingsStore',
          SecureSettingsStore(secure),
          secure.readAll,
          (value) => secure.write(key: _key, value: value),
        ),
        (
          'WebSettingsStore',
          WebSettingsStore(web),
          () async => web.values,
          (value) async => web.write(_key, value),
        ),
      ];

  for (final (name, store, stored, put) in stores) {
    test('$name returns null when nothing is stored', () async {
      expect(await store.loadTheme(), isNull);
    });

    for (final choice in ThemeChoice.values) {
      test('$name writes and reads ${choice.name}', () async {
        await store.saveTheme(choice);
        expect(await stored(), {_key: choice.name});
        expect(await store.loadTheme(), choice);
      });
    }

    test('$name returns null for an unknown value', () async {
      await put('sepia');
      expect(await store.loadTheme(), isNull);
    });
  }
}
