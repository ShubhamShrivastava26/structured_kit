import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

Map<String, Object?> _object(
  Map<String, Object?> properties, {
  List<String> required = const [],
  bool? extra,
}) => {
  'type': 'object',
  'properties': properties,
  'required': required,
  'additionalProperties': ?extra,
};

ParseResult<Map<String, dynamic>> _parse(
  Map<String, Object?> schema,
  String reply,
) => Shape.fromJsonSchema(schema, decode: (json) => json).parse(reply);

List<String> _issues(Map<String, Object?> schema, String reply) =>
    switch (_parse(schema, reply)) {
      Accepted() => [],
      Rejected(:final issues) => [for (final issue in issues) '$issue'],
    };

class _Point {
  _Point.fromJson(Map<String, dynamic> json)
    : x = json['x'] as int,
      tags = List<String>.from(json['tags'] as List);
  final int x;
  final List<String> tags;
}

void main() {
  test('decodes with a fromJson constructor', () {
    final shape = Shape.fromJsonSchema(
      _object(
        {
          'x': {'type': 'integer'},
          'tags': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        },
        required: ['x'],
      ),
      decode: _Point.fromJson,
    );
    final point = (shape.parse('{"x": 25.0, "tags": ["a"]}') as Accepted).value;
    expect(point, isA<_Point>());
    expect((point as _Point).x, 25);
    expect(point.tags, ['a']);

    // The schema lets tags be missing, but fromJson does not.
    final issues = (shape.parse('{"x": 1}') as Rejected).issues;
    expect('${issues.single}', startsWith(r'$: could not build the value: '));
  });

  test('checks the same rules as typed fields', () {
    final schema = _object(
      {
        's': {'type': 'string', 'minLength': 2, 'maxLength': 3},
        'e': {
          'type': 'string',
          'enum': ['a', 'b'],
        },
        'i': {'type': 'integer', 'minimum': 1, 'maximum': 5},
        'n': {'type': 'number', 'minimum': 0},
        'b': {'type': 'boolean'},
        'l': {
          'type': 'array',
          'items': {'type': 'integer'},
          'minItems': 1,
          'maxItems': 2,
        },
        'o': _object(
          {
            'in side': {'type': 'string'},
          },
          required: ['in side'],
          extra: false,
        ),
      },
      required: ['s'],
      extra: false,
    );
    expect(
      _issues(
        schema,
        '{"s": "ab", "e": "a", "i": 5, "n": 0, "b": true, "l": [1], '
        '"o": {"in side": ""}}',
      ),
      isEmpty,
    );
    expect(
      _issues(
        schema,
        '{"e": "c", "i": 6, "n": -1, "b": "yes", "l": [], "o": {"y": 1}, '
        '"z": 1}',
      ),
      [
        r'$.s: missing required field',
        r'$.e: expected one of "a", "b", got "c"',
        r'$.i: expected at most 5, got 6',
        r'$.n: expected at least 0, got -1',
        r'$.b: expected boolean, got "yes"',
        r'$.l: expected at least 1 items, got 0',
        r'$.o["in side"]: missing required field',
        r'$.o.y: unexpected field',
        r'$.z: unexpected field',
      ],
    );
  });

  test('null and missing are different, as in JSON Schema', () {
    final schema = _object(
      {
        'plain': {'type': 'string'},
        'nullable': {
          'type': ['null', 'string'],
        },
      },
      required: ['nullable'],
    );
    expect(_issues(schema, '{"nullable": null}'), isEmpty);
    expect(_issues(schema, '{"plain": null}'), [
      r'$.plain: expected string, got null',
      r'$.nullable: missing required field',
    ]);
  });

  test('an enum allows null only if it lists null', () {
    Map<String, Object?> schema(List<Object?> values) => _object({
      'x': {
        'type': ['string', 'null'],
        'enum': values,
      },
    });
    expect(_issues(schema(['a', null]), '{"x": null}'), isEmpty);
    expect(_issues(schema(['a']), '{"x": null}'), hasLength(1));
  });

  test('extra fields are kept unless the schema forbids them', () {
    final result = _parse(_object({}), '{"x": [1]}');
    expect((result as Accepted).value, {
      'x': [1],
    });
    expect(_issues(_object({}, extra: false), '{"x": 1}'), hasLength(1));
  });

  test('the schema is copied and given back unchanged', () {
    final schema = _object({
      'x': {'type': 'string', 'description': 'A name', 'default': 'a'},
    });
    final shape = Shape.fromJsonSchema(schema, decode: (json) => json);
    expect(shape.toJsonSchema(), schema);
    (schema['properties']! as Map).clear();
    expect(shape.toJsonSchema()['properties'], isNotEmpty);
  });

  group('refuses', () {
    Map<String, Object?> x(Map<String, Object?> schema) =>
        _object({'x': schema});
    final cases = <String, (Map<String, Object?>, String)>{
      'an unknown keyword': (
        x({'type': 'string', 'pattern': 'a+'}),
        r'"pattern" at $.x is not supported',
      ),
      'a reference': (x({r'$ref': '#/a'}), r'"$ref" at $.x is not supported'),
      'a union': (x({'anyOf': <Object?>[]}), r'"anyOf" at $.x is not'),
      'a keyword at the top': (
        {..._object({}), r'$defs': <String, Object?>{}},
        r'"$defs" at $ is not supported',
      ),
      'a problem inside a list': (
        x({
          'type': 'array',
          'items': {'type': 'string', 'format': 'date'},
        }),
        r'"format" at $.x[] is not supported',
      ),
      'a keyword for another type': (
        x({'type': 'string', 'minimum': 1}),
        'does not apply to type string',
      ),
      'a missing type': (x({}), r'"type" at $.x must be one of'),
      'an unknown type': (x({'type': 'date'}), 'must be one of'),
      'several types': (
        x({
          'type': ['string', 'integer'],
        }),
        'must be one of',
      ),
      'a list at the top': (
        {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'the top level must be an object',
      ),
      'a nullable top': (
        {
          'type': ['object', 'null'],
        },
        'the top level must be an object',
      ),
      'an array without items': (x({'type': 'array'}), 'is needed'),
      'numbers in an enum': (
        x({
          'type': 'string',
          'enum': [1],
        }),
        'must hold only strings',
      ),
      'an enum of integers': (
        x({
          'type': 'integer',
          'enum': [1],
        }),
        'does not apply to type integer',
      ),
      'a required field that is not described': (
        _object({}, required: ['x']),
        'is not in properties',
      ),
      'a schema for extra fields': (
        {
          'type': 'object',
          'additionalProperties': {'type': 'string'},
        },
        'has a value of the wrong type',
      ),
      'a fractional length': (
        x({'type': 'string', 'minLength': 1.5}),
        'must be a whole number',
      ),
      'a property that is not a schema': (
        _object({'x': true}),
        'expected a JSON Schema object',
      ),
    };
    for (final MapEntry(:key, value: (schema, message)) in cases.entries) {
      test(key, () {
        expect(
          () => Shape.fromJsonSchema(schema, decode: (json) => json),
          throwsA(
            isArgumentError.having((e) => '$e', 'text', contains(message)),
          ),
        );
      });
    }
  });
}
