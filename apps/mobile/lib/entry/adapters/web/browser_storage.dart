import 'package:web/web.dart' as web;

import 'key_value_storage.dart';

/// [KeyValueStorage] over the browser's `sessionStorage` or `localStorage`.
class BrowserStorage implements KeyValueStorage {
  BrowserStorage._(this._storage);

  /// Ends with the tab.
  factory BrowserStorage.session() =>
      BrowserStorage._(web.window.sessionStorage);

  /// Kept until the site's data is cleared.
  factory BrowserStorage.local() => BrowserStorage._(web.window.localStorage);

  final web.Storage _storage;

  @override
  String? read(String key) => _storage.getItem(key);

  @override
  void write(String key, String value) => _storage.setItem(key, value);

  @override
  void delete(String key) => _storage.removeItem(key);
}
