import 'dart:ui';

import 'package:flutter/material.dart' show SliderThemeData;
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/hue_track.dart';

void main() {
  test('hue 0, 120 and 240 are full-saturation red, green and blue', () {
    expect(hueColor(0), const Color(0xFFFF0000));
    expect(hueColor(120), const Color(0xFF00FF00));
    expect(hueColor(240), const Color(0xFF0000FF));
  });

  test('the gradient covers hue 0 to 359', () {
    final g = hueTrack();
    expect(g.stops!.first, 0);
    expect(g.stops!.last, 1);
    expect(g.colors.first, hueColor(0));
    expect(g.colors.last, hueColor(359));
    expect(g.colors, contains(hueColor(120)));
    expect(g.colors, contains(hueColor(240)));
  });

  test('the slider theme hides the track and ticks and keeps the thumb', () {
    const base = SliderThemeData(thumbColor: Color(0xFF123456));
    final t = hueSliderTheme(base);
    const clear = Color(0x00000000);
    expect(t.activeTrackColor, clear);
    expect(t.inactiveTrackColor, clear);
    expect(t.disabledActiveTrackColor, clear);
    expect(t.disabledInactiveTrackColor, clear);
    expect(t.activeTickMarkColor, clear);
    expect(t.inactiveTickMarkColor, clear);
    expect(t.disabledActiveTickMarkColor, clear);
    expect(t.disabledInactiveTickMarkColor, clear);
    expect(t.thumbColor, const Color(0xFF123456));
  });
}
