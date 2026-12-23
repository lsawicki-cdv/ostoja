import '../domain/entities/cloud_account.dart';
import '../domain/entities/personal_token.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/password_sign_in.dart';
import 'decode_cloud_account.dart';

const _unexpected = ServerError('Unexpected answer from the cloud.');

/// A session with this much time left or less is refused, and an accepted one
/// is dropped this long before its token expires.
const minSessionLifetime = Duration(seconds: 60);

/// Trades e-mail and password for a short-lived session of the signed-in
/// account, on its own cloud only.
class UnlockManagement {
  const UnlockManagement(this._signIn, this._account);

  final PasswordSignIn _signIn;
  final CloudAccount _account;

  Future<WebappSession> call(String email, String password) async {
    // First, so that no password is sent when the token is refused.
    final userId = await _signIn.accountId(_account.baseUrl, _account.token);
    final session = await _signIn.signIn(
      origin(_account.baseUrl),
      email,
      password,
    );

    // Not revoked: nothing goes to a cloud the user did not sign in to.
    if (!sameCloud(session.baseUrl, _account.baseUrl)) {
      throw const WrongAccount();
    }

    try {
      final lifetime = session.expiresIn;
      if (lifetime == null || lifetime <= minSessionLifetime) throw _unexpected;
      final String sessionUserId;
      try {
        sessionUserId = await _signIn.accountId(session.baseUrl, session.token);
      } on Unauthorized {
        // Unauthorized from this use case always means the personal token.
        throw _unexpected;
      }
      if (sessionUserId != userId) throw const WrongAccount();
    } catch (_) {
      try {
        await _signIn.revoke(session);
      } catch (_) {}
      rethrow;
    }
    return session;
  }
}
