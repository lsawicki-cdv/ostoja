import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

// `flutter test` runs with apps/mobile as the working directory.
const _res = 'android/app/src/main/res';
const _densities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];
const _green = '#1F4D3A';
const _paper = '#F4F2EC';

/// Width and height from the PNG's IHDR chunk.
(int, int) _size(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: '$path is missing');
  final bytes = file.readAsBytesSync();
  expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10], reason: path);
  final header = bytes.buffer.asByteData();
  return (header.getUint32(16), header.getUint32(20));
}

XmlDocument _xml(String path) =>
    XmlDocument.parse(File(path).readAsStringSync());

void main() {
  for (final (name, sizes) in const [
    ('ic_launcher_foreground', [108, 162, 216, 324, 432]),
    ('ic_launcher', [48, 72, 96, 144, 192]),
  ]) {
    test('$name has a picture of the right size for each density', () {
      for (final (i, density) in _densities.indexed) {
        final path = '$_res/mipmap-$density/$name.png';
        expect(_size(path), (sizes[i], sizes[i]), reason: path);
      }
    });
  }

  test('the web icons and the favicon have their sizes', () {
    for (final (path, side) in const [
      ('web/icons/Icon-192.png', 192),
      ('web/icons/Icon-512.png', 512),
      ('web/icons/Icon-maskable-192.png', 192),
      ('web/icons/Icon-maskable-512.png', 512),
      ('web/favicon.png', 64),
    ]) {
      expect(_size(path), (side, side), reason: path);
    }
  });

  test('the marks have their sizes and are declared', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final name in const ['mark.png', 'mark_reversed.png']) {
      for (final (folder, size) in const [
        ('', (72, 77)),
        ('2.0x/', (144, 154)),
        ('3.0x/', (216, 231)),
        ('4.0x/', (288, 308)),
      ]) {
        final path = 'assets/branding/$folder$name';
        expect(_size(path), size, reason: path);
      }
      expect(pubspec, contains('- assets/branding/$name\n'));
    }
  });

  test('the adaptive icon is the foreground on Ostoja Green', () {
    final icon = _xml('$_res/mipmap-anydpi-v26/ic_launcher.xml').rootElement;
    String drawable(String layer) =>
        icon.getElement(layer)!.getAttribute('android:drawable')!;
    expect(drawable('background'), '@color/ic_launcher_background');
    expect(drawable('foreground'), '@mipmap/ic_launcher_foreground');
    final colour = _xml('$_res/values/ic_launcher_background.xml')
        .findAllElements('color')
        .singleWhere((c) => c.getAttribute('name') == 'ic_launcher_background');
    expect(colour.innerText, _green);
  });

  test('the web manifest and the touch icon use the new pictures', () {
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(manifest['theme_color'], _green);
    expect(manifest['background_color'], _paper);
    expect(
      File('web/index.html').readAsStringSync(),
      contains('rel="apple-touch-icon" href="icons/Icon-maskable-192.png"'),
    );
  });
}
