# StructuredKit example

One screen that shows a recipe filling in while a model writes it. It plays
saved replies, so it needs no model and no network.

```bash
flutter run
```

- **Clean** needs nothing fixed.
- **Broken** has a code fence around the object. The raw reply marks each repair.
- **Needs a retry** has an unescaped quote. The package does not guess where the
  text ends. It rejects the reply and asks again.

The replies are real ones from the [benchmark](../benchmark), with the model and
date in each file in `assets/replies`.

## Where to look

| File | What it shows |
| --- | --- |
| `lib/recipe.dart` | Describing a typed value |
| `lib/recipe_cubit.dart` | Turning the package's events into states |
| `lib/recipe_card.dart` | Showing fields that are still arriving |
| `lib/edge_ai_model.dart` | Connecting a model that runs on the phone |

## Ask a model on the phone

This is optional, and the button is hidden unless you name a model:

```bash
flutter run --release --dart-define=LIVE_MODEL=qwen3.5-0.8b
```

It uses [Flutter Edge AI](https://pub.dev/packages/flutter_edge_ai) with a model
from its LiteRT catalog. The first use downloads the model, 487 MB for this one.
It needs an arm64 phone with Android 11 or iOS 17, or later.

This mode has been built for Android but not yet tried on a phone. It has not
been built for an iPhone.
