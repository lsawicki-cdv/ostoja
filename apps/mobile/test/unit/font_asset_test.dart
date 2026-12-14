import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// `flutter test` runs with apps/mobile as the working directory.
const _fonts = {
  'assets/fonts/Roboto-Regular.ttf': 400,
  'assets/fonts/Roboto-Medium.ttf': 500,
  'assets/fonts/Roboto-Bold.ttf': 700,
};

void main() {
  final lines = File('pubspec.yaml').readAsLinesSync();

  test('pubspec declares the Roboto family with three weights', () {
    final start = lines.indexWhere((l) => l.trim() == '- family: Roboto');
    expect(start, isNonNegative, reason: 'no Roboto family');
    final block = lines
        .skip(start + 1)
        .takeWhile((l) => l.startsWith('      '));
    final text = block.join('\n');
    for (final e in _fonts.entries) {
      expect(
        RegExp('asset: ${RegExp.escape(e.key)}\\s*\\n\\s*weight: ${e.value}\\b')
            .hasMatch(text),
        isTrue,
        reason: '${e.key} at weight ${e.value}',
      );
    }
  });

  test('each font file exists and has a TrueType header', () {
    for (final path in _fonts.keys) {
      final bytes = File(path).readAsBytesSync();
      expect(bytes.sublist(0, 4), [0, 1, 0, 0], reason: path);
    }
  });

  test('the licence file is the Apache-2.0 text', () {
    final text = File('assets/fonts/Roboto_LICENSE.txt').readAsStringSync();
    expect(text, contains('Apache License'));
    expect(text, contains('Version 2.0, January 2004'));
  });
}
