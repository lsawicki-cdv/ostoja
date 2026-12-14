import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/live_identity.dart';
import '../../domain/repositories/live_identity_store.dart';

/// Keeps the [LiveIdentity] in Keystore-backed secure storage.
class SecureLiveIdentityStore implements LiveIdentityStore {
  SecureLiveIdentityStore(this._storage);

  static const _hostKey = 'ostoja.live.host';
  static const _emailKey = 'ostoja.live.email';
  static const _guidKey = 'ostoja.live.guid';
  static const _authKeyKey = 'ostoja.live.authKey';

  final FlutterSecureStorage _storage;

  @override
  Future<LiveIdentity?> loadIdentity() async {
    final host = await _storage.read(key: _hostKey);
    final email = await _storage.read(key: _emailKey);
    final guid = await _storage.read(key: _guidKey);
    final authKey = await _storage.read(key: _authKeyKey);
    if (host == null || email == null || guid == null || authKey == null) {
      return null;
    }
    try {
      return LiveIdentity(
        host: host,
        email: email,
        guid: base64.decode(guid),
        authKey: base64.decode(authKey),
      );
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  Future<void> saveIdentity(LiveIdentity identity) async {
    await _storage.write(key: _hostKey, value: identity.host);
    await _storage.write(key: _emailKey, value: identity.email);
    await _storage.write(key: _guidKey, value: base64.encode(identity.guid));
    await _storage.write(
      key: _authKeyKey,
      value: base64.encode(identity.authKey),
    );
  }

  @override
  Future<void> clearIdentity() async {
    await _storage.delete(key: _hostKey);
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _guidKey);
    await _storage.delete(key: _authKeyKey);
  }
}
