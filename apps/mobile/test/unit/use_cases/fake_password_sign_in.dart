import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';

/// Records calls in [calls]; each method can be scripted to throw.
class FakePasswordSignIn implements PasswordSignIn {
  FakePasswordSignIn({required this.session, required this.token});

  WebappSession session;
  String token;
  int newId = 10;
  List<PersonalToken> existing = [];
  Object? signInError;
  Object? personalTokensError;
  Object? deleteError;

  /// The user id per token; any other token is [userId]'s.
  final accountIds = <String, String>{};
  String userId = 'user-1';
  final accountIdErrors = <String, Object>{};
  Object? revokeError;
  final revoked = <String>[];

  /// The server of each [signIn].
  final signInServers = <Uri>[];
  final calls = <String>[];
  String? createdName;
  Set<String>? createdScopes;
  final deleted = <int>[];
  int closes = 0;

  @override
  Future<WebappSession> signIn(
    Uri server,
    String email,
    String password,
  ) async {
    calls.add('signIn');
    signInServers.add(server);
    if (signInError != null) throw signInError!;
    return session;
  }

  @override
  Future<({int id, String token})> createPersonalToken(
    WebappSession session,
    String name,
    Set<String> scopes,
  ) async {
    calls.add('createPersonalToken');
    createdName = name;
    createdScopes = scopes;
    return (id: newId, token: token);
  }

  @override
  Future<List<PersonalToken>> personalTokens(WebappSession session) async {
    calls.add('personalTokens');
    if (personalTokensError != null) throw personalTokensError!;
    return existing;
  }

  @override
  Future<void> deletePersonalToken(WebappSession session, int id) async {
    calls.add('deletePersonalToken');
    deleted.add(id);
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<String> accountId(Uri cloud, String token) async {
    calls.add('accountId');
    if (accountIdErrors[token] case final error?) throw error;
    return accountIds[token] ?? userId;
  }

  @override
  Future<void> revoke(WebappSession session) async {
    calls.add('revoke');
    if (revokeError != null) throw revokeError!;
    revoked.add(session.token);
  }

  @override
  void close() => closes++;
}
