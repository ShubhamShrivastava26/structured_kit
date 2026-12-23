import 'package:http/http.dart' as http;

import '../engine/text_model.dart';
import 'http_stream.dart';
import 'provider_schema.dart';

/// A model behind OpenAI's Chat Completions API, or a server that copies it,
/// such as Ollama.
///
/// Do not ship an API key inside an app: anyone can read it there. Send the
/// requests through a server of your own and make that the [baseUrl].
final class OpenAICompatibleModel implements TextModel {
  /// Creates a model that sends requests to `chat/completions` under
  /// [baseUrl], such as `https://api.openai.com/v1` or
  /// `http://localhost:11434/v1`.
  ///
  /// Set [supportsSchema] to false if the server or model does not accept a
  /// JSON Schema in `response_format`.
  const OpenAICompatibleModel({
    required this.baseUrl,
    required this.model,
    this.apiKey,
    this.supportsSchema = true,
    this.options = const {},
    this.client,
  });

  /// Where the API is, up to and including its version.
  final Uri baseUrl;

  /// The model's name, as the server knows it.
  final String model;

  /// Sent as a bearer token, if the server needs one.
  final String? apiKey;

  @override
  final bool supportsSchema;

  /// More fields for the request, such as `{'temperature': 0}`.
  final Map<String, Object?> options;

  /// Sends the requests. It is never closed here. If null, each request uses
  /// a client of its own.
  final http.Client? client;

  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    final schema = request.schema;
    final strictSchema = schema == null ? null : openAIStrictSchema(schema);
    var refused = false;
    return streamReply(
      client: client,
      url: addPath(baseUrl, 'chat/completions'),
      headers: {if (apiKey case final key?) 'authorization': 'Bearer $key'},
      body: {
        ...withOptions({
          'model': model,
          'messages': [
            for (final message in request.messages)
              {'role': message.role.name, 'content': message.text},
          ],
          'max_completion_tokens': ?request.maxOutputTokens,
          if (schema != null)
            'response_format': {
              'type': 'json_schema',
              'json_schema': {
                'name': 'reply',
                'strict': strictSchema != null,
                'schema': strictSchema ?? schema,
              },
            },
        }, options),
        'stream': true,
      },
      read: (event) sync* {
        final choices = event['choices'];
        if (choices is! List<Object?> || choices.isEmpty) return;
        final choice = choices.first! as Map<String, Object?>;
        if (choice['delta'] case final Map<String, Object?> delta) {
          if (delta['content'] case final String text when text.isNotEmpty) {
            yield TextChunk(text);
          }
          // Kept as text, so the app can see what the model said.
          if (delta['refusal'] case final String text when text.isNotEmpty) {
            refused = true;
            yield TextChunk(text);
          }
        }
        if (choice['finish_reason'] case final String reason) {
          yield FinishChunk(switch (reason) {
            _ when refused => FinishReason.refused,
            'stop' => FinishReason.complete,
            'length' => FinishReason.cutOff,
            'content_filter' => FinishReason.refused,
            _ => FinishReason.other,
          });
        }
      },
    );
  }
}
