import 'records.dart';
import 'schemas.dart';

/// Which prompts may be read while writing repair rules.
enum Split {
  /// Used to write the repair rules.
  rules('rules'),

  /// Kept unread until the rules are frozen, then scored once.
  heldBack('held_back');

  const Split(this._folder);

  final String _folder;

  /// Where the first replies are.
  String get replies => 'replies/$_folder';

  /// Where the replies to the retries are.
  String get retries => 'replies/retries/$_folder';
}

/// One prompt built from a known record, so the right answer is known.
final class BenchmarkPrompt {
  const BenchmarkPrompt({
    required this.id,
    required this.schemaName,
    required this.split,
    required this.text,
    required this.expected,
  });

  final String id;
  final String schemaName;
  final Split split;
  final String text;
  final Map<String, Object?> expected;

  Map<String, Object?> get schema => schemas[schemaName]!;
}

/// All 160 prompts: 40 per schema, of which every fourth is for writing rules.
List<BenchmarkPrompt> buildPrompts() => [
  for (final name in schemas.keys)
    for (var i = 0; i < 40; i++) _prompt(name, i),
];

BenchmarkPrompt _prompt(String schemaName, int i) {
  final (text, expected) = switch (schemaName) {
    'recipe' => recipe(i),
    'event' => event(i),
    'order' => order(i),
    'review' => review(i),
    _ => throw ArgumentError.value(schemaName, 'schemaName'),
  };
  return BenchmarkPrompt(
    id: '$schemaName-${'$i'.padLeft(2, '0')}',
    schemaName: schemaName,
    split: i % 4 == 0 ? Split.rules : Split.heldBack,
    text:
        'Extract the details from this text. Copy names and sentences exactly '
        'as written.\n\n$text',
    expected: expected,
  );
}
