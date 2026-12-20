import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'step_names.dart';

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

  String? _branchText(BuildContext context, VersionEntity version) {
    final parent = version.parent;

    if (parent == null) {
      return null;
    }

    if (parent == version.id - 1) {
      return null;
    }

    return context.l10n.from_v_x(parent);
  }

  String _changesText(BuildContext context, VersionEntity version) {
    if (version.parent == null) {
      return context.l10n.x_notes(
        version.notes.values.fold(0, (a, b) => a + b),
      );
    }

    if (version.changed.isEmpty) {
      return context.l10n.no_notes_changed;
    }

    String signed(int count) => count > 0 ? '+$count' : '−${-count}';
    final parts = [
      for (final partChange in version.changed.entries)
        '${partChange.key} ${signed(partChange.value)}',
    ];

    return '${context.l10n.x_notes_changed(signed(version.totalChange))} '
        '(${parts.join(', ')})';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final names = {for (final step in steps) step.id: step.name};

    return AlertDialog(
      title: Text(l10n.versions_of_x(title)),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(
              l10n.each_clean_up_step_saves_a_new_version,
              style: context.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final version in history.versions.reversed)
                    ListTile(
                      key: ValueKey('version-${version.id}'),
                      selected: version.id == history.current,
                      leading: Icon(
                        version.id == history.current
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      title: Text(
                        l10n.v_x_y(
                          version.id,
                          stepName(context, version.step, names[version.step]),
                        ),
                      ),
                      subtitle: Text(
                        [
                          _changesText(context, version),
                          DateFormat(
                            'd MMM, HH:mm',
                            locale,
                          ).format(version.created),
                          ?_branchText(context, version),
                          if (version.id == history.current) l10n.current,
                        ].join(' · '),
                      ),
                      trailing: version.id == history.current
                          ? null
                          : TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                onRestore(version.id);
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
