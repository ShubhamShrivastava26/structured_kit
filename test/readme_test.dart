@TestOn('vm')
library;

import 'dart:io';

import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

import 'readme_snippets.dart';

void main() {
  final readme = File('README.md').readAsStringSync();

  test('the code in the README is the code that is tested', () {
    String flat(String code) =>
        code.split('\n').map((line) => line.trim()).join('\n');
    final tested = flat(File('test/readme_snippets.dart').readAsStringSync());
    final blocks = RegExp(
      r'```dart\n(.*?)\n```',
      dotAll: true,
    ).allMatches(readme).map((match) => match[1]!).toList();
    expect(blocks, hasLength(6));
    for (final block in blocks) {
      expect(tested, contains(flat(block)));
    }
    expect(blocks.first.split('\n').length, lessThan(20));
  });

  test('the figures in the README are the ones in the results', () {
    final results = File('benchmark/results/held_back.md').readAsStringSync();
    List<int> validIn(String tool) => [
      for (final mode in ['prompt', 'schema'])
        int.parse(
          RegExp(
            '^\\| ${RegExp.escape(tool)} \\| (\\d+)',
            multiLine: true,
          ).firstMatch(results.split('## All models, $mode mode').last)![1]!,
        ),
    ];
    for (final (inReadme, inResults) in [
      ('`jsonDecode`', 'Raw (jsonDecode)'),
      ('After removing code fences and other text', 'Extracted'),
      ('StructuredKit, no retry', 'Repaired (StructuredKit, no retry)'),
      ('StructuredKit, one retry', 'Retried (StructuredKit, one retry)'),
    ]) {
      expect(
        readme,
        contains('| $inReadme | ${validIn(inResults).join(' | ')} |'),
      );
    }
  });

  test('the shapes in the README do what it says', () {
    expect(recipe.parse('{"title":"Dal"}'), isA<Rejected<Object?>>());
    final result = trip.parse('{"start":"2026-02-02","end":"2026-02-01"}');
    expect(
      '${(result as Rejected).issues.single}',
      contains('end is before start'),
    );
  });
}
