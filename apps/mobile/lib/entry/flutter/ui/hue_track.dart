import 'package:flutter/material.dart';

/// Full-saturation, full-value colour of a hue in degrees (0-359). The only
/// colours outside the theme besides the temperature scale (ADR-0010).
Color hueColor(int hue) => HSVColor.fromAHSV(1, hue.toDouble(), 1, 1).toColor();

const _hueMax = 359;
const _hueStops = [0, 60, 120, 180, 240, 300, _hueMax];

/// The gradient behind the colour slider's track, hue 0 to 359.
LinearGradient hueTrack() => LinearGradient(
  colors: [for (final h in _hueStops) hueColor(h)],
  stops: [for (final h in _hueStops) h / _hueMax],
);
