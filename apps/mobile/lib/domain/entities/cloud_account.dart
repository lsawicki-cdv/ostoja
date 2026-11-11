/// A Supla Cloud address with the access token for it.
class CloudAccount {
  const CloudAccount({required this.baseUrl, required this.token});

  final Uri baseUrl;
  final String token;

  @override
  bool operator ==(Object other) =>
      other is CloudAccount && other.baseUrl == baseUrl && other.token == token;

  @override
  int get hashCode => Object.hash(baseUrl, token);

  @override
  String toString() => 'CloudAccount($baseUrl)';
}
