import '../domain/entities/cloud_account.dart';
import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/cloud_account_verifier.dart';

const requiredScopes = {
  'channels_r',
  'channels_rw',
  'channels_ea',
  'locations_r',
  'scenes_r',
  'scenes_ea',
  'channelgroups_r',
  'channelgroups_ea',
  'schedules_r',
  'schedules_rw',
  'iodevices_r',
  'clientapps_r',
  'accessids_r',
  'account_r',
};

/// The token lacks scopes the app needs.
class MissingScopes implements Exception {
  const MissingScopes(this.missing);

  final Set<String> missing;

  @override
  String toString() =>
      'MissingScopes: ${(missing.toList()..sort()).join(', ')}';
}

/// User-facing text for a token that lacks scopes.
String missingScopesText(MissingScopes e) =>
    'The token lacks required scopes: '
    '${(e.missing.toList()..sort()).join(', ')}. '
    'Make a new token in Supla Cloud and sign in with it.';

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
