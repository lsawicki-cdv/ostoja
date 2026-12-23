/// The short-lived webapp token and the account's cloud URL. Never stored;
/// a separate type from `CloudAccount` so it cannot reach the token store.
class WebappSession {
  const WebappSession({
    required this.baseUrl,
    required this.token,
    this.expiresIn,
  });

  final Uri baseUrl;
  final String token;

  /// The token's lifetime; null when the cloud gave none.
  final Duration? expiresIn;

  @override
  String toString() => 'WebappSession';
}

/// An entry in the account's personal access token list.
class PersonalToken {
  const PersonalToken({required this.id, required this.name});

  final int id;
  final String name;
}
