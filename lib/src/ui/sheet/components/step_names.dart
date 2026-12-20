import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/history_entity.dart';

String stepName(BuildContext context, String id, [String? fallback]) =>
    switch (id) {
      VersionEntity.transcription => context.l10n.transcription,
      'merge_restrikes' => context.l10n.merge_re_struck_notes,
      'remove_doubled' => context.l10n.remove_doubled_notes,
      'remove_quiet' => context.l10n.remove_quiet_notes,
      'remove_strays' => context.l10n.remove_stray_octaves,
      'transcribe_drums' => context.l10n.write_the_drums,
      _ => fallback ?? id,
    };

String stepDescription(
  BuildContext context,
  StepEntity step,
) => switch (step.id) {
  'merge_restrikes' => context.l10n.a_note_that_ends_and_starts_again_at_once,
  'remove_doubled' => context.l10n.a_note_two_parts_play_at_the_same_moment,
  'remove_quiet' => context.l10n.removes_notes_much_quieter_than_the_loud_notes,
  'remove_strays' => context.l10n.removes_notes_far_above_or_below,
  _ => step.description,
};

String stepSettingValue(
  BuildContext context,
  StepEntity step,
  double settingValue,
) {
  final text = settingValue == settingValue.roundToDouble()
      ? settingValue.round().toString()
      : settingValue.toStringAsFixed(1);

  return switch (step.id) {
    'remove_quiet' => context.l10n.notes_x_db_or_more_quieter(text),
    'remove_strays' => context.l10n.notes_more_than_x_octaves_away(text),
    _ => '$text ${step.setting?.unit ?? ''}',
  };
}
