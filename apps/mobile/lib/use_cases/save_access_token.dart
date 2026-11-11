import '../domain/entities/cloud_account.dart';
import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/cloud_account_verifier.dart';

const requiredScopes = {'channels_r', 'channels_ea', 'locations_r'};

/// The token lacks scopes the app needs.
class MissingScopes implements Exception {
  const MissingScopes(this.missing);

  final Set<String> missing;

  @override
  String toString() =>
      'MissingScopes: ${(missing.toList()..sort()).join(', ')}';
}

/// Verifies a confirmed account and saves it.
class SaveAccessToken {
  const SaveAccessToken(this._verifier, this._store);

  final CloudAccountVerifier _verifier;
  final AccessTokenStore _store;

  Future<void> call(CloudAccount account) async {
    final granted = await _verifier.verify(account);
    final missing = requiredScopes.difference(granted);
    if (missing.isNotEmpty) throw MissingScopes(missing);
    await _store.save(account);
  }
}
