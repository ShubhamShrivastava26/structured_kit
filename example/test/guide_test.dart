import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:structured_kit/structured_kit.dart';
import 'package:structured_kit/testing.dart';

import 'guide_snippets.dart';

const _start = '{"title":"Dal","minutes":20,"level":';
const _end = '"easy","steps":["Boil"]}';

StructuredKit _kit(List<SavedReply> replies) =>
    StructuredKit(ReplayModel(replies), maxRetries: 0);

void main() {
  Future<void> show(WidgetTester tester, List<SavedReply> replies) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RecipeView(kit: _kit(replies), prompt: 'A quick dal'),
      ),
    );
    expect(find.text('Asking...'), findsOneWidget);
    await tester.pumpAndSettle();
  }

  testWidgets('the StreamBuilder shows the recipe', (tester) async {
    await show(tester, [
      const SavedReply([_start, _end]),
    ]);
    expect(find.text('Dal, 20 min'), findsOneWidget);
  });

  testWidgets('the StreamBuilder shows a failure', (tester) async {
    await show(tester, [
      const SavedReply(['no']),
    ]);
    expect(find.text('No usable recipe.'), findsOneWidget);
  });

  testWidgets('the StreamBuilder shows a model error', (tester) async {
    await show(tester, []);
    expect(find.text('Could not reach the model.'), findsOneWidget);
  });

  blocTest<RecipeCubit, RecipeState>(
    'the Cubit shows the fields, then the recipe',
    build: () => RecipeCubit(
      _kit([
        const SavedReply([_start, _end]),
      ]),
    ),
    act: (cubit) => cubit.ask('A quick dal'),
    expect: () => [
      isA<RecipeArriving>(),
      isA<RecipeArriving>()
          .having((s) => s.title, 'title', 'Dal')
          .having((s) => s.minutes, 'minutes', 20),
      isA<RecipeArriving>().having((s) => s.steps, 'steps', ['Boil']),
      isA<RecipeReady>(),
    ],
  );

  blocTest<RecipeCubit, RecipeState>(
    'the Cubit shows a model error',
    build: () => RecipeCubit(_kit([])),
    act: (cubit) => cubit.ask('A quick dal'),
    expect: () => [isA<RecipeArriving>(), isA<RecipeFailed>()],
  );
}
