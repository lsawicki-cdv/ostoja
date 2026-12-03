sealed class DomainError implements Exception {
  const DomainError(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// 401/403: the token is missing, expired or lacks a scope.
class Unauthorized extends DomainError {
  const Unauthorized(super.message);
}

/// Network error or timeout.
class NotReachable extends DomainError {
  const NotReachable(super.message);
}

/// 4xx answer to an action.
class ActionRejected extends DomainError {
  const ActionRejected(super.message);
}

/// 409 answer to a write: the thing changed elsewhere.
class Conflict extends DomainError {
  const Conflict(super.message);
}

/// 5xx answer, any other 4xx on a read, or a 2xx answer that cannot be parsed.
class ServerError extends DomainError {
  const ServerError(super.message);
}
