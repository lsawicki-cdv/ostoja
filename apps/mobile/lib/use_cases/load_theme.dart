import '../domain/entities/theme_choice.dart';
import '../domain/repositories/settings_store.dart';

class LoadTheme {
  const LoadTheme(this._settings);

  final SettingsStore _settings;

  /// Never throws: the first screen waits for this.
  Future<ThemeChoice> call() async {
    try {
      return await _settings.loadTheme() ?? ThemeChoice.system;
    } catch (_) {
      return ThemeChoice.system;
    }
  }
}
