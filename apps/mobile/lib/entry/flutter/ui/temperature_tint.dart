import 'package:flutter/material.dart';

const _blue = Color(0xFF1E88E5);
const _teal = Color(0xFF26A69A);
const _amber = Color(0xFFFFB300);
const _red = Color(0xFFE53935);

/// Accents of a thermostat card that is heating or cooling now.
const heatingAccent = _red;
const coolingAccent = _blue;

const _lightStrength = 0.22;
const _darkStrength = 0.28;

/// Tint on the own cool-to-warm scale, or null for no tint (null or 21 °C).
Color? temperatureTint(double? celsius) {
  if (celsius == null || celsius == 21) return null;
  if (celsius <= 16) return _blue;
  if (celsius < 19) return Color.lerp(_blue, _teal, (celsius - 16) / 3);
  if (celsius < 21) {
    return _teal.withValues(alpha: (21 - celsius) / 2);
  }
  if (celsius < 24) {
    return _amber.withValues(alpha: (celsius - 21) / 3);
  }
  if (celsius < 27) return Color.lerp(_amber, _red, (celsius - 24) / 3);
  return _red;
}

/// The surface of a card: the tinted one online, the plain low one offline.
Color cardSurface(
  ColorScheme scheme, {
  required bool online,
  double? celsius,
}) => online ? tintedSurface(scheme, celsius) : scheme.surfaceContainerLowest;

/// The card surface with the temperature tint blended over it.
Color tintedSurface(ColorScheme scheme, double? celsius) {
  final tint = temperatureTint(celsius);
  if (tint == null) return scheme.surfaceContainer;
  final strength = scheme.brightness == Brightness.light
      ? _lightStrength
      : _darkStrength;
  return Color.alphaBlend(
    tint.withValues(alpha: tint.a * strength),
    scheme.surfaceContainer,
  );
}
