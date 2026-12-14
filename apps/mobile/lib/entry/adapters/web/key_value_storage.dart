/// A string store such as a browser's session or local storage.
abstract interface class KeyValueStorage {
  String? read(String key);
  void write(String key, String value);
  void delete(String key);
}
