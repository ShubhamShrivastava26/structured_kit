import 'dart:io';

import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:test/test.dart';

void main() {
  final prompts = {for (final p in buildPrompts()) p.id: p};

  for (final split in Split.values) {
    final replies = readReplies(Directory(split.replies));
    final count = {Split.rules: 240, Split.heldBack: 720}[split];

    test('all $count ${split.name} replies are saved once', () {
      expect(replies, hasLength(count!));
      expect(
        replies.map((r) => (r.model, r.mode, r.promptId)).toSet(),
        hasLength(count),
      );
    });

    test('each ${split.name} reply has its settings and prompt', () {
      _check(replies, prompts, split);
    });

    test('each ${split.name} retry belongs to a saved reply', () {
      final retries = readReplies(Directory(split.retries));
      final ids = {for (final reply in replies) reply.id};
      expect(ids, containsAll([for (final retry in retries) retry.id]));
      _check(retries, prompts, split);
    });
  }
}

void _check(
  List<RecordedReply> replies,
  Map<String, BenchmarkPrompt> prompts,
  Split split,
) {
  for (final reply in replies) {
    final id = reply.id;
    expect(prompts[reply.promptId]!.split, split, reason: id);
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
    expect(
      reply.message,
      startsWith(prompts[reply.promptId]!.text),
      reason: '$id: the prompt changed after recording',
    );
  }
}
