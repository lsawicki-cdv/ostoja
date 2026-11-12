import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

XmlElement _root(String path) =>
    XmlDocument.parse(File('android/app/src/$path').readAsStringSync())
        .rootElement;

const _android = 'http://schemas.android.com/apk/res/android';

void main() {
  test('manifest disables backup and wires the XML configs', () {
    final app = _root('main/AndroidManifest.xml').getElement('application')!;
    String? attr(String name) => app.getAttribute(name, namespaceUri: _android);
    expect(attr('allowBackup'), 'false');
    expect(attr('fullBackupContent'), '@xml/backup_rules');
    expect(attr('dataExtractionRules'), '@xml/data_extraction_rules');
    expect(attr('networkSecurityConfig'), '@xml/network_security_config');
  });

  test('main manifest declares INTERNET for release builds', () {
    final permissions = _root('main/AndroidManifest.xml')
        .findElements('uses-permission')
        .map((e) => e.getAttribute('name', namespaceUri: _android));
    expect(permissions, contains('android.permission.INTERNET'));
  });

  test('backup rules exclude everything', () {
    final excludes = _root('main/res/xml/backup_rules.xml')
        .findElements('exclude')
        .map((e) => e.getAttribute('domain'))
        .toSet();
    expect(
      excludes,
      containsAll(['root', 'file', 'database', 'sharedpref', 'external']),
    );
    expect(
      _root('main/res/xml/backup_rules.xml').findElements('include'),
      isEmpty,
    );
  });

  test('data extraction rules exclude everything for cloud and transfer', () {
    final root = _root('main/res/xml/data_extraction_rules.xml');
    for (final section in ['cloud-backup', 'device-transfer']) {
      final el = root.getElement(section)!;
      expect(el.findElements('include'), isEmpty);
      expect(
        el.findElements('exclude').map((e) => e.getAttribute('domain')),
        containsAll(['root', 'file', 'database', 'sharedpref', 'external']),
      );
    }
  });

  test('main network config forbids cleartext', () {
    final root = _root('main/res/xml/network_security_config.xml');
    final base = root.getElement('base-config')!;
    expect(base.getAttribute('cleartextTrafficPermitted'), 'false');
    final anchors = base
        .getElement('trust-anchors')!
        .findElements('certificates')
        .map((e) => e.getAttribute('src'));
    expect(anchors, ['system']);
    expect(root.findElements('domain-config'), isEmpty);
  });

  test('debug network config permits cleartext only to 10.0.2.2', () {
    final root = _root('debug/res/xml/network_security_config.xml');
    expect(
      root.getElement('base-config')!.getAttribute('cleartextTrafficPermitted'),
      'false',
    );
    final configs = root.findElements('domain-config').toList();
    expect(configs, hasLength(1));
    expect(configs.single.getAttribute('cleartextTrafficPermitted'), 'true');
    expect(configs.single.findElements('domain').map((e) => e.innerText), [
      '10.0.2.2',
    ]);
  });
}
