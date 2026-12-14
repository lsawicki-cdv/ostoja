import '../domain/cloud_host_rule.dart';
import '../domain/proxy_route.dart';

/// Decides what to do with a request (design 5.2); pure.
class RouteRequest {
  /// [devUpstream] replaces `https://<host>` as the forward base.
  const RouteRequest({required this.port, this.devUpstream});

  final int port;
  final Uri? devUpstream;

  static const _cloudMethods = {'GET', 'POST', 'PUT', 'PATCH', 'DELETE'};

  ProxyRoute call(
    String method,
    String path,
    String query,
    String? host,
    String? origin,
  ) {
    if (host != '127.0.0.1:$port' && host != 'localhost:$port') {
      return const Refuse(403, 'proxy: host not allowed');
    }
    if (origin != null &&
        origin != 'http://127.0.0.1:$port' &&
        origin != 'http://localhost:$port') {
      return const Refuse(403, 'proxy: origin not allowed');
    }

    if (!path.startsWith('/')) return _badPath;
    final raw = path.substring(1).split('/');
    final decoded = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final segment = _decode(raw[i]);
      final trailing = i == raw.length - 1;
      if (segment == null ||
          (segment.isEmpty && !trailing) ||
          segment == '.' ||
          segment == '..' ||
          segment.contains('/') ||
          segment.contains(r'\')) {
        return _badPath;
      }
      decoded.add(segment);
    }

    if (decoded.first != 'cloud' || decoded.length < 2) {
      if (method != 'GET' && method != 'HEAD') {
        return const Refuse(405, 'proxy: method not allowed');
      }
      final file = decoded.where((s) => s.isNotEmpty).join('/');
      return ServeFile(file.isEmpty ? 'index.html' : file);
    }

    final cloudHost = decoded[1];
    if (!CloudHostRule.allows(cloudHost)) {
      return const Refuse(403, 'proxy: cloud host not allowed');
    }
    if (raw.length < 3 || raw[2] != 'api') {
      return const Refuse(404, 'proxy: not found');
    }
    if (!_cloudMethods.contains(method)) {
      return const Refuse(405, 'proxy: method not allowed');
    }
    final base = devUpstream?.origin ?? 'https://$cloudHost';
    final rest = '/${raw.skip(2).join('/')}';
    return Forward(Uri.parse('$base$rest${query.isEmpty ? '' : '?$query'}'));
  }

  static const _badPath = Refuse(400, 'proxy: bad path');

  static String? _decode(String segment) {
    try {
      return Uri.decodeComponent(segment);
    } on ArgumentError {
      return null;
    }
  }
}
