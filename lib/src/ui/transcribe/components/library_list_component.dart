import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../controllers/library_store.dart';
import 'recording_clip_component.dart';

/// The projects, newest first: tap to open, bin to delete.
class LibraryListComponent extends StatelessWidget {
  const LibraryListComponent({
    super.key,
    required this.state,
    required this.onOpen,
    required this.onDelete,
    required this.onRetry,
  });

  final LibraryState state;
  final ValueChanged<String> onOpen;
  final ValueChanged<ProjectSummaryEntity> onDelete;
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
            Text(context.l10n.could_not_load_projects, textAlign: .center),
            TextButton(onPressed: onRetry, child: Text(context.l10n.retry)),
          ],
        ),
      ),
      LibraryEmptyState() => Padding(
        padding: const .all(16),
        child: Text(context.l10n.no_projects, textAlign: .center),
      ),
      LibrarySuccessState(:final projects) => ListView.builder(
        shrinkWrap: true,
        itemCount: projects.length,
        itemBuilder: (context, i) => ProjectTileComponent(
          project: projects[i],
          onTap: () => onOpen(projects[i].id),
          onDelete: () => onDelete(projects[i]),
        ),
      ),
    };
  }
}

class ProjectTileComponent extends StatelessWidget {
  const ProjectTileComponent({
    super.key,
    required this.project,
    required this.onTap,
    required this.onDelete,
  });

  final ProjectSummaryEntity project;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return ListTile(
      leading: const Icon(Icons.folder_outlined),
      title: Text(project.title),
      subtitle: Text(
        [
          l10n.project_counts(
            project.clips,
            project.analyses,
            project.transcriptions,
          ),
          [
            DateFormat('d MMM, HH:mm', locale).format(project.created),
            formatClipTime(project.duration),
          ].join(' · '),
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: onTap,
      trailing: IconButton(
        tooltip: l10n.delete,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    );
  }
}

/// Asks before deleting the project [title] with everything in it; true to
/// go ahead.
Future<bool> confirmDeleteProject(BuildContext context, String title) =>
    confirmDelete(
      context,
      title: context.l10n.delete_project_title,
      content: context.l10n.delete_project_content(title),
    );

/// Asks before deleting something; true to go ahead.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String content,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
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

/// Asks for a name, starting from [initial]; null when cancelled. Empty is
/// allowed unless [required].
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String initial,
  String? label,
  String? hint,
  bool required = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _NameDialog(
      title: title,
      initial: initial,
      label: label ?? context.l10n.name_label,
      hint: hint,
      required: required,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.initial,
    required this.label,
    required this.hint,
    required this.required,
  });

  final String title;
  final String initial;
  final String label;
  final String? hint;
  final bool required;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  bool get _valid => !widget.required || _text.text.trim().isNotEmpty;

  void _save() {
    if (_valid) {
      Navigator.pop(context, _text.text.trim());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: TextField(
          key: const ValueKey('name-field'),
          controller: _text,
          autofocus: true,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _valid ? _save : null,
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}
