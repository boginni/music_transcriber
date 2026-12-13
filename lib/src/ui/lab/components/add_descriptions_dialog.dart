import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/lab_lines.dart';
import 'lab_descriptions_field_widget.dart';

class AddDescriptionsDialog extends StatelessWidget {
  const AddDescriptionsDialog({
    super.key,
    required this.descriptions,
    this.source,
  });

  final TextEditingController descriptions;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AlertDialog(
      title: Text(l10n.add_descriptions),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 12,
          children: [
            Text(l10n.from_x(source ?? l10n.original_clip)),
            LabDescriptionsFieldWidget(controller: descriptions),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: descriptions,
          builder: (context, child) {
            return FilledButton(
              key: const ValueKey('lab-add-confirm'),
              onPressed: labLines(descriptions.text).isEmpty
                  ? null
                  : () =>
                        Navigator.of(context).pop(labLines(descriptions.text)),
              child: Text(l10n.add_descriptions),
            );
          },
        ),
      ],
    );
  }
}
