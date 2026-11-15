/// Raised when a successful response does not match the published C2/C3 shape.
class ProtocolException implements Exception {
  const ProtocolException(this.message);

  final String message;

  @override
  String toString() => 'ProtocolException($message)';
}
