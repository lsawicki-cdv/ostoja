import '../entities/personal_token.dart';

abstract interface class PasswordSignIn {
  Future<WebappSession> signIn(Uri server, String email, String password);

  /// Creates a token and returns it with its id.
  Future<({int id, String token})> createPersonalToken(
    WebappSession session,
    String name,
    Set<String> scopes,
  );

  Future<List<PersonalToken>> personalTokens(WebappSession session);

  Future<void> deletePersonalToken(WebappSession session, int id);

  /// The id of the user that [token] belongs to on [cloud].
  Future<String> accountId(Uri cloud, String token);

  /// Revokes the session's token.
  Future<void> revoke(WebappSession session);

  /// Releases the adapter's resources.
  void close();
}

enum SignInRefusal { wrongCredentials, locked, notConfirmed }

/// The cloud refused the e-mail sign-in. Not a `DomainError`.
class SignInRefused implements Exception {
  const SignInRefused(this.reason);

  final SignInRefusal reason;

  @override
  String toString() => 'SignInRefused: ${reason.name}';
}

/// The credentials belong to another account.
class WrongAccount implements Exception {
  const WrongAccount();

  String get message =>
      'These are the credentials of another account. '
      'Use the account you signed in with.';

  @override
  String toString() => 'WrongAccount';
}

/// The server reports another address than the one entered.
class CloudMismatch implements Exception {
  const CloudMismatch(this.host);

  final String host;

  String get message =>
      'The server reports its address as $host. Enter $host as the server.';

  @override
  String toString() => 'CloudMismatch: $host';
}
