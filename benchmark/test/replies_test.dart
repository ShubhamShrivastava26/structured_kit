import 'dart:io';

import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:test/test.dart';

void main() {
  final replies = readReplies(Directory('replies/rules'));
  final prompts = {for (final p in buildPrompts()) p.id: p};

  test('all 240 rule-writing replies are saved once', () {
    expect(replies, hasLength(240));
    expect(
      replies.map((r) => (r.model, r.mode, r.promptId)).toSet(),
      hasLength(240),
    );
  });

  test('each reply has its settings and a rule-writing prompt', () {
    for (final reply in replies) {
      final id = '${reply.model} ${reply.mode.name} ${reply.promptId}';
      expect(prompts[reply.promptId]!.split, Split.rules, reason: id);
      expect(reply.text, isNotEmpty, reason: id);
      for (final key in [
        'messages',
        'runtime',
        'model_digest',
        'quantization',
        'options',
        'date',
        'finish_reason',
      ]) {
        expect(reply.json[key], isNotNull, reason: '$id $key');
      }
      final message = (reply.json['messages']! as List<Object?>).single;
      expect(
        (message! as Map<String, Object?>)['content'],
        startsWith(prompts[reply.promptId]!.text),
        reason: '$id: the prompt changed after recording',
      );
    }
  });
}
