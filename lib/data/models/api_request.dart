import 'dart:typed_data';

/// One request whose wire bytes are fixed before it is sent, so a retry sends
/// the same bytes.
class ApiRequest {
  const ApiRequest({
    required this.method,
    required this.uri,
    required this.body,
    required this.contentType,
  });

  ApiRequest.get(this.uri)
    : method = 'GET',
      body = Uint8List(0),
      contentType = '';

  final String method;
  final Uri uri;
  final Uint8List body;
  final String contentType;
}
