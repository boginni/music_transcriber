import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import 'lab_descriptions_field_widget.dart';

class AddDescriptionsDialog extends StatefulWidget {
  const AddDescriptionsDialog({super.key, this.source});

  final String? source;

  @override
  State<AddDescriptionsDialog> createState() => _AddDescriptionsDialogState();
}

class _AddDescriptionsDialogState extends State<AddDescriptionsDialog> {
  final _descriptions = TextEditingController();

  @override
  void dispose() {
    _descriptions.dispose();
    super.dispose();
  }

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
            Text(l10n.from_x(widget.source ?? l10n.original_clip)),
            LabDescriptionsFieldWidget(controller: _descriptions),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: _descriptions,
          builder: (context, child) => FilledButton(
            key: const ValueKey('lab-add-confirm'),
            onPressed: labLines(_descriptions.text).isEmpty
                ? null
                : () => Navigator.of(context).pop(labLines(_descriptions.text)),
            child: Text(l10n.add_descriptions),
          ),
        ),
      ],
    );
  }
}
