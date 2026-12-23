import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/entry/flutter/settings/settings_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/theme_controller.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/use_cases/load_theme.dart';
import 'package:ostoja_mobile/use_cases/save_theme.dart';

import '../unit/use_cases/fake_settings_store.dart';

void main() {
  late FakeSettingsStore store;
  late ThemeController controller;

  setUp(() {
    store = FakeSettingsStore();
    controller = ThemeController(
      loadTheme: LoadTheme(store),
      saveTheme: SaveTheme(store),
    );
  });

  tearDown(() => controller.dispose());

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(home: SettingsScreen(controller: controller)),
  );

  ThemeChoice? selected(WidgetTester tester) => tester
      .widget<RadioGroup<ThemeChoice>>(find.byType(RadioGroup<ThemeChoice>))
      .groupValue;

  testWidgets('one section with the three choices', (tester) async {
    await pump(tester);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    for (final label in ['Follow the system', 'Light', 'Dark']) {
      expect(
        find.widgetWithText(RadioListTile<ThemeChoice>, label),
        findsOneWidget,
      );
    }
    expect(selected(tester), ThemeChoice.system);
    expect(find.byType(WideCap), findsOneWidget);
  });

  testWidgets('a tap selects at once and saves', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(selected(tester), ThemeChoice.dark);
    expect(store.theme, ThemeChoice.dark);
    expect(find.text('Could not save this setting.'), findsNothing);
  });

  testWidgets('a failed save keeps the choice and says so', (tester) async {
    store.error = StateError('no storage');
    await pump(tester);
    await tester.tap(find.text('Light'));
    await tester.pump();
    expect(selected(tester), ThemeChoice.light);
    expect(find.text('Could not save this setting.'), findsOneWidget);
    store.error = null;
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(find.text('Could not save this setting.'), findsNothing);
  });
}
