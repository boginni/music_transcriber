import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'clip_analysis_component.dart';
import 'library_list_component.dart';
import 'recording_clip_component.dart';
import 'separation_mode_l10n.dart';
import 'transcribe_options_bar_component.dart';
import 'transcription_engine_l10n.dart';

/// The analyses already made of [range] in [project] (the server keeps one
/// clip per range, to 50 ms), newest first.
List<AnalysisSummaryEntity> analysesOfRange(
  ProjectEntity project,
  ClipEntity range,
) {
  const near = Duration(milliseconds: 50);
  bool close(Duration a, Duration b) => (a - b).abs() <= near;
  return [
    for (final clip in project.clips)
      if (close(clip.start, range.start) && close(clip.end, range.end))
        ...project.analysesOf(clip.id),
  ];
}

/// Asks whether to open one of the [previous] analyses of a part or to
/// analyze it again with [detector]: `(open: the analysis picked)`,
/// `(open: null)` to analyze again, or null when cancelled.
Future<({AnalysisSummaryEntity? open})?> askPreviousAnalysis(
  BuildContext context, {
  required List<AnalysisSummaryEntity> previous,
  required String detector,
}) {
  final l10n = context.l10n;
  return showDialog<({AnalysisSummaryEntity? open})>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.previous_analyses_title),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(l10n.previous_analyses_content),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final a in previous)
                    AnalysisTileComponent(
                      analysis: a,
                      onTap: () => Navigator.pop(context, (open: a)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('analyze-again'),
          onPressed: () => Navigator.pop(context, (open: null)),
          child: Text(l10n.analyze_again(detector)),
        ),
      ],
    ),
  );
}

/// What the project page asks of its owner.
class ProjectActions {
  const ProjectActions({
    required this.onRenameProject,
    required this.onDeleteProject,
    required this.onSelectClip,
    required this.onRenameClip,
    required this.onDeleteClip,
    required this.onOpenAnalysis,
    required this.onRenameAnalysis,
    required this.onDeleteAnalysis,
    required this.onOpenTranscription,
    required this.onRenameTranscription,
    required this.onDeleteTranscription,
  });

  final ValueChanged<String> onRenameProject;
  final VoidCallback onDeleteProject;

  /// Selects the clip on the waveform.
  final ValueChanged<ClipEntity> onSelectClip;
  final void Function(ProjectClipEntity clip, String name) onRenameClip;
  final ValueChanged<ProjectClipEntity> onDeleteClip;
  final ValueChanged<AnalysisSummaryEntity> onOpenAnalysis;
  final void Function(AnalysisSummaryEntity analysis, String name)
  onRenameAnalysis;
  final ValueChanged<AnalysisSummaryEntity> onDeleteAnalysis;
  final ValueChanged<String> onOpenTranscription;
  final void Function(TranscriptionJobEntity job, String name)
  onRenameTranscription;
  final ValueChanged<TranscriptionJobEntity> onDeleteTranscription;
}

/// A project: its recording's waveform, to select a part and analyze or
/// transcribe it ([waveform]), then its clips, each with the analyses and
/// transcriptions made of it.
class ProjectComponent extends StatelessWidget {
  const ProjectComponent({
    super.key,
    required this.project,
    required this.selected,
    required this.waveform,
    required this.actions,
  });

  final ProjectEntity project;

  /// The part selected on the waveform.
  final ClipEntity selected;

  /// The [RecordingClipComponent].
  final Widget waveform;
  final ProjectActions actions;

  Future<void> _rename(BuildContext context) async {
    final title = await askName(
      context,
      title: context.l10n.rename,
      initial: project.title,
      label: context.l10n.title_label,
      required: true,
    );
    if (title != null) {
      actions.onRenameProject(title);
    }
  }

  Future<void> _delete(BuildContext context) async {
    if (await confirmDeleteProject(context, project.title)) {
      actions.onDeleteProject();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unclipped = project.unclipped;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const .all(24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    project.title,
                    style: context.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.rename,
                  onPressed: () => _rename(context),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: l10n.delete_project,
                  onPressed: () => _delete(context),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            waveform,
            const SizedBox(height: 32),
            Text(l10n.clips_title, style: context.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (project.clips.isEmpty) Text(l10n.clips_empty),
            for (final clip in project.clips)
              ClipCardComponent(
                key: ValueKey('clip-${clip.id}'),
                project: project,
                clip: clip,
                selected: clip == selected,
                actions: actions,
              ),
            if (unclipped.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.unclipped_title, style: context.textTheme.titleMedium),
              for (final job in unclipped)
                TranscriptionTileComponent(job: job, actions: actions),
            ],
          ],
        ),
      ),
    );
  }
}

/// A clip with its analyses and transcriptions.
class ClipCardComponent extends StatelessWidget {
  const ClipCardComponent({
    super.key,
    required this.project,
    required this.clip,
    required this.selected,
    required this.actions,
  });

  final ProjectEntity project;
  final ProjectClipEntity clip;
  final bool selected;
  final ProjectActions actions;

  bool get _whole =>
      clip.start == Duration.zero && clip.end >= project.duration;

  String _range(BuildContext context) => context.l10n.clip_range(
    formatClipTime(clip.start),
    formatClipTime(clip.end),
    formatClipTime(clip.length),
  );

  Future<void> _rename(BuildContext context) async {
    final name = await askName(
      context,
      title: context.l10n.rename,
      initial: clip.name,
    );
    if (name != null) {
      actions.onRenameClip(clip, name);
    }
  }

  Future<void> _delete(BuildContext context, int analyses, int jobs) async {
    final ok = await confirmDelete(
      context,
      title: context.l10n.delete_clip_title,
      content: context.l10n.delete_clip_content(analyses, jobs),
    );
    if (ok) {
      actions.onDeleteClip(clip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final analyses = project.analysesOf(clip.id);
    final jobs = project.transcriptionsOf(clip.id);
    final title = clip.name.isNotEmpty
        ? clip.name
        : _whole
        ? l10n.whole_recording
        : _range(context);
    return Card.outlined(
      margin: const .only(bottom: 12),
      color: selected ? context.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const .symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: .stretch,
          children: [
            ListTile(
              leading: const Icon(Icons.content_cut),
              title: Text(title, style: context.textTheme.titleSmall),
              subtitle: clip.name.isNotEmpty || _whole
                  ? Text(_range(context))
                  : null,
              onTap: () => actions.onSelectClip(clip),
              trailing: Row(
                mainAxisSize: .min,
                children: [
                  IconButton(
                    tooltip: l10n.select_clip,
                    onPressed: () => actions.onSelectClip(clip),
                    icon: const Icon(Icons.highlight_alt),
                  ),
                  IconButton(
                    tooltip: l10n.rename,
                    onPressed: () => _rename(context),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: l10n.delete,
                    onPressed: () =>
                        _delete(context, analyses.length, jobs.length),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
            for (final a in analyses)
              Padding(
                padding: const .only(left: 32),
                child: AnalysisTileComponent(analysis: a, actions: actions),
              ),
            for (final job in jobs)
              Padding(
                padding: const .only(left: 32),
                child: TranscriptionTileComponent(job: job, actions: actions),
              ),
          ],
        ),
      ),
    );
  }
}

/// 3 Dec, 14:05
String _when(BuildContext context, DateTime time) => DateFormat(
  'd MMM, HH:mm',
  Localizations.localeOf(context).toLanguageTag(),
).format(time);

String styleLabel(BuildContext context, MusicStyle? style) {
  final l10n = context.l10n;
  return switch (style) {
    null => l10n.style_unclear,
    MusicStyle.electronic => l10n.style_electronic,
    MusicStyle.rockPop => l10n.style_rock_pop,
    MusicStyle.jazz => l10n.style_jazz,
    MusicStyle.orchestral => l10n.style_orchestral,
    MusicStyle.soloPiano => l10n.style_solo_piano,
  };
}

/// Rename and delete, behind a menu.
class _ItemMenu extends StatelessWidget {
  const _ItemMenu({required this.onRename, required this.onDelete});

  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(value: onRename, child: Text(context.l10n.rename)),
        PopupMenuItem(value: onDelete, child: Text(context.l10n.delete)),
      ],
    );
  }
}

class AnalysisTileComponent extends StatelessWidget {
  const AnalysisTileComponent({
    super.key,
    required this.analysis,
    this.actions,
    this.onTap,
  });

  final AnalysisSummaryEntity analysis;

  /// Open, rename and delete; null: only [onTap], no menu.
  final ProjectActions? actions;

  /// Instead of opening it.
  final VoidCallback? onTap;

  String _described(BuildContext context) => [
    styleLabel(context, analysis.style),
    if (analysis.recommended case final mode?)
      context.l10n.analysis_recommends(mode.shortLabel(context)),
    detectorLabel(context, analysis.detector),
  ].join(' · ');

  Future<void> _rename(BuildContext context) async {
    final name = await askName(
      context,
      title: context.l10n.rename,
      initial: analysis.name,
    );
    if (name != null) {
      actions?.onRenameAnalysis(analysis, name);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDelete(
      context,
      title: context.l10n.delete_analysis_title,
      content: context.l10n.delete_analysis_content,
    );
    if (ok) {
      actions?.onDeleteAnalysis(analysis);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final described = _described(context);
    return ListTile(
      key: ValueKey('analysis-${analysis.id}'),
      dense: true,
      leading: const Icon(Icons.search),
      title: Text(analysis.name.isNotEmpty ? analysis.name : described),
      subtitle: Text(
        [
          if (analysis.name.isNotEmpty) described,
          if (analysis.suggested.isNotEmpty)
            l10n.analysis_suggested(analysis.suggested.join(', ')),
          _when(context, analysis.created),
        ].join(' · '),
      ),
      onTap: onTap ?? () => actions?.onOpenAnalysis(analysis),
      trailing: actions == null
          ? null
          : _ItemMenu(
              onRename: () => _rename(context),
              onDelete: () => _delete(context),
            ),
    );
  }
}

class TranscriptionTileComponent extends StatelessWidget {
  const TranscriptionTileComponent({
    super.key,
    required this.job,
    required this.actions,
  });

  final TranscriptionJobEntity job;
  final ProjectActions actions;

  String _settings(BuildContext context) => [
    job.engine.shortLabel(context),
    job.separation.shortLabel(context),
    if (job.isolator case final size?) isolatorLabel(context, size),
    if (job.fast) context.l10n.mode_fast,
  ].join(', ');

  Future<void> _rename(BuildContext context) async {
    final name = await askName(
      context,
      title: context.l10n.rename,
      initial: job.name,
      hint: context.l10n.name_hint,
    );
    if (name != null) {
      actions.onRenameTranscription(job, name);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDelete(
      context,
      title: context.l10n.delete_transcription_title,
      content: context.l10n.delete_transcription_content,
    );
    if (ok) {
      actions.onDeleteTranscription(job);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = _settings(context);
    return ListTile(
      key: ValueKey('transcription-${job.id}'),
      dense: true,
      leading: const Icon(Icons.library_music_outlined),
      title: Text(job.name.isNotEmpty ? job.name : settings),
      subtitle: Text(
        [
          [
            if (job.name.isNotEmpty) settings,
            job.parts.join(', '),
            if (job.hints.isNotEmpty)
              l10n.told_instruments(job.hints.join(', ')),
          ].join(' · '),
          [
            _when(context, job.created),
            if (job.analysisId != null) l10n.from_analysis,
            for (final MapEntry(:key, :value) in job.labels.entries)
              '$key: ${labelModeName(context, value)}',
          ].join(' · '),
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: () => actions.onOpenTranscription(job.id),
      trailing: _ItemMenu(
        onRename: () => _rename(context),
        onDelete: () => _delete(context),
      ),
    );
  }
}
