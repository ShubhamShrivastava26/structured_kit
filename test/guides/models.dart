// The code in doc/models.md. guides_test.dart checks that they match.

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';

// Ollama

final ollama = OpenAICompatibleModel(
  baseUrl: Uri.parse('http://localhost:11434/v1'),
  model: 'granite4.1:3b',
  options: {'temperature': 0, 'seed': 7},
);

// Cloud

OpenAICompatibleModel openAI(String apiKey, String modelName) =>
    OpenAICompatibleModel(
      baseUrl: Uri.parse('https://api.openai.com/v1'),
      model: modelName,
      apiKey: apiKey,
    );

AnthropicModel anthropic(String apiKey, String modelName) => AnthropicModel(
  model: modelName,
  apiKey: apiKey,
  options: {
    'output_config': {'effort': 'low'},
  },
);

GeminiModel gemini(String apiKey, String modelName) => GeminiModel(
  model: modelName,
  apiKey: apiKey,
  options: {
    'generationConfig': {'seed': 1},
  },
);

// Own server

OpenAICompatibleModel throughMyServer(String userToken) =>
    OpenAICompatibleModel(
      baseUrl: Uri.parse('https://api.example.com/ai/v1'),
      model: 'recipes',
      apiKey: userToken, // Your own user's token, not the provider's key.
    );

// Settings

StructuredKit withSettings(TextModel model) => StructuredKit(
  model,
  schemaMode: SchemaMode.prompt,
  maxRetries: 2,
  maxOutputTokens: 1000,
);

// Shared client

Future<void> withOneConnection() async {
  final client = http.Client();
  try {
    final model = OpenAICompatibleModel(
      baseUrl: Uri.parse('http://localhost:11434/v1'),
      model: 'granite4.1:3b',
      client: client,
    );
    print(model.model); // Use the model for as many requests as you like.
  } finally {
    client.close();
  }
}

// Own adapter

/// Stands for any library that gives a reply as a stream of text.
abstract interface class SomeEngine {
  Stream<String> reply(String prompt, {int? maxTokens});
}

final class SomeEngineModel implements TextModel {
  const SomeEngineModel(this._engine);

  final SomeEngine _engine;

  @override
  bool get supportsSchema => false;

  @override
  Stream<ModelChunk> generate(ModelRequest request) {
    final prompt = request.messages.map((message) => message.text).join('\n\n');
    return _engine
        .reply(prompt, maxTokens: request.maxOutputTokens)
        .map(TextChunk.new);
  }
}
