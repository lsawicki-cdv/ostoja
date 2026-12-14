/// Command-line settings of the proxy (design 5.1).
class ProxyConfig {
  const ProxyConfig({required this.port, this.webDir, this.devUpstream});

  final int port;
  final String? webDir;
  final Uri? devUpstream;

  /// Throws [FormatException] with a short message for any refused argument.
  factory ProxyConfig.parse(List<String> args) {
    var port = 8080;
    String? webDir;
    Uri? devUpstream;
    for (var i = 0; i < args.length; i += 2) {
      final flag = args[i];
      if (flag != '--port' && flag != '--web-dir' && flag != '--dev-upstream') {
        throw FormatException('unknown argument: $flag');
      }
      if (i + 1 >= args.length) {
        throw FormatException('$flag needs a value');
      }
      final value = args[i + 1];
      switch (flag) {
        case '--port':
          final p = int.tryParse(value);
          if (p == null || p < 0 || p > 65535) {
            throw const FormatException('--port must be 0-65535');
          }
          port = p;
        case '--web-dir':
          webDir = value;
        default:
          devUpstream = _loopbackUpstream(value);
      }
    }
    return ProxyConfig(port: port, webDir: webDir, devUpstream: devUpstream);
  }
}

Uri _loopbackUpstream(String value) {
  final uri = Uri.tryParse(value);
  const message =
      '--dev-upstream must be http://127.0.0.1:<port> '
      'or http://localhost:<port>';
  if (uri == null ||
      uri.scheme != 'http' ||
      (uri.host != '127.0.0.1' && uri.host != 'localhost') ||
      !uri.hasPort ||
      uri.port == 0 ||
      uri.userInfo.isNotEmpty ||
      (uri.path.isNotEmpty && uri.path != '/') ||
      uri.hasQuery ||
      uri.hasFragment) {
    throw const FormatException(message);
  }
  return uri;
}
