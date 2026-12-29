import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

// `flutter test` runs with apps/mobile as the working directory.
const _families = {
  'Inter': {
    'assets/fonts/Inter-Regular.ttf': 400,
    'assets/fonts/Inter-Medium.ttf': 500,
  },
  'SpaceGrotesk': {
    'assets/fonts/SpaceGrotesk-Medium.ttf': 500,
    'assets/fonts/SpaceGrotesk-Bold.ttf': 700,
  },
  'Roboto': {'assets/fonts/Roboto-Regular.ttf': 400},
};

final _paths = [for (final files in _families.values) ...files.keys];

/// The code points that the font's Unicode `cmap` subtables give a glyph.
Set<int> _codePoints(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  int u16(int at) => data.getUint16(at);
  int u32(int at) => data.getUint32(at);
  var cmap = 0;
  for (var i = 0; i < u16(4); i++) {
    final record = 12 + 16 * i;
    if (u32(record) == 0x636d6170) cmap = u32(record + 8);
  }
  final found = <int>{};
  for (var i = 0; i < u16(cmap + 2); i++) {
    final record = cmap + 4 + 8 * i;
    final platform = u16(record);
    final unicode =
        platform == 0 || (platform == 3 && [1, 10].contains(u16(record + 2)));
    if (!unicode) continue;
    final table = cmap + u32(record + 4);
    switch (u16(table)) {
      case 4:
        final segments = u16(table + 6) ~/ 2;
        final ends = table + 14;
        final starts = ends + 2 * segments + 2;
        final deltas = starts + 2 * segments;
        final offsets = deltas + 2 * segments;
        for (var s = 0; s < segments; s++) {
          final start = u16(starts + 2 * s);
          final delta = u16(deltas + 2 * s);
          final offset = u16(offsets + 2 * s);
          for (var c = start; c <= u16(ends + 2 * s) && c < 0xffff; c++) {
            var glyph = offset == 0
                ? c
                : u16(offsets + 2 * s + offset + 2 * (c - start));
            if (offset == 0 || glyph != 0) glyph = (glyph + delta) & 0xffff;
            if (glyph != 0) found.add(c);
          }
        }
      case 12:
        for (var g = 0; g < u32(table + 12); g++) {
          final group = table + 16 + 12 * g;
          for (var c = u32(group); c <= u32(group + 4); c++) {
            found.add(c);
          }
        }
    }
  }
  return found;
}

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('pubspec declares exactly these families and weights', () {
    final declared = <String, Map<String, int>>{};
    var family = '';
    var asset = '';
    for (final line in pubspec.split('\n').map((l) => l.trim())) {
      if (line.startsWith('- family: ')) {
        family = line.substring('- family: '.length);
        declared[family] = {};
      } else if (line.startsWith('- asset: ')) {
        asset = line.substring('- asset: '.length);
      } else if (line.startsWith('weight: ')) {
        declared[family]![asset] = int.parse(line.substring('weight: '.length));
      }
    }
    expect(declared, _families);
  });

  test('each font file exists and has a TrueType header', () {
    for (final path in _paths) {
      final bytes = File(path).readAsBytesSync();
      expect(bytes.sublist(0, 4), [0, 1, 0, 0], reason: path);
    }
  });

  for (final (file, title, version) in const [
    ('Inter', 'SIL OPEN FONT LICENSE', 'Version 1.1'),
    ('SpaceGrotesk', 'SIL OPEN FONT LICENSE', 'Version 1.1'),
    ('Roboto', 'Apache License', 'Version 2.0, January 2004'),
  ]) {
    test('the licence of $file is bundled with its text', () {
      final path = 'assets/fonts/${file}_LICENSE.txt';
      final text = File(path).readAsStringSync();
      expect(text, contains(title));
      expect(text, contains(version));
      expect(pubspec, contains('- $path'));
    });
  }

  test('the fonts have the Polish letters and the signs of the UI', () {
    const needed = 'ąćęłńóśźżĄĆĘŁŃÓŚŹŻ°²³·—–…’';
    final found = {for (final path in _paths) ..._codePoints(path)};
    final missing = needed.runes.where((c) => !found.contains(c));
    expect(String.fromCharCodes(missing), isEmpty);
  });
}
