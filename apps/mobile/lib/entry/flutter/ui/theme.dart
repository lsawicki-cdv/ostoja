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
