// The code in README.md, so that it is analysed and tested.
// readme_test.dart checks that the two are the same.

import 'package:structured_kit/models.dart';
import 'package:structured_kit/structured_kit.dart';

final title = Field.string('title');
final minutes = Field.integer('minutes', min: 1);
final recipe = Shape.object(
  fields: [title, minutes],
  build: (read) => (title: read(title), minutes: read(minutes)),
);

Future<void> main() async {
  final model = OpenAICompatibleModel(
    baseUrl: Uri.parse('http://localhost:11434/v1'),
    model: 'granite4.1:3b',
  );
  final kit = StructuredKit(model);
  final result = await kit.generate(recipe, prompt: 'A quick dal');
  print('${result.value.title}: ${result.value.minutes} min');
}

// Streaming.

Future<void> stream(StructuredKit kit) async {
  await for (final event in kit.stream(recipe, prompt: 'A quick dal')) {
    switch (event) {
      case Filling(:final fields):
        print(fields.peek(title)); // String?, grows as text arrives
        print(fields.statusOf(title)); // waiting, streaming or complete
      case Retrying(:final issues):
        print('Trying again: $issues');
      case Done(:final result):
        print(result.value);
      case Failed(:final error):
        print(error);
    }
  }
}

// More fields and rules.

enum Level { easy, medium, hard }

final level = Field.enumeration('level', Level.values);
final steps = Field.list('steps', Shape.string(), minItems: 1);
final note = Field.string('note', maxLength: 200).optional(); // String?

final start = Field.string('start', description: 'As YYYY-MM-DD');
final end = Field.string('end', description: 'As YYYY-MM-DD');
final trip = Shape.object(
  fields: [start, end],
  build: (read) =>
      (start: DateTime.parse(read(start)), end: DateTime.parse(read(end))),
  check: (trip) => trip.end.isBefore(trip.start) ? 'end is before start' : null,
);

// An existing schema.

class Person {
  Person.fromJson(Map<String, dynamic> json) : name = json['name'] as String;

  final String name;
}

ObjectShape<Person> existing(Map<String, Object?> schemaMap) {
  final person = Shape.fromJsonSchema(schemaMap, decode: Person.fromJson);
  return person;
}

// Text you already have.

void read(String reply) {
  switch (recipe.parse(reply)) {
    case Accepted(:final value, :final repairs):
      print('${value.title}, repairs: $repairs');
    case Rejected(:final issues):
      issues.forEach(print); // $.minutes: missing required field
  }
}
