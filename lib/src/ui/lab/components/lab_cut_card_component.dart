import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';
import 'lab_derive_menu_widget.dart';

class LabCutCardComponent extends StatelessWidget {
  const LabCutCardComponent({
    super.key,
    required this.cut,
    required this.heard,
    required this.enabled,
    required this.onHear,
    required this.onRate,
    required this.onNote,
    required this.onDelete,
    required this.onDerive,
    this.depth = 0,
    this.source,
  });

  final LabCutEntity cut;

  final int depth;

  final LabCutEntity? source;

  final ValueChanged<LabDerive> onDerive;

  final bool heard;
  final bool enabled;
  final VoidCallback onHear;
  final ValueChanged<int> onRate;
  final ValueChanged<String> onNote;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final done = cut.status == LabCutStatus.done;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: heard ? scheme.primaryContainer.withValues(alpha: 0.35) : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: heard ? scheme.primary : scheme.outlineVariant,
          width: heard ? 2 : 1,
        ),
      ),
      padding: const .fromLTRB(8, 8, 12, 8),
      child: Row(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          IconButton.filledTonal(
            key: ValueKey('hear-${cut.id}'),
            isSelected: heard,
            tooltip: l10n.hear_this_one,
            onPressed: done ? onHear : null,
            icon: const Icon(Icons.headphones_outlined),
            selectedIcon: const Icon(Icons.headphones),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              spacing: 6,
              children: [
                Row(
                  children: [
                    if (cut.op == LabCutOp.removeDrums)
                      const Padding(
                        padding: .only(right: 6),
                        child: Icon(Icons.filter_alt_outlined, size: 18),
                      ),
                    Expanded(
                      child: SelectableText(
                        labCutName(context, cut),
                        style: context.textTheme.titleMedium,
                      ),
                    ),
                    if (done) _Stars(cut: cut, onRate: onRate),
                    if (done)
                      LabDeriveMenuWidget(
                        key: ValueKey('derive-${cut.id}'),
                        enabled: enabled,
                        onDerive: onDerive,
                      ),
                    IconButton(
                      tooltip: l10n.remove_this_description,
                      visualDensity: VisualDensity.compact,
                      onPressed: enabled ? onDelete : null,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                Text(
                  l10n.from_x(
                    source == null
                        ? l10n.original_clip
                        : labCutName(context, source!),
                  ),
                  style: context.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                switch (cut.status) {
                  LabCutStatus.pending => Text(
                    l10n.not_extracted_yet,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  LabCutStatus.failed => Text(
                    l10n.failed_x(cut.error),
                    style: TextStyle(color: scheme.error),
                  ),
                  LabCutStatus.done => _Metrics(cut: cut),
                },
                if (done)
                  _NotesField(
                    key: ValueKey('notes-${cut.id}'),
                    notes: cut.notes,
                    onNote: onNote,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(left: 32.0 * depth),
      child: card,
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.cut, required this.onRate});

  final LabCutEntity cut;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: ValueKey('star-${cut.id}-$i'),
            visualDensity: VisualDensity.compact,
            onPressed: () => onRate(i),
            icon: Icon(
              i <= cut.rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= cut.rating ? Colors.amber : null,
            ),
          ),
      ],
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.cut});

  final LabCutEntity cut;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = cut.metrics;
    final small = context.textTheme.bodySmall?.copyWith(
      color: context.colorScheme.onSurfaceVariant,
    );
    if (m == null) {
      return const SizedBox.shrink();
    }
    final names = [
      l10n.low,
      l10n.body,
      l10n.crunch,
      l10n.air,
    ];
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      crossAxisAlignment: .center,
      children: [
        Text(
          l10n.x_db_vs_the_clip(m.levelDb.toStringAsFixed(1)),
          style: small,
        ),
        for (final (i, share) in m.bands.indexed)
          Tooltip(
            message: l10n.share_of_the_clips_energy_in_this_band,
            child: Row(
              mainAxisSize: .min,
              spacing: 4,
              children: [
                Text(names[i], style: small),
                SizedBox(
                  width: 48,
                  child: LinearProgressIndicator(
                    value: (share / 100).clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Text('${share.round()}%', style: small),
              ],
            ),
          ),
        if (m.closestDescription case final other?)
          Tooltip(
            message: l10n.the_most_similar_other_cut,
            child: Text(
              l10n.approximately_x_y(
                other,
                (m.closestCorrelation ?? 0).toStringAsFixed(2),
              ),
              style: m.isCopy
                  ? small?.copyWith(
                      color: context.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    )
                  : small,
            ),
          ),
        Text(l10n.x_s(cut.took.inSeconds), style: small),
      ],
    );
  }
}

class _NotesField extends StatefulWidget {
  const _NotesField({super.key, required this.notes, required this.onNote});

  final String notes;
  final ValueChanged<String> onNote;

  @override
  State<_NotesField> createState() => _NotesFieldState();
}

class _NotesFieldState extends State<_NotesField> {
  late final _text = TextEditingController(text: widget.notes);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) {
        widget.onNote(_text.text);
      }
    });
  }

  @override
  void didUpdateWidget(_NotesField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.notes != _text.text) {
      _text.text = widget.notes;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _text,
      focusNode: _focus,
      minLines: 1,
      maxLines: 4,
      decoration: InputDecoration(
        hintText: context.l10n.notes_what_you_hear_in_it,
        isDense: true,
      ),
      onSubmitted: widget.onNote,
      onTapOutside: (_) => _focus.unfocus(),
    );
  }
}
