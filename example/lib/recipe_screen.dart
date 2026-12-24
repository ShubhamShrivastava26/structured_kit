import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'raw_reply.dart';
import 'recipe_card.dart';
import 'recipe_cubit.dart';
import 'recipe_state.dart';

class RecipeScreen extends StatelessWidget {
  const RecipeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('StructuredKit'),
      actions: [
        // Up here, so that the card does not move when it comes and goes.
        if (context.select((RecipeCubit cubit) => cubit.state.isBusy))
          TextButton(
            onPressed: context.read<RecipeCubit>().stop,
            child: const Text('Stop'),
          ),
      ],
    ),
    body: SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: BlocBuilder<RecipeCubit, RecipeState>(
              builder: (context, state) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Controls(isBusy: state.isBusy),
                  RecipeCard(state),
                  RawReply(state),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
