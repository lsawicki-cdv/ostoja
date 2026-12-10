import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

const _forbiddenEverywhere = [
  'package:flutter/',
  'package:http/',
  'package:ostoja_mobile/entry/',
];

/// Imports found in `.dart` files under [dir], as `file: uri` strings for
/// those where [isForbidden] returns true.
List<String> _violations(String dir, bool Function(String uri) isForbidden) {
  final found = <String>[];
  final root = Directory(dir);
  if (!root.existsSync()) return found;
  for (final entity in root.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    for (final line in entity.readAsLinesSync()) {
      final uri = _import.firstMatch(line)?.group(1);
      if (uri != null && isForbidden(uri)) found.add('${entity.path}: $uri');
    }
  }
  return found;
}

bool _entry(String uri) =>
    _forbiddenEverywhere.any(uri.startsWith) ||
    uri == 'dart:io' ||
    uri.startsWith('entry/') ||
    uri.contains('/entry/');

bool _useCases(String uri) =>
    uri.startsWith('package:ostoja_mobile/use_cases/') ||
    uri.startsWith('use_cases/') ||
    uri.contains('/use_cases/');

void main() {
  test('domain imports no Flutter, HTTP, entry or use cases', () {
    expect(
      _violations('lib/domain', (u) => _entry(u) || _useCases(u)),
      isEmpty,
    );
  });

  test('use cases import no Flutter, HTTP or entry', () {
    expect(_violations('lib/use_cases', _entry), isEmpty);
  });

  test('the rule catches a dart:io import', () {
    final dir = Directory.systemTemp.createTempSync('arch_fixture');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/a.dart').writeAsStringSync("import 'dart:io';\n");
    expect(_violations(dir.path, _entry), hasLength(1));
  });
}
