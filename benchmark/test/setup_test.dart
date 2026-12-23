import 'package:structured_kit/structured_kit.dart';
import 'package:test/test.dart';

void main() {
  test('the benchmark project can use the package', () {
    expect(const Issue(r'$', 'cut off').toString(), r'$: cut off');
  });
}
