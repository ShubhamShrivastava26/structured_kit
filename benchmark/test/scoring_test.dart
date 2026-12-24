import 'dart:io';

import 'package:structured_kit_benchmark/kit_run.dart';
import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:structured_kit_benchmark/schemas.dart';
import 'package:structured_kit_benchmark/scoring.dart';
import 'package:structured_kit_benchmark/tools.dart';
import 'package:test/test.dart';

const _good = '{"title": "Dal", "minutes": 25, "level": "easy", "steps": []}';
const _bad =
    '{"title": "Dal", "minutes": "soon", "level": "easy", "steps": []}';

RecordedReply _reply(
  List<String> chunks, {
  String finishReason = 'stop',
  String? message,
}) => RecordedReply({
  'prompt_id': 'recipe-01',
  'schema': 'recipe',
  'mode': 'prompt',
  'model': 'm',
  'finish_reason': finishReason,
  'chunks': chunks,
  'messages': [
    {'role': 'user', 'content': message ?? _message},
  ],
});

/// What the package sent for a real recipe prompt.
final _message = RecordedReply.read(
  File('replies/rules/gemma3_1b/prompt/recipe-00.json'),
).message;

void main() {
  test('a value is invalid, valid with a wrong field, or correct', () {
    const expected = {
      'title': 'Dal',
      'minutes': 25,
      'level': 'easy',
      'steps': ['Boil'],
    };
    Verdict verdict(Object? value) => judge(value, 'recipe', expected);
    expect(verdict(expected), Verdict.correct);
    expect(verdict({...expected, 'note': null}), Verdict.correct);
    expect(verdict({...expected, 'minutes': 25.0}), Verdict.correct);
    expect(verdict({...expected, 'note': 'x'}), Verdict.wrongField);
    expect(verdict({...expected, 'title': 'dal'}), Verdict.wrongField);
    expect(verdict({...expected, 'steps': <String>[]}), Verdict.wrongField);
    expect(verdict({...expected, 'minutes': '25'}), Verdict.invalid);
    expect(verdict([expected]), Verdict.invalid);
    expect(verdict(null), Verdict.invalid);
  });

  test('every right answer passes its own schema', () {
    for (final prompt in buildPrompts()) {
      expect(
        judge(prompt.expected, prompt.schemaName, prompt.expected),
        Verdict.correct,
        reason: prompt.id,
      );
    }
    expect(schemas, hasLength(4));
  });

  test('Wilson intervals match published values', () {
    // Newcombe (1998), table I: 81 of 263 and 0 of 20.
    final (low, high) = wilson(81, 263);
    expect(low, closeTo(25.53, 0.01));
    expect(high, closeTo(36.62, 0.01));
    final (none, some) = wilson(0, 20);
    expect(none, 0);
    expect(some, closeTo(16.11, 0.01));
    expect(wilson(120, 120).$2, closeTo(100, 1e-9));
  });

  test('extraction drops what is around the object and repairs nothing', () {
    expect(extracted(_reply(['Sure:\n```json\n{"a": 1}\n```'])), {'a': 1});
    expect(() => extracted(_reply(['{"a": 1,}'])), throwsFormatException);
    expect(() => extracted(_reply(['none'])), throwsFormatException);
    expect(() => raw(_reply(['```{}```'])), throwsFormatException);
  });

  test('every other package reads a fenced reply', () {
    final reply = _reply(['```json\n', _good, '\n```']);
    for (final MapEntry(:key, :value) in otherPackages.entries) {
      expect(value(reply), containsPair('minutes', 25), reason: key);
    }
  });

  test(
    'the package runs on saved replies and says when it needs one',
    () async {
      final bad = _reply([_bad]);
      expect(
        await runKit(_reply(['```\n', _good])),
        containsPair('minutes', 25),
      );
      expect(await runKit(bad, maxRetries: 0), isNull);

      final message = await runKit(bad).then<String>(
        (_) => throw TestFailure('It did not ask for a retry.'),
        onError: (Object error) => (error as RetryNeeded).message,
      );
      expect(message, startsWith(_message));
      expect(message, contains(r'- $.minutes: expected integer, got "soon"'));
      final retry = _reply([_good], message: message);
      expect(await runKit(bad, retry: retry), containsPair('title', 'Dal'));
      expect(
        await runKit(bad, retry: _reply([_bad], message: message)),
        isNull,
      );
      await expectLater(
        runKit(bad, retry: _reply([_good], message: 'other')),
        throwsStateError,
      );
    },
  );

  test('a reply cut off by the limit is not retried', () async {
    final cut = _reply(['{"title": "D'], finishReason: 'length');
    expect(await runKit(cut), isNull);
  });
}
