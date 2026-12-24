// Records one retry for each saved reply that the package rejects and would
// ask again about.
//
//   dart run bin/record_retries.dart rules
//   dart run bin/record_retries.dart heldBack
//
// Safe to stop and start again. It prints ids only, never the replies.
import 'dart:io';

import 'package:structured_kit_benchmark/freeze.dart';
import 'package:structured_kit_benchmark/kit_run.dart';
import 'package:structured_kit_benchmark/ollama.dart';
import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';

Future<void> main(List<String> arguments) async {
  final split = Split.values.byName(arguments[0]);
  if (split == Split.heldBack) checkFrozen();
  final prompts = {for (final prompt in buildPrompts()) prompt.id: prompt};

  final jobs = <(RecordedReply, String)>[];
  for (final reply in readReplies(Directory(split.replies))) {
    try {
      await runKit(reply);
    } on RetryNeeded catch (retry) {
      jobs.add((reply, retry.message));
    }
  }
  for (final (i, (reply, message)) in jobs.indexed) {
    final file = replyFile(
      split.retries,
      reply.model,
      reply.mode,
      reply.promptId,
    );
    if (!file.existsSync()) {
      final prompt = prompts[reply.promptId]!;
      (await record(reply.model, reply.mode, prompt, message)).write(file);
    }
    stdout.writeln('${i + 1}/${jobs.length} ${reply.id}');
  }
  closeConnections();
}
