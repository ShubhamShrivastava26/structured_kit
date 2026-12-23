// Scores saved replies. No model is needed.
//
//   dart run bin/score.dart            rebuilds results/held_back.json and .md
//   dart run bin/score.dart --check    fails if they would change
//   dart run bin/score.dart rules      prints the rule-writing scores only
import 'dart:convert';
import 'dart:io';

import 'package:structured_kit_benchmark/failures.dart';
import 'package:structured_kit_benchmark/freeze.dart';
import 'package:structured_kit_benchmark/kit_run.dart';
import 'package:structured_kit_benchmark/ollama.dart';
import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:structured_kit_benchmark/schemas.dart';
import 'package:structured_kit_benchmark/scoring.dart';
import 'package:structured_kit_benchmark/tools.dart';

const _repaired = 'Repaired (StructuredKit, no retry)';
const _retried = 'Retried (StructuredKit, one retry)';
const _steps = ['Raw (jsonDecode)', 'Extracted', _repaired, _retried];

/// What every step and package made of one reply.
typedef _Scored = ({
  RecordedReply reply,
  Map<String, Verdict> verdicts,
  Map<String, Object?> values,
  Set<String> causes,
  bool wasRetried,
});

Future<void> main(List<String> arguments) async {
  final split = arguments.contains('rules') ? Split.rules : Split.heldBack;
  if (split == Split.heldBack) checkFrozen();

  final prompts = {for (final prompt in buildPrompts()) prompt.id: prompt};
  final scored = [
    for (final reply in readReplies(Directory(split.replies)))
      await _score(reply, prompts[reply.promptId]!, split),
  ];
  final groups = <String, List<_Scored>>{
    for (final model in models)
      for (final mode in Mode.values) '$model, ${mode.name} mode': [],
  };
  for (final one in scored) {
    groups['${one.reply.model}, ${one.reply.mode.name} mode']!.add(one);
  }
  for (final mode in Mode.values) {
    groups['All models, ${mode.name} mode'] = [
      for (final one in scored)
        if (one.reply.mode == mode) one,
    ];
  }

  final results = {
    'about':
        'Valid: the value matches the JSON Schema, checked by the same '
        'separate code for every tool. Wrong field: valid, but at least one '
        'field differs from the known right answer, with text compared '
        'exactly. Intervals are 95% Wilson intervals. The replies came from a '
        'Mac, so this measures the models and settings, not phone speed.',
    'split': split.name,
    'groups': {
      for (final MapEntry(:key, :value) in groups.entries) key: _summary(value),
    },
  };
  final json = '${const JsonEncoder.withIndent('  ').convert(results)}\n';
  final markdown = _markdown(results);
  if (split == Split.rules) {
    stdout.write(markdown);
    return;
  }
  final files = {
    'results/held_back.json': json,
    'results/held_back.md': markdown,
  };
  for (final MapEntry(:key, :value) in files.entries) {
    final file = File(key);
    if (!arguments.contains('--check')) {
      file.writeAsStringSync(value);
    } else if (file.readAsStringSync().replaceAll('\r\n', '\n') != value) {
      stderr.writeln('$key is not what the saved replies give.');
      exitCode = 1;
    }
  }
  if (exitCode == 0) stdout.write(markdown);
}

Future<_Scored> _score(
  RecordedReply reply,
  BenchmarkPrompt prompt,
  Split split,
) async {
  final retryFile = replyFile(
    split.retries,
    reply.model,
    reply.mode,
    reply.promptId,
  );
  final retry = retryFile.existsSync() ? RecordedReply.read(retryFile) : null;
  Object? read(Tool tool) {
    try {
      return tool(reply);
    } catch (_) {
      return null;
    }
  }

  final values = {
    _steps[0]: read(raw),
    _steps[1]: read(extracted),
    _repaired: await runKit(reply, maxRetries: 0),
    _retried: await runKit(reply, retry: retry),
    for (final MapEntry(:key, :value) in otherPackages.entries)
      key: read(value),
  };
  return (
    reply: reply,
    values: values,
    verdicts: {
      for (final MapEntry(:key, :value) in values.entries)
        key: judge(value, reply.schemaName, prompt.expected),
    },
    causes: failureCauses(
      reply.text,
      schemas[reply.schemaName]!,
      cutOff: reply.finishReason == 'length',
    ),
    wasRetried: retry != null,
  );
}

Map<String, Object?> _summary(List<_Scored> replies) {
  Map<String, Object?> count(String name) {
    final verdicts = [for (final one in replies) one.verdicts[name]!];
    final valid = verdicts.where((v) => v.isValid).length;
    final (low, high) = wilson(valid, replies.length);
    return {
      'valid': valid,
      'valid_percent': _round(valid * 100 / replies.length),
      'valid_95_percent_interval': [_round(low), _round(high)],
      'all_fields_right': verdicts.where((v) => v == Verdict.correct).length,
      'valid_with_a_wrong_field': verdicts
          .where((v) => v == Verdict.wrongField)
          .length,
    };
  }

  List<String> where(bool Function(_Scored one) test) => [
    for (final one in replies)
      if (test(one)) one.reply.id,
  ];
  final causes = <String, int>{};
  for (final cause in replies.expand((one) => one.causes)) {
    causes[cause] = (causes[cause] ?? 0) + 1;
  }
  final names = causes.keys.toList()
    ..sort(
      (a, b) => causes[b] == causes[a]
          ? a.compareTo(b)
          : causes[b]!.compareTo(causes[a]!),
    );
  return {
    'replies': replies.length,
    'retries': replies.where((one) => one.wasRetried).length,
    'steps': {for (final step in _steps) step: count(step)},
    'other_packages': {
      for (final name in otherPackages.keys)
        name: {
          ...count(name),
          'only_structured_kit_valid': where(
            (one) =>
                one.verdicts[_repaired]!.isValid &&
                !one.verdicts[name]!.isValid,
          ),
          'only_this_package_valid': where(
            (one) =>
                !one.verdicts[_repaired]!.isValid &&
                one.verdicts[name]!.isValid,
          ),
          'both_valid_with_different_values': where(
            (one) =>
                one.verdicts[_repaired]!.isValid &&
                one.verdicts[name]!.isValid &&
                !sameValue(one.values[_repaired], one.values[name]),
          ),
        },
    },
    'problems_in_first_replies': {for (final name in names) name: causes[name]},
  };
}

double _round(double value) => (value * 10).round() / 10;

String _markdown(Map<String, Object?> results) {
  final out = StringBuffer(
    'Rebuilt from the saved replies by `dart run bin/score.dart`.\n\n'
    '${results['about']}\n',
  );
  final groups = results['groups']! as Map<String, Object?>;
  for (final MapEntry(key: name, :value) in groups.entries) {
    final group = value! as Map<String, Object?>;
    out.write(
      '\n## $name\n\n${group['replies']} replies, ${group['retries']} of them '
      'retried.\n\n'
      '| | Valid | 95% interval | Valid with a wrong field | All right |\n'
      '| --- | --- | --- | --- | --- |\n',
    );
    for (final part in ['steps', 'other_packages']) {
      for (final MapEntry(:key, :value)
          in (group[part]! as Map<String, Object?>).entries) {
        final row = value! as Map<String, Object?>;
        final [low, high] = row['valid_95_percent_interval']! as List<Object?>;
        out.writeln(
          '| $key | ${row['valid']} (${row['valid_percent']}%) | '
          '$low to $high% | ${row['valid_with_a_wrong_field']} | '
          '${row['all_fields_right']} |',
        );
      }
    }
  }
  return '$out';
}
