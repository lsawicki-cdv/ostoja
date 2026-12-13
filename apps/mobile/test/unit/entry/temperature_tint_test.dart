import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_tint.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

const _blue = Color(0xFF1E88E5);
const _teal = Color(0xFF26A69A);
const _amber = Color(0xFFFFB300);
const _red = Color(0xFFE53935);

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('temperatureTint', () {
    test('is null for null and for exactly 21 °C', () {
      expect(temperatureTint(null), isNull);
      expect(temperatureTint(21), isNull);
    });

    test('returns the stop colours', () {
      expect(temperatureTint(16), _blue);
      expect(temperatureTint(0), _blue);
      expect(temperatureTint(19), _teal);
      expect(temperatureTint(24), _amber);
      expect(temperatureTint(27), _red);
      expect(temperatureTint(40), _red);
    });

    test('interpolates the colour between 16-19 and 24-27', () {
      expect(temperatureTint(17.5), Color.lerp(_blue, _teal, 0.5));
      expect(temperatureTint(25.5), Color.lerp(_amber, _red, 0.5));
    });

    test('fades the teal out between 19 and 21', () {
      final t = temperatureTint(20)!;
      expect(t.a, closeTo(0.5, 0.01));
      expect(t.withValues(alpha: 1), _teal);
    });

    test('fades the amber in between 21 and 24', () {
      final t = temperatureTint(22.5)!;
      expect(t.a, closeTo(0.5, 0.01));
      expect(t.withValues(alpha: 1), _amber);
    });
  });

  group('tintedSurface', () {
    for (final brightness in Brightness.values) {
      final scheme = ostojaTheme(brightness).colorScheme;
      final strength = brightness == Brightness.light ? 0.22 : 0.28;

      test('$brightness: no tint gives the surface itself', () {
        expect(tintedSurface(scheme, null), scheme.surfaceContainer);
        expect(tintedSurface(scheme, 21), scheme.surfaceContainer);
      });

      test('$brightness: blends at $strength', () {
        expect(
          tintedSurface(scheme, 16),
          Color.alphaBlend(
            _blue.withValues(alpha: strength),
            scheme.surfaceContainer,
          ),
        );
      });

      test('$brightness: onSurface keeps 4.5:1 on every stop', () {
        for (final c in [16.0, 19.0, 24.0, 27.0]) {
          expect(
            _contrast(scheme.onSurface, tintedSurface(scheme, c)),
            greaterThanOrEqualTo(4.5),
            reason: '$c °C',
          );
        }
      });
    }
  });

  test('the accents are the scale\'s red and blue', () {
    expect(heatingAccent, _red);
    expect(coolingAccent, _blue);
  });

  group('cardSurface', () {
    final scheme = ostojaTheme(Brightness.light).colorScheme;

    test('offline uses surfaceContainerLowest, whatever the temperature', () {
      expect(
        cardSurface(scheme, online: false, celsius: 28),
        scheme.surfaceContainerLowest,
      );
    });

    test('online uses the tinted surface', () {
      expect(
        cardSurface(scheme, online: true, celsius: 28),
        tintedSurface(scheme, 28),
      );
      expect(cardSurface(scheme, online: true), tintedSurface(scheme, null));
    });
  });
}
