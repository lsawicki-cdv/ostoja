import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_dial.dart';

void main() {
  const range = (min: 5.0, max: 30.0);
  const start = 3 * math.pi / 4;
  const sweep = 3 * math.pi / 2;

  test('the arc starts at the minimum and ends at the maximum', () {
    expect(dialAngle(5, range), closeTo(start, 1e-9));
    expect(dialAngle(30, range), closeTo(start + sweep, 1e-9));
    expect(dialAngle(17.5, range), closeTo(start + sweep / 2, 1e-9));
  });

  test('an angle maps back to the temperature', () {
    expect(dialTemperature(start, range), 5);
    expect(dialTemperature(start + sweep, range), 30);
    expect(dialTemperature(start + sweep / 2, range), 17.5);
  });

  test('the value snaps to 0.5 degrees', () {
    // 21.3 degrees is 0.652 of the way along the range.
    expect(dialTemperature(start + sweep * (16.3 / 25), range), 21.5);
    expect(dialTemperature(start + sweep * (16.2 / 25), range), 21.0);
  });

  test('the gap at the bottom goes to the nearer end', () {
    expect(dialTemperature(math.pi / 2 + 0.1, range), 5);
    expect(dialTemperature(math.pi / 2 - 0.1, range), 30);
  });

  test('angles beyond a turn are normalised', () {
    expect(dialTemperature(start + sweep / 2 - 2 * math.pi, range), 17.5);
  });

  test('the result stays inside a range that is not on the 0.5 grid', () {
    const odd = (min: 5.2, max: 29.8);
    expect(dialTemperature(start, odd), 5.2);
    expect(dialTemperature(start + sweep, odd), 29.8);
  });

  test('snapTemperature clamps to the range', () {
    expect(snapTemperature(2, range), 5);
    expect(snapTemperature(40, range), 30);
    expect(snapTemperature(20.26, range), 20.5);
  });

  test('an empty range maps to its start without NaN', () {
    const flat = (min: 20.0, max: 20.0);
    expect(dialAngle(20, flat), start);
    expect(dialAngle(25, flat), start);
    expect(dialTemperature(start + sweep / 2, flat), 20);
  });

  test('a range off the 0.5 grid snaps and clamps at both ends', () {
    const odd = (min: 10.5, max: 24.0);
    expect(snapTemperature(10.2, odd), 10.5);
    expect(snapTemperature(10.8, odd), 11);
    expect(snapTemperature(23.8, odd), 24);
    expect(snapTemperature(24.3, odd), 24);
    expect(dialTemperature(start, odd), 10.5);
    expect(dialTemperature(start + sweep, odd), 24);
  });
}
