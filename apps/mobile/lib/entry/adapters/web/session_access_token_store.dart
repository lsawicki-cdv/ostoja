import 'dart:math';

import '../../../domain/entities/cloud_account.dart';
import '../../../domain/repositories/access_token_store.dart';
import 'key_value_storage.dart';

/// Keeps the [CloudAccount] in [session] storage, so it ends with the tab,
/// and the install id in [local] storage.
class SessionAccessTokenStore implements AccessTokenStore {
  SessionAccessTokenStore(this._session, this._local);

  static const _baseUrlKey = 'ostoja.baseUrl';
  static const _tokenKey = 'ostoja.token';
  static const _installIdKey = 'ostoja.installId';

  final KeyValueStorage _session;
  final KeyValueStorage _local;

  @override
  Future<CloudAccount?> load() async {
    final baseUrl = _session.read(_baseUrlKey);
    final token = _session.read(_tokenKey);
    if (baseUrl == null || token == null) return null;
    return CloudAccount(baseUrl: Uri.parse(baseUrl), token: token);
  }

  @override
  Future<void> save(CloudAccount account) async {
    _session.write(_baseUrlKey, account.baseUrl.toString());
    _session.write(_tokenKey, account.token);
  }

  @override
  Future<void> clear() async {
    _session.delete(_baseUrlKey);
    _session.delete(_tokenKey);
  }

  @override
  Future<String> installId() async {
    final stored = _local.read(_installIdKey);
    if (stored != null) return stored;
    final random = Random.secure();
    final id = [
      for (var i = 0; i < 4; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    _local.write(_installIdKey, id);
    return id;
  }
}
