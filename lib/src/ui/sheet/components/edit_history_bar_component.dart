import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import 'history_dialog.dart';
import 'step_names.dart';
import 'step_setting_dialog.dart';

class EditHistoryBarComponent extends StatelessWidget {
  const EditHistoryBarComponent({
    super.key,
    required this.title,
    required this.history,
    required this.steps,
    required this.enabled,
    required this.settingValue,
    required this.onStep,
    required this.onRestore,
    required this.onUndo,
  });

  final String title;
  final HistoryEntity history;
  final List<StepEntity> steps;
  final bool enabled;
  final ValueNotifier<double> settingValue;

  final void Function(String id, double? value) onStep;
  final ValueChanged<int> onRestore;
  final VoidCallback onUndo;

  Future<void> _runStep(BuildContext context, StepEntity step) async {
    final setting = step.setting;

    if (setting == null) {
      return onStep(step.id, null);
    }

    settingValue.value = setting.defaultValue;
    final chosenValue = await showDialog<double>(
      context: context,
      builder: (context) {
        return StepSettingDialog(
          step: step,
          setting: setting,
          value: settingValue,
        );
      },
    );

    if (chosenValue != null) {
      onStep(step.id, chosenValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final parent = history.parentOfCurrent;

    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: .center,
        children: [
          Text(l10n.clean_up),

          for (final step in steps)
            FilledButton.tonal(
              key: ValueKey('step-${step.id}'),
              onPressed: enabled ? () => _runStep(context, step) : null,
              child: Tooltip(
                message: stepDescription(context, step),
                child: Text(stepName(context, step.id, step.name)),
              ),
            ),

          const SizedBox(width: 8),
          IconButton(
            tooltip: parent == null
                ? null
                : l10n.undo_back_to_version_x(parent),
            onPressed: enabled && parent != null ? onUndo : null,
            icon: const Icon(Icons.undo),
          ),
          OutlinedButton.icon(
            onPressed: enabled
                ? () => showDialog<void>(
                    context: context,
                    builder: (context) {
                      return HistoryDialog(
                        title: title,
                        history: history,
                        steps: steps,
                        onRestore: onRestore,
                      );
                    },
                  )
                : null,
            icon: const Icon(Icons.history),
            label: Text(l10n.history_v_x(history.current)),
          ),
        ],
      ),
    );
  }
}
