import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/config/app_version.dart';

void main() {
  test('appVersion equals the version in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final version = line.substring('version:'.length).trim().split('+').first;
    expect(appVersion, version);
  });
}
