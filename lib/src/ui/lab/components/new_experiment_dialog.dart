import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/new_experiment_store.dart';
import 'new_experiment_form_component.dart';

class NewExperimentDialog extends StatelessWidget {
  const NewExperimentDialog({super.key, required this.store});

  final NewExperimentStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AlertDialog(
      title: Text(l10n.new_experiment),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, child) {
              return NewExperimentFormComponent(store: store);
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            store,
            store.start,
            store.length,
            store.descriptions,
          ]),
          builder: (context, child) {
            return FilledButton(
              key: const ValueKey('lab-create'),
              onPressed: store.params == null
                  ? null
                  : () => Navigator.of(context).pop(store.params),
              child: Text(l10n.create),
            );
          },
        ),
      ],
    );
  }
}
