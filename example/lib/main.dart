import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'edge_ai_model.dart';
import 'recipe_cubit.dart';
import 'recipe_screen.dart';

void main() {
  runApp(
    ExampleApp(cubit: RecipeCubit(live: EdgeAiLiveModel.fromEnvironment())),
  );
}

/// Shows how a typed value fills in while a model writes it.
class ExampleApp extends StatelessWidget {
  const ExampleApp({required this.cubit, super.key});

  final RecipeCubit cubit;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => cubit,
    child: MaterialApp(
      title: 'StructuredKit',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const RecipeScreen(),
    ),
  );

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF1B6B4A),
      brightness: brightness,
    ),
  );
}
