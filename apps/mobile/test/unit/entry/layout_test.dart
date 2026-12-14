import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';

void main() {
  test('not wide: 2 columns below 600, 3 from 600', () {
    expect(gridColumns(wide: false, width: 599), 2);
    expect(gridColumns(wide: false, width: 600), 3);
  });

  test('wide: columns from the width, clamped to 3..6', () {
    expect(gridColumns(wide: true, width: 760), 3);
    expect(gridColumns(wide: true, width: 1015), 3);
    expect(gridColumns(wide: true, width: 1016), 4);
    expect(gridColumns(wide: true, width: 1512), 6);
    expect(gridColumns(wide: true, width: 2400), 6);
  });
}
