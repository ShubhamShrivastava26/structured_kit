import 'package:http/http.dart' as http;

import '../engine/text_model.dart';
import 'http_stream.dart';
import 'provider_schema.dart';

/// A Gemini model behind Google's `streamGenerateContent` API.
///
/// Do not ship an API key inside an app: anyone can read it there. Send the
/// requests through a server of your own and make that the [baseUrl].
final class GeminiModel implements TextModel {
  /// Creates a model that sends requests under [baseUrl], or to Google if that
  /// is null.
  const GeminiModel({
    required this.model,
    required this.apiKey,
    this.baseUrl,
    this.options = const {},
    this.client,
  });

  static final _google = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta',
  );

  /// The model's name, without `models/` in front.
  final String model;

  /// The key for the API.
  final String apiKey;

  /// Where the API is, up to and including `v1beta`.
  final Uri? baseUrl;

  /// More fields for the request, such as
  /// `{'generationConfig': {'seed': 1}}`.
  final Map<String, Object?> options;

  /// Sends the requests. It is never closed here. If null, each request uses
  /// a client of its own.
  final http.Client? client;

  @override
  bool get supportsSchema => true;

  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    final system = [
      for (final message in request.messages)
        if (message.role == MessageRole.system) {'text': message.text},
    ];
    final url = addPath(
      baseUrl ?? _google,
      'models/$model:streamGenerateContent',
    );
    return streamReply(
      client: client,
      url: url.replace(queryParameters: {...url.queryParameters, 'alt': 'sse'}),
      headers: {'x-goog-api-key': apiKey},
      body: withOptions({
        if (system.isNotEmpty) 'systemInstruction': {'parts': system},
        'contents': [
          for (final message in request.messages)
            if (message.role != MessageRole.system)
              {
                'role': message.role == MessageRole.user ? 'user' : 'model',
                'parts': [
                  {'text': message.text},
                ],
              },
        ],
        'generationConfig': {
          'maxOutputTokens': ?request.maxOutputTokens,
          if (request.schema case final schema?)
            'responseFormat': {
              'text': {
                'mimeType': 'APPLICATION_JSON',
                'schema': geminiSchema(schema),
              },
            },
        },
      }, options),
      read: (event) sync* {
        if (event case {'promptFeedback': {'blockReason': String _}}) {
          yield const FinishChunk(FinishReason.refused);
        }
        final candidates = event['candidates'];
        if (candidates is! List<Object?> || candidates.isEmpty) return;
        final candidate = candidates.first! as Map<String, Object?>;
        if (candidate case {'content': {'parts': final List<Object?> parts}}) {
          for (final part in parts) {
            if (part case {
              'text': final String text,
            } when part['thought'] != true) {
              yield TextChunk(text);
            }
          }
        }
        if (candidate['finishReason'] case final String reason) {
          yield FinishChunk(_finishReason(reason));
        }
      },
    );
  }

  static FinishReason _finishReason(String reason) => switch (reason) {
    'STOP' => FinishReason.complete,
    'MAX_TOKENS' || 'CONTINUATION' => FinishReason.cutOff,
    'SAFETY' ||
    'RECITATION' ||
    'LANGUAGE' ||
    'BLOCKLIST' ||
    'PROHIBITED_CONTENT' ||
    'SPII' ||
    'ESCALATION' ||
    'PUP_LIMITED_DISABLED' => FinishReason.refused,
    _ => FinishReason.other,
  };
}
