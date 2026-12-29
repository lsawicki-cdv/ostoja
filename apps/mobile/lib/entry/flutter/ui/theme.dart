import 'package:flutter/material.dart';

const _seed = Color(0xFF2E7D74);
const _textFamily = 'Inter';
const _headingFamily = 'SpaceGrotesk';

/// The Ostoja theme for one brightness, from a single seed colour.
ThemeData ostojaTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
  final theme = ThemeData(
    useMaterial3: true,
    fontFamily: _textFamily,
    // Roboto is bundled, so the web never fetches it for a missing glyph.
    fontFamilyFallback: const [_textFamily, 'Roboto'],
    colorScheme: scheme,
    typography: Typography.material2021(),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: scheme.secondaryContainer,
        selectedForegroundColor: scheme.onSecondaryContainer,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
  return theme.copyWith(
    textTheme: _withHeadings(theme.textTheme),
    navigationBarTheme: _barLabels(theme.textTheme, scheme),
  );
}

/// Bottom bar labels without letter spacing, so that "Schedules" fits at 320 dp.
NavigationBarThemeData _barLabels(TextTheme text, ColorScheme scheme) {
  // The style replaces Material's whole one, and sizes are not in `text` yet.
  final style = Typography.material2021().englishLike.labelMedium!
      .merge(text.labelMedium)
      .copyWith(letterSpacing: 0);
  return NavigationBarThemeData(
    labelTextStyle: WidgetStateProperty.resolveWith(
      (states) => style.copyWith(
        color: states.contains(WidgetState.selected)
            ? scheme.onSurface
            : scheme.onSurfaceVariant,
      ),
    ),
  );
}

/// Display, headline and app bar title styles in the heading family.
TextTheme _withHeadings(TextTheme text) {
  TextStyle heading(TextStyle? style) =>
      style!.copyWith(fontFamily: _headingFamily, fontWeight: FontWeight.w500);
  return text.copyWith(
    displayLarge: heading(text.displayLarge),
    displayMedium: heading(text.displayMedium),
    displaySmall: heading(text.displaySmall),
    headlineLarge: heading(text.headlineLarge),
    headlineMedium: heading(text.headlineMedium),
    headlineSmall: heading(text.headlineSmall),
    titleLarge: heading(text.titleLarge),
  );
}

/// Light backdrop that keeps the cloud's light user icons legible in dark mode.
Color iconBackdrop() => _lightBackdrop;

final _lightBackdrop = ostojaTheme(Brightness.light).colorScheme.surfaceBright;

/// Fill and text colour of a schedule program; 0 is Off. Keys above 4 reuse
/// the pairs of 1 to 4 in turn.
({Color fill, Color text}) programColour(ColorScheme scheme, int program) {
  if (program <= 0) {
    return (fill: scheme.surfaceContainerHighest, text: scheme.onSurface);
  }
  return switch ((program - 1) % 4) {
    0 => (fill: scheme.primary, text: scheme.onPrimary),
    1 => (fill: scheme.tertiary, text: scheme.onTertiary),
    2 => (fill: scheme.secondary, text: scheme.onSecondary),
    _ => (fill: scheme.primaryContainer, text: scheme.onPrimaryContainer),
  };
}
