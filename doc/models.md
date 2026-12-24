# Connecting a model

| Adapter | For | Tried against the real service? |
| --- | --- | --- |
| `OpenAICompatibleModel` | Ollama, OpenAI, and servers with the same API | With Ollama, yes. With OpenAI itself, no. |
| `AnthropicModel` | Claude | No. Built from the documentation. |
| `GeminiModel` | Gemini | No. Built from the documentation. |

They are in `package:structured_kit/models.dart`. If one of the untested adapters
does not work for you, please
[open an issue](https://github.com/ShubhamShrivastava26/structured_kit/issues)
with the error message.

- [Ollama and other local servers](#ollama-and-other-local-servers)
- [OpenAI, Anthropic and Gemini](#openai-anthropic-and-gemini)
- [Keep your API key off the phone](#keep-your-api-key-off-the-phone)
- [Settings](#settings)
- [Writing your own adapter](#writing-your-own-adapter)
- [Models on the phone](#models-on-the-phone)

## Ollama and other local servers

```dart
final ollama = OpenAICompatibleModel(
  baseUrl: Uri.parse('http://localhost:11434/v1'),
  model: 'granite4.1:3b',
  options: {'temperature': 0, 'seed': 7},
);
```

`options` adds fields to the request, using the names in the server's own
documentation.

- **From the Android emulator**, use `http://10.0.2.2:11434/v1`. There, `localhost`
  is the emulator itself.
- **From a real phone**, use your computer's address on the local network, and let
  Ollama accept connections from other devices.
- **If the server has no schema mode**, set `supportsSchema: false`. The schema is
  then only in the prompt.
- **If an older server ignores the token limit**, it may expect the older name.
  Add `'max_tokens': 1000` to `options`.

## OpenAI, Anthropic and Gemini

Take the model name from the provider's own list:
[OpenAI](https://platform.openai.com/docs/models),
[Anthropic](https://platform.claude.com/docs/en/about-claude/models/overview) or
[Gemini](https://ai.google.dev/gemini-api/docs/models).

```dart
OpenAICompatibleModel openAI(String apiKey, String modelName) =>
    OpenAICompatibleModel(
      baseUrl: Uri.parse('https://api.openai.com/v1'),
      model: modelName,
      apiKey: apiKey,
    );
```

```dart
AnthropicModel anthropic(String apiKey, String modelName) => AnthropicModel(
  model: modelName,
  apiKey: apiKey,
  options: {
    'output_config': {'effort': 'low'},
  },
);
```

```dart
GeminiModel gemini(String apiKey, String modelName) => GeminiModel(
  model: modelName,
  apiKey: apiKey,
  options: {
    'generationConfig': {'seed': 1},
  },
);
```

Good to know:

- Options inside an object are added to what the adapter sends, so setting `effort`
  does not remove the schema.
- Providers support different parts of JSON Schema. The adapter adjusts what it
  sends, and the kit still checks the reply against all of your rules.
- Anthropic needs a token limit. If you set none, 16,000 is sent.
- Thinking is left out of the reply.

## Keep your API key off the phone

**Do not put a provider's key in an app.** Anyone can extract it and spend your
money. Put a small server in between that checks your user, adds the key and passes
the request on. Then point the adapter at it:

```dart
OpenAICompatibleModel throughMyServer(String userToken) =>
    OpenAICompatibleModel(
      baseUrl: Uri.parse('https://api.example.com/ai/v1'),
      model: 'recipes',
      apiKey: userToken, // Your own user's token, not the provider's key.
    );
```

`AnthropicModel` and `GeminiModel` take a `baseUrl` too. They send `apiKey` as
`x-api-key` and `x-goog-api-key`. To keep streaming, your server must pass each
piece on as it arrives.

## Settings

```dart
StructuredKit withSettings(TextModel model) => StructuredKit(
  model,
  schemaMode: SchemaMode.prompt,
  maxRetries: 2,
  maxOutputTokens: 1000,
);
```

| Setting | Default | What it does |
| --- | --- | --- |
| `schemaMode` | `auto` | `auto` uses the model's schema mode if it has one. `native` insists on it. `prompt` never uses it. |
| `maxRetries` | 1 | How often a rejected reply is retried |
| `maxOutputTokens` | The model's own limit | The longest reply allowed |

Keep `auto` unless you have measured something better. In the
[benchmark](../benchmark/results/held_back.md), every reply in schema mode was
valid. The schema is in the prompt in every mode.

## Sharing a connection

Without a `client`, each request opens and closes its own. To reuse one, or to add
logging, pass your own and close it when you are done:

```dart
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
```

## Writing your own adapter

Implement `TextModel`: one getter, and one method that returns the reply as a
stream. For a library that already gives you a stream of text, that is all:

```dart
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
```

To make it complete:

1. **Say why the model stopped.** End with a `FinishChunk`. With `cutOff` or
   `refused`, the kit knows not to ask again. Without one, the reply is judged by
   its content.
2. **Use the schema if you can.** If the engine can be made to follow a JSON Schema,
   return true from `supportsSchema` and pass on `request.schema`.
3. **Let errors through.** An error in the stream reaches the app unchanged.
4. **Stop when cancelled.** Do not write `generate` as an `async*` function that
   waits for the model. Cancelling one of those has no effect until the model sends
   something more. Use `map`, as here, or a `StreamController`.
5. **Send all messages.** The kit sends one user message today, but the list may hold
   more.

Test it with a fake engine, as [Testing](testing.md) shows for the rest of your app.

## Models on the phone

The example app has a complete
[adapter for Flutter Edge AI](../example/lib/edge_ai_model.dart), which you can copy.
**It is untested on a real phone.** It builds for Android and its schema conversion
has tests, but it has not run a model yet. The
[example's README](../example/README.md) explains how to try it.
