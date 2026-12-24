import 'package:structured_kit/structured_kit.dart';

import 'recipe.dart';

/// What the screen shows.
sealed class RecipeState {
  const RecipeState();

  bool get isBusy => switch (this) {
    Loading() || Filling() || Retrying() => true,
    Idle() || Done() || Failed() => false,
  };
}

/// Nothing has been played yet.
final class Idle extends RecipeState {
  const Idle();
}

/// The on-device model is being downloaded or opened.
final class Loading extends RecipeState {
  const Loading([this.percent]);

  /// How much is downloaded, or null when that is not known.
  final int? percent;
}

/// The reply is arriving.
final class Filling extends RecipeState {
  const Filling({
    required this.fields,
    required this.text,
    required this.repairs,
    this.rejected = const [],
  });

  final PartialFields fields;
  final String text;
  final List<Repair> repairs;

  /// What was wrong with the reply before this one. Empty on the first try.
  final List<Issue> rejected;
}

/// A reply was rejected, and nothing of the next one has arrived.
final class Retrying extends RecipeState {
  const Retrying(this.issues);

  final List<Issue> issues;
}

/// The recipe passed every check.
final class Done extends RecipeState {
  const Done(this.result);

  final StructuredResult<Recipe> result;
}

/// There is no recipe.
final class Failed extends RecipeState {
  const Failed(this.reasons, {this.text = '', this.repairs = const []});

  final List<String> reasons;

  /// The last raw reply, if there was one.
  final String text;
  final List<Repair> repairs;
}
