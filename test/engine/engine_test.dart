import 'dart:async';

import 'package:structured_kit/src/engine/prompt.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:test/test.dart';

import '../shape/recipe.dart';

const _good = SavedReply([
  '```json\n{"title": "D',
  'al", "minutes": 25, ',
  '"level": "easy", "steps": ["Rinse", "Bo',
  'il"]}\n```',
]);
const _wrong = SavedReply([
  '{"title": "Dal", "minutes": "soon", ',
  '"level": "easy", "steps": []}',
]);
const _problem = r'$.minutes: expected integer, got "soon"';

/// A model whose replies the test writes by hand.
final class _ManualModel implements TextModel {
  _ManualModel(this._reply);
  final Stream<ModelChunk> Function() _reply;

  @override
  bool get supportsSchema => false;

  @override
  Stream<ModelChunk> generate(ModelRequest request) => _reply();
}

Future<StructuredOutputException> _failure(StructuredKit kit) async {
  try {
    await kit.generate(recipeShape, prompt: 'A quick dal');
  } on StructuredOutputException catch (error) {
    return error;
  }
  throw TestFailure('No exception was thrown.');
}

/// A short name for each event, without repeating [Filling].
List<String> _names(List<StructuredEvent<Object?>> events) {
  final names = <String>[];
  for (final event in events) {
    final name = switch (event) {
      Filling() => 'Filling',
      Retrying() => 'Retrying',
      Done() => 'Done',
      Failed() => 'Failed',
    };
    if (names.isEmpty || names.last != name) names.add(name);
  }
  return names;
}

void main() {
  group('generate', () {
    test('gives a typed value and its repairs', () async {
      final model = ReplayModel([_good]);
      final result = await StructuredKit(
        model,
      ).generate(recipeShape, prompt: 'A quick dal');
      final String name = result.value.title;
      expect(name, 'Dal');
      expect(result.value.steps, ['Rinse', 'Boil']);
      expect(result.repairs.map((r) => r.rule).toSet(), {RepairRule.codeFence});
      expect(result.attempts, 1);
      expect(result.text, _good.chunks.join());
    });

    test('sends the prompt template and nothing else', () async {
      final model = ReplayModel([_good]);
      await StructuredKit(model).generate(recipeShape, prompt: 'A quick dal');
      final message = model.requests.single.messages.single;
      expect(message.role, MessageRole.user);
      expect(
        message.text,
        buildPrompt('A quick dal', recipeShape.toJsonSchema()),
      );
      expect(model.requests.single.maxOutputTokens, isNull);
    });

    test('retries once with the problems, not the failed reply', () async {
      final model = ReplayModel([_wrong, _good]);
      final result = await StructuredKit(
        model,
      ).generate(recipeShape, prompt: 'A quick dal');
      expect(result.attempts, 2);
      final message = model.requests.last.messages.single.text;
      expect(
        message,
        '${buildPrompt('A quick dal', recipeShape.toJsonSchema())}\n'
        '\n'
        'An earlier reply was rejected because of these problems:\n'
        '- $_problem\n'
        'Write a new reply without them.',
      );
    });

    test('throws with every attempt when the retry fails too', () async {
      final error = await _failure(
        StructuredKit(ReplayModel([_wrong, _wrong])),
      );
      expect(error.attempts, hasLength(2));
      for (final attempt in error.attempts) {
        expect(attempt.text, _wrong.chunks.join());
        expect('${attempt.issues.single}', _problem);
        expect(attempt.repairs, isEmpty);
        expect(attempt.finishReason, FinishReason.complete);
      }
      expect(
        '$error',
        'StructuredOutputException: no valid reply after 2 attempts. '
            'The last one had:\n- $_problem',
      );
    });

    test('uses the number of retries it was given', () async {
      final none = ReplayModel([_wrong]);
      await _failure(StructuredKit(none, maxRetries: 0));
      expect(none.requests, hasLength(1));

      final two = ReplayModel([_wrong, _wrong, _good]);
      final result = await StructuredKit(
        two,
        maxRetries: 2,
      ).generate(recipeShape, prompt: '');
      expect(result.attempts, 3);
    });

    test('retries when the app cannot build the value', () async {
      final day = Field.string('day');
      final shape = Shape.object(
        fields: [day],
        build: (read) => DateTime.parse(read(day)),
      );
      final model = ReplayModel(const [
        SavedReply(['{"day": "soon"}']),
        SavedReply(['{"day": "2026-01-02"}']),
      ]);
      final result = await StructuredKit(model).generate(shape, prompt: '');
      expect(result.value, DateTime(2026, 1, 2));
      expect(
        model.requests.last.messages.single.text,
        contains(r'- $: could not build the value: FormatException'),
      );
    });
  });

  group('when the model stops early', () {
    test('a cut-off reply fails without a retry', () async {
      final model = ReplayModel(const [
        SavedReply([
          '{"title": "Dal", "minutes": 2',
        ], finishReason: FinishReason.cutOff),
      ]);
      final error = await _failure(StructuredKit(model));
      expect(error.attempts.single.issues.map((i) => '$i'), [
        r'$.minutes: the reply ended before the object was complete',
        r'$: the reply was cut off by the token limit',
      ]);
      expect(error.attempts.single.finishReason, FinishReason.cutOff);
    });

    test('a whole object is used even if the text after it was cut', () async {
      final model = ReplayModel([
        SavedReply([
          ..._good.chunks,
          ' I hope th',
        ], finishReason: FinishReason.cutOff),
      ]);
      final result = await StructuredKit(
        model,
      ).generate(recipeShape, prompt: '');
      expect(result.value.title, 'Dal');
    });

    test('a refusal fails without a retry', () async {
      final model = ReplayModel(const [
        SavedReply(['I cannot help.'], finishReason: FinishReason.refused),
      ]);
      final error = await _failure(StructuredKit(model));
      expect(error.attempts.single.issues.map((i) => '$i'), [
        r'$: the model refused to answer',
      ]);
      expect(error.attempts.single.text, 'I cannot help.');
      expect('$error', contains('after 1 attempt.'));
    });

    test('any other reason is judged by the reply', () async {
      for (final reason in [FinishReason.other, null]) {
        Stream<ModelChunk> reply(SavedReply reply) => Stream.fromIterable([
          for (final chunk in reply.chunks) TextChunk(chunk),
          if (reason != null) FinishChunk(reason),
        ]);
        final replies = [reply(_wrong), reply(_good)].iterator;
        final model = _ManualModel(() => (replies..moveNext()).current);
        final result = await StructuredKit(
          model,
        ).generate(recipeShape, prompt: '');
        expect(result.attempts, 2);
      }
    });

    test('an empty reply is retried', () async {
      final model = ReplayModel([
        const SavedReply(['']),
        _good,
      ]);
      await StructuredKit(model).generate(recipeShape, prompt: '');
      expect(
        model.requests.last.messages.single.text,
        contains(r'- $: the reply has no JSON object'),
      );
    });
  });

  group('stream', () {
    test('fills, then is done', () async {
      final events = await StructuredKit(
        ReplayModel([_good]),
      ).stream(recipeShape, prompt: '').toList();
      expect(_names(events), ['Filling', 'Done']);

      final filling = events.whereType<Filling<Recipe>>().toList();
      expect(filling, hasLength(_good.chunks.length));
      // Read after the end, so this also shows that events do not change.
      expect(filling.map((e) => e.fields.peek(title)), [
        'D',
        'Dal',
        'Dal',
        'Dal',
      ]);
      expect(filling.map((e) => e.fields.statusOf(title)), [
        FieldStatus.streaming,
        FieldStatus.complete,
        FieldStatus.complete,
        FieldStatus.complete,
      ]);
      expect(filling[2].fields.peek(steps), ['Rinse', 'Bo']);
      expect(filling.first.text, _good.chunks.first);
      expect(filling.last.text, _good.chunks.join());
      expect(filling.first.repairs, hasLength(1));
      expect(filling.last.repairs, hasLength(1));

      final result = (events.last as Done<Recipe>).result;
      expect(result.value.steps, ['Rinse', 'Boil']);
      expect(result.repairs, hasLength(2));
    });

    test('says that it retries, then starts with empty fields', () async {
      final events = await StructuredKit(
        ReplayModel([_wrong, _good]),
      ).stream(recipeShape, prompt: '').toList();
      expect(_names(events), ['Filling', 'Retrying', 'Filling', 'Done']);

      final at = events.indexWhere((event) => event is Retrying);
      expect('${(events[at] as Retrying).issues.single}', _problem);
      final next = events[at + 1] as Filling<Recipe>;
      expect(next.text, _good.chunks.first);
      expect(next.fields.peek(title), 'D');
      expect(next.fields.statusOf(minutes), FieldStatus.waiting);
      expect((events.last as Done<Recipe>).result.attempts, 2);
    });

    test('ends with the same error that generate throws', () async {
      final events = await StructuredKit(
        ReplayModel([_wrong, _wrong]),
      ).stream(recipeShape, prompt: '').toList();
      expect(_names(events), ['Filling', 'Retrying', 'Filling', 'Failed']);
      expect((events.last as Failed<Recipe>).error.attempts, hasLength(2));
    });

    test('does not ask the model until it is listened to', () async {
      final model = ReplayModel([_good]);
      final stream = StructuredKit(model).stream(recipeShape, prompt: '');
      expect(model.requests, isEmpty);
      await stream.drain<void>();
      expect(model.requests, hasLength(1));
    });

    test('cancelling stops the request, even while it is silent', () async {
      var cancelled = false;
      final reply = StreamController<ModelChunk>(
        onCancel: () => cancelled = true,
      );
      final events = StreamIterator(
        StructuredKit(
          _ManualModel(() => reply.stream),
        ).stream(recipeShape, prompt: ''),
      );
      reply.add(const TextChunk('{"title": "Da'));
      expect(await events.moveNext(), isTrue);
      await events.cancel();
      expect(cancelled, isTrue);
      unawaited(reply.close());
    });

    test('pausing pauses the model, also across a retry', () async {
      final replies = [
        for (var i = 0; i < 2; i++) StreamController<ModelChunk>(),
      ];
      var asked = 0;
      final kit = StructuredKit(_ManualModel(() => replies[asked++].stream));
      final events = <StructuredEvent<Recipe>>[];
      late final StreamSubscription<StructuredEvent<Recipe>> subscription;
      subscription = kit.stream(recipeShape, prompt: '').listen((event) {
        events.add(event);
        if (event is Retrying) subscription.pause();
      });
      replies[0].add(const TextChunk('{}'));
      unawaited(replies[0].close());
      await pumpEventQueue();
      expect(_names(events), ['Filling', 'Retrying']);
      expect(replies[1].isPaused, isTrue);

      subscription.resume();
      expect(replies[1].isPaused, isFalse);
      replies[1].add(TextChunk(_good.chunks.join()));
      unawaited(replies[1].close());
      await pumpEventQueue();
      expect(_names(events), ['Filling', 'Retrying', 'Filling', 'Done']);
      await subscription.cancel();
    });
  });

  group('errors that are not about the reply', () {
    test('reach the app unchanged and are not retried', () async {
      final lost = TimeoutException('lost');
      final models = <String, Stream<ModelChunk> Function()>{
        'before any text': () => Stream.error(lost),
        'after some text': () async* {
          yield const TextChunk('{"title": "Da');
          throw lost;
        },
        'instead of a stream': () => throw lost,
      };
      for (final MapEntry(:key, value: reply) in models.entries) {
        var asked = 0;
        final kit = StructuredKit(
          _ManualModel(() {
            asked++;
            return reply();
          }),
        );
        await expectLater(
          kit.generate(recipeShape, prompt: ''),
          throwsA(same(lost)),
          reason: key,
        );
        expect(asked, 1, reason: key);

        final events = kit.stream(recipeShape, prompt: '');
        await expectLater(
          events.where((event) => event is! Filling),
          emitsInOrder([emitsError(same(lost)), emitsDone]),
          reason: key,
        );
      }
    });

    test('include a field that the shape does not list', () async {
      final shape = Shape.object(
        fields: [title],
        build: (read) => read(minutes),
      );
      final kit = StructuredKit(
        ReplayModel(const [
          SavedReply(['{"title": "Dal"}']),
        ]),
      );
      await expectLater(kit.generate(shape, prompt: ''), throwsArgumentError);
    });
  });

  group('settings', () {
    Future<ModelRequest> request(SchemaMode mode, {required bool supports}) =>
        () async {
          final model = ReplayModel([_good], supportsSchema: supports);
          final kit = StructuredKit(
            model,
            schemaMode: mode,
            maxOutputTokens: 200,
          );
          await kit.generate(recipeShape, prompt: 'A quick dal');
          return model.requests.single;
        }();

    test('auto sends the schema only to a model that supports it', () async {
      final schema = recipeShape.toJsonSchema();
      final on = await request(SchemaMode.auto, supports: true);
      final off = await request(SchemaMode.auto, supports: false);
      expect(on.schema, schema);
      expect(off.schema, isNull);
      expect(on.messages.single.text, off.messages.single.text);
      expect(on.maxOutputTokens, 200);
    });

    test('the other modes force it on or off', () async {
      final native = await request(SchemaMode.native, supports: true);
      final prompt = await request(SchemaMode.prompt, supports: true);
      expect(native.schema, isNotNull);
      expect(prompt.schema, isNull);
    });

    test('impossible settings are refused', () {
      final model = ReplayModel([]);
      expect(
        () => StructuredKit(model, schemaMode: SchemaMode.native),
        throwsArgumentError,
      );
      expect(() => StructuredKit(model, maxRetries: -1), throwsArgumentError);
      expect(
        () => StructuredKit(model, maxOutputTokens: 0),
        throwsArgumentError,
      );
    });
  });
}
