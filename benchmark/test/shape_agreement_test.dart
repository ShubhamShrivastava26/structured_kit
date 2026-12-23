import 'dart:convert';
import 'dart:io';

import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit_benchmark/reply.dart';
import 'package:structured_kit_benchmark/schema_check.dart';
import 'package:structured_kit_benchmark/schemas.dart';
import 'package:test/test.dart';

enum _Level { easy, medium, hard }

void main() {
  final shapes = {
    for (final MapEntry(:key, value: schema) in schemas.entries)
      key: Shape.fromJsonSchema(schema, decode: (json) => json),
  };

  test('the package and the separate schema check agree on every reply', () {
    var checked = 0;
    for (final reply in readReplies(Directory('replies/rules'))) {
      final name = reply.json['schema']! as String;
      final id = '${reply.model} ${reply.mode.name} ${reply.promptId}';
      final result = shapes[name]!.parse(reply.text);
      // Only replies that hold one whole object can be compared.
      final start = reply.text.indexOf('{');
      final end = reply.text.lastIndexOf('}') + 1;
      final Object? json;
      try {
        json = jsonDecode(reply.text.substring(start, end));
      } on FormatException {
        expect(result, isA<Rejected<Object?>>(), reason: id);
        continue;
      }
      checked++;
      final problems = schemaProblems(json, schemas[name]!);
      switch (result) {
        case Accepted(:final value):
          expect(problems, isEmpty, reason: id);
          expect(value, json, reason: id);
        case Rejected(:final issues):
          expect(
            {for (final issue in issues) issue.path},
            {for (final problem in problems) problem.split(': ').first},
            reason: id,
          );
      }
    }
    expect(checked, greaterThan(200));
  });

  test('typed fields give the schema the replies were recorded with', () {
    final shape = Shape.object<void>(
      fields: [
        Field.string('title'),
        Field.integer('minutes', min: 1),
        Field.enumeration('level', _Level.values),
        Field.list('steps', Shape.string()),
        Field.string('note').optional(),
      ],
      build: (_) {},
    );
    expect(jsonEncode(shape.toJsonSchema()), jsonEncode(schemas['recipe']));
  });
}
