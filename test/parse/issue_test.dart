import 'dart:convert';

import 'package:structured_kit/src/parse/json_node.dart';
import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:test/test.dart';

import 'parse_helpers.dart';

void main() {
  // Text, the issue, the issue's position, and the fields kept as complete.
  final cases = <(String, String, int, Map<String, Object?>)>[
    (
      '{"a": 1, "b": "x"\n"c": 2}',
      r'$.b: missing comma after the value',
      17,
      {'a': 1},
    ),
    ('{"a": "x" "b": 1}', r'$.a: missing comma after the value', 9, {}),
    ('{"a": [{"b": 1} {}]}', r'$.a[0]: missing comma after the value', 15, {}),
    ('{"a": 1 "b": 1}', r'$.a: missing comma after the value', 7, {}),
    (
      '{"a": 1, "b": "Use a 6" pan"}',
      r'$.b: unescaped quote inside the string',
      22,
      {'a': 1},
    ),
    (
      '{"a": 1, "b": "Use 6", not 9"}',
      r'$.not: expected ":" after the key',
      27,
      {'a': 1},
    ),
    (
      '{"s": ["x", "say "hi""]}',
      r'$.s[1]: unescaped quote inside the string',
      17,
      {},
    ),
    (
      '{"a": 1, "b": soon}',
      r'$.b: text without quotes, starting with "soon"',
      14,
      {'a': 1},
    ),
    ('{"a": 25 minutes}', r'$.a: unexpected text after the value', 9, {}),
    ('{"a": 1.}', r'$.a: invalid number "1."', 6, {}),
    ('{"a": 012}', r'$.a: invalid number "012"', 6, {}),
    ('{"a": NaN}', r'$.a: text without quotes, starting with "NaN"', 6, {}),
    ('{"a": }', r'$.a: expected a value', 6, {}),
    ('{"a": [1,,2]}', r'$.a[1]: expected a value', 9, {}),
    ('{,}', r'$: expected a key in quotes', 1, {}),
    ('{1: 2}', r'$: expected a key in quotes', 1, {}),
    ('{"a" 1}', r'$.a: expected ":" after the key', 5, {}),
    ('{"a": [1}', r'$.a: expected "]", got "}"', 8, {}),
    ('{"a": 1]', r'$: expected "}", got "]"', 7, {}),
    ('{"a": 1 / 2}', r'$: unexpected "/"', 8, {}),
    (r'{"a": "\x"}', r'$.a: invalid escape "\x" inside the string', 7, {}),
    (r'{"a": "\u12g4"}', r'$.a: invalid "\u" escape inside the string', 7, {}),
    ('{"a": "x\ty"}', r'$.a: unescaped tab inside the string', 8, {}),
    (
      '{"a": "x\u0001"}',
      r'$.a: unescaped control character inside the string',
      8,
      {},
    ),
    ('', r'$: the reply has no JSON object', 0, {}),
    ('I cannot help.', r'$: the reply has no JSON object', 0, {}),
    ('[{"a": 1}]', r'$: expected an object, got a list', 1, {}),
    (
      '{"a": 1} {"a": 2}',
      r'$: the reply has more than one JSON object',
      9,
      {'a': 1},
    ),
    (
      '{"a": 1, "b": "x',
      r'$.b: the reply ended before the object was complete',
      16,
      {'a': 1},
    ),
    (
      '```\n{"a": 1, "b": {"c": 2}\n```',
      r'$: the reply ended before the object was complete',
      27,
      {
        'a': 1,
        'b': {'c': 2},
      },
    ),
  ];

  for (final (text, issue, offset, kept) in cases) {
    test('${jsonEncode(text)} gives $issue', () {
      final parser = parseWhole(text);

      expect(parser.issue.toString(), issue);
      expect(parser.issue!.offset, offset);
      expect(_completeFields(parser), kept);
    });
  }

  test('nothing after an issue is read', () {
    final parser = JsonParser()..add('{"a": "6" pan", "b": 1}');
    final before = describe(parser);
    parser
      ..add('{"c": 3}')
      ..close();

    expect(describe(parser), before);
  });

  test('a string is not complete until what follows proves it', () {
    final parser = JsonParser()..add('{"a": "6"');
    final a = parser.root!.fields['a']!;
    expect(a.value, '6');
    expect(a.complete, isFalse);

    parser.add(', ');
    expect(a.complete, isFalse);

    parser.add('"');
    expect(a.complete, isTrue);
  });
}

Map<String, Object?> _completeFields(JsonParser parser) => {
  for (final MapEntry(:key, :value)
      in (parser.root?.fields ?? <String, JsonNode>{}).entries)
    if (value.complete) key: value.value,
};
