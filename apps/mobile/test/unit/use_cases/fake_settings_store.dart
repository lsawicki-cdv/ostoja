import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/domain/repositories/settings_store.dart';

class FakeSettingsStore implements SettingsStore {
  ThemeChoice? theme;

  /// Thrown by every call while set.
  Object? error;

  @override
  Future<ThemeChoice?> loadTheme() async {
    if (error != null) throw error!;
    return theme;
  }

  @override
  Future<void> saveTheme(ThemeChoice choice) async {
    if (error != null) throw error!;
    theme = choice;
  }
}
