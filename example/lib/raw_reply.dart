import 'package:material_ui/material_ui.dart';
import 'package:structured_kit/structured_kit.dart' show Repair;

import 'recipe_state.dart';

/// The raw text of the reply, with each repair marked and named.
class RawReply extends StatelessWidget {
  const RawReply(this.state, {super.key});

  final RecipeState state;

  @override
  Widget build(BuildContext context) {
    final (text, repairs) = switch (state) {
      Filling(:final text, :final repairs) => (text, repairs),
      Done(:final result) => (result.text, result.repairs),
      Failed(:final text, :final repairs) => (text, repairs),
      _ => ('', const <Repair>[]),
    };
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        title: const Text('Raw reply'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text.isEmpty)
            const Text('The text from the model appears here.')
          else
            Text.rich(
              TextSpan(children: _spans(context, text, repairs)),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: ['Menlo'],
              ),
            ),
        ],
      ),
    );
  }

  static List<InlineSpan> _spans(
    BuildContext context,
    String text,
    List<Repair> repairs,
  ) {
    final colors = Theme.of(context).colorScheme;
    final marked = TextStyle(
      color: colors.onTertiaryContainer,
      backgroundColor: colors.tertiaryContainer,
    );
    final spans = <InlineSpan>[];
    var from = 0;
    final inOrder = [...repairs]..sort((a, b) => a.start.compareTo(b.start));
    for (final repair in inOrder) {
      // Two repairs can share some text, which must not appear twice.
      final start = repair.start.clamp(from, text.length);
      final end = repair.end.clamp(start, text.length);
      spans
        ..add(TextSpan(text: text.substring(from, start)))
        ..add(TextSpan(text: text.substring(start, end), style: marked))
        ..add(
          TextSpan(
            text: ' ${repair.rule.label} ',
            style: TextStyle(
              color: colors.tertiary,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      from = end;
    }
    return spans..add(TextSpan(text: text.substring(from)));
  }
}
