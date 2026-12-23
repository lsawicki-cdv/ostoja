import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/theme_choice.dart';
import '../../domain/repositories/settings_store.dart';

/// Keeps the settings in secure storage, beside the account.
class SecureSettingsStore implements SettingsStore {
  SecureSettingsStore(this._storage);

  static const _themeKey = 'ostoja.settings.theme';

  final FlutterSecureStorage _storage;

  @override
  Future<ThemeChoice?> loadTheme() async {
    final stored = await _storage.read(key: _themeKey);
    return ThemeChoice.values.asNameMap()[stored];
  }

  @override
  Future<void> saveTheme(ThemeChoice choice) =>
      _storage.write(key: _themeKey, value: choice.name);
}
