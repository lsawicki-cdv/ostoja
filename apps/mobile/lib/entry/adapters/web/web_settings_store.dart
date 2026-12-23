import '../../../domain/entities/theme_choice.dart';
import '../../../domain/repositories/settings_store.dart';
import 'key_value_storage.dart';

/// Keeps the settings in [local] storage, so they outlive the tab.
class WebSettingsStore implements SettingsStore {
  WebSettingsStore(this._local);

  static const _themeKey = 'ostoja.settings.theme';

  final KeyValueStorage _local;

  @override
  Future<ThemeChoice?> loadTheme() async =>
      ThemeChoice.values.asNameMap()[_local.read(_themeKey)];

  @override
  Future<void> saveTheme(ThemeChoice choice) async =>
      _local.write(_themeKey, choice.name);
}
