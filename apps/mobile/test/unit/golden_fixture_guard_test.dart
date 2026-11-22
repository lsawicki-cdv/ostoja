import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Names of the sources (by path) that reach the fake cloud or its fixtures.
/// Golden tests may only use in-memory fakes with made-up data (ADR-0011).
List<String> fixtureReaders(Map<String, String> sources) => [
  for (final MapEntry(:key, :value) in sources.entries)
    if (value.contains('package:supla_fake_cloud') ||
        RegExp('[\'"][^\'"\n]*fixtures[^\'"\n]*[\'"]').hasMatch(value))
      key,
];

void main() {
  group('fixtureReaders', () {
    test('passes on no sources', () {
      expect(fixtureReaders({}), isEmpty);
    });

    test('passes on a source with made-up data', () {
      expect(fixtureReaders({'a.dart': "const caption = 'Lamp';"}), isEmpty);
    });

    test('flags an import of the fake cloud', () {
      expect(
        fixtureReaders({
          'a.dart': "import 'package:supla_fake_cloud/server.dart';",
        }),
        ['a.dart'],
      );
    });

    test('flags a string literal with the fixtures path', () {
      expect(
        fixtureReaders({
          'a.dart': "File('../../packages/supla_fake_cloud/fixtures/x.json')",
          'b.dart': 'File("fixtures/x.json")',
          'c.dart': "const ok = 1;",
        }),
        ['a.dart', 'b.dart'],
      );
    });
  });

  test('no golden test reads the fake cloud or its fixtures', () {
    final sources = {
      for (final f in Directory('test/goldens').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
    };
    expect(sources, isNotEmpty);
    expect(fixtureReaders(sources), isEmpty);
  });
}
