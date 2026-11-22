import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

void main() {
  for (final brightness in Brightness.values) {
    group('ostojaTheme($brightness)', () {
      final theme = ostojaTheme(brightness);

      test('is Material 3 with the Ostoja scheme', () {
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D74),
          brightness: brightness,
        );
        expect(theme.useMaterial3, isTrue);
        expect(theme.colorScheme, scheme);
        expect(theme.brightness, brightness);
      });

      test('cards have 12 dp corners and no elevation', () {
        final card = theme.cardTheme;
        expect(card.elevation, 0);
        expect(
          card.shape,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        );
        expect(card.color, theme.colorScheme.surfaceContainer);
      });

      test('themes segmented buttons and chips', () {
        expect(theme.segmentedButtonTheme.style, isNotNull);
        expect(theme.chipTheme.shape, isNotNull);
      });

      test('uses Typography.material2021', () {
        expect(theme.typography, Typography.material2021());
      });
    });
  }

  test('iconBackdrop is the light scheme surfaceBright', () {
    expect(
      iconBackdrop(),
      ostojaTheme(Brightness.light).colorScheme.surfaceBright,
    );
  });
}
