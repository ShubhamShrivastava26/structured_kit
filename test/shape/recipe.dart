import 'package:structured_kit/structured_kit.dart';

// The recipe from the documentation, kept as it is written there.

enum Level { easy, medium, hard }

class Recipe {
  Recipe({
    required this.title,
    required this.minutes,
    required this.level,
    required this.steps,
    this.note,
  });

  final String title;
  final int minutes;
  final Level level;
  final List<String> steps;
  final String? note;
}

final title = Field.string('title', description: 'Short dish name');
final minutes = Field.integer('minutes', min: 1);
final level = Field.enumeration('level', Level.values);
final steps = Field.list('steps', Shape.string());
final note = Field.string('note').optional();

final recipeShape = Shape.object<Recipe>(
  fields: [title, minutes, level, steps, note],
  build: (read) => Recipe(
    title: read(title),
    minutes: read(minutes),
    level: read(level),
    steps: read(steps),
    note: read(note),
  ),
);
