import '../domain/entities/cloud_account.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/password_sign_in.dart';
import 'decode_cloud_account.dart';
import 'save_access_token.dart';

const _unexpected = ServerError('Unexpected answer from the cloud.');

/// Signs in with e-mail and password, mints a personal token named after
/// this install, verifies and saves it, and removes the install's older ones.
class SignInWithPassword {
  const SignInWithPassword(this._signIn, this._store, this._decode, this._save);

  final PasswordSignIn _signIn;
  final AccessTokenStore _store;
  final DecodeCloudAccount _decode;
  final SaveAccessToken _save;

  Future<CloudAccount> call(Uri server, String email, String password) async {
    final name = 'Ostoja · ${await _store.installId()}';
    final session = await _signIn.signIn(server, email, password);

    // The default cloud may only hand out sessions on *.supla.org.
    if (sameCloud(server, suplaCloud)) {
      final host = session.baseUrl.host.toLowerCase();
      if (host != 'cloud.supla.org' && !host.endsWith('.supla.org')) {
        throw _unexpected;
      }
    }

    final created = await _signIn.createPersonalToken(
      session,
      name,
      requiredScopes,
    );
    final CloudAccount account;
    try {
      try {
        account = _decode(created.token);
      } on Exception {
        throw _unexpected;
      }
      if (!sameCloud(origin(account.baseUrl), origin(session.baseUrl))) {
        throw CloudMismatch(account.baseUrl.host);
      }
      await _save(account);
    } catch (_) {
      try {
        await _signIn.deletePersonalToken(session, created.id);
      } catch (_) {}
      rethrow;
    }

    try {
      for (final t in await _signIn.personalTokens(session)) {
        if (t.name == name && t.id != created.id) {
          await _signIn.deletePersonalToken(session, t.id);
        }
      }
    } catch (_) {}
    return account;
  }
}
