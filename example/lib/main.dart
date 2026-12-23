import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const ExampleApp());
}

/// The example app. It is empty until the package has something to show.
class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'StructuredKit',
      home: Scaffold(body: Center(child: Text('StructuredKit example'))),
    );
  }
}
