import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/label_mode_extensions.dart';

class LabelsDropdownWidget extends StatelessWidget {
  const LabelsDropdownWidget({
    super.key,
    required this.value,
    required this.byDefault,
    required this.onChanged,
  });

  final LabelModeEnum? value;
  final LabelModeEnum byDefault;
  final ValueChanged<LabelModeEnum?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final isChanged = value != null;
    final otherModes = LabelModeEnum.values.where((mode) => mode != byDefault);
    final style = isChanged
        ? TextStyle(
            color: context.colorScheme.primary,
            fontWeight: FontWeight.w600,
          )
        : null;

    return DropdownButton<LabelModeEnum?>(
      value: value,
      isDense: true,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      icon: Icon(isChanged ? Icons.label_important : Icons.arrow_drop_down),
      onChanged: onChanged,
      items: [
        DropdownMenuItem(
          child: Text(
            context.l10n.default_x(byDefault.label(context)),
            overflow: TextOverflow.ellipsis,
          ),
        ),

        for (final mode in otherModes)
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
