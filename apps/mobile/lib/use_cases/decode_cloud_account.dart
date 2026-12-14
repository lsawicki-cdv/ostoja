import 'dart:convert';

import '../domain/entities/cloud_account.dart';

/// The token carries no usable cloud URL; the user must type one.
class UrlNeeded implements Exception {
  const UrlNeeded();

  @override
  String toString() => 'UrlNeeded: enter the cloud URL';
}

/// The URL is `http://` and cleartext is not allowed.
class CleartextRejected implements Exception {
  const CleartextRejected();

  @override
  String toString() => 'CleartextRejected: only https:// is accepted';
}

/// The address carries user info (`user@host`), which can disguise the host.
class SuspiciousAddress implements Exception {
  const SuspiciousAddress();

  @override
  String toString() => 'SuspiciousAddress: the address carries user info';
}

/// The production Supla Cloud, the default sign-in server.
final suplaCloud = Uri.parse('https://cloud.supla.org');

/// Applies the URL rules: http(s) with a host, no user info, and `http` only
/// when [allowCleartext] is set.
Uri parseCloudUrl(String text, {required bool allowCleartext}) {
  final url = Uri.tryParse(text.trim());
  if (url == null ||
      !(url.scheme == 'https' || url.scheme == 'http') ||
      url.host.isEmpty) {
    throw const UrlNeeded();
  }
  if (url.userInfo.isNotEmpty) throw const SuspiciousAddress();
  if (url.scheme == 'http' && !allowCleartext) throw const CleartextRejected();
  return url;
}

int _port(Uri u) => u.hasPort ? u.port : (u.scheme == 'https' ? 443 : 80);

/// True when scheme, host (case-insensitive) and effective port match.
bool sameCloud(Uri a, Uri b) =>
    a.scheme == b.scheme &&
    a.host.toLowerCase() == b.host.toLowerCase() &&
    _port(a) == _port(b);

/// True for `cloud.supla.org` and any `*.supla.org` host.
bool isSuplaOrgHost(String host) {
  final h = host.toLowerCase();
  return h == 'cloud.supla.org' || h.endsWith('.supla.org');
}

/// Scheme, host and port only: no path, query or trailing slash.
Uri origin(Uri u) =>
    Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null);

/// Builds the account from a pasted token so the UI can show the host
/// before any request is sent (threats T2).
class DecodeCloudAccount {
  const DecodeCloudAccount({this.allowCleartext = false});

  final bool allowCleartext;

  /// Takes the URL from [manualUrl] or, if null, from the token's last
  /// `.`-separated segment (base64 of the cloud address).
  CloudAccount call(String token, {String? manualUrl}) {
    final url = parseCloudUrl(
      manualUrl ?? _decodeSuffix(token) ?? '',
      allowCleartext: allowCleartext,
    );
    return CloudAccount(baseUrl: url, token: token);
  }

  String? _decodeSuffix(String token) {
    final dot = token.lastIndexOf('.');
    if (dot < 0) return null;
    var segment = token
        .substring(dot + 1)
        .replaceAll('-', '+')
        .replaceAll('_', '/')
        .replaceAll('=', '');
    segment = segment.padRight((segment.length + 3) ~/ 4 * 4, '=');
    try {
      return utf8.decode(base64.decode(segment));
    } on FormatException {
      return null;
    }
  }
}
