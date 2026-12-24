// The code in ../doc/flutter.md. The package's test/guides_test.dart checks
// that the two match, and guide_test.dart tries it.

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:flutter/widgets.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit_example/recipe.dart';

// StreamBuilder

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

// Cubit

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
