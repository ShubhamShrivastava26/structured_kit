// Runs the package's parser and partial_json on the same inputs and writes
// results/parser_comparison.json. It uses the rule-writing replies and one
// written example of each mistake, never the held-back replies.
//
//   dart run bin/compare_parsers.dart
import 'dart:convert';
import 'dart:io';

import 'package:partial_json/partial_json.dart';
// The parser is not part of the public API.
// ignore: implementation_imports
import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:structured_kit_benchmark/reply.dart';

/// Each has a good field first, to see whether it survives the mistake.
const _mistakes = {
  'code fence': '```json\n{"a": 1, "b": "x"}\n```',
  'text around the object': 'Here it is: {"a": 1, "b": "x"} Bye.',
  'thinking tags': '<think>Is it {"a": 2}?</think>{"a": 1, "b": "x"}',
  'trailing comma': '{"a": 1, "b": "x",}',
  'comment': '{"a": 1, /* b */ "b": "x"} ',
  'single quotes': "{\"a\": 1, 'b': 'x'}",
  'curly quotes': '{"a": 1, "b": “x”}',
  'unquoted key': '{"a": 1, b: "x"}',
  'Python literal': '{"a": 1, "b": None}',
  'raw line break': '{"a": 1, "b": "x\ny"}',
  'missing comma': '{"a": 1, "b": "x"\n"c": 2}',
  'unescaped quote': '{"a": 1, "b": "Use a 6" pan"}',
  'unquoted text': '{"a": 1, "b": soon}',
  'cut off': '{"a": 1, "b": "x',
};

/// What a parser made of one reply.
typedef _Outcome = ({Object? value, String? problem, int repairs});

void main() {
  final replies = readReplies(Directory('replies/rules'));
  var bothRead = 0, sameValue = 0;
  final onlyOurs = <String>[], onlyTheirs = <String>[], neither = <String>[];
  for (final reply in replies) {
    final id = '${reply.model} ${reply.mode.name} ${reply.promptId}';
    final ours = _structuredKit(reply.chunks);
    final theirs = _partialJson(reply.chunks);
    switch ((ours.problem, theirs.problem)) {
      case (null, null):
        bothRead++;
        if (jsonEncode(ours.value) == jsonEncode(theirs.value)) sameValue++;
      case (null, _):
        onlyOurs.add(id);
      case (_, null):
        onlyTheirs.add(id);
      default:
        neither.add('$id: ${ours.problem} | ${theirs.problem}');
    }
  }

  final result = {
    'about':
        'partial_json 0.2.0 with repair: true, on the same chunks. "Read" '
        'means a whole object came back, not that its values are right.',
    'recorded_replies': {
      'total': replies.length,
      'both_read': bothRead,
      'both_read_with_the_same_value': sameValue,
      'only_structured_kit_read': onlyOurs,
      'only_partial_json_read': onlyTheirs,
      'neither_read': neither,
    },
    'written_mistakes': {
      for (final MapEntry(:key, value: text) in _mistakes.entries)
        key: {
          'input': text,
          'structured_kit': _describe(_structuredKit([text])),
          'partial_json': _describe(_partialJson([text])),
        },
    },
  };
  final json = const JsonEncoder.withIndent('  ').convert(result);
  File('results/parser_comparison.json').writeAsStringSync('$json\n');
  stdout.writeln(json);
}

Map<String, Object?> _describe(_Outcome o) => {
  'value': o.value,
  'problem': ?o.problem,
  if (o.repairs > 0) 'repairs_reported': o.repairs,
};

_Outcome _structuredKit(List<String> chunks) {
  final parser = JsonParser();
  chunks.forEach(parser.add);
  parser.close();
  return (
    value: parser.root?.value,
    problem: parser.issue?.toString(),
    repairs: parser.repairs.length,
  );
}

_Outcome _partialJson(List<String> chunks) {
  final parser = PartialJsonParser(repair: true);
  Object? value() => parser.hasValue ? parser.value : null;
  try {
    chunks.forEach(parser.add);
    return (value: parser.close(), problem: null, repairs: 0);
  } on FormatException catch (e) {
    return (value: value(), problem: e.message, repairs: 0);
  }
}
