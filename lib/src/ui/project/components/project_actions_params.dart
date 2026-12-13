import 'package:flutter/widgets.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';

class ProjectActionsParams {
  const ProjectActionsParams({
    required this.onRename,
    required this.onDelete,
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

  final ValueChanged<String> onRename;
  final VoidCallback onDelete;
  final ValueChanged<ProjectClipEntity> onSelectClip;
  final void Function(ProjectClipEntity clip, String name) onRenameClip;
  final ValueChanged<ProjectClipEntity> onDeleteClip;
  final ValueChanged<AnalysisSummaryEntity> onOpenAnalysis;
  final void Function(AnalysisSummaryEntity analysis, String name)
  onRenameAnalysis;
  final ValueChanged<AnalysisSummaryEntity> onDeleteAnalysis;
  final ValueChanged<TranscriptionJobEntity> onOpenTranscription;
  final void Function(TranscriptionJobEntity job, String name)
  onRenameTranscription;
  final ValueChanged<TranscriptionJobEntity> onDeleteTranscription;
}
