enum PlannerErrorKind {
  /// No key / proxy / model saved yet.
  notConfigured,

  /// The AI provider refused the user's API key.
  keyRejected,

  /// The proxy's access token is wrong or missing.
  proxyToken,
  rateLimited,
  network,
  timeout,

  /// The model declined the goal.
  refused,

  /// The answer could not be turned into tasks.
  invalidResponse,

  /// The provider or proxy rejected the request itself (e.g. unknown model).
  badRequest,
  server,
}

/// A failure with a message written for the user.
class PlannerException implements Exception {
  const PlannerException(this.kind, this.message);

  final PlannerErrorKind kind;
  final String message;

  /// Errors the user fixes in the settings sheet.
  bool get needsSettings =>
      kind == PlannerErrorKind.notConfigured ||
      kind == PlannerErrorKind.keyRejected ||
      kind == PlannerErrorKind.proxyToken ||
      kind == PlannerErrorKind.badRequest;

  @override
  String toString() => message;
}
