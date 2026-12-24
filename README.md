# StructuredKit

[![CI](https://github.com/ShubhamShrivastava26/structured_kit/actions/workflows/ci.yaml/badge.svg)](https://github.com/ShubhamShrivastava26/structured_kit/actions/workflows/ci.yaml)
[![pub package](https://img.shields.io/pub/v/structured_kit.svg)](https://pub.dev/packages/structured_kit)

Ask a language model for a typed Dart value, and show it while it arrives.

- **Typed fields without code generation.** Describe each field once. That gives
  you the JSON Schema, the checks and the types.
- **Typed values while streaming.** Read each field as it fills in, and see
  whether it is finished.
- **Nothing is guessed.** Mistakes with one clear meaning are repaired and
  reported. Anything else is rejected, and the model is asked again.
- **Any model.** Three adapters are included, and others need one small class.

<img src="doc/demo.gif" width="300" alt="A recipe card fills in, a reply with an unescaped quote is rejected, and the card fills in again from the retry.">

The [example app](example) plays saved replies, so it runs without a model.

**Guides:** [Getting started](doc/getting-started.md) ·
[Describing data](doc/describing-data.md) · [Streaming](doc/streaming.md) ·
[Errors and retries](doc/errors-and-retries.md) · [Repairs](doc/repairs.md) ·
[Models](doc/models.md) · [Flutter](doc/flutter.md) · [Testing](doc/testing.md) ·
[How it works](doc/how-it-works.md)

## Quick start

```bash
dart pub add structured_kit
```

This asks a model running in [Ollama](https://ollama.com) on your computer:

```dart
import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';

final title = Field.string('title');
final minutes = Field.integer('minutes', min: 1);
final recipe = Shape.object(
  fields: [title, minutes],
  build: (read) => (title: read(title), minutes: read(minutes)),
);

Future<void> main() async {
  final model = OpenAICompatibleModel(
    baseUrl: Uri.parse('http://localhost:11434/v1'),
    model: 'granite4.1:3b',
  );
  final kit = StructuredKit(model);
  final result = await kit.generate(recipe, prompt: 'A quick dal');
  print('${result.value.title}: ${result.value.minutes} min');
}
```

`result` also has the raw `text`, the `repairs` and the number of `attempts`. If
every attempt fails, `generate` throws a `StructuredOutputException` that holds
each reply and what was wrong with it.

## Show it while it arrives

```dart
await for (final event in kit.stream(recipe, prompt: 'A quick dal')) {
  switch (event) {
    case Filling(:final fields):
      print(fields.peek(title)); // String?, grows as text arrives
      print(fields.statusOf(title)); // waiting, streaming or complete
    case Retrying(:final issues):
      print('Trying again: $issues');
    case Done(:final result):
      print(result.value);
    case Failed(:final error):
      print(error);
  }
}
```

- A number or enum appears only once it is complete, so nothing wrong is shown.
- For nested data, use `fields.object(...)` and `fields.items(...)`.
- Cancelling the stream stops the request.

## Describe your data

```dart
final level = Field.enumeration('level', Level.values);
final steps = Field.list('steps', Shape.string(), minItems: 1);
final note = Field.string('note', maxLength: 200).optional(); // String?
```

The types are string, integer, number, boolean, enum, list and nested object.
Your own rule can compare fields. Its text is sent to the model in the retry:

```dart
final start = Field.string('start', description: 'As YYYY-MM-DD');
final end = Field.string('end', description: 'As YYYY-MM-DD');
final trip = Shape.object(
  fields: [start, end],
  build: (read) =>
      (start: DateTime.parse(read(start)), end: DateTime.parse(read(end))),
  check: (trip) => trip.end.isBefore(trip.start) ? 'end is before start' : null,
);
```

If you already have a JSON Schema and a `fromJson`, use them:

```dart
final person = Shape.fromJsonSchema(schemaMap, decode: Person.fromJson);
```

It throws an `ArgumentError` for a schema keyword it does not support, so no rule
is ignored without you knowing.

## What is repaired

| In the reply | What happens |
| --- | --- |
| Code fences, or text or thinking tags around the object | Repaired and reported |
| Trailing commas and comments | Repaired and reported |
| Single quotes, curly quotes and unquoted keys | Repaired and reported |
| `True`, `False` and `None` | Repaired and reported |
| Raw line breaks inside text | Repaired and reported |
| A missing comma, or an unescaped quote inside text | Rejected |
| A wrong type, such as `"25"` for an integer | Rejected |
| A missing field, or one you did not list | Rejected |
| A reply that was cut off | Rejected |

A rejected reply is retried once by default, with a short list of its problems.
Change that with `maxRetries`. Refusals and replies cut off by the token limit
are not retried.

You can also read text you already have:

```dart
switch (recipe.parse(reply)) {
  case Accepted(:final value, :final repairs):
    print('${value.title}, repairs: $repairs');
  case Rejected(:final issues):
    issues.forEach(print); // $.minutes: missing required field
}
```

## Benchmark

Three small models (qwen3.5:0.8b, gemma3:1b and granite4.1:3b) each answered 120
prompts in two modes. The repair rules were frozen before these replies were
scored. The figures are from
[held_back.md](benchmark/results/held_back.md), which also has each model on its
own and the 95% intervals.

| Valid replies, out of 360 | Schema in the prompt only | The model's schema mode |
| --- | --- | --- |
| `jsonDecode` | 170 | 360 |
| After removing code fences and other text | 224 | 360 |
| StructuredKit, no retry | 224 | 360 |
| StructuredKit, one retry | 239 | 360 |

What this means:

- **Use schema mode when the model has one.** It is the default.
- **On these models, repair added nothing beyond removing fences and other
  text.** Code fences were in 126 of the 360 replies. A raw line break appeared
  once, in a retry. No recorded reply needed any of the other repairs.
- **Other packages read these replies as well.** partial_json 0.2.0 and
  llm_schema 0.1.0 also gave 224 valid replies. json_repair_flutter 2.0.2 gave
  228, but fewer of them had every field right: 109, against 115.
- **Valid is not the same as correct.** In schema mode, only 141 of the 360
  replies had every field right. Check values that matter.

[How it was measured](benchmark/README.md). The replies are saved, so you can
rebuild the scores without a model.

## Connect a model

| Adapter | Tried against the real service? |
| --- | --- |
| `OpenAICompatibleModel` | With Ollama, yes. With OpenAI itself, no. |
| `AnthropicModel` | No. Built from the documentation. |
| `GeminiModel` | No. Built from the documentation. |

Do not ship an API key inside an app, because people can extract it. Send the
requests through your own server instead, using `baseUrl`.

For any other model, implement `TextModel`: one getter and one method that
returns a stream of text. The example has an
[adapter for Flutter Edge AI](example/lib/edge_ai_model.dart), which runs models
on the phone. **On-device use is untested:** the adapter builds for Android but
has not run on a phone.

## Test without a model

`package:structured_kit/testing.dart` has a `ReplayModel` that plays saved
replies and a `RecordingModel` that saves them. To test a retry, play a bad reply
followed by a good one.

## When to use something else

- **Your model has a schema mode and you do not stream:** `jsonDecode` and a
  `fromJson` may be all you need.
- **You only need to read JSON while it streams:**
  [partial_json](https://pub.dev/packages/partial_json) does just that and has no
  dependencies.
- **You want types made from annotated classes:**
  [typed_llm](https://pub.dev/packages/typed_llm).
- **You need tools, agents or embeddings:**
  [Genkit](https://pub.dev/packages/genkit) or
  [ai_sdk_dart](https://pub.dev/packages/ai_sdk_dart).
- **You want as many replies as possible accepted, even if some are guessed:**
  [json_repair_flutter](https://pub.dev/packages/json_repair_flutter).

StructuredKit has no tool calling, agents or chat history.
