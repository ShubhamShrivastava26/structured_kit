import 'dart:convert';

import 'package:structured_kit/src/models/provider_schema.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

enum _Size { small, large }

final _shape = Shape.object<Object?>(
  fields: [
    Field.string('name', description: 'Full name', minLength: 2, maxLength: 9),
    Field.integer('age', min: 0, max: 120),
    Field.enumeration('size', _Size.values, description: 'Fit').optional(),
    Field.list('tags', Shape.string(), minItems: 2, maxItems: 5),
    Field.object(
      'home',
      Shape.object<Object?>(
        fields: [Field.string('city').optional()],
        build: (read) => null,
      ),
    ),
  ],
  build: (read) => null,
);

void main() {
  final schema = _shape.toJsonSchema();

  test('OpenAI: every field is required and the limits stay', () {
    expect(openAIStrictSchema(schema), {
      'type': 'object',
      'properties': {
        'name': {
          'type': 'string',
          'minLength': 2,
          'maxLength': 9,
          'description': 'Full name',
        },
        'age': {'type': 'integer', 'minimum': 0, 'maximum': 120},
        'size': {
          'type': ['string', 'null'],
          'enum': ['small', 'large', null],
          'description': 'Fit',
        },
        'tags': {
          'type': 'array',
          'items': {'type': 'string'},
          'minItems': 2,
          'maxItems': 5,
        },
        'home': {
          'type': 'object',
          'properties': {
            'city': {
              'type': ['string', 'null'],
            },
          },
          'required': ['city'],
          'additionalProperties': false,
        },
      },
      'required': ['name', 'age', 'size', 'tags', 'home'],
      'additionalProperties': false,
    });
  });

  test(
    'OpenAI: a field that may be missing but not null has no strict form',
    () {
      Map<String, Object?> wrap(Map<String, Object?> field) => {
        'type': 'object',
        'properties': {'a': field},
      };
      const text = {'type': 'string'};
      const nullable = {
        'type': ['string', 'null'],
      };
      expect(openAIStrictSchema(wrap(text)), isNull);
      expect(openAIStrictSchema(wrap(nullable)), isNotNull);
      expect(
        openAIStrictSchema({
          ...wrap(wrap(text)),
          'required': ['a'],
        }),
        isNull,
        reason: 'in an object',
      );
      expect(
        openAIStrictSchema({
          ...wrap({'type': 'array', 'items': wrap(text)}),
          'required': ['a'],
        }),
        isNull,
        reason: 'in a list',
      );
      expect(
        openAIStrictSchema(
          wrap({
            ...nullable,
            'enum': ['x'],
          }),
        ),
        isNull,
        reason: 'the enum does not allow null',
      );
    },
  );

  test('Anthropic: limits it rejects are left out', () {
    expect(anthropicSchema(schema), {
      'type': 'object',
      'properties': {
        'name': {'type': 'string', 'description': 'Full name'},
        'age': {'type': 'integer'},
        'size': {
          'description': 'Fit',
          'anyOf': [
            {
              'type': 'string',
              'enum': ['small', 'large'],
            },
            {'type': 'null'},
          ],
        },
        'tags': {
          'type': 'array',
          'items': {'type': 'string'},
          'minItems': 1,
        },
        'home': {
          'type': 'object',
          'properties': {
            'city': {
              'type': ['string', 'null'],
            },
          },
          'required': <String>[],
          'additionalProperties': false,
        },
      },
      'required': ['name', 'age', 'tags', 'home'],
      'additionalProperties': false,
    });
  });

  test('Gemini: only the nullable enum changes', () {
    final sent = geminiSchema(schema);
    final properties = sent['properties']! as Map<String, Object?>;
    expect(properties['size'], {
      'description': 'Fit',
      'anyOf': [
        {
          'type': 'string',
          'enum': ['small', 'large'],
        },
        {'type': 'null'},
      ],
    });
    final original = schema['properties']! as Map<String, Object?>;
    expect({...properties, 'size': original['size']}, original);
    expect(sent['required'], schema['required']);
  });

  test('notes are dropped, objects are closed, the original is untouched', () {
    final own = {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      'type': 'object',
      'properties': {
        // Fields whose names are also keywords are still fields.
        'default': {'type': 'string', 'default': 'x', 'title': 'T'},
        'maximum': {
          'type': 'number',
          'maximum': 3,
          'examples': [1],
        },
        'nothing': {'type': 'object'},
      },
      'required': ['default', 'maximum', 'nothing'],
    };
    final before = jsonEncode(own);
    expect(anthropicSchema(own), {
      'type': 'object',
      'properties': {
        'default': {'type': 'string', 'title': 'T'},
        'maximum': {'type': 'number'},
        'nothing': {
          'type': 'object',
          'properties': <String, Object?>{},
          'additionalProperties': false,
        },
      },
      'required': ['default', 'maximum', 'nothing'],
      'additionalProperties': false,
    });
    expect(openAIStrictSchema(own), isNotNull);
    geminiSchema(own);
    expect(jsonEncode(own), before);
  });
}
