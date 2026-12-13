import 'dart:io';

import 'package:test/test.dart';

List<File> _dartFiles(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return [];
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

List<String> _offenders(String dir, List<Pattern> forbidden) => [
  for (final f in _dartFiles(dir))
    for (final line in f.readAsLinesSync())
      if (RegExp(r'''^\s*(import|export)\s''').hasMatch(line) &&
          forbidden.any((p) => line.contains(p)))
        '${f.path}: $line',
];

void main() {
  for (final dir in ['lib/domain', 'lib/use_cases']) {
    test('$dir imports no dart:io and no entry/', () {
      expect(_offenders(dir, ['dart:io', 'entry/']), isEmpty);
    });
  }

  test('lib/domain does not import use_cases/', () {
    expect(_offenders('lib/domain', ['use_cases/']), isEmpty);
  });
}
