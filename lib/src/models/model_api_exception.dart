import 'dart:convert';

/// A model's API answered with an error.
///
/// StructuredKit does not retry these. A lost connection is not one of them:
/// it arrives as the HTTP client's own exception.
final class ModelApiException implements Exception {
  /// Creates an exception.
  const ModelApiException(
    this.message, {
    required this.body,
    this.statusCode,
    this.headers = const {},
  });

  /// Reads the message from the [body] of an error response.
  factory ModelApiException.fromBody(
    String body, {
    int? statusCode,
    Map<String, String> headers = const {},
  }) => ModelApiException(
    _messageIn(body),
    body: body,
    statusCode: statusCode,
    headers: headers,
  );

  /// What went wrong, in the API's words.
  final String message;

  /// The HTTP status, or null if the error came after the reply had started.
  final int? statusCode;

  /// The response's headers, such as `retry-after`, with names in lower case.
  /// Empty if the error came after the reply had started.
  final Map<String, String> headers;

  /// Everything the API sent about the error.
  final String body;

  @override
  String toString() => statusCode == null
      ? 'ModelApiException: $message'
      : 'ModelApiException: HTTP $statusCode, $message';
}

/// All three APIs, and most servers like them, send `{"error": {"message"}}`.
String _messageIn(String body) {
  try {
    if (jsonDecode(body) case {'error': final Object error}) {
      return switch (error) {
        {'message': final String message} => message,
        final String message => message,
        _ => body,
      };
    }
  } on FormatException {
    // A proxy may answer with a web page.
  }
  return body.trim().isEmpty ? 'no details' : body;
}
