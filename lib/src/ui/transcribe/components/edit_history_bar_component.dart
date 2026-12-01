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
  final ValueChanged<String> onStep;
  final ValueChanged<int> onRestore;
  final VoidCallback onUndo;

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
          Text(l10n.cleanup_label),
          for (final step in steps)
            FilledButton.tonal(
              onPressed: enabled ? () => onStep(step.id) : null,
              child: Tooltip(
                message: stepDescription(context, step),
                child: Text(stepName(context, step.id, step.name)),
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: parent == null ? null : l10n.undo_version(parent),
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
            label: Text(l10n.history_button(history.current)),
          ),
        ],
      ),
    );
  }
}

/// A step's name in the user's language (the server's for unknown ones).
String stepName(BuildContext context, String id, [String? fallback]) =>
    switch (id) {
      VersionEntity.transcription => context.l10n.step_transcription,
      'merge_restrikes' => context.l10n.step_merge_restrikes,
      'remove_doubled' => context.l10n.step_remove_doubled,
      _ => fallback ?? id,
    };

String stepDescription(BuildContext context, StepEntity step) =>
    switch (step.id) {
      'merge_restrikes' => context.l10n.step_merge_restrikes_tooltip,
      'remove_doubled' => context.l10n.step_remove_doubled_tooltip,
      _ => step.description,
    };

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
      return context.l10n.version_notes(
        v.notes.values.fold(0, (a, b) => a + b),
      );
    }
    if (v.changed.isEmpty) {
      return context.l10n.version_unchanged;
    }
    String signed(int n) => n > 0 ? '+$n' : '−${-n}';
    final parts = [
      for (final e in v.changed.entries) '${e.key} ${signed(e.value)}',
    ];
    return '${context.l10n.version_change(signed(v.totalChange))} '
        '(${parts.join(', ')})';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final names = {for (final s in steps) s.id: s.name};
    return AlertDialog(
      title: Text(l10n.history_title(title)),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(l10n.history_text, style: context.textTheme.bodySmall),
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
                        l10n.version_title(
                          v.id,
                          stepName(context, v.step, names[v.step]),
                        ),
                      ),
                      subtitle: Text(
                        [
                          _changes(context, v),
                          DateFormat('d MMM, HH:mm', locale).format(v.created),
                          if (v.parent case final p? when p != v.id - 1)
                            l10n.version_from(p),
                          if (v.id == history.current) l10n.version_current,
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
