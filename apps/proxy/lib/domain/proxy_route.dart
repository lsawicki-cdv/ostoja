/// What the proxy does with a request.
sealed class ProxyRoute {
  const ProxyRoute();
}

/// Forward the request to [target].
class Forward extends ProxyRoute {
  const Forward(this.target);

  final Uri target;
}

/// Serve [relativePath] from the web build's directory.
class ServeFile extends ProxyRoute {
  const ServeFile(this.relativePath);

  final String relativePath;
}

/// Answer [status] with [reason], a short text that names no host or path.
class Refuse extends ProxyRoute {
  const Refuse(this.status, this.reason);

  final int status;
  final String reason;
}
