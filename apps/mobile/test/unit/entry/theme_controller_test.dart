import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/entry/flutter/settings/theme_controller.dart';
import 'package:ostoja_mobile/use_cases/load_theme.dart';
import 'package:ostoja_mobile/use_cases/save_theme.dart';

import '../use_cases/fake_settings_store.dart';

/// Holds every save until [gate] completes.
class _GatedStore extends FakeSettingsStore {
  final gate = Completer<void>();

  @override
  Future<void> saveTheme(ThemeChoice choice) async {
    await gate.future;
    await super.saveTheme(choice);
  }
}

/// Each save ends when the test completes its entry in [saves].
class _ManualStore extends FakeSettingsStore {
  final saves = <Completer<void>>[];

  @override
  Future<void> saveTheme(ThemeChoice choice) {
    saves.add(Completer<void>());
    return saves.last.future;
  }
}

ThemeController _controller(FakeSettingsStore store) =>
    ThemeController(loadTheme: LoadTheme(store), saveTheme: SaveTheme(store));

void main() {
  late FakeSettingsStore store;

  setUp(() => store = FakeSettingsStore());

  test('starts at system; load takes the stored choice', () async {
    store.theme = ThemeChoice.dark;
    final controller = _controller(store);
    addTearDown(controller.dispose);
    expect(controller.choice, ThemeChoice.system);
    var notified = 0;
    controller.addListener(() => notified++);
    await controller.load();
    expect(controller.choice, ThemeChoice.dark);
    expect(notified, 1);
  });

  test('choose notifies before the save ends', () async {
    final gated = _GatedStore();
    final controller = _controller(gated);
    addTearDown(controller.dispose);
    final seen = <ThemeChoice>[];
    controller.addListener(() => seen.add(controller.choice));
    final saving = controller.choose(ThemeChoice.light);
    expect(seen, [ThemeChoice.light]);
    expect(gated.theme, isNull);
    gated.gate.complete();
    await saving;
    expect(gated.theme, ThemeChoice.light);
    expect(controller.error, isNull);
  });

  test('a failed save keeps the choice until the next good save', () async {
    final controller = _controller(store);
    addTearDown(controller.dispose);
    store.error = StateError('no storage');
    var notified = 0;
    controller.addListener(() => notified++);
    await controller.choose(ThemeChoice.dark);
    expect(controller.choice, ThemeChoice.dark);
    expect(controller.error, 'Could not save this setting.');
    expect(notified, 2);
    store.error = null;
    await controller.choose(ThemeChoice.light);
    expect(controller.error, isNull);
    expect(store.theme, ThemeChoice.light);
  });

  for (final newestFails in [false, true]) {
    test('the newest save sets the error, failed: $newestFails', () async {
      final manual = _ManualStore();
      final controller = _controller(manual);
      addTearDown(controller.dispose);
      final older = controller.choose(ThemeChoice.dark);
      final newest = controller.choose(ThemeChoice.light);
      void end(int save, {required bool fails}) => fails
          ? manual.saves[save].completeError(StateError('no storage'))
          : manual.saves[save].complete();
      end(1, fails: newestFails);
      await newest;
      end(0, fails: !newestFails);
      await older;
      expect(
        controller.error,
        newestFails ? 'Could not save this setting.' : isNull,
      );
    });
  }

  test('nothing is notified after dispose', () async {
    final gated = _GatedStore()..theme = ThemeChoice.dark;
    final controller = _controller(gated);
    var notified = 0;
    controller.addListener(() => notified++);
    final saving = controller.choose(ThemeChoice.light);
    final loading = controller.load();
    controller.dispose();
    gated.gate.completeError(StateError('no storage'));
    // A notify after dispose throws.
    await Future.wait([saving, loading]);
    expect(notified, 1);
  });
}
