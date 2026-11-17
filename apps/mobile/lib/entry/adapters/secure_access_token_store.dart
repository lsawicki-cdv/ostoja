import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/cloud_account.dart';
import '../../domain/repositories/access_token_store.dart';

/// Keeps the [CloudAccount] in Keystore-backed secure storage.
class SecureAccessTokenStore implements AccessTokenStore {
  SecureAccessTokenStore(this._storage);

  static const _baseUrlKey = 'ostoja.baseUrl';
  static const _tokenKey = 'ostoja.token';

  final FlutterSecureStorage _storage;

  @override
  Future<CloudAccount?> load() async {
    final baseUrl = await _storage.read(key: _baseUrlKey);
    final token = await _storage.read(key: _tokenKey);
    if (baseUrl == null || token == null) return null;
    return CloudAccount(baseUrl: Uri.parse(baseUrl), token: token);
  }

  @override
  Future<void> save(CloudAccount account) async {
    await _storage.write(key: _baseUrlKey, value: account.baseUrl.toString());
    await _storage.write(key: _tokenKey, value: account.token);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _baseUrlKey);
    await _storage.delete(key: _tokenKey);
  }
}
