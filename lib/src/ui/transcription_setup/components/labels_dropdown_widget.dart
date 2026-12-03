import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/label_mode_extensions.dart';

class LabelsDropdownWidget extends StatelessWidget {
  const LabelsDropdownWidget({
    super.key,
    required this.value,
    required this.byDefault,
    required this.onChanged,
  });

  final LabelMode? value;
  final LabelMode byDefault;
  final ValueChanged<LabelMode?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = value != null;
    final style = changed
        ? TextStyle(
            color: context.colorScheme.primary,
            fontWeight: FontWeight.w600,
          )
        : null;
    return DropdownButton<LabelMode?>(
      value: value,
      isDense: true,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      icon: Icon(changed ? Icons.label_important : Icons.arrow_drop_down),
      onChanged: onChanged,
      items: [
        DropdownMenuItem(
          child: Text(
            context.l10n.labels_by_default(byDefault.label(context)),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final mode in LabelMode.values)
          if (mode != byDefault)
            DropdownMenuItem(
              value: mode,
              child: Text(
                mode.label(context),
                style: style,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      ],
    );
  }
}
