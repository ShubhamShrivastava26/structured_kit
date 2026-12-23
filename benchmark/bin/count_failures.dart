// Counts why the rule-writing replies fail and writes results/rule_failures.json.
//
//   dart run bin/count_failures.dart
import 'dart:convert';
import 'dart:io';

import 'package:structured_kit_benchmark/failures.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:structured_kit_benchmark/schemas.dart';

void main() {
  final replies = readReplies(Directory('replies/rules'));
  final clean = <String, int>{};
  final total = <String, int>{};
  final byCause = <String, Map<String, List<String>>>{};

  for (final reply in replies) {
    final group = '${reply.model} ${reply.mode.name}';
    total[group] = (total[group] ?? 0) + 1;
    clean[group] ??= 0;
    final causes = failureCauses(
      reply.text,
      schemas[reply.json['schema']]!,
      cutOff: reply.finishReason == 'length',
    );
    if (causes.isEmpty) clean[group] = clean[group]! + 1;
    for (final cause in causes) {
      ((byCause[cause] ??= {})[group] ??= []).add(reply.promptId);
    }
  }

  final ordered = byCause.entries.toList()
    ..sort((a, b) => _count(b.value).compareTo(_count(a.value)));
  final result = {
    'about':
        'Rule-writing replies only. One reply can have several causes. After '
        'a mistake with no clear meaning, later ones are not counted.',
    'replies': total,
    'clean': clean,
    'causes': {
      for (final MapEntry(:key, :value) in ordered)
        key: {'total': _count(value), 'replies': value},
    },
  };
  File('results/rule_failures.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(result)}\n',
    );

  final groups = total.keys.toList();
  stdout.writeln('| | ${groups.join(' | ')} | Total |');
  stdout.writeln('|${' --- |' * (groups.length + 2)}');
  _row('Replies', [for (final g in groups) total[g]!]);
  _row('Clean', [for (final g in groups) clean[g]!]);
  for (final MapEntry(:key, :value) in ordered) {
    _row(key, [for (final g in groups) value[g]?.length ?? 0]);
  }
}

int _count(Map<String, List<String>> groups) =>
    groups.values.fold(0, (sum, ids) => sum + ids.length);

void _row(String name, List<int> cells) => stdout.writeln(
  '| $name | ${cells.join(' | ')} | ${cells.fold(0, (a, b) => a + b)} |',
);
