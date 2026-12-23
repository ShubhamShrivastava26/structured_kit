import 'dart:convert';

import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

import 'parse_helpers.dart';

/// A broken reply that is repaired, and a near miss that must stay untouched.
typedef _Case = ({
  RepairRule rule,
  String broken,
  Map<String, Object?> value,
  String repaired,
  String path,
  String nearMiss,
});

void main() {
  const cases = <_Case>[
    (
      rule: RepairRule.codeFence,
      broken: '```json\n{"a": 1}',
      value: {'a': 1},
      repaired: '```json',
      path: r'$',
      nearMiss: '{"a": "```json"}',
    ),
    (
      rule: RepairRule.surroundingText,
      broken: 'Here you go: {"a": 1}',
      value: {'a': 1},
      repaired: 'Here you go:',
      path: r'$',
      nearMiss: ' \n{"a": "Here you go: {}"}\n ',
    ),
    (
      rule: RepairRule.surroundingText,
      broken: '{"a": 1} Enjoy!',
      value: {'a': 1},
      repaired: 'Enjoy!',
      path: r'$',
      nearMiss: '{"a": "1} Enjoy!"}',
    ),
    (
      rule: RepairRule.thinkingTags,
      broken: '<think>Maybe {"a": 2}? No.</think>\n{"a": 1}',
      value: {'a': 1},
      repaired: '<think>Maybe {"a": 2}? No.</think>',
      path: r'$',
      nearMiss: '{"a": "<think>no</think>"}',
    ),
    (
      rule: RepairRule.trailingComma,
      broken: '{"a": 1,}',
      value: {'a': 1},
      repaired: ',',
      path: r'$',
      nearMiss: '{"a": ",}"}',
    ),
    (
      rule: RepairRule.trailingComma,
      broken: '{"a": [1, 2,\n]}',
      value: {
        'a': [1, 2],
      },
      repaired: ',',
      path: r'$.a',
      nearMiss: '{"a": ["1,]"]}',
    ),
    (
      rule: RepairRule.comment,
      broken: '{"a": 1, // one\n"b": 2}',
      value: {'a': 1, 'b': 2},
      repaired: '// one',
      path: r'$',
      nearMiss: '{"a": "https://a.b", "b": "c // d"}',
    ),
    (
      rule: RepairRule.comment,
      broken: '{"a": 1 /* , "b" * / */}',
      value: {'a': 1},
      repaired: '/* , "b" * / */',
      path: r'$',
      nearMiss: '{"a": "/* 1 */"}',
    ),
    (
      rule: RepairRule.comment,
      broken: '{\n# one\n"a": 1}',
      value: {'a': 1},
      repaired: '# one',
      path: r'$',
      nearMiss: '{"a": "#1"}',
    ),
    (
      rule: RepairRule.singleQuotes,
      broken: r'''{"a": 'it\'s "ok"'}''',
      value: {'a': 'it\'s "ok"'},
      repaired: r"""'it\'s "ok"'""",
      path: r'$.a',
      nearMiss: '{"a": "it\'s \'ok\'"}',
    ),
    (
      rule: RepairRule.curlyQuotes,
      broken: '{"a": “x”}',
      value: {'a': 'x'},
      repaired: '“x”',
      path: r'$.a',
      nearMiss: '{"a": "“x” ‘y’"}',
    ),
    (
      rule: RepairRule.unquotedKey,
      broken: '{a_1: 1}',
      value: {'a_1': 1},
      repaired: 'a_1',
      path: r'$',
      nearMiss: '{"a_1": "b: 1"}',
    ),
    (
      rule: RepairRule.pythonLiteral,
      broken: '{"a": True}',
      value: {'a': true},
      repaired: 'True',
      path: r'$.a',
      nearMiss: '{"a": "True", "None": true}',
    ),
    (
      rule: RepairRule.pythonLiteral,
      broken: '{"a": [None]}',
      value: {
        'a': [null],
      },
      repaired: 'None',
      path: r'$.a[0]',
      nearMiss: '{"a": ["None", null]}',
    ),
    (
      rule: RepairRule.rawLineBreak,
      broken: '{"a": "x\ny"}',
      value: {'a': 'x\ny'},
      repaired: '\n',
      path: r'$.a',
      nearMiss: '{\n"a":\n"x\\ny"\n}',
    ),
  ];

  for (final c in cases) {
    group(c.rule.label, () {
      test('repairs ${jsonEncode(c.broken)}', () {
        final parser = parseWhole(c.broken);

        expect(parser.issue, isNull);
        expect(parser.root!.value, c.value);
        final repair = parser.repairs.single;
        expect(repair.rule, c.rule);
        expect(repair.path, c.path);
        expect(c.broken.substring(repair.start, repair.end), c.repaired);
      });

      test('leaves ${jsonEncode(c.nearMiss)} alone', () {
        final parser = parseWhole(c.nearMiss);

        expect(parser.issue, isNull);
        expect(parser.repairs, isEmpty);
        expect(parser.root!.value, jsonDecode(c.nearMiss));
      });
    });
  }

  test('every rule has a case', () {
    expect(cases.map((c) => c.rule).toSet(), RepairRule.values.toSet());
  });

  test('a repaired string in quotes covers the quotes too', () {
    const text = "{'a': 'b'}";
    final repairs = parseWhole(text).repairs;

    expect(repairs.map((r) => text.substring(r.start, r.end)), ["'a'", "'b'"]);
    expect(repairs.map((r) => r.path), [r'$', r'$.a']);
  });

  test('a Windows line break is one repair and keeps both characters', () {
    final parser = parseWhole('{"a": "x\r\ny\n\nz"}');

    expect(parser.root!.value, {'a': 'x\r\ny\n\nz'});
    expect(parser.repairs, hasLength(3));
  });

  test('fences, text and thinking are reported separately', () {
    final parser = parseWhole(
      '<think>hm</think>Sure!\n```json\n{"a": 1}\n```\nBye.',
    );

    expect(parser.issue, isNull);
    expect(parser.repairs.map((r) => r.rule), [
      RepairRule.thinkingTags,
      RepairRule.surroundingText,
      RepairRule.codeFence,
      RepairRule.codeFence,
      RepairRule.surroundingText,
    ]);
  });

  test('inline code and other tags are only text', () {
    final parser = parseWhole('Use `x` <b>now</b> ``{"a": 1}');

    expect(parser.root!.value, {'a': 1});
    expect(parser.repairs.single.toString(), r'$: text around the object');
  });

  test('a lone closing tag is skipped', () {
    final parser = parseWhole('hm</think>{"a": 1}');

    expect(parser.root!.value, {'a': 1});
    expect(parser.repairs.map((r) => r.rule), [
      RepairRule.surroundingText,
      RepairRule.thinkingTags,
    ]);
  });
}
