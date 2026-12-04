import 'package:flutter/material.dart';

const _seed = Color(0xFF2E7D74);

/// The Ostoja theme for one brightness, from a single seed colour.
ThemeData ostojaTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
  return ThemeData(
    useMaterial3: true,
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
