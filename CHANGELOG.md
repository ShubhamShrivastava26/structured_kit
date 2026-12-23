## 0.1.0-dev

- Not published yet.
- Add a streaming JSON parser that repairs common mistakes and reports each one.
- Add typed shapes and fields, with validation and JSON Schema output.
- Read an existing JSON Schema with `Shape.fromJsonSchema`.
- Show typed fields while a reply is still arriving, also inside objects and
  lists of objects.
- Add `StructuredKit` with `generate` and `stream`, and one retry by default.
- Add `ReplayModel` and `RecordingModel` for tests without a model.
- Add `OpenAICompatibleModel`, `AnthropicModel` and `GeminiModel` in
  `models.dart`. The last two were built from the documentation and have not
  been tried against the live services.
