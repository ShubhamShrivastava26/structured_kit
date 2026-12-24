import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'recipe_cubit.dart';
import 'sample.dart';

/// Chooses which reply to play, and how fast.
class Controls extends StatefulWidget {
  const Controls({required this.isBusy, super.key});

  final bool isBusy;

  @override
  State<Controls> createState() => _ControlsState();
}

class _ControlsState extends State<Controls> {
  Speed _speed = Speed.normal;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RecipeCubit>();
    final live = cubit.live;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text(
          'Play a saved reply from a small model',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kind in SampleKind.values)
              FilledButton.tonal(
                onPressed: () => cubit.play(kind, speed: _speed),
                child: Text(switch (kind) {
                  SampleKind.clean => 'Clean',
                  SampleKind.broken => 'Broken',
                  SampleKind.retry => 'Needs a retry',
                }),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Speed'),
            for (final speed in Speed.values)
              ChoiceChip(
                label: Text(switch (speed) {
                  Speed.slow => 'Slow',
                  Speed.normal => 'Normal',
                  Speed.fast => 'Fast',
                }),
                selected: speed == _speed,
                onSelected: (_) => setState(() => _speed = speed),
              ),
          ],
        ),
        if (live != null) ...[
          FilledButton.icon(
            onPressed: widget.isBusy ? null : () => cubit.askLive(live),
            icon: const Icon(Icons.smartphone),
            label: Text('Ask ${live.name} on this device'),
          ),
          Text(
            'The first time, this downloads ${live.downloadSize}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
