import 'package:flutter_test/flutter_test.dart';
import 'package:structured_kit_example/main.dart';

void main() {
  testWidgets('the app opens', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('StructuredKit example'), findsOneWidget);
  });
}
