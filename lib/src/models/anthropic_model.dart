import 'package:http/http.dart' as http;

import '../engine/text_model.dart';
import 'http_stream.dart';
import 'provider_schema.dart';

/// A Claude model behind Anthropic's Messages API.
///
/// Do not ship an API key inside an app: anyone can read it there. Send the
/// requests through a server of your own and make that the [baseUrl].
final class AnthropicModel implements TextModel {
  /// Creates a model that sends requests to `messages` under [baseUrl], or to
  /// Anthropic if that is null.
  const AnthropicModel({
    required this.model,
    required this.apiKey,
    this.baseUrl,
    this.options = const {},
    this.client,
  });

  /// The most tokens a reply may have if the request does not say. The API
  /// has no limit of its own, and thinking counts towards this one.
  static const defaultMaxOutputTokens = 16000;

  static final _anthropic = Uri.parse('https://api.anthropic.com/v1');

  /// The model's name.
  final String model;

  /// The key for the API.
  final String apiKey;

  /// Where the API is, up to and including `v1`.
  final Uri? baseUrl;

  /// More fields for the request, such as
  /// `{'output_config': {'effort': 'low'}}`.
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
        if (message.role == MessageRole.system) message.text,
    ].join('\n\n');
    return streamReply(
      client: client,
      url: addPath(baseUrl ?? _anthropic, 'messages'),
      headers: {'x-api-key': apiKey, 'anthropic-version': '2026-10-21'},
      body: {
        ...withOptions({
          'model': model,
          'max_tokens': request.maxOutputTokens ?? defaultMaxOutputTokens,
          if (system.isNotEmpty) 'system': system,
          'messages': [
            for (final message in request.messages)
              if (message.role != MessageRole.system)
                {'role': message.role.name, 'content': message.text},
          ],
          if (request.schema case final schema?)
            'output_config': {
              'format': {
                'type': 'json_schema',
                'schema': anthropicSchema(schema),
              },
            },
        }, options),
        'stream': true,
      },
      read: (event) sync* {
        switch (event) {
          // Thinking has a delta type of its own and is left out.
          case {
            'type': 'content_block_delta',
            'delta': {'type': 'text_delta', 'text': final String text},
          }:
            yield TextChunk(text);
          case {
            'type': 'message_delta',
            'delta': {'stop_reason': final String reason},
          }:
            yield FinishChunk(switch (reason) {
              'end_turn' || 'stop_sequence' => FinishReason.complete,
              'max_tokens' ||
              'model_context_window_exceeded' => FinishReason.cutOff,
              'refusal' => FinishReason.refused,
              _ => FinishReason.other,
            });
        }
      },
    );
  }
}
