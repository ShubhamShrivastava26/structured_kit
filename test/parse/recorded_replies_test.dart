@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:structured_kit/src/parse/json_node.dart';
import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:test/test.dart';

import 'parse_helpers.dart';

/// Broken text that the recorded replies do not cover, so that splitting and
/// cutting are tested on every rule and every kind of issue.
const _written = [
  '<thinking>{"a"}</thinking>Hi `x` <b> ```json\n'
      "{'a': “b\r\nc”, d: [True, None,], /* e */ \"f\": 1.5e3, // g\n"
      '"h": {"i": "\\u00e9 😀", # j\n},}\n``` bye',
  '{"a": [{"b": "x"}, {"b": "say "hi""}], "c": 1}',
  '{"a": 1, "b": "Use 6", not 9"}',
  '{"a": "x"\n"b": 2}',
  '{"a": 1}} `',
  'no <thin object ``',
];

void main() {
  final recorded = [
    for (final file in _files('benchmark/replies/rules'))
      _chunks(file.readAsStringSync()),
  ];
  final all = [
    ...recorded,
    for (final text in _written) [text],
  ];

  test('the recorded replies are there', () {
    expect(recorded, hasLength(240));
  });

  test('splitting at any point gives the same result', () {
    for (final chunks in all) {
      final text = chunks.join();
      final whole = describe(parseWhole(text));

      expect(describe(_parse(chunks)), whole);
      expect(describe(_parse(text.split(''))), whole);
      for (var i = 0; i <= text.length; i++) {
        final split = _parse([text.substring(0, i), text.substring(i)]);
        if (describe(split) != whole) {
          fail('Split at $i:\n$text\n${describe(split)}\n\nWhole:\n$whole');
        }
      }
    }
  });

  test('cutting at any point gives a result and never throws', () {
    for (final chunks in all) {
      final text = chunks.join();
      for (var i = 0; i <= text.length; i++) {
        final parser = parseWhole(text.substring(0, i));
        final finished = parser.root?.complete ?? false;
        expect(parser.issue != null || finished, isTrue);
      }
    }
  });

  test('a completed value never changes', () {
    for (final chunks in all) {
      final parser = JsonParser();
      final seen = <JsonNode, String>{};
      for (final c in chunks.join().split('')) {
        parser.add(c);
        for (final node in _nodes(parser.root)) {
          if (!node.complete) continue;
          final value = '${node.value}';
          expect(seen.putIfAbsent(node, () => value), value);
        }
      }
    }
  });

  test('replies that are valid JSON match jsonDecode', () {
    var valid = 0;
    for (final chunks in recorded) {
      final text = chunks.join();
      final Object? expected;
      try {
        expected = jsonDecode(text);
      } on FormatException {
        continue;
      }
      valid++;
      final parser = _parse(chunks);
      expect(parser.issue, isNull);
      expect(parser.repairs, isEmpty);
      expect(jsonEncode(parser.root!.value), jsonEncode(expected));
    }
    expect(valid, greaterThan(0));
  });

  test('random damage never throws', () {
    final random = Random(1);
    const junk = ['"', "'", '{', '}', '[', ',', ':', r'\', '`', '<', '/', '\n'];
    for (var i = 0; i < 5000; i++) {
      final text = all[random.nextInt(all.length)].join();
      final at = random.nextInt(text.length);
      final damaged = text.replaceRange(
        at,
        min(text.length, at + random.nextInt(3)),
        junk[random.nextInt(junk.length)],
      );
      final parser = parseWhole(damaged);
      expect(parser.issue != null || parser.root!.complete, isTrue);
    }
  });
}

JsonParser _parse(Iterable<String> chunks) {
  final parser = JsonParser();
  chunks.forEach(parser.add);
  return parser..close();
}

Iterable<JsonNode> _nodes(JsonNode? node) sync* {
  if (node == null) return;
  yield node;
  switch (node) {
    case ObjectNode(:final fields):
      yield* fields.values.expand(_nodes);
    case ListNode(:final items):
      yield* items.expand(_nodes);
    case StringNode() || LiteralNode():
      break;
  }
}

List<File> _files(String folder) => [
  for (final entry in Directory(folder).listSync(recursive: true))
    if (entry is File && entry.path.endsWith('.json')) entry,
]..sort((a, b) => a.path.compareTo(b.path));

List<String> _chunks(String json) =>
    ((jsonDecode(json) as Map<String, Object?>)['chunks']! as List<Object?>)
        .cast();
