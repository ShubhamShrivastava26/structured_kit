import 'dart:convert';

import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

import 'recipe.dart';

/// The type the compiler gives to [value].
Type staticType<T>(T value) => T;

/// Issues from reading [json] as the only field, `x`, of an object.
List<String> issuesOf(Field<Object?> field, String json) =>
    switch (shapeOf(field).parse('{"x": $json}')) {
      Accepted() => [],
      Rejected(:final issues) => [for (final issue in issues) '$issue'],
    };

T valueOf<T>(Field<T> field, String json) =>
    switch (shapeOf(field).parse('{"x": $json}')) {
      Accepted(:final value) => value,
      Rejected(:final issues) => throw TestFailure('$issues'),
    };

ObjectShape<T> shapeOf<T>(Field<T> field) =>
    Shape.object(fields: [field], build: (read) => read(field));

void main() {
  group('recipe example', () {
    test('has the types shown in the documentation', () {
      // Collected first, because an error inside build becomes an issue.
      final types = <Type>[];
      Shape.object<void>(
        fields: [title, minutes, level, steps, note],
        build: (read) => types.addAll([
          staticType(read(title)),
          staticType(read(minutes)),
          staticType(read(level)),
          staticType(read(steps)),
          staticType(read(note)),
        ]),
      ).parse(_good);
      expect(types, [
        String,
        int,
        Level,
        List<String>,
        staticType<String?>(null),
      ]);
      expect(staticType(note), Field<String?>);
      expect(staticType(recipeShape), ObjectShape<Recipe>);
    });

    test('reads a reply and lists its repairs', () {
      final result = recipeShape.parse('```json\n$_good\n```');
      expect(result, isA<Accepted<Recipe>>());
      final Accepted(:value, :repairs) = result as Accepted<Recipe>;
      expect(value.title, 'Dal');
      expect(value.minutes, 25);
      expect(value.level, Level.easy);
      expect(value.steps, ['Rinse', 'Boil']);
      expect(value.note, isNull);
      expect(repairs.first.rule, RepairRule.codeFence);
    });

    test('lists every problem at once', () {
      final result = recipeShape.parse(
        '{"minutes": "soon", "level": "Easy", "steps": ["Rinse", 2], '
        '"servings": 4}',
      );
      expect((result as Rejected<Recipe>).issues.map((i) => '$i'), [
        r'$.title: missing required field',
        r'$.minutes: expected integer, got "soon"',
        r'$.level: expected one of "easy", "medium", "hard", got "Easy"',
        r'$.steps[1]: expected string, got 2',
        r'$.servings: unexpected field',
      ]);
    });

    test('gives its JSON Schema', () {
      expect(jsonDecode(jsonEncode(recipeShape.toJsonSchema())), {
        'type': 'object',
        'properties': {
          'title': {'type': 'string', 'description': 'Short dish name'},
          'minutes': {'type': 'integer', 'minimum': 1},
          'level': {
            'type': 'string',
            'enum': ['easy', 'medium', 'hard'],
          },
          'steps': {
            'type': 'array',
            'items': {'type': 'string'},
          },
          'note': {
            'type': ['string', 'null'],
          },
        },
        'required': ['title', 'minutes', 'level', 'steps'],
        'additionalProperties': false,
      });
    });
  });

  group('checks', () {
    final cases = <(String, Field<Object?>, String good, String bad, String)>[
      ('string', Field.string('x'), '"a"', '5', 'expected string, got 5'),
      ('no null', Field.string('x'), '""', 'null', 'expected string, got null'),
      (
        'min length',
        Field.string('x', minLength: 2),
        '"ab"',
        '"a"',
        'expected at least 2 characters, got 1',
      ),
      (
        'max length, counting an emoji once',
        Field.string('x', maxLength: 2),
        '"👍👍"',
        '"abc"',
        'expected at most 2 characters, got 3',
      ),
      (
        'allowed text',
        Field.string('x', allowed: ['a', 'b']),
        '"b"',
        '"c"',
        'expected one of "a", "b", got "c"',
      ),
      ('integer', Field.integer('x'), '-3', '2.5', 'expected integer, got 2.5'),
      (
        'integer in quotes',
        Field.integer('x'),
        '25',
        '"25"',
        'expected integer, got "25"',
      ),
      (
        'integer min',
        Field.integer('x', min: 1),
        '1',
        '0',
        'expected at least 1, got 0',
      ),
      (
        'integer max',
        Field.integer('x', max: 5),
        '5',
        '6',
        'expected at most 5, got 6',
      ),
      (
        'number min',
        Field.number('x', min: 0.5),
        '0.5',
        '0.4',
        'expected at least 0.5, got 0.4',
      ),
      (
        'number max',
        Field.number('x', max: 1),
        '1',
        '1.1',
        'expected at most 1, got 1.1',
      ),
      ('boolean', Field.boolean('x'), 'true', '1', 'expected boolean, got 1'),
      (
        'list',
        Field.list('x', Shape.integer()),
        '[]',
        '{}',
        'expected list, got an object',
      ),
      (
        'min items',
        Field.list('x', Shape.integer(), minItems: 1),
        '[1]',
        '[]',
        'expected at least 1 items, got 0',
      ),
      (
        'max items',
        Field.list('x', Shape.integer(), maxItems: 1),
        '[1]',
        '[1, 2]',
        'expected at most 1 items, got 2',
      ),
      (
        'optional with a wrong type',
        Field.integer('x').optional(),
        'null',
        '"1"',
        'expected integer, got "1"',
      ),
    ];
    for (final (name, field, good, bad, problem) in cases) {
      test(name, () {
        expect(issuesOf(field, good), isEmpty);
        expect(issuesOf(field, bad), ['\$.x: $problem']);
      });
    }

    test('a nested problem has a full path', () {
      final inner = shapeOf(Field.integer('x'));
      final field = Field.list('x', inner);
      expect(issuesOf(field, '[{"x": 1}, {"x": "a"}, {}, 3]'), [
        r'$.x[1].x: expected integer, got "a"',
        r'$.x[2].x: missing required field',
        r'$.x[3]: expected object, got 3',
      ]);
    });

    test('a long wrong value is shortened', () {
      final issue = issuesOf(Field.integer('x'), '"${'a' * 100}"').single;
      expect(issue, '\$.x: expected integer, got "${'a' * 40}..."');
    });
  });

  group('numbers', () {
    test('25.0 becomes an int', () {
      final value = valueOf(Field.integer('x'), '25.0');
      expect(value, 25);
      expect('$value', '25');
      expect(valueOf(Field.integer('x'), '1e3'), 1000);
    });

    test('a whole number becomes a double', () {
      expect(valueOf<Object?>(Field.number('x'), '3'), isA<double>());
    });

    test('a number too large to hold is an issue, not a wrong value', () {
      expect(
        issuesOf(Field.integer('x'), '123456789012345678901234567890').single,
        startsWith(r'$.x: expected a smaller integer'),
      );
      expect(
        issuesOf(Field.integer('x'), '1e999').single,
        startsWith(r'$.x: expected a smaller integer'),
      );
      expect(issuesOf(Field.number('x'), '1e999'), [
        r'$.x: expected a smaller number, got Infinity',
      ]);
    });
  });

  group('optional', () {
    final field = Field.enumeration('x', Level.values).optional();

    test('accepts a missing field, null and a value', () {
      expect((shapeOf(field).parse('{}') as Accepted).value, isNull);
      expect(valueOf(field, 'null'), isNull);
      expect(valueOf(field, '"hard"'), Level.hard);
    });

    test('allows null in the schema, also for an enum', () {
      final schema = shapeOf(field).toJsonSchema();
      expect((schema['properties']! as Map)['x'], {
        'type': ['string', 'null'],
        'enum': ['easy', 'medium', 'hard', null],
      });
      expect(schema['required'], isEmpty);
    });

    test('twice is the same as once', () {
      expect(
        shapeOf(field.optional()).toJsonSchema(),
        shapeOf(field).toJsonSchema(),
      );
    });
  });

  group('building', () {
    final start = Field.string('start');
    final end = Field.string('end');
    final trip = Shape.object<(DateTime, DateTime)>(
      fields: [start, end],
      build: (read) => (DateTime.parse(read(start)), DateTime.parse(read(end))),
      check: (trip) => trip.$2.isBefore(trip.$1) ? 'end is before start' : null,
    );
    List<String> issues(String start, String end) =>
        switch (trip.parse('{"start": "$start", "end": "$end"}')) {
          Accepted() => [],
          Rejected(:final issues) => [for (final issue in issues) '$issue'],
        };

    test('runs the check', () {
      expect(issues('2026-01-01', '2026-01-02'), isEmpty);
      expect(issues('2026-01-02', '2026-01-01'), [r'$: end is before start']);
    });

    test('an error becomes an issue on one line', () {
      expect(issues('soon', '2026-01-02'), [
        r'$: could not build the value: FormatException: '
            'Invalid date format soon',
      ]);
    });

    test('a nested check has the path of its object', () {
      expect(
        issuesOf(
          Field.object('x', trip),
          '{"start": "2026-01-02", "end": "2026-01-01"}',
        ),
        [r'$.x: end is before start'],
      );
    });

    test('is skipped when a field is wrong', () {
      var built = false;
      final field = Field.integer('x');
      Shape.object<void>(
        fields: [field],
        build: (_) => built = true,
      ).parse('{"x": "a"}');
      expect(built, isFalse);
    });

    test('reading a field that is not listed is a mistake in the app', () {
      final shape = Shape.object<String>(
        fields: [start],
        build: (read) => read(end),
      );
      expect(() => shape.parse('{"start": "a"}'), throwsArgumentError);
    });
  });

  group('a reply with a syntax problem', () {
    List<String> issues(String reply) =>
        (recipeShape.parse(reply) as Rejected<Recipe>).issues
            .map((i) => '$i')
            .toList();

    test('is not said to miss fields that may have followed', () {
      expect(issues('{"title": "Dal", "minutes": 2'), [
        r'$.minutes: the reply ended before the object was complete',
      ]);
    });

    test('still lists the problems in finished fields', () {
      expect(issues('{"minutes": "soon", "steps": ["Use a 6" pan"]}'), [
        r'$.minutes: expected integer, got "soon"',
        r'$.steps[0]: unescaped quote inside the string',
      ]);
    });

    test('with two objects reports only that', () {
      expect(issues('{} {}'), [r'$: the reply has more than one JSON object']);
    });

    test('with no object reports only that', () {
      expect(issues('Sorry.'), [r'$: the reply has no JSON object']);
    });
  });

  test('impossible descriptions are refused', () {
    final impossible = <void Function()>[
      () => Shape.integer(min: 2, max: 1),
      () => Shape.number(min: 2, max: 1),
      () => Shape.string(minLength: -1),
      () => Shape.string(minLength: 2, maxLength: 1),
      () => Shape.string(allowed: []),
      () => Shape.list(Shape.string(), maxItems: -1),
      () => Shape.enumeration(<Level>[]),
      () => Shape.object<void>(
        fields: [Field.string('a'), Field.integer('a')],
        build: (_) {},
      ),
    ];
    for (final (i, make) in impossible.indexed) {
      expect(make, throwsArgumentError, reason: 'case $i');
    }
  });
}

const _good =
    '{"title": "Dal", "minutes": 25.0, "level": "easy", '
    '"steps": ["Rinse", "Boil"], "note": null}';
