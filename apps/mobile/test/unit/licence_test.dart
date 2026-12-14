import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// `flutter test` runs with apps/mobile as the working directory.
String _read(String name) => File('../../$name').readAsStringSync();

void main() {
  test('LICENSE is the GPL-3.0 text', () {
    final licence = _read('LICENSE');
    expect(licence, contains('GNU GENERAL PUBLIC LICENSE'));
    expect(licence, contains('Version 3, 29 June 2007'));
  });

  test('README names the licence and credits Supla', () {
    final readme = _read('README.md');
    expect(readme, contains('GPL-3.0-or-later'));
    expect(readme, contains('AC SOFTWARE SP. Z O.O.'));
  });
}
