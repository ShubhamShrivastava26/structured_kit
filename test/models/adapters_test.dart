@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

import '../shape/recipe.dart';

/// Answers every request with a saved response, in pieces of [size] bytes.
MockClient _saved(
  String file, {
  int status = 200,
  int size = 7,
  void Function(http.BaseRequest request, Map<String, Object?> body)? onSend,
}) => MockClient.streaming((request, body) async {
  onSend?.call(
    request,
    jsonDecode(await body.bytesToString()) as Map<String, Object?>,
  );
  final bytes = File('test/models/responses/$file').readAsBytesSync();
  return http.StreamedResponse(
    Stream.fromIterable([
      for (var i = 0; i < bytes.length; i += size)
        bytes.sublist(i, i + size > bytes.length ? bytes.length : i + size),
    ]),
    status,
    headers: {'retry-after': '3'},
  );
});

TextModel _openAI(
  http.Client client, {
  Map<String, Object?> options = const {},
  bool supportsSchema = true,
}) => OpenAICompatibleModel(
  baseUrl: Uri.parse('https://example.test/v1/'),
  model: 'm',
  apiKey: 'secret',
  supportsSchema: supportsSchema,
  options: options,
  client: client,
);

TextModel _anthropic(
  http.Client client, {
  Map<String, Object?> options = const {},
}) => AnthropicModel(
  model: 'm',
  apiKey: 'secret',
  options: options,
  client: client,
);

TextModel _gemini(
  http.Client client, {
  Map<String, Object?> options = const {},
}) =>
    GeminiModel(model: 'm', apiKey: 'secret', options: options, client: client);

const _messages = [
  ModelMessage(MessageRole.system, 'Be brief.'),
  ModelMessage(MessageRole.user, 'Hi'),
  ModelMessage(MessageRole.assistant, 'Hello'),
  ModelMessage(MessageRole.user, 'A dal'),
];

Future<StructuredOutputException> _rejected(TextModel model) async {
  try {
    await StructuredKit(model).generate(recipeShape, prompt: 'A quick dal');
  } on StructuredOutputException catch (error) {
    return error;
  }
  throw TestFailure('No exception was thrown.');
}

/// The request a model sends for [request].
Future<(http.BaseRequest, Map<String, Object?>)> _sent(
  TextModel Function(http.Client client) model,
  String file,
  ModelRequest request,
) async {
  late (http.BaseRequest, Map<String, Object?>) sent;
  final client = _saved(file, onSend: (r, body) => sent = (r, body));
  await model(client).generate(request).drain<void>();
  return sent;
}

void main() {
  final adapters = {
    'OpenAI-compatible': (
      model: _openAI,
      normal: 'documented/openai-normal.sse',
      cutOff: 'recorded/ollama-cut-off.sse',
      refusal: 'documented/openai-refusal.sse',
      error: 'recorded/ollama-error.json',
      message: "model 'no-such-model' not found",
    ),
    'Anthropic': (
      model: _anthropic,
      normal: 'documented/anthropic-normal.sse',
      cutOff: 'documented/anthropic-cut-off.sse',
      refusal: 'documented/anthropic-refusal.sse',
      error: 'documented/anthropic-error.json',
      message: 'The requested resource could not be found.',
    ),
    'Gemini': (
      model: _gemini,
      normal: 'documented/gemini-normal.sse',
      cutOff: 'documented/gemini-cut-off.sse',
      refusal: 'documented/gemini-refusal.sse',
      error: 'documented/gemini-error.json',
      message: 'API key not valid. Please pass a valid API key.',
    ),
  };

  for (final MapEntry(key: name, value: adapter) in adapters.entries) {
    group(name, () {
      test('a normal reply, split anywhere', () async {
        for (final size in [1, 7, 1000000]) {
          final model = adapter.model(_saved(adapter.normal, size: size));
          final result = await StructuredKit(
            model,
          ).generate(recipeShape, prompt: 'A quick dal');
          expect(result.value.title, 'Dal');
          expect(result.value.steps, ['Boil']);
          expect(
            result.text,
            '{"title":"Dal","minutes":25,"level":"easy","steps":["Boil"],'
            '"note":null}',
          );
          expect(result.attempts, 1);
        }
      });

      test('a cut-off reply is not retried', () async {
        final error = await _rejected(adapter.model(_saved(adapter.cutOff)));
        expect(error.attempts.single.finishReason, FinishReason.cutOff);
      });

      test('a refusal is not retried', () async {
        final error = await _rejected(adapter.model(_saved(adapter.refusal)));
        expect(error.attempts.single.finishReason, FinishReason.refused);
      });

      test('an API error reaches the app', () async {
        final model = adapter.model(_saved(adapter.error, status: 429));
        await expectLater(
          StructuredKit(model).generate(recipeShape, prompt: 'A quick dal'),
          throwsA(
            isA<ModelApiException>()
                .having((e) => e.message, 'message', adapter.message)
                .having((e) => e.statusCode, 'statusCode', 429)
                .having((e) => e.headers['retry-after'], 'retry-after', '3')
                .having((e) => '$e', 'text', isNot(contains('secret'))),
          ),
        );
      });
    });
  }

  test('a reply recorded from Ollama', () async {
    final result = await StructuredKit(
      _openAI(_saved('recorded/ollama-normal.sse')),
    ).generate(recipeShape, prompt: 'A quick dal');
    expect(result.value.title, 'Quick Dal');
    expect(result.value.steps, hasLength(3));
    expect(result.repairs, isEmpty);
  });

  test('what a model said when it refused is kept', () async {
    for (final model in [
      _openAI(_saved('documented/openai-refusal.sse')),
      _anthropic(_saved('documented/anthropic-refusal.sse')),
    ]) {
      final error = await _rejected(model);
      expect(error.attempts.single.text, "I can't help with that.");
    }
  });

  test(
    'an error in the middle of an Anthropic reply reaches the app',
    () async {
      final model = _anthropic(
        _saved('documented/anthropic-error-mid-reply.sse'),
      );
      await expectLater(
        StructuredKit(model).generate(recipeShape, prompt: 'A quick dal'),
        throwsA(
          isA<ModelApiException>()
              .having((e) => e.message, 'message', 'Overloaded')
              .having((e) => e.statusCode, 'statusCode', null),
        ),
      );
    },
  );

  test('a prompt that Gemini blocks counts as refused', () async {
    final error = await _rejected(
      _gemini(_saved('documented/gemini-blocked-prompt.sse')),
    );
    expect(error.attempts.single.finishReason, FinishReason.refused);
  });

  group('requests', () {
    const schema = {
      'type': 'object',
      'properties': {
        'a': {'type': 'integer', 'minimum': 1},
      },
      'required': ['a'],
      'additionalProperties': false,
    };
    const full = ModelRequest(_messages, schema: schema, maxOutputTokens: 50);

    test('OpenAI-compatible', () async {
      final (request, body) = await _sent(
        (client) => _openAI(client, options: {'temperature': 0}),
        'documented/openai-normal.sse',
        full,
      );
      expect('${request.url}', 'https://example.test/v1/chat/completions');
      expect(request.method, 'POST');
      expect(request.headers['authorization'], 'Bearer secret');
      expect(request.headers['content-type'], startsWith('application/json'));
      expect(body, {
        'model': 'm',
        'messages': [
          {'role': 'system', 'content': 'Be brief.'},
          {'role': 'user', 'content': 'Hi'},
          {'role': 'assistant', 'content': 'Hello'},
          {'role': 'user', 'content': 'A dal'},
        ],
        'max_completion_tokens': 50,
        'response_format': {
          'type': 'json_schema',
          'json_schema': {'name': 'reply', 'strict': true, 'schema': schema},
        },
        'temperature': 0,
        'stream': true,
      });
    });

    test('OpenAI-compatible, with a schema strict mode cannot hold', () async {
      const loose = {
        'type': 'object',
        'properties': {
          'a': {'type': 'string'},
        },
      };
      final (_, body) = await _sent(
        _openAI,
        'documented/openai-normal.sse',
        const ModelRequest(_messages, schema: loose),
      );
      expect(body['response_format'], {
        'type': 'json_schema',
        'json_schema': {'name': 'reply', 'strict': false, 'schema': loose},
      });
    });

    test('Anthropic', () async {
      final (request, body) = await _sent(
        (client) => _anthropic(
          client,
          options: {
            'output_config': {'effort': 'low'},
          },
        ),
        'documented/anthropic-normal.sse',
        full,
      );
      expect('${request.url}', 'https://api.anthropic.com/v1/messages');
      expect(request.headers['x-api-key'], 'secret');
      expect(request.headers['anthropic-version'], '2026-10-21');
      expect(body, {
        'model': 'm',
        'max_tokens': 50,
        'system': 'Be brief.',
        'messages': [
          {'role': 'user', 'content': 'Hi'},
          {'role': 'assistant', 'content': 'Hello'},
          {'role': 'user', 'content': 'A dal'},
        ],
        'output_config': {
          'format': {
            'type': 'json_schema',
            'schema': {
              'type': 'object',
              'properties': {
                'a': {'type': 'integer'},
              },
              'required': ['a'],
              'additionalProperties': false,
            },
          },
          'effort': 'low',
        },
        'stream': true,
      });
    });

    test('Gemini', () async {
      final (request, body) = await _sent(
        (client) => _gemini(
          client,
          options: {
            'generationConfig': {'seed': 1},
          },
        ),
        'documented/gemini-normal.sse',
        full,
      );
      expect(
        '${request.url}',
        'https://generativelanguage.googleapis.com/v1beta/models/'
            'm:streamGenerateContent?alt=sse',
      );
      expect(request.headers['x-goog-api-key'], 'secret');
      Map<String, Object?> content(String role, String text) => {
        'role': role,
        'parts': [
          {'text': text},
        ],
      };
      expect(body, {
        'systemInstruction': {
          'parts': [
            {'text': 'Be brief.'},
          ],
        },
        'contents': [
          content('user', 'Hi'),
          content('model', 'Hello'),
          content('user', 'A dal'),
        ],
        'generationConfig': {
          'maxOutputTokens': 50,
          'responseFormat': {
            'text': {'mimeType': 'APPLICATION_JSON', 'schema': schema},
          },
          'seed': 1,
        },
      });
    });

    test('without a schema or limit, neither is sent', () async {
      const plain = ModelRequest([ModelMessage(MessageRole.user, 'Hi')]);
      final (_, openAI) = await _sent(
        _openAI,
        'documented/openai-normal.sse',
        plain,
      );
      expect(openAI.keys, {'model', 'messages', 'stream'});
      final (_, anthropic) = await _sent(
        _anthropic,
        'documented/anthropic-normal.sse',
        plain,
      );
      expect(anthropic.keys, {'model', 'max_tokens', 'messages', 'stream'});
      final (_, gemini) = await _sent(
        _gemini,
        'documented/gemini-normal.sse',
        plain,
      );
      expect(gemini, {
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': 'Hi'},
            ],
          },
        ],
        'generationConfig': <String, Object?>{},
      });
    });

    test('supportsSchema can be turned off', () async {
      late Map<String, Object?> body;
      final model = _openAI(
        _saved(
          'documented/openai-normal.sse',
          onSend: (_, sent) => body = sent,
        ),
        supportsSchema: false,
      );
      await StructuredKit(model).generate(recipeShape, prompt: 'A quick dal');
      expect(body, isNot(contains('response_format')));
    });
  });
}
