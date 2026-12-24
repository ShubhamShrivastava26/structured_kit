import 'package:flutter_edge_ai/flutter_edge_ai.dart' show ResponseFormat;
import 'package:flutter_test/flutter_test.dart';
import 'package:structured_kit_example/edge_ai_model.dart';
import 'package:structured_kit_example/recipe.dart';

void main() {
  test(
    'optional fields lose null, at any depth, and required ones keep it',
    () {
      final nullable = {
        'type': ['string', 'null'],
      };
      expect(
        withoutNullTypes({
          'type': 'object',
          'properties': {
            'kept': nullable,
            'note': nullable,
            'items': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {'unit': nullable},
              },
            },
          },
          'required': ['kept', 'items'],
        }),
        {
          'type': 'object',
          'properties': {
            'kept': nullable,
            'note': {'type': 'string'},
            'items': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {
                  'unit': {'type': 'string'},
                },
              },
            },
          },
          'required': ['kept', 'items'],
        },
      );
    },
  );

  test('Flutter Edge AI accepts the recipe schema', () {
    final schema = withoutNullTypes(Recipe.shape.toJsonSchema());
    expect(() => ResponseFormat.jsonSchema(schema), returnsNormally);
  });

  test('no live model is offered when none is named', () {
    expect(EdgeAiLiveModel.fromEnvironment(), isNull);
  });
}
