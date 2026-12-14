import 'package:http/http.dart' as http;
import 'package:ostoja_proxy/domain/cloud_host_rule.dart';

/// Sends each cloud request to `<origin>/cloud/<host>/...` on the page's own
/// origin, and refuses any URL the proxy would not forward.
class ProxyRoutingClient extends http.BaseClient {
  ProxyRoutingClient(this._inner, {required this.origin});

  final http.Client _inner;
  final String origin;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final url = request.url;
    final allowed =
        url.scheme == 'https' &&
        url.userInfo.isEmpty &&
        (!url.hasPort || url.port == 443) &&
        CloudHostRule.allows(url.host);
    if (!allowed) {
      throw http.ClientException('The cloud is not reachable.', url);
    }
    final query = url.hasQuery ? '?${url.query}' : '';
    final routed =
        http.StreamedRequest(
            request.method,
            Uri.parse('$origin/cloud/${url.host}${url.path}$query'),
          )
          ..followRedirects = request.followRedirects
          ..maxRedirects = request.maxRedirects
          ..persistentConnection = request.persistentConnection
          ..headers.addAll(request.headers);
    request.finalize().listen(
      routed.sink.add,
      onError: routed.sink.addError,
      onDone: routed.sink.close,
    );
    return _inner.send(routed);
  }

  @override
  void close() => _inner.close();
}
