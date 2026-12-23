import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/use_cases/load_theme.dart';
import 'package:ostoja_mobile/use_cases/save_theme.dart';

import 'fake_settings_store.dart';

void main() {
  late FakeSettingsStore store;

  setUp(() => store = FakeSettingsStore());

  test('LoadTheme returns the stored choice', () async {
    store.theme = ThemeChoice.dark;
    expect(await LoadTheme(store)(), ThemeChoice.dark);
  });

  test('LoadTheme returns system when none is stored', () async {
    expect(await LoadTheme(store)(), ThemeChoice.system);
  });

  test('LoadTheme returns system when the store throws', () async {
    store
      ..theme = ThemeChoice.dark
      ..error = StateError('blocked');
    expect(await LoadTheme(store)(), ThemeChoice.system);
  });

  test('SaveTheme writes the choice', () async {
    await SaveTheme(store)(ThemeChoice.light);
    expect(store.theme, ThemeChoice.light);
  });

  test('SaveTheme passes an error on', () async {
    store.error = StateError('blocked');
    await expectLater(SaveTheme(store)(ThemeChoice.light), throwsStateError);
  });
}
