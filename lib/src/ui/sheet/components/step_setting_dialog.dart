import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'step_names.dart';

class StepSettingDialog extends StatelessWidget {
  const StepSettingDialog({
    super.key,
    required this.step,
    required this.setting,
    required this.value,
  });

  final StepEntity step;
  final StepSettingEntity setting;
  final ValueNotifier<double> value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shownSetting = setting;

    return ValueListenableBuilder(
      valueListenable: value,
      builder: (context, currentValue, child) {
        return AlertDialog(
          title: Text(stepName(context, step.id, step.name)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                Text(stepDescription(context, step)),
                const SizedBox(height: 16),
                Text(
                  stepSettingValue(context, step, currentValue),
                  key: const ValueKey('step-setting-value'),
                  style: context.textTheme.titleMedium,
                ),
                Slider(
                  key: const ValueKey('step-setting'),
                  value: currentValue,
                  min: shownSetting.min,
                  max: shownSetting.max,
                  divisions: shownSetting.divisions,
                  onChanged: (v) => value.value = v,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: const ValueKey('step-run'),
              onPressed: () => Navigator.of(context).pop(currentValue),
              child: Text(l10n.run),
            ),
          ],
        );
      },
    );
  }
}
