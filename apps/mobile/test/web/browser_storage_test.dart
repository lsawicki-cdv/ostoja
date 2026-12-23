@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/entry/adapters/web/browser_storage.dart';
import 'package:ostoja_mobile/entry/adapters/web/session_access_token_store.dart';
import 'package:ostoja_mobile/entry/adapters/web/web_settings_store.dart';

void main() {
  for (final (name, make) in [
    ('session', BrowserStorage.session),
    ('local', BrowserStorage.local),
  ]) {
    test('$name storage writes, reads and deletes a key', () {
      final storage = make();
      storage.delete('t.key');
      expect(storage.read('t.key'), isNull);
      storage.write('t.key', 'value');
      expect(storage.read('t.key'), 'value');
      storage.delete('t.key');
      expect(storage.read('t.key'), isNull);
    });
  }

  test(
    'install id stays in local storage after clear, token in session only',
    () async {
      final session = BrowserStorage.session();
      final local = BrowserStorage.local();
      final store = SessionAccessTokenStore(session, local);
      await store.save(
        CloudAccount(
          baseUrl: Uri.parse('https://example.supla.org'),
          token: 't',
        ),
      );
      final id = await store.installId();
      expect(session.read('ostoja.token'), 't');
      expect(local.read('ostoja.token'), isNull);
      expect(local.read('ostoja.installId'), id);
      await store.clear();
      expect(await store.load(), isNull);
      expect(session.read('ostoja.installId'), isNull);
      expect(await store.installId(), id);
      local.delete('ostoja.installId');
    },
  );

  test('the theme choice is kept in local storage only', () async {
    final session = BrowserStorage.session();
    final local = BrowserStorage.local();
    local.delete('ostoja.settings.theme');
    await WebSettingsStore(local).saveTheme(ThemeChoice.dark);
    expect(local.read('ostoja.settings.theme'), 'dark');
    expect(session.read('ostoja.settings.theme'), isNull);
    expect(
      await WebSettingsStore(BrowserStorage.local()).loadTheme(),
      ThemeChoice.dark,
    );
    local.delete('ostoja.settings.theme');
  });
}
