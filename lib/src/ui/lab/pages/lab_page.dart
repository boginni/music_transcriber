import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../transcribe/components/model_pickers_component.dart';
import '../../transcribe/components/recording_clip_component.dart';
import '../../transcribe/components/transport_component.dart';
import '../../transcribe/controllers/player_store.dart';
import '../components/lab_cut_card_component.dart';
import '../components/new_experiment_dialog.dart';
import '../controllers/lab_controller.dart';
import '../controllers/lab_store.dart';

/// The SAM description lab: experiments on the left; the open one's clip
/// and cuts, heard one at a time (A/B), rated and noted.
class LabPage extends StatefulWidget {
  const LabPage({super.key, required this.controller});

  final LabController controller;

  @override
  State<LabPage> createState() => _LabPageState();
}

class _LabPageState extends State<LabPage> {
  LabController get controller => widget.controller;

  LabStore get store => controller.store;

  PlayerStore get player => controller.playerController.store;

  final _keys = FocusNode(debugLabel: 'lab-keys');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.init());
  }

  @override
  void dispose() {
    _keys.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> _new() async {
    final params = await showDialog<CreateLabExperimentParamsEntity>(
      context: context,
      builder: (context) => NewExperimentDialog(projects: store.projects),
    );
    if (params != null) {
      await controller.create(params);
    }
  }

  /// More cuts from the clip ([source] null) or from a cut.
  Future<void> _derive(LabDerive how, {LabCutEntity? source}) async {
    if (how == LabDerive.removeDrums) {
      return controller.removeDrums(parent: source?.id);
    }
    final lines = await showDialog<List<String>>(
      context: context,
      builder: (context) => AddDescriptionsDialog(
        source: source == null ? null : labCutName(context, source),
      ),
    );
    if (lines != null) {
      await controller.addCuts(lines, parent: source?.id);
    }
  }

  Future<void> _rename(LabExperimentEntity open) async {
    final text = TextEditingController(text: open.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.rename),
        content: TextField(
          controller: text,
          autofocus: true,
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(text.text),
            child: Text(context.l10n.rename),
          ),
        ],
      ),
    );
    text.dispose();
    if (name != null) {
      await controller.rename(name);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.lab_delete_title),
        content: Text(context.l10n.lab_delete_content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('lab-delete-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await controller.deleteOpen();
    }
  }

  /// 1–5: rate the cut being heard.
  void _rateHeard(int stars) {
    final cut = store.open?.cuts.where((c) => c.id == store.heard).firstOrNull;
    if (cut != null) {
      controller.rate(cut, stars);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final player = controller.playerController;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): player.togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            controller.hearNext,
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            controller.hearNext(back: true),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            player.skip(const Duration(seconds: -5)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            player.skip(const Duration(seconds: 5)),
        for (var i = 1; i <= 5; i++)
          SingleActivator(LogicalKeyboardKey(0x30 + i)): () => _rateHeard(i),
      },
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.lab_title),
            actions: [
              Padding(
                padding: const .only(right: 12),
                child: FilledButton.icon(
                  key: const ValueKey('lab-new'),
                  onPressed: _new,
                  icon: const Icon(Icons.add),
                  label: Text(l10n.lab_new),
                ),
              ),
            ],
          ),
          body: ListenableBuilder(
            listenable: store,
            builder: (context, child) => Row(
              crossAxisAlignment: .stretch,
              children: [
                SizedBox(width: 300, child: _list(context)),
                const VerticalDivider(width: 1),
                Expanded(child: _detail(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final l10n = context.l10n;
    final experiments = store.experiments;
    if (experiments == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (experiments.isEmpty) {
      return Padding(
        padding: const .all(16),
        child: Text(l10n.lab_empty),
      );
    }
    return ListView(
      children: [
        for (final e in experiments)
          ListTile(
            key: ValueKey('experiment-${e.id}'),
            selected: store.open?.id == e.id,
            title: Text(e.name),
            subtitle: Text(
              '${e.projectTitle} · ${formatClipTime(e.start)}–'
              '${formatClipTime(e.end)} · ${isolatorLabel(context, e.isolator)}'
              '\n${l10n.lab_summary(e.done, e.cuts, e.rated)}',
            ),
            isThreeLine: true,
            onTap: store.running ? null : () => controller.open(e.id),
          ),
      ],
    );
  }

  Widget _detail(BuildContext context) {
    final l10n = context.l10n;
    final open = store.open;
    if (open == null) {
      return Center(
        child: Text(
          l10n.lab_pick,
          style: TextStyle(color: context.colorScheme.onSurfaceVariant),
        ),
      );
    }
    final pending = open.pending.length;
    final failure = store.failure;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Padding(
          padding: const .fromLTRB(24, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(open.name, style: context.textTheme.titleLarge),
                    Text(
                      '${open.projectTitle} · ${formatClipTime(open.start)}–'
                      '${formatClipTime(open.end)} · '
                      '${isolatorLabel(context, open.isolator)}',
                      style: TextStyle(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.rename,
                onPressed: store.running ? null : () => _rename(open),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('lab-delete'),
                tooltip: l10n.lab_delete_title,
                onPressed: store.running ? null : _delete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        Padding(
          padding: const .symmetric(horizontal: 24),
          child: store.running
              ? _progress(context)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('lab-run'),
                      onPressed: pending == 0 ? null : controller.run,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(l10n.lab_run(pending)),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('lab-add'),
                      onPressed: () => _derive(LabDerive.sam),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.lab_add),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('lab-remove-drums'),
                      onPressed: () => _derive(LabDerive.removeDrums),
                      icon: const Icon(Icons.filter_alt_outlined),
                      label: Text(l10n.lab_derive_drums),
                    ),
                  ],
                ),
        ),
        if (failure != null)
          Padding(
            padding: const .fromLTRB(24, 8, 24, 0),
            child: Text(
              failure.toString(),
              style: TextStyle(color: context.colorScheme.error),
            ),
          ),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: player,
          builder: (context, child) => _transport(context),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const .all(16),
            children: [
              _original(context),
              for (final (cut, depth) in open.tree)
                Padding(
                  padding: const .only(top: 8),
                  child: LabCutCardComponent(
                    key: ValueKey('cut-${cut.id}'),
                    cut: cut,
                    depth: depth,
                    source: open.cut(cut.parent),
                    onDerive: (how) => _derive(how, source: cut),
                    heard: store.heard == cut.id,
                    enabled: !store.running,
                    onHear: () => controller.hear(cut.id),
                    onRate: (stars) => controller.rate(cut, stars),
                    onNote: (notes) => controller.note(cut, notes),
                    onDelete: () => controller.deleteCut(cut),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _original(BuildContext context) {
    final heard = store.heard == LabStore.clipId;
    final scheme = context.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: heard ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: heard ? scheme.primary : scheme.outlineVariant,
          width: heard ? 2 : 1,
        ),
      ),
      padding: const .all(8),
      child: Row(
        spacing: 8,
        children: [
          IconButton.filledTonal(
            key: const ValueKey('hear-clip'),
            isSelected: heard,
            tooltip: context.l10n.lab_hear,
            onPressed: () => controller.hear(LabStore.clipId),
            icon: const Icon(Icons.headphones_outlined),
            selectedIcon: const Icon(Icons.headphones),
          ),
          Expanded(
            child: Text(
              context.l10n.lab_original,
              style: context.textTheme.titleMedium,
            ),
          ),
          LabDeriveMenu(
            key: const ValueKey('derive-clip'),
            enabled: !store.running,
            onDerive: _derive,
          ),
        ],
      ),
    );
  }

  Widget _transport(BuildContext context) {
    final player = controller.playerController;
    final store = player.store;
    final length = store.length;
    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            children: [
              TransportComponent(
                store: store,
                onTogglePlay: player.togglePlay,
                onStop: player.stop,
                onSkip: player.skip,
              ),
              const SizedBox(width: 12),
              Text(
                '${formatClipTime(store.position)} / '
                '${formatClipTime(length)}',
              ),
              Expanded(
                child: Slider(
                  value: store.position.inMilliseconds
                      .clamp(0, length.inMilliseconds)
                      .toDouble(),
                  max: length.inMilliseconds.toDouble().clamp(
                    1,
                    double.infinity,
                  ),
                  onChanged: length == Duration.zero
                      ? null
                      : (v) => player.seek(Duration(milliseconds: v.round())),
                ),
              ),
              if (store.tracks.any((t) => t.loading))
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          Text(
            context.l10n.lab_keys,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress(BuildContext context) {
    final l10n = context.l10n;
    final status = controller.statusController.store;
    return ListenableBuilder(
      listenable: status,
      builder: (context, child) {
        final task = status.status?.task;
        final steps = task?.steps ?? 0;
        final done = task == null || steps == 0
            ? null
            : ((task.step + task.fraction) / steps).clamp(0.0, 1.0);
        return Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 4,
                children: [
                  Text(
                    task?.partName == null
                        ? l10n.lab_running
                        : l10n.lab_running_part(
                            task!.partName!,
                            task.step + 1,
                            steps,
                          ),
                  ),
                  LinearProgressIndicator(value: done),
                ],
              ),
            ),
            OutlinedButton(
              key: const ValueKey('lab-cancel'),
              onPressed: store.cancelling ? null : controller.cancel,
              child: Text(store.cancelling ? l10n.cancelling : l10n.cancel),
            ),
          ],
        );
      },
    );
  }
}
