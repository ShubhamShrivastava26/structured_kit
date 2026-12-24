import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:structured_kit/structured_kit.dart' as kit;
import 'package:structured_kit/testing.dart';
import 'package:structured_kit_example/live_model.dart';
import 'package:structured_kit_example/recipe.dart';
import 'package:structured_kit_example/recipe_cubit.dart';
import 'package:structured_kit_example/recipe_state.dart';
import 'package:structured_kit_example/sample.dart';

const _good =
    '{"title":"Dal","minutes":20,"level":"easy","steps":["Boil","Stir"]}';
const _bad = '{"title":"Dal","minutes":0,"level":"easy","steps":[]}';

/// Loads a sample that plays [replies], each in one piece.
Future<Sample> Function(SampleKind) _replies(List<String> replies) =>
    (_) async => Sample(
      prompt: 'A recipe',
      replies: [
        for (final reply in replies) SavedReply([reply]),
      ],
    );

final class _FakeLive implements LiveModel {
  _FakeLive(this.onLoad);

  final Future<kit.TextModel> Function(void Function(int)) onLoad;

  @override
  String get name => 'Test model';

  @override
  String get downloadSize => '1 MB';

  @override
  Future<kit.TextModel> load(void Function(int percent) onProgress) =>
      onLoad(onProgress);
}

final class _LostConnection implements kit.TextModel {
  @override
  bool get supportsSchema => false;

  @override
  Stream<kit.ModelChunk> generate(kit.ModelRequest request) async* {
    yield const kit.TextChunk('{"title":"D');
    throw Exception('connection lost');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  blocTest<RecipeCubit, RecipeState>(
    'a clean reply fills in and is done',
    build: () => RecipeCubit(load: _replies([_good])),
    act: (cubit) => cubit.play(SampleKind.clean, speed: Speed.fast),
    wait: const Duration(milliseconds: 100),
    expect: () => [
      isA<Filling>()
          .having((s) => s.fields.peek(Recipe.titleField), 'title', 'Dal')
          .having((s) => s.rejected, 'rejected', isEmpty),
      isA<Done>().having((s) => s.result.value.minutes, 'minutes', 20).having(
        (s) => s.result.value.steps,
        'steps',
        ['Boil', 'Stir'],
      ),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'a broken reply reports its repairs',
    build: () => RecipeCubit(load: _replies(['```json\n$_good\n```'])),
    act: (cubit) => cubit.play(SampleKind.broken, speed: Speed.fast),
    wait: const Duration(milliseconds: 100),
    skip: 1,
    expect: () => [
      isA<Done>().having((s) => s.result.repairs, 'repairs', isNotEmpty),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'the reason for a retry stays while the next reply fills in',
    build: () => RecipeCubit(load: _replies([_bad, _good])),
    act: (cubit) => cubit.play(SampleKind.retry, speed: Speed.fast),
    wait: const Duration(milliseconds: 150),
    expect: () => [
      isA<Filling>().having((s) => s.rejected, 'rejected', isEmpty),
      isA<Retrying>().having((s) => s.issues.single.path, 'path', r'$.minutes'),
      isA<Filling>().having(
        (s) => s.rejected.single.path,
        'path',
        r'$.minutes',
      ),
      isA<Done>().having((s) => s.result.attempts, 'attempts', 2),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'two bad replies fail, with the reasons and the raw text',
    build: () => RecipeCubit(load: _replies([_bad, _bad])),
    act: (cubit) => cubit.play(SampleKind.retry, speed: Speed.fast),
    wait: const Duration(milliseconds: 150),
    skip: 3,
    expect: () => [
      isA<Failed>()
          .having((s) => s.reasons.single, 'reason', contains(r'$.minutes'))
          .having((s) => s.text, 'text', _bad),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'stopping goes back to idle, and nothing more arrives',
    build: () => RecipeCubit(load: _replies([_good])),
    act: (cubit) async {
      await cubit.play(SampleKind.clean, speed: Speed.slow);
      await cubit.stop();
    },
    wait: const Duration(milliseconds: 300),
    expect: () => [isA<Idle>()],
  );

  test('a slow start cannot replace a newer run', () async {
    final slow = Completer<Sample>();
    final cubit = RecipeCubit(
      load: (kind) => kind == SampleKind.clean
          ? slow.future
          : _replies(['{"title":"Newer"']).call(kind),
    );
    final first = cubit.play(SampleKind.clean);
    await cubit.play(SampleKind.broken, speed: Speed.fast);
    slow.complete(await _replies([_good])(SampleKind.clean));
    await first;
    await cubit.stream.firstWhere((state) => state is Filling);
    expect((cubit.state as Filling).fields.peek(Recipe.titleField), 'Newer');
    await cubit.close();
  });

  final live = _FakeLive((onProgress) async {
    onProgress(40);
    return ReplayModel([
      SavedReply([_good]),
    ]);
  });
  blocTest<RecipeCubit, RecipeState>(
    'the live model shows its download and then fills in',
    build: () => RecipeCubit(live: live),
    act: (cubit) => cubit.askLive(live),
    wait: const Duration(milliseconds: 50),
    expect: () => [
      isA<Loading>().having((s) => s.percent, 'percent', null),
      isA<Loading>().having((s) => s.percent, 'percent', 40),
      isA<Filling>(),
      isA<Done>(),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'a download that fails is shown',
    build: RecipeCubit.new,
    act: (cubit) =>
        cubit.askLive(_FakeLive((_) => throw Exception('no network'))),
    expect: () => [
      isA<Loading>(),
      isA<Failed>().having(
        (s) => s.reasons.single,
        'reason',
        contains('no network'),
      ),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'an error from the model during a reply is shown',
    build: RecipeCubit.new,
    act: (cubit) => cubit.askLive(_FakeLive((_) async => _LostConnection())),
    wait: const Duration(milliseconds: 50),
    skip: 2,
    expect: () => [
      isA<Failed>().having(
        (s) => s.reasons.single,
        'reason',
        contains('connection lost'),
      ),
    ],
  );
}
