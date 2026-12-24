import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:structured_kit/testing.dart';
import 'package:structured_kit_example/main.dart';
import 'package:structured_kit_example/recipe_cubit.dart';
import 'package:structured_kit_example/sample.dart';

const _reply =
    '{"title":"Dal","minutes":20,"level":"easy",'
    '"steps":["Boil the lentils"],"note":"Serve hot"}';

Future<Sample> _load(SampleKind kind) async => Sample(
  prompt: 'A recipe',
  replies: [
    switch (kind) {
      SampleKind.clean => const SavedReply(['{"title":"Dal","mi', 'nu']),
      SampleKind.broken => const SavedReply(['```json\n$_reply\n```']),
      SampleKind.retry => const SavedReply(['{"title":"Dal"}']),
    },
    if (kind == SampleKind.retry) const SavedReply([_reply]),
  ],
);

void main() {
  Future<void> open(WidgetTester tester) =>
      tester.pumpWidget(ExampleApp(cubit: RecipeCubit(load: _load)));

  /// Taps [button] and waits for [pieces] of the reply.
  Future<void> play(WidgetTester tester, String button, int pieces) async {
    await tester.tap(find.text(button));
    await tester.pump();
    for (var i = 0; i < pieces; i++) {
      await tester.pump(Speed.normal.delay);
    }
  }

  testWidgets('starts empty, without a live mode', (tester) async {
    await open(tester);
    expect(find.text('Choose a reply to play'), findsOneWidget);
    expect(find.textContaining('on this device'), findsNothing);
  });

  testWidgets('shows a field as soon as it is there', (tester) async {
    await open(tester);
    await play(tester, 'Clean', 1);
    expect(find.text('Dal'), findsOneWidget);
    // Screen readers get one item for each field.
    final title = tester.getSemantics(find.text('Dal'));
    expect((title.label, title.value), ('Title\nDal', 'complete'));
    expect(find.bySemanticsLabel('Filling in'), findsOneWidget);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle(Speed.normal.delay);
    expect(find.text('Dal'), findsNothing);
  });

  testWidgets('names each repair in the raw reply', (tester) async {
    await open(tester);
    await play(tester, 'Broken', 2);
    await tester.pumpAndSettle();
    expect(find.text('Serve hot'), findsOneWidget);
    expect(find.text('Done, with 2 repairs'), findsOneWidget);
    expect(find.textContaining('code fence', findRichText: true), findsOne);
  });

  testWidgets('says why a reply was rejected', (tester) async {
    await open(tester);
    await play(tester, 'Needs a retry', 1);
    expect(find.textContaining('The last reply was rejected'), findsOneWidget);
    expect(find.textContaining(r'$.minutes'), findsOneWidget);
    await tester.pump(Speed.normal.delay);
    await tester.pumpAndSettle();
    expect(find.text('Done after 2 tries'), findsOneWidget);
  });

  for (final (name, features) in [
    ('reduced motion', const FakeAccessibilityFeatures(reduceMotion: true)),
    (
      'disabled animations',
      const FakeAccessibilityFeatures(disableAnimations: true),
    ),
  ]) {
    testWidgets('nothing in the card moves with $name', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await open(tester);
      final scales = tester.widgetList<AnimatedScale>(
        find.byType(AnimatedScale),
      );
      final fades = tester.widgetList<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      );
      expect(scales, hasLength(5));
      expect(
        {
          for (final scale in scales) scale.duration,
          for (final fade in fades) fade.duration,
        },
        {Duration.zero},
      );
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'meets the contrast and size guidelines in ${brightness.name}',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        await open(tester);
        await play(tester, 'Broken', 2);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      },
    );
  }

  testWidgets('fits a small phone with very large text', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    await tester.ensureVisible(find.text('Broken'));
    await play(tester, 'Broken', 2);
    await tester.pumpAndSettle();
    // An overflow fails the test by itself.
    expect(find.text('Serve hot'), findsOneWidget);
  });
}
