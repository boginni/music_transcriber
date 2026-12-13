import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/label_mode_extensions.dart';

class DefaultLabelsWidget extends StatelessWidget {
  const DefaultLabelsWidget({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final LabelModeEnum value;
  final ValueChanged<LabelModeEnum>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onChanged = this.onChanged;

    return Tooltip(
      message: l10n.what_muscriptor_is_told,
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            l10n.labels_for_every_instrument,
            style: context.textTheme.titleSmall,
          ),
          DropdownButton<LabelModeEnum>(
            key: const ValueKey('labels-default'),
            value: value,
            onChanged: onChanged == null ? null : (mode) => onChanged(mode!),
            items: [
              for (final mode in LabelModeEnum.values)
                DropdownMenuItem(
                  value: mode,
                  child: Text(mode.label(context)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
