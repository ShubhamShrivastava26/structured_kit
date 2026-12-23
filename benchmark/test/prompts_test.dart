import 'package:structured_kit_benchmark/prompts.dart';
import 'package:structured_kit_benchmark/schema_check.dart';
import 'package:test/test.dart';

void main() {
  final prompts = buildPrompts();

  test('there are 40 prompts per schema, 10 of them for writing rules', () {
    expect(prompts, hasLength(160));
    for (final name in ['recipe', 'event', 'order', 'review']) {
      final own = prompts.where((p) => p.schemaName == name);
      expect(own, hasLength(40));
      expect(own.where((p) => p.split == Split.rules), hasLength(10));
    }
  });

  test('ids and texts are unique', () {
    expect(prompts.map((p) => p.id).toSet(), hasLength(160));
    expect(prompts.map((p) => p.text).toSet(), hasLength(160));
  });

  test('every right answer matches its schema and appears in the text', () {
    for (final prompt in prompts) {
      expect(
        schemaProblems(prompt.expected, prompt.schema),
        isEmpty,
        reason: prompt.id,
      );
      for (final text in _strings(prompt.expected)) {
        expect(prompt.text, contains(text), reason: prompt.id);
      }
    }
  });
}

Iterable<String> _strings(Object? value) => switch (value) {
  final String text => [text],
  final List<Object?> list => list.expand(_strings),
  final Map<String, Object?> map => map.values.expand(_strings),
  _ => const [],
};
