import 'package:flutter/material.dart';

/// The brand kit's colours.
const ostojaGreen = Color(0xFF1F4D3A);
const greenDark = Color(0xFF163828);
const greenSoft = Color(0xFFDCE8E1);
const ink = Color(0xFF1B1F1D);
const stone = Color(0xFF5B625E);
const paper = Color(0xFFF4F2EC);
const amber = Color(0xFFF2A93B);

const _textFamily = 'Inter';
const _headingFamily = 'SpaceGrotesk';

/// The Ostoja theme for one brightness.
ThemeData ostojaTheme(Brightness brightness) {
  final scheme = _scheme(brightness);
  final theme = ThemeData(
    useMaterial3: true,
    fontFamily: _textFamily,
    // Roboto is bundled, so the web never fetches it for a missing glyph.
    fontFamilyFallback: const [_textFamily, 'Roboto'],
    colorScheme: scheme,
    typography: Typography.material2021(colorScheme: scheme),
    appBarTheme: AppBarThemeData(
      backgroundColor: brightness == Brightness.light ? ostojaGreen : greenDark,
      foregroundColor: Colors.white,
      // Material's tint would change the colour once content scrolls under.
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainer,
      // White cards on paper differ too little without it.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    switchTheme: _switches(brightness),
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

/// Seeded from Ostoja Green; the light scheme takes the kit's exact colours in
/// the roles the kit names.
ColorScheme _scheme(Brightness brightness) {
  final seeded = ColorScheme.fromSeed(
    seedColor: ostojaGreen,
    brightness: brightness,
  );
  if (brightness == Brightness.dark) return seeded;
  return seeded.copyWith(
    primary: ostojaGreen,
    onPrimary: Colors.white,
    secondaryContainer: greenSoft,
    onSecondaryContainer: greenDark,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: stone,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerLowest: paper,
  );
}

/// The mark's colours for a switch that is on and enabled; null elsewhere
/// leaves Material's own, so an offline "on" stays grey.
SwitchThemeData _switches(Brightness brightness) {
  WidgetStateProperty<Color?> whenOn(Color? colour) =>
      WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) &&
                !states.contains(WidgetState.disabled)
            ? colour
            : null,
      );
  return SwitchThemeData(
    thumbColor: whenOn(ostojaGreen),
    trackColor: whenOn(amber),
    // Amber alone is too weak on a light card.
    trackOutlineColor: whenOn(
      brightness == Brightness.light ? ostojaGreen : null,
    ),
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
