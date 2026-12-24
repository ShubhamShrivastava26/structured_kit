import 'package:structured_kit/structured_kit.dart';

enum Level { easy, medium, hard }

/// The value the app asks for.
final class Recipe {
  const Recipe({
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

  static final titleField = Field.string('title');
  static final minutesField = Field.integer('minutes', min: 1);
  static final levelField = Field.enumeration('level', Level.values);
  static final stepsField = Field.list('steps', Shape.string());
  static final noteField = Field.string('note').optional();

  /// Describes a recipe to the model, and turns its reply into one.
  static final shape = Shape.object(
    fields: [titleField, minutesField, levelField, stepsField, noteField],
    build: (read) => Recipe(
      title: read(titleField),
      minutes: read(minutesField),
      level: read(levelField),
      steps: read(stepsField),
      note: read(noteField),
    ),
  );
}
