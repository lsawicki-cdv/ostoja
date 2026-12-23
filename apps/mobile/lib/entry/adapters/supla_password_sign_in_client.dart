import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/personal_token.dart';
import '../../domain/errors/errors.dart';
import '../../domain/repositories/password_sign_in.dart';
import '../../use_cases/decode_cloud_account.dart';
import 'http_errors.dart';

/// E-mail and password sign-in against Supla Cloud. One instance serves one
/// sign-in, unlock or revoke. No exception carries a body, header or credential.
class SuplaPasswordSignInClient implements PasswordSignIn {
  SuplaPasswordSignInClient({
    required this.allowCleartext,
    this.timeout = const Duration(seconds: 10),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final bool allowCleartext;
  final Duration timeout;
  final http.Client _http;

  /// Releases the HTTP connections; the client is unusable afterwards.
  @override
  void close() => _http.close();

  @override
  Future<WebappSession> signIn(
    Uri server,
    String email,
    String password,
  ) async {
    final response = await _send(
      'POST',
      origin(server).resolve('/api/webapp-auth'),
      body: {'username': email, 'password': password},
    );
    switch (response.statusCode) {
      case 401:
        throw const SignInRefused(SignInRefusal.wrongCredentials);
      case 429:
        throw const SignInRefused(SignInRefusal.locked);
      case 409:
        throw const SignInRefused(SignInRefusal.notConfirmed);
    }
    _check(response.statusCode);
    final json = _decode(response);
    try {
      final map = json as Map<String, dynamic>;
      final token = map['access_token'] as String;
      final target = map['target_url'] as String?;
      final base = target == null
          ? origin(server)
          : origin(parseCloudUrl(target, allowCleartext: allowCleartext));
      final seconds = map['expires_in'];
      return WebappSession(
        baseUrl: base,
        token: token,
        expiresIn: seconds is int && seconds > 0
            ? Duration(seconds: seconds)
            : null,
      );
    } on Object {
      throw const ServerError('Unexpected answer from the cloud.');
    }
  }

  @override
  Future<({int id, String token})> createPersonalToken(
    WebappSession session,
    String name,
    Set<String> scopes,
  ) async {
    final response = await _pat(
      session,
      'POST',
      '',
      body: {'name': name, 'scope': scopes.join(' ')},
    );
    final json = _decode(response);
    try {
      final map = json as Map<String, dynamic>;
      return (id: map['id'] as int, token: map['token'] as String);
    } on Object {
      throw const ServerError('Unexpected answer from the cloud.');
    }
  }

  @override
  Future<List<PersonalToken>> personalTokens(WebappSession session) async {
    final json = _decode(await _pat(session, 'GET', ''));
    try {
      return [
        for (final t in (json as List).cast<Map<String, dynamic>>())
          PersonalToken(id: t['id'] as int, name: t['name'] as String),
      ];
    } on Object {
      throw const ServerError('Unexpected answer from the cloud.');
    }
  }

  @override
  Future<void> deletePersonalToken(WebappSession session, int id) async {
    await _pat(session, 'DELETE', '/$id');
  }

  @override
  Future<String> accountId(Uri cloud, String token) async {
    final response = await _send(
      'GET',
      origin(cloud).resolve('/api/3/token-info'),
      bearer: token,
    );
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw Unauthorized('The cloud refused the token (HTTP $status).');
    }
    _check(status);
    if (_decode(response) case {'userShortUniqueId': final String id}
        when id.isNotEmpty) {
      return id;
    }
    throw const ServerError('Unexpected answer from the cloud.');
  }

  @override
  Future<void> revoke(WebappSession session) async {
    final response = await _send(
      'POST',
      origin(session.baseUrl).resolve('/api/3/logout'),
      bearer: session.token,
    );
    _check(response.statusCode);
  }

  Future<http.Response> _pat(
    WebappSession session,
    String method,
    String suffix, {
    Map<String, Object?>? body,
  }) async {
    final response = await _send(
      method,
      origin(session.baseUrl).resolve('/api/3/oauth-personal-tokens$suffix'),
      body: body,
      bearer: session.token,
    );
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw const ServerError('The cloud refused to create a token.');
    }
    _check(status);
    return response;
  }

  Future<http.Response> _send(
    String method,
    Uri url, {
    Map<String, Object?>? body,
    String? bearer,
  }) {
    final request = http.Request(method, url)
      ..headers['Accept'] = 'application/json';
    if (bearer != null) request.headers['Authorization'] = 'Bearer $bearer';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return sendMapped(_http, request, timeout);
  }

  void _check(int status) {
    if (status >= 500) throw ServerError('The cloud failed (HTTP $status).');
    if (status >= 400) {
      throw ServerError('Unexpected answer from the cloud (HTTP $status).');
    }
  }

  Object? _decode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on Object {
      throw const ServerError('Unexpected answer from the cloud.');
    }
  }
}
