import 'package:material_ui/material_ui.dart';
import 'package:structured_kit/structured_kit.dart'
    show FieldStatus, PartialFields;

import 'motion.dart';
import 'recipe.dart';
import 'recipe_state.dart';

/// The recipe, which fills in as the reply arrives.
class RecipeCard extends StatelessWidget {
  const RecipeCard(this.state, {super.key});

  final RecipeState state;

  @override
  Widget build(BuildContext context) {
    final view = _RecipeView.of(state);
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      // Screen readers get one item for each field, not one for the whole card.
      semanticContainer: false,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            _StatusLine(state),
            _Entry(
              label: 'Title',
              status: view.title.$2,
              child: _TextOrPlaceholder(
                view.title.$1,
                style: text.headlineSmall,
              ),
            ),
            _Entry(
              label: 'Minutes',
              status: view.minutes.$2,
              child: _TextOrPlaceholder(switch (view.minutes.$1) {
                final minutes? => '$minutes min',
                null => null,
              }, width: 72),
            ),
            _Entry(
              label: 'Level',
              status: view.level.$2,
              child: _TextOrPlaceholder(view.level.$1?.name, width: 72),
            ),
            _Entry(
              label: 'Steps',
              status: view.steps.$2,
              child: switch (view.steps.$1) {
                final steps? when steps.isNotEmpty => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [for (final step in steps) Text(step)],
                ),
                _ => const _Placeholder(lines: 3),
              },
            ),
            _Entry(
              label: 'Note',
              status: view.note.$2,
              child: state is Done && view.note.$1 == null
                  ? const Text('None')
                  : _TextOrPlaceholder(view.note.$1),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Value<T> = (T? value, FieldStatus status);

/// The five fields, whether they are partial or final.
final class _RecipeView {
  const _RecipeView({
    this.title = const (null, FieldStatus.waiting),
    this.minutes = const (null, FieldStatus.waiting),
    this.level = const (null, FieldStatus.waiting),
    this.steps = const (null, FieldStatus.waiting),
    this.note = const (null, FieldStatus.waiting),
  });

  factory _RecipeView.of(RecipeState state) => switch (state) {
    Filling(:final fields) => _RecipeView._partial(fields),
    Done(:final result) => _RecipeView._final(result.value),
    _ => const _RecipeView(),
  };

  factory _RecipeView._partial(PartialFields fields) => _RecipeView(
    title: (fields.peek(Recipe.titleField), fields.statusOf(Recipe.titleField)),
    minutes: (
      fields.peek(Recipe.minutesField),
      fields.statusOf(Recipe.minutesField),
    ),
    level: (fields.peek(Recipe.levelField), fields.statusOf(Recipe.levelField)),
    steps: (fields.peek(Recipe.stepsField), fields.statusOf(Recipe.stepsField)),
    note: (
      fields.peek<String?>(Recipe.noteField),
      fields.statusOf(Recipe.noteField),
    ),
  );

  factory _RecipeView._final(Recipe recipe) => _RecipeView(
    title: (recipe.title, FieldStatus.complete),
    minutes: (recipe.minutes, FieldStatus.complete),
    level: (recipe.level, FieldStatus.complete),
    steps: (recipe.steps, FieldStatus.complete),
    note: (recipe.note, FieldStatus.complete),
  );

  final _Value<String> title;
  final _Value<int> minutes;
  final _Value<Level> level;
  final _Value<List<String>> steps;
  final _Value<String> note;
}

/// A label, a value, and a tick once the value is complete.
class _Entry extends StatelessWidget {
  const _Entry({
    required this.label,
    required this.status,
    required this.child,
  });

  final String label;
  final FieldStatus status;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final complete = status == FieldStatus.complete;
    final time = motion(context, const Duration(milliseconds: 250));
    return MergeSemantics(
      child: Semantics(
        value: complete ? 'complete' : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 6,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
                AnimatedScale(
                  scale: complete ? 1 : 0,
                  duration: time,
                  curve: Curves.easeOutBack,
                  child: Icon(
                    Icons.check_circle,
                    size: 16,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
            AnimatedOpacity(
              opacity: status == FieldStatus.streaming ? 0.75 : 1,
              duration: time,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _TextOrPlaceholder extends StatelessWidget {
  const _TextOrPlaceholder(this.text, {this.style, this.width});

  final String? text;
  final TextStyle? style;
  final double? width;

  @override
  Widget build(BuildContext context) => switch (text) {
    final text? when text.isNotEmpty => Text(text, style: style),
    _ => _Placeholder(width: width),
  };
}

/// Soft bars where a value will appear.
class _Placeholder extends StatelessWidget {
  const _Placeholder({this.lines = 1, this.width});

  final int lines;
  final double? width;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      for (var line = 0; line < lines; line++)
        Container(
          width: width ?? double.infinity,
          height: MediaQuery.textScalerOf(context).scale(18),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
    ],
  );
}

/// Says what is happening, and what was wrong with a rejected reply.
class _StatusLine extends StatelessWidget {
  const _StatusLine(this.state);

  final RecipeState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (title, details) = switch (state) {
      Idle() => ('Choose a reply to play', const <String>[]),
      Loading(percent: final percent?) when percent < 100 => (
        'Downloading the model: $percent%',
        const <String>[],
      ),
      Loading() => ('Opening the model', const <String>[]),
      Filling(rejected: []) => ('Filling in', const <String>[]),
      Filling(:final rejected) => (
        'Trying again. The last reply was rejected:',
        ['${rejected.first}'],
      ),
      Retrying(:final issues) => (
        'Trying again. The last reply was rejected:',
        ['${issues.first}'],
      ),
      Done(:final result) => (
        switch ((result.repairs.length, result.attempts)) {
          (0, 1) => 'Done. Nothing needed fixing.',
          (0, final tries) => 'Done after $tries tries',
          (1, _) => 'Done, with 1 repair',
          (final repairs, _) => 'Done, with $repairs repairs',
        },
        const <String>[],
      ),
      Failed(:final reasons) => ('No valid recipe', reasons),
    };
    final color = state is Failed ? colors.error : colors.onSurface;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: color),
          ),
          for (final detail in details)
            Text(detail, style: TextStyle(color: colors.error)),
        ],
      ),
    );
  }
}
