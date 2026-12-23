import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

void main() {
  test('an issue prints its path and message', () {
    const issue = Issue(r'$.minutes', 'expected integer, got "soon"');

    expect(issue.toString(), r'$.minutes: expected integer, got "soon"');
  });
}
