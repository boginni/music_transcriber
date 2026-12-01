import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../controllers/library_store.dart';
import 'recording_clip_component.dart';
import 'separation_mode_l10n.dart';
import 'transcription_engine_l10n.dart';

/// Saved transcriptions, newest first: tap to reopen, bin to delete.
class LibraryListComponent extends StatelessWidget {
  const LibraryListComponent({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onDelete,
    required this.onRetry,
    this.currentId,
  });

  final LibraryState state;
  final String? currentId;
  final ValueChanged<String> onOpen;
  final ValueChanged<TranscriptionJobEntity> onDelete;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      LibraryInitialState() || LibraryLoadingState() => const Center(
        child: CircularProgressIndicator(),
      ),
      LibraryFailureState() => Padding(
        padding: const .all(16),
        child: Column(
          mainAxisSize: .min,
          children: [
            Text(
              context.l10n.could_not_load_saved_scores,
              textAlign: .center,
            ),
            TextButton(onPressed: onRetry, child: Text(context.l10n.retry)),
          ],
        ),
      ),
      LibraryEmptyState() => Padding(
        padding: const .all(16),
        child: Text(context.l10n.no_saved_scores, textAlign: .center),
      ),
      LibrarySuccessState(:final jobs) => ListView.builder(
        shrinkWrap: true,
        itemCount: jobs.length,
        itemBuilder: (context, i) => TranscriptionJobTileComponent(
          job: jobs[i],
          selected: jobs[i].id == currentId,
          onTap: () => onOpen(jobs[i].id),
          onDelete: () => onDelete(jobs[i]),
        ),
      ),
    };
  }
}

class TranscriptionJobTileComponent extends StatelessWidget {
  const TranscriptionJobTileComponent({
    super.key,
    required this.job,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final TranscriptionJobEntity job;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  String _subtitle(BuildContext context) {
    final l10n = context.l10n;
    final duration = job.duration;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return [
      [
        job.engine.shortLabel(context),
        job.separation.shortLabel(context),
        if (job.fast) l10n.mode_fast,
      ].join(', '),
      [
        job.parts.join(', '),
        if (job.hints.isNotEmpty)
          '(${l10n.told_instruments(job.hints.join(', '))})',
      ].join('  '),
      [
        DateFormat('d MMM, HH:mm', locale).format(job.created),
        if (duration != null)
          '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
        if (job.clip case final clip?)
          l10n.clip_of(formatClipTime(clip.start), formatClipTime(clip.end)),
      ].join(' · '),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      leading: const Icon(Icons.library_music_outlined),
      title: Text(job.title),
      subtitle: Text(_subtitle(context)),
      isThreeLine: true,
      onTap: onTap,
      trailing: IconButton(
        tooltip: context.l10n.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }
}

/// Asks before deleting [job]; true to go ahead.
Future<bool> confirmDeleteJob(
  BuildContext context,
  TranscriptionJobEntity job,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.delete_score_title),
      content: Text(context.l10n.delete_score_content(job.title)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.l10n.delete),
        ),
      ],
    ),
  );
  return ok ?? false;
}
