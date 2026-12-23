import 'package:structured_kit/src/engine/prompt.dart';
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
}
