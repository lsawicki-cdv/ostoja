import '../entities/theme_choice.dart';

/// Settings kept on the device; they survive sign-out.
abstract interface class SettingsStore {
  /// Null when nothing usable is stored.
  Future<ThemeChoice?> loadTheme();

  Future<void> saveTheme(ThemeChoice choice);
}
