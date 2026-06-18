// ─── Exceptions (thrown in data layer) ─────────────────────────────────────

class ServerException implements Exception {
  final String message;
  const ServerException(this.message);
  @override
  String toString() => message;
}

class CacheException implements Exception {
  final String message;
  const CacheException(this.message);
  @override
  String toString() => message;
}

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

class StreamException implements Exception {
  final String message;
  const StreamException(this.message);
  @override
  String toString() => message;
}

/// A [StreamException] caused specifically by a timeout — either the server
/// never accepted the connection, or the SSE stream stalled mid-response.
/// Subtypes [StreamException] so existing `StreamException`→`StreamFailure`
/// handling still catches it, while callers can special-case the timeout.
class StreamTimeoutException extends StreamException {
  const StreamTimeoutException([super.message = 'Stream timed out']);
}
