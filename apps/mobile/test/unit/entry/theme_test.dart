import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

import '../../contrast.dart';

void main() {
  for (final brightness in Brightness.values) {
    group('ostojaTheme($brightness)', () {
      final theme = ostojaTheme(brightness);

      final seeded = ColorScheme.fromSeed(
        seedColor: const Color(0xFF1F4D3A),
        brightness: brightness,
      );
      final light = brightness == Brightness.light;
      final barColour = Color(light ? 0xFF1F4D3A : 0xFF163828);

      test('is Material 3 with the Ostoja scheme', () {
        const white = Color(0xFFFFFFFF);
        const paper = Color(0xFFF4F2EC);
        final scheme = light
            ? seeded.copyWith(
                primary: const Color(0xFF1F4D3A),
                onPrimary: white,
                secondaryContainer: const Color(0xFFDCE8E1),
                onSecondaryContainer: const Color(0xFF163828),
                surface: paper,
                onSurface: const Color(0xFF1B1F1D),
                onSurfaceVariant: const Color(0xFF5B625E),
                surfaceContainerLow: white,
                surfaceContainer: white,
                surfaceContainerHigh: white,
                surfaceContainerLowest: paper,
              )
            : seeded;
        expect(theme.useMaterial3, isTrue);
        expect(theme.colorScheme, scheme);
        expect(theme.brightness, brightness);
      });

      test('cards have 12 dp corners, an outline and no elevation', () {
        final card = theme.cardTheme;
        expect(card.elevation, 0);
        expect(
          card.shape,
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        );
        expect(card.color, theme.colorScheme.surfaceContainer);
      });

      testWidgets('the app bar is green with white, also when scrolled under', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              appBar: AppBar(
                title: const Text('Title'),
                actions: [
                  IconButton(icon: const Icon(Icons.refresh), onPressed: () {}),
                ],
              ),
              body: ListView(children: const [SizedBox(height: 2000)]),
            ),
          ),
        );
        Material bar() => tester.widget<Material>(
          find
              .descendant(
                of: find.byType(AppBar),
                matching: find.byType(Material),
              )
              .first,
        );
        Color? colourOf(Finder text) => tester
            .renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            )
            .text
            .style!
            .color;
        void check() {
          expect(bar().color, barColour);
          // A tint would change the colour under the elevation.
          expect(bar().surfaceTintColor, Colors.transparent);
          expect(colourOf(find.text('Title')), Colors.white);
          expect(colourOf(find.byIcon(Icons.refresh)), Colors.white);
        }

        check();
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(bar().elevation, greaterThan(0));
        check();
        final overlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        );
        expect(overlay.value.statusBarIconBrightness, Brightness.light);
      });

      test('text keeps 4.5:1', () {
        final s = theme.colorScheme;
        final surfaces = {
          'surface': s.surface,
          'surfaceContainerLowest': s.surfaceContainerLowest,
          'surfaceContainerLow': s.surfaceContainerLow,
          'surfaceContainer': s.surfaceContainer,
          'surfaceContainerHigh': s.surfaceContainerHigh,
        };
        final pairs = [
          ('onPrimary', s.onPrimary, s.primary),
          (
            'onSecondaryContainer',
            s.onSecondaryContainer,
            s.secondaryContainer,
          ),
          for (final MapEntry(:key, :value) in surfaces.entries) ...[
            ('onSurface on $key', s.onSurface, value),
            ('onSurfaceVariant on $key', s.onSurfaceVariant, value),
          ],
          ('onSurface on Highest', s.onSurface, s.surfaceContainerHighest),
          ('primary on surface', s.primary, s.surface),
          ('primary on surfaceContainer', s.primary, s.surfaceContainer),
          // Dialog buttons.
          ('primary on High', s.primary, s.surfaceContainerHigh),
          (
            'app bar',
            theme.appBarTheme.foregroundColor!,
            theme.appBarTheme.backgroundColor!,
          ),
        ];
        for (final (name, text, surface) in pairs) {
          expect(
            contrast(text, surface),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
      });

      test('themes segmented buttons and chips', () {
        expect(theme.segmentedButtonTheme.style, isNotNull);
        expect(theme.chipTheme.shape, isNotNull);
      });

      test('uses Typography.material2021 of its scheme', () {
        expect(
          theme.typography,
          Typography.material2021(colorScheme: theme.colorScheme),
        );
      });

      testWidgets('text is onSurface', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: const Scaffold(body: Text('plain')),
          ),
        );
        final onSurface = theme.colorScheme.onSurface;
        expect(
          tester
              .renderObject<RenderParagraph>(find.text('plain'))
              .text
              .style!
              .color,
          onSurface,
        );
        final text = Theme.of(tester.element(find.text('plain'))).textTheme;
        for (final (name, style) in [
          ('displayLarge', text.displayLarge),
          ('displayMedium', text.displayMedium),
          ('displaySmall', text.displaySmall),
          ('headlineLarge', text.headlineLarge),
          ('headlineMedium', text.headlineMedium),
          ('headlineSmall', text.headlineSmall),
          ('titleLarge', text.titleLarge),
          ('titleMedium', text.titleMedium),
          ('titleSmall', text.titleSmall),
          ('bodyLarge', text.bodyLarge),
          ('bodyMedium', text.bodyMedium),
          ('bodySmall', text.bodySmall),
          ('labelLarge', text.labelLarge),
          ('labelMedium', text.labelMedium),
          ('labelSmall', text.labelSmall),
        ]) {
          expect(style!.color, onSurface, reason: name);
        }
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
