import 'dart:convert';
import 'dart:math';

import 'package:structured_kit/src/parse/json_node.dart';
import 'package:structured_kit/src/parse/json_parser.dart';
import 'package:test/test.dart';

import 'parse_helpers.dart';

void main() {
  void expectSame(String json) {
    final parser = parseWhole(json);
    expect(parser.issue, isNull, reason: json);
    expect(parser.repairs, isEmpty, reason: json);
    final expected = jsonDecode(json);
    expect(parser.root!.value, expected, reason: json);
    // Also tells 1 from 1.0 and keeps the order of keys. In JavaScript there is
    // no 1.0, and jsonDecode moves keys such as "1" to the front.
    if (!identical(0, 0.0)) expect('${parser.root!.value}', '$expected');
    expect(parser.root!.complete, isTrue);
  }

  test('matches jsonDecode on unusual but valid JSON', () {
    for (final json in [
      '{}',
      ' \r\n\t{ } ',
      '{"":""}',
      '{"a":[],"b":{},"c":[[[]]],"d":[{},{}]}',
      '{"a":0,"b":-0,"c":-0.0,"d":1.0,"e":1e3,"f":1E-2,"g":-12.5e+1}',
      '{"a":9007199254740993,"b":123456789012345678901234567890,"c":1e999}',
      r'{"a":"\"\\\/\b\f\n\r\t\u0041\u00e9\ud83d\ude00\ud83d"}',
      '{"a":"é 😀 “x” \u2028 \u007f"}',
      '{"a":1,"b":2,"a":3}',
      '{"a":{"b":1},"a":{"c":2}}',
      '{"a b":{"c.d":[null,true,false]}}',
    ]) {
      expectSame(json);
    }
  });

  test('matches jsonDecode on 2000 random objects', () {
    final random = Random(1);
    for (var i = 0; i < 2000; i++) {
      final value = {'root': _randomValue(random, 4)};
      expectSame(
        random.nextBool()
            ? jsonEncode(value)
            : const JsonEncoder.withIndent('  ').convert(value),
      );
    }
  });

  test('very deep nesting does not overflow', () {
    const depth = 100000;
    final parser = JsonParser()
      ..add('{"a":${'[' * depth}')
      ..close();
    expect(parser.issue, isNotNull);

    final whole = parseWhole('{"a":${'[' * depth}${']' * depth}}');
    expect(whole.issue, isNull);
  });

  test('half an emoji is held back while streaming', () {
    final parser = JsonParser()..add('{"a": "hi ${'😀'[0]}');
    final a = parser.root!.fields['a']! as StringNode;
    expect(a.value, 'hi ');

    parser.add('😀'[1]);
    expect(a.value, 'hi 😀');
  });
}

Object? _randomValue(Random random, int depth) => switch (random.nextInt(
  depth > 0 ? 8 : 6,
)) {
  0 => null,
  1 => random.nextBool(),
  2 => random.nextInt(0x100000000) - (1 << 31),
  3 => (random.nextDouble() - 0.5) * pow(10, random.nextInt(30) - 10),
  4 || 5 => _randomString(random),
  6 => [
    for (var i = random.nextInt(4); i > 0; i--) _randomValue(random, depth - 1),
  ],
  _ => {
    for (var i = random.nextInt(4); i > 0; i--)
      _randomString(random): _randomValue(random, depth - 1),
  },
};

String _randomString(Random random) {
  const parts = [
    'a', 'word', ' ', '"', "'", r'\', '/', '//', '/*', '#', ',', ':', '{', '}',
    '[', ']', '```', '<think>', '\n', '\r', '\t', '\u0001', 'é', '😀', '“', '”',
    'True', 'null', '1', //
  ];
  return [
    for (var i = random.nextInt(6); i > 0; i--)
      parts[random.nextInt(parts.length)],
  ].join();
}
