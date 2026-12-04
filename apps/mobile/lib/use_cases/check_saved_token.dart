import '../domain/entities/cloud_account.dart';
import '../domain/repositories/cloud_account_verifier.dart';
import 'save_access_token.dart';

/// Re-checks the saved token's scopes at the start of a session. Clears
/// nothing; the caller decides what a failure means.
class CheckSavedToken {
  const CheckSavedToken(this._verifier);

  final CloudAccountVerifier _verifier;

  /// Throws [MissingScopes], or the verifier's `DomainError`.
  Future<void> call(CloudAccount account) async {
    final missing = requiredScopes.difference(await _verifier.verify(account));
    if (missing.isNotEmpty) throw MissingScopes(missing);
  }
}
