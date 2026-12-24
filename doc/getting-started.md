# Getting started

You need Dart 3.9 or later, and a model. This guide uses
[Ollama](https://ollama.com), which is free and runs on your computer. To use
another one, see [Connecting a model](models.md).

## 1. Get a model

Install Ollama, then download a small model:

```bash
ollama pull granite4.1:3b
```

## 2. Add the package

```bash
dart pub add structured_kit
```

## 3. Ask for a typed value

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

Run it with `dart run`. It prints something like `Quick Dal: 20 min`.

## What happened

1. **You described the fields.** `title` is text and `minutes` is a whole number
   of 1 or more. `build` turns them into your own type, here a record.
2. **The kit asked the model.** It added a JSON Schema made from the fields to
   your prompt. If the model has a schema mode, that is used as well.
3. **It read the reply.** Small mistakes with one clear meaning were repaired.
4. **It checked every field.** If anything had been wrong, it would have asked
   once more and said what the problem was.
5. **You got a typed value.** `result.value.minutes` is an `int`, not something
   to look up in a map.

## What is in the result

| Property | What it holds |
| --- | --- |
| `value` | Your typed value |
| `text` | The model's raw reply |
| `repairs` | Every change made to read it. Empty if there were none |
| `attempts` | 1, or more if it was retried |

A value that passes every check is valid, but it can still be wrong: a model may
give 20 minutes when the text said 40. Check values that matter.

## The three libraries

| Import | Use it for |
| --- | --- |
| `package:structured_kit/structured_kit.dart` | Shapes, fields and `StructuredKit` |
| `package:structured_kit/models.dart` | Models reached over HTTP |
| `package:structured_kit/testing.dart` | Playing and recording replies in tests |

## Next

- [Describe your own data](describing-data.md)
- [Show it while it arrives](streaming.md)
- [Handle errors](errors-and-retries.md)
