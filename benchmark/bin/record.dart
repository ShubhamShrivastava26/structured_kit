// Records model replies with a local Ollama server.
//
//   dart run bin/record.dart rules
//   dart run bin/record.dart heldBack
//
// Safe to stop and start again: replies already saved are skipped. It prints
// progress only and never the replies, so the held-back ones stay unread.
import 'dart:io';

// The replies must be recorded with the package's own prompt template.
// ignore: implementation_imports
import 'package:structured_kit/src/engine/prompt.dart';
import 'package:structured_kit_benchmark/ollama.dart';
import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';

Future<void> main(List<String> arguments) async {
  final split = Split.values.byName(arguments[0]);
  final output = arguments.elementAtOrNull(1) ?? split.replies;
  final prompts = buildPrompts().where((p) => p.split == split).toList();
  final jobs = [
    for (final model in models)
      for (final mode in Mode.values)
        for (final prompt in prompts) (model, mode, prompt),
  ];

  var done = 0;
  for (final (model, mode, prompt) in jobs) {
    final file = replyFile(output, model, mode, prompt.id);
    if (!file.existsSync()) {
      final message = buildPrompt(prompt.text, prompt.schema);
      (await record(model, mode, prompt, message)).write(file);
    }
    done++;
    stdout.writeln('$done/${jobs.length} $model ${mode.name} ${prompt.id}');
  }
  closeConnections();
}
