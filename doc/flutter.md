# Using it in Flutter

The package is plain Dart, so it works with any state management. This guide shows
`StreamBuilder` and Cubit. Both use the `Recipe` from the example app, which keeps
its [fields and shape](../example/lib/recipe.dart) as static members.

| Light | Dark |
| --- | --- |
| <img src="app-light.png" width="240" alt="The example app in light mode, showing a finished recipe."> | <img src="app-dark.png" width="240" alt="The example app in dark mode, showing a finished recipe."> |

## With StreamBuilder

This is enough for one widget that asks once:

```dart
class RecipeView extends StatefulWidget {
  const RecipeView({required this.kit, required this.prompt, super.key});

  final StructuredKit kit;
  final String prompt;

  @override
  State<RecipeView> createState() => _RecipeViewState();
}

class _RecipeViewState extends State<RecipeView> {
  // Made once. A stream made in build would ask the model on every rebuild.
  late final _events = widget.kit.stream(Recipe.shape, prompt: widget.prompt);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _events,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Could not reach the model.');
      return switch (snapshot.data) {
        null => const Text('Asking...'),
        Filling(:final fields) => Text(fields.peek(Recipe.titleField) ?? '...'),
        Retrying() => const Text('Trying again...'),
        Done(:final result) => Text(
          '${result.value.title}, ${result.value.minutes} min',
        ),
        Failed() => const Text('No usable recipe.'),
      };
    },
  );
}
```

Create the stream **outside** `build`. When the widget goes away, `StreamBuilder`
cancels it and the request stops.

## With Cubit

Use a Cubit when the user can ask again, or when the logic needs tests of its own.
First the states:

```dart
sealed class RecipeState {
  const RecipeState();
}

final class RecipeIdle extends RecipeState {
  const RecipeIdle();
}

final class RecipeArriving extends RecipeState {
  const RecipeArriving({this.title, this.minutes, this.steps = const []});

  final String? title;
  final int? minutes;
  final List<String> steps;
}

final class RecipeReady extends RecipeState {
  const RecipeReady(this.recipe);

  final Recipe recipe;
}

final class RecipeFailed extends RecipeState {
  const RecipeFailed(this.message);

  final String message;
}
```

Then the Cubit, which turns the package's events into them:

```dart
class RecipeCubit extends Cubit<RecipeState> {
  RecipeCubit(this._kit) : super(const RecipeIdle());

  final StructuredKit _kit;
  StreamSubscription<StructuredEvent<Recipe>>? _events;

  void ask(String prompt) {
    unawaited(_events?.cancel());
    emit(const RecipeArriving());
    _events = _kit
        .stream(Recipe.shape, prompt: prompt)
        .listen(
          _show,
          onError: (Object _) =>
              emit(const RecipeFailed('Could not reach the model.')),
        );
  }

  void _show(StructuredEvent<Recipe> event) => emit(switch (event) {
    Filling(:final fields) => RecipeArriving(
      title: fields.peek(Recipe.titleField),
      minutes: fields.peek(Recipe.minutesField),
      steps: fields.peek(Recipe.stepsField) ?? const [],
    ),
    Retrying() => const RecipeArriving(),
    Done(:final result) => RecipeReady(result.value),
    Failed() => const RecipeFailed('No usable recipe.'),
  });

  @override
  Future<void> close() async {
    await _events?.cancel();
    return super.close();
  }
}
```

Three details matter:

- **Cancel the old request before a new one**, or the two will mix.
- **Cancel in `close`**, or the model keeps writing for a screen that is gone.
- **Handle `onError`.** A lost connection is not a `Failed` event.

The example app's [own Cubit](../example/lib/recipe_cubit.dart) also shows repairs,
the reason for a retry, and a download.

## Showing a card that fills in

What worked well in the example app:

- **Show every label from the start**, with a placeholder for each value. The user
  sees what is coming, and less moves.
- **Mark finished fields** with `statusOf`, so growing text is not mistaken for the
  final text.
- **Say why it starts again.** When a retry begins, the card empties. Keep a short
  explanation on the screen.
- **Respect reduced motion.** iOS reports it as `reduceMotion` and Android as
  `disableAnimations`, so check both. See
  [motion.dart](../example/lib/motion.dart).
- **Do not announce every piece of text** to a screen reader. The example announces
  only the status line.

## Before you release

- Android needs the `INTERNET` permission in the main manifest. Flutter's template
  adds it for debug and profile builds only.
- A sandboxed macOS app needs the `com.apple.security.network.client` entitlement.
- Keep API keys [off the phone](models.md#keep-your-api-key-off-the-phone).
- The adapters have not been tried in a browser.

## Testing your widgets

Give the widget or Cubit a `StructuredKit` with a `ReplayModel`. No network is
needed. See [Testing](testing.md).
