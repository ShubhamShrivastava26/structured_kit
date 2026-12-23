@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';
import 'package:test/test.dart';

/// Every rule-writing reply, played through the engine as it was recorded.
void main() {
  final files =
      Directory('benchmark/replies/rules')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final recorded = [for (final file in files) _Recorded(file)];

  test('there are replies to test', () => expect(recorded, hasLength(240)));

  test('the engine sends the message each reply was recorded with', () async {
    for (final reply in recorded) {
      final model = ReplayModel([reply.saved]);
      await StructuredKit(
        model,
        maxRetries: 0,
      ).stream(reply.shape, prompt: reply.prompt).drain<void>();
      expect(
        model.requests.single.messages.single.text,
        reply.message,
        reason: reply.path,
      );
    }
  });

  test('stream and generate agree with parse', () async {
    for (final reply in recorded) {
      StructuredKit kit() =>
          StructuredKit(ReplayModel([reply.saved]), maxRetries: 0);
      final parsed = reply.shape.parse(reply.saved.chunks.join());
      final last = await kit().stream(reply.shape, prompt: '').last;
      final generated = kit().generate(reply.shape, prompt: '');
      switch (parsed) {
        case Accepted(:final value, :final repairs):
          final result = (last as Done<Object?>).result;
          expect(result.value, value, reason: reply.path);
          expect('${result.repairs}', '$repairs', reason: reply.path);
          expect((await generated).value, value, reason: reply.path);
        case Rejected(:final issues):
          final error = (last as Failed<Object?>).error;
          expect(
            '${error.attempts.single.issues}',
            '$issues',
            reason: reply.path,
          );
          await expectLater(
            generated,
            throwsA(isA<StructuredOutputException>()),
            reason: reply.path,
          );
      }
    }
  });

  test('a rejected reply followed by a good one is retried', () async {
    var retried = 0;
    for (final bad in recorded) {
      if (bad.shape.parse(bad.saved.chunks.join()) is Accepted) continue;
      final good = recorded.firstWhere(
        (reply) =>
            reply.message == bad.message &&
            reply.shape.parse(reply.saved.chunks.join()) is Accepted,
      );
      final result = await StructuredKit(
        ReplayModel([bad.saved, good.saved]),
      ).generate(bad.shape, prompt: bad.prompt);
      expect(result.attempts, 2, reason: bad.path);
      retried++;
    }
    expect(retried, greaterThan(0));
  });
}

final class _Recorded {
  _Recorded(File file)
    : this._(
        file.path,
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
      );

  _Recorded._(this.path, Map<String, Object?> json)
    : saved = SavedReply((json['chunks']! as List<Object?>).cast()),
      message =
          ((json['messages']! as List<Object?>).single!
                  as Map<String, Object?>)['content']!
              as String;

  final String path;
  final SavedReply saved;

  /// The whole message that was sent, which ends with the schema.
  final String message;

  String get prompt =>
      message.substring(0, message.lastIndexOf('\n\nReply with one JSON'));

  late final ObjectShape<Map<String, dynamic>> shape = Shape.fromJsonSchema(
    jsonDecode(message.substring(message.lastIndexOf('\n') + 1))
        as Map<String, Object?>,
    decode: (json) => json,
  );
}
