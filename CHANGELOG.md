## 0.1.0

First release.

- Typed shapes and fields without code generation, with validation and JSON
  Schema output. `Shape.fromJsonSchema` reads a schema you already have.
- `StructuredKit` with `generate` and `stream`, and one retry by default that
  tells the model what was wrong.
- Typed fields while a reply is still arriving, also inside objects and lists of
  objects.
- A streaming JSON parser that repairs mistakes with one clear meaning, reports
  each one and rejects the rest.
- `OpenAICompatibleModel`, `AnthropicModel` and `GeminiModel`. The first was
  tried with Ollama. The other two were built from the documentation and have
  not been tried against the live services.
- `ReplayModel` and `RecordingModel` for tests without a model.
