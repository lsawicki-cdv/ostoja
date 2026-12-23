import '../domain/entities/theme_choice.dart';
import '../domain/repositories/settings_store.dart';

class SaveTheme {
  const SaveTheme(this._settings);

  final SettingsStore _settings;

  Future<void> call(ThemeChoice choice) => _settings.saveTheme(choice);
}
