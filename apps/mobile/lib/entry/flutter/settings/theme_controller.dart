import 'package:flutter/foundation.dart';

import '../../../domain/entities/theme_choice.dart';
import '../../../use_cases/load_theme.dart';
import '../../../use_cases/save_theme.dart';

/// The user's theme choice; a new one applies before it is saved.
class ThemeController extends ChangeNotifier {
  ThemeController({required this.loadTheme, required this.saveTheme});

  final LoadTheme loadTheme;
  final SaveTheme saveTheme;

  ThemeChoice _choice = ThemeChoice.system;
  String? _error;
  int _saves = 0;
  bool _disposed = false;

  ThemeChoice get choice => _choice;

  /// Set while the last save failed.
  String? get error => _error;

  Future<void> load() async {
    _choice = await loadTheme();
    _notify();
  }

  Future<void> choose(ThemeChoice choice) async {
    _choice = choice;
    _notify();
    final save = ++_saves;
    String? error;
    try {
      await saveTheme(choice);
    } on Object {
      error = 'Could not save this setting.';
    }
    // Only the newest save says whether the choice is kept.
    if (save != _saves || error == _error) return;
    _error = error;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
