import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:structured_kit/structured_kit.dart' as kit;
import 'package:structured_kit/testing.dart';

import 'live_model.dart';
import 'recipe.dart';
import 'recipe_state.dart';
import 'sample.dart';

/// How long to wait between two pieces of a saved reply.
enum Speed {
  slow(Duration(milliseconds: 140)),
  normal(Duration(milliseconds: 55)),
  fast(Duration(milliseconds: 15));

  const Speed(this.delay);

  final Duration delay;
}

/// Turns the package's events into the states of the screen.
class RecipeCubit extends Cubit<RecipeState> {
  RecipeCubit({this.live, this.load = loadSample}) : super(const Idle());

  /// The model on this device, or null if none is set up.
  final LiveModel? live;

  final Future<Sample> Function(SampleKind kind) load;

  StreamSubscription<kit.StructuredEvent<Recipe>>? _events;

  /// Goes up with each run, so that a slow start cannot replace a newer run.
  int _run = 0;

  /// Plays saved replies as if a model were writing them now.
  Future<void> play(SampleKind kind, {Speed speed = Speed.normal}) =>
      _start(() async {
        final sample = await load(kind);
        return (ReplayModel(sample.replies, delay: speed.delay), sample.prompt);
      });

  /// Asks the model on this device.
  Future<void> askLive(LiveModel live) => _start(() async {
    final run = _run;
    emit(const Loading());
    final model = await live.load((percent) {
      if (run == _run && !isClosed) emit(Loading(percent));
    });
    return (model, livePrompt);
  });

  /// Stops the reply and clears the card.
  Future<void> stop() async {
    _run++;
    await _events?.cancel();
    if (!isClosed) emit(const Idle());
  }

  Future<void> _start(
    Future<(kit.TextModel, String prompt)> Function() prepare,
  ) async {
    final run = ++_run;
    unawaited(_events?.cancel());
    _events = null;
    try {
      final (model, prompt) = await prepare();
      if (run != _run || isClosed) return;
      _events = kit.StructuredKit(model)
          .stream(Recipe.shape, prompt: prompt)
          .listen(_show, onError: _fail);
    } catch (error) {
      if (run == _run && !isClosed) _fail(error);
    }
  }

  void _show(kit.StructuredEvent<Recipe> event) => emit(switch (event) {
    kit.Filling(:final fields, :final text, :final repairs) => Filling(
      fields: fields,
      text: text,
      repairs: repairs,
      rejected: switch (state) {
        Retrying(:final issues) => issues,
        Filling(:final rejected) => rejected,
        _ => const [],
      },
    ),
    kit.Retrying(:final issues) => Retrying(issues),
    kit.Done(:final result) => Done(result),
    kit.Failed(:final error) => Failed(
      [for (final issue in error.attempts.last.issues) '$issue'],
      text: error.attempts.last.text,
      repairs: error.attempts.last.repairs,
    ),
  });

  /// Errors from the model itself, such as a failed download.
  void _fail(Object error) => emit(Failed(['$error']));

  @override
  Future<void> close() async {
    _run++;
    await _events?.cancel();
    return super.close();
  }
}
