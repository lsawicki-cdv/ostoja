import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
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

      testWidgets('headings are Space Grotesk 500, the rest Inter', (
        tester,
      ) async {
        late TextTheme text;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) {
                text = Theme.of(context).textTheme;
                return const SizedBox();
              },
            ),
          ),
        );
        final material = Typography.material2021().englishLike;
        for (final (name, style, sized, heading) in [
          ('displayLarge', text.displayLarge, material.displayLarge, true),
          ('displayMedium', text.displayMedium, material.displayMedium, true),
          ('displaySmall', text.displaySmall, material.displaySmall, true),
          ('headlineLarge', text.headlineLarge, material.headlineLarge, true),
          (
            'headlineMedium',
            text.headlineMedium,
            material.headlineMedium,
            true,
          ),
          ('headlineSmall', text.headlineSmall, material.headlineSmall, true),
          ('titleLarge', text.titleLarge, material.titleLarge, true),
          ('titleMedium', text.titleMedium, material.titleMedium, false),
          ('titleSmall', text.titleSmall, material.titleSmall, false),
          ('bodyLarge', text.bodyLarge, material.bodyLarge, false),
          ('bodyMedium', text.bodyMedium, material.bodyMedium, false),
          ('bodySmall', text.bodySmall, material.bodySmall, false),
          ('labelLarge', text.labelLarge, material.labelLarge, false),
          ('labelMedium', text.labelMedium, material.labelMedium, false),
          ('labelSmall', text.labelSmall, material.labelSmall, false),
        ]) {
          expect(
            style!.fontFamily,
            heading ? 'SpaceGrotesk' : 'Inter',
            reason: name,
          );
          if (heading) {
            expect(style.fontWeight, FontWeight.w500, reason: name);
          }
          expect(style.fontFamilyFallback, ['Inter', 'Roboto'], reason: name);
          expect(style.fontSize, sized!.fontSize, reason: name);
        }
      });

      testWidgets('only the bottom bar labels lose their letter spacing', (
        tester,
      ) async {
        const labels = ['One', 'Two'];
        // The first label is the selected one.
        Future<List<TextStyle>> drawn(ThemeData data, Widget home) async {
          await tester.pumpWidget(
            MaterialApp(key: UniqueKey(), theme: data, home: home),
          );
          return [
            for (final label in labels)
              tester
                  .renderObject<RenderParagraph>(find.text(label))
                  .text
                  .style!,
          ];
        }

        final bar = Scaffold(
          bottomNavigationBar: NavigationBar(
            destinations: [
              for (final label in labels)
                NavigationDestination(
                  icon: const Icon(Icons.tune),
                  label: label,
                ),
            ],
          ),
        );
        final ours = await drawn(theme, bar);
        final material = await drawn(
          theme.copyWith(navigationBarTheme: const NavigationBarThemeData()),
          bar,
        );
        for (final (i, style) in ours.indexed) {
          expect(style, material[i].copyWith(letterSpacing: 0));
          expect(style.fontFamily, 'Inter');
          expect(style.fontSize, 12);
          expect(style.fontWeight, FontWeight.w500);
        }
        expect(ours[0].color, theme.colorScheme.onSurface);
        expect(ours[1].color, theme.colorScheme.onSurfaceVariant);

        final rail = await drawn(
          theme,
          Scaffold(
            body: NavigationRail(
              selectedIndex: 0,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final label in labels)
                  NavigationRailDestination(
                    icon: const Icon(Icons.tune),
                    label: Text(label),
                  ),
              ],
            ),
          ),
        );
        for (final style in rail) {
          expect(style.letterSpacing, 0.5);
        }
      });

      // MaterialBanner replaces the ambient text style with the one it is given.
      testWidgets('the error banner text is Inter', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(body: ErrorBanner(message: 'failed')),
          ),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text('failed'),
        );
        expect(paragraph.text.style!.fontFamily, 'Inter');
        expect(paragraph.text.style!.color, theme.colorScheme.onErrorContainer);
      });
    });
  }

  test('iconBackdrop is the light scheme surfaceBright', () {
    expect(
      iconBackdrop(),
      ostojaTheme(Brightness.light).colorScheme.surfaceBright,
    );
  });

  group('programColour', () {
    final scheme = ostojaTheme(Brightness.light).colorScheme;

    test('gives the five fill and text pairs', () {
      final pairs = [
        (scheme.surfaceContainerHighest, scheme.onSurface),
        (scheme.primary, scheme.onPrimary),
        (scheme.tertiary, scheme.onTertiary),
        (scheme.secondary, scheme.onSecondary),
        (scheme.primaryContainer, scheme.onPrimaryContainer),
      ];
      for (var i = 0; i < pairs.length; i++) {
        final c = programColour(scheme, i);
        expect((c.fill, c.text), pairs[i], reason: 'program $i');
      }
    });

    test('repeats the pairs from 1 above 4', () {
      for (var i = 5; i < 14; i++) {
        expect(
          programColour(scheme, i),
          programColour(scheme, (i - 1) % 4 + 1),
          reason: 'program $i',
        );
      }
    });
  });
}
