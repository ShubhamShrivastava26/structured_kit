import 'package:structured_kit/src/engine/prompt.dart';
import 'package:structured_kit/src/issue.dart';
import 'package:test/test.dart';

void main() {
  // The saved replies depend on this wording. If this test has to change, the
  // replies have to be recorded again.
  test('the prompt template has not changed', () {
    expect(
      buildPrompt('A quick dal', {'type': 'object'}),
      'A quick dal\n'
      '\n'
      'Reply with one JSON object that matches this JSON Schema. '
      'Reply with the JSON object only.\n'
      '{"type":"object"}',
    );
  });

  test('the retry prompt lists only the first five problems', () {
    final prompt = buildRetryPrompt('A quick dal', {}, [
      for (var i = 1; i <= 7; i++) Issue(r'$', 'problem $i'),
    ]);
    expect(prompt, contains('- \$: problem 5\n- and 2 more\n'));
    expect(prompt, isNot(contains('problem 6')));
  });
}
