import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../app/extensions/context_extensions.dart';

/// The post-processing steps to run on the sheet's notes (each saves a new
/// version), undo, and the history of versions.
class EditHistoryBarComponent extends StatelessWidget {
  const EditHistoryBarComponent({
    super.key,
    required this.title,
    required this.history,
    required this.steps,
    required this.enabled,
    required this.onStep,
    required this.onRestore,
    required this.onUndo,
  });

  final String title;
  final HistoryEntity history;
  final List<StepEntity> steps;
  final bool enabled;

  /// A step's id and, for one with a setting, the value chosen.
  final void Function(String id, double? value) onStep;
  final ValueChanged<int> onRestore;
  final VoidCallback onUndo;

  Future<void> _run(BuildContext context, StepEntity step) async {
    final setting = step.setting;
    if (setting == null) {
      return onStep(step.id, null);
    }
    final value = await showDialog<double>(
      context: context,
      builder: (context) => StepSettingDialog(step: step, setting: setting),
    );
    if (value != null) {
      onStep(step.id, value);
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
              onPressed: enabled ? () => _run(context, step) : null,
              child: Tooltip(
                message: stepDescription(context, step),
                child: Text(stepName(context, step.id, step.name)),
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: parent == null ? null : l10n.undo_back_to_version_x(parent),
            onPressed: enabled && parent != null ? onUndo : null,
            icon: const Icon(Icons.undo),
          ),
          OutlinedButton.icon(
            onPressed: enabled
                ? () => showDialog<void>(
                    context: context,
                    builder: (context) => HistoryDialog(
                      title: title,
                      history: history,
                      steps: steps,
                      onRestore: onRestore,
                    ),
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

/// A step's name in the user's language (the server's for unknown ones).
String stepName(BuildContext context, String id, [String? fallback]) =>
    switch (id) {
      VersionEntity.transcription => context.l10n.transcription,
      'merge_restrikes' => context.l10n.merge_re_struck_notes,
      'remove_doubled' => context.l10n.remove_doubled_notes,
      'remove_quiet' => context.l10n.remove_quiet_notes,
      'remove_strays' => context.l10n.remove_stray_octaves,
      _ => fallback ?? id,
    };

String stepDescription(BuildContext context, StepEntity step) =>
    switch (step.id) {
      'merge_restrikes' => context.l10n.a_note_that_ends_and_starts_again_at_once,
      'remove_doubled' => context.l10n.a_note_two_parts_play_at_the_same_moment,
      'remove_quiet' => context.l10n.removes_notes_much_quieter_than_the_loud_notes,
      'remove_strays' => context.l10n.removes_notes_far_above_or_below,
      _ => step.description,
    };

/// [value] in the setting's terms: "24 dB quieter", "2.5 octaves away".
String stepSettingValue(BuildContext context, StepEntity step, double value) {
  final text = value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
  return switch (step.id) {
    'remove_quiet' => context.l10n.notes_x_db_or_more_quieter(text),
    'remove_strays' => context.l10n.notes_more_than_x_octaves_away(text),
    _ => '$text ${step.setting?.unit ?? ''}',
  };
}

/// Chooses a step's setting, then runs it.
class StepSettingDialog extends StatefulWidget {
  const StepSettingDialog({
    super.key,
    required this.step,
    required this.setting,
  });

  final StepEntity step;
  final StepSettingEntity setting;

  @override
  State<StepSettingDialog> createState() => _StepSettingDialogState();
}

class _StepSettingDialogState extends State<StepSettingDialog> {
  late double _value = widget.setting.defaultValue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = widget.setting;
    return AlertDialog(
      title: Text(stepName(context, widget.step.id, widget.step.name)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Text(stepDescription(context, widget.step)),
            const SizedBox(height: 16),
            Text(
              stepSettingValue(context, widget.step, _value),
              key: const ValueKey('step-setting-value'),
              style: context.textTheme.titleMedium,
            ),
            Slider(
              key: const ValueKey('step-setting'),
              value: _value,
              min: s.min,
              max: s.max,
              divisions: s.divisions,
              onChanged: (v) => setState(() => _value = v),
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
          onPressed: () => Navigator.of(context).pop(_value),
          child: Text(l10n.run),
        ),
      ],
    );
  }
}

/// Every version, newest first: what made it, what changed, restore.
class HistoryDialog extends StatelessWidget {
  const HistoryDialog({
    super.key,
    required this.title,
    required this.history,
    required this.steps,
    required this.onRestore,
  });

  final String title;
  final HistoryEntity history;
  final List<StepEntity> steps;
  final ValueChanged<int> onRestore;

  String _changes(BuildContext context, VersionEntity v) {
    if (v.parent == null) {
      return context.l10n.x_notes(
        v.notes.values.fold(0, (a, b) => a + b),
      );
    }
    if (v.changed.isEmpty) {
      return context.l10n.no_notes_changed;
    }
    String signed(int n) => n > 0 ? '+$n' : '−${-n}';
    final parts = [
      for (final e in v.changed.entries) '${e.key} ${signed(e.value)}',
    ];
    return '${context.l10n.x_notes_changed(signed(v.totalChange))} '
        '(${parts.join(', ')})';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final names = {for (final s in steps) s.id: s.name};
    return AlertDialog(
      title: Text(l10n.versions_of_x(title)),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(l10n.each_clean_up_step_saves_a_new_version, style: context.textTheme.bodySmall),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final v in history.versions.reversed)
                    ListTile(
                      key: ValueKey('version-${v.id}'),
                      selected: v.id == history.current,
                      leading: Icon(
                        v.id == history.current
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      title: Text(
                        l10n.v_x_y(
                          v.id,
                          stepName(context, v.step, names[v.step]),
                        ),
                      ),
                      subtitle: Text(
                        [
                          _changes(context, v),
                          DateFormat('d MMM, HH:mm', locale).format(v.created),
                          if (v.parent case final p? when p != v.id - 1)
                            l10n.from_v_x(p),
                          if (v.id == history.current) l10n.current,
                        ].join(' · '),
                      ),
                      trailing: v.id == history.current
                          ? null
                          : TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                onRestore(v.id);
                              },
                              child: Text(l10n.restore),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}
