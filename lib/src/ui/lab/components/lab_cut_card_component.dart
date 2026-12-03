import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';

/// One description's cut: hear it, what it measured, stars and notes.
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

  /// How far down the tree (0: made from the clip).
  final int depth;

  /// What it's made from (null: the clip).
  final LabCutEntity? source;

  /// Make more cuts from this one.
  final ValueChanged<LabDerive> onDerive;

  /// The one playing (solo).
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
            tooltip: l10n.lab_hear,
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
                      LabDeriveMenu(
                        key: ValueKey('derive-${cut.id}'),
                        enabled: enabled,
                        onDerive: onDerive,
                      ),
                    IconButton(
                      tooltip: l10n.lab_cut_delete,
                      visualDensity: VisualDensity.compact,
                      onPressed: enabled ? onDelete : null,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                Text(
                  l10n.lab_from(
                    source == null
                        ? l10n.lab_original
                        : labCutName(context, source!),
                  ),
                  style: context.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                switch (cut.status) {
                  LabCutStatus.pending => Text(
                    l10n.lab_pending,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  LabCutStatus.failed => Text(
                    l10n.lab_failed(cut.error),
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

/// A cut's name: its description, or what its operation did.
String labCutName(BuildContext context, LabCutEntity cut) => switch (cut.op) {
  LabCutOp.removeDrums => context.l10n.lab_without_drums,
  LabCutOp.sam => cut.description,
};

enum LabDerive { sam, removeDrums }

/// Make more cuts from a source: SAM descriptions, or without drums.
class LabDeriveMenu extends StatelessWidget {
  const LabDeriveMenu({
    super.key,
    required this.enabled,
    required this.onDerive,
  });

  final bool enabled;
  final ValueChanged<LabDerive> onDerive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<LabDerive>(
      enabled: enabled,
      tooltip: l10n.lab_derive,
      icon: const Icon(Icons.call_split),
      onSelected: onDerive,
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const ValueKey('derive-sam'),
          value: LabDerive.sam,
          child: ListTile(
            leading: const Icon(Icons.content_cut),
            title: Text(l10n.lab_derive_sam),
          ),
        ),
        PopupMenuItem(
          key: const ValueKey('derive-drums'),
          value: LabDerive.removeDrums,
          child: ListTile(
            leading: const Icon(Icons.filter_alt_outlined),
            title: Text(l10n.lab_derive_drums),
          ),
        ),
      ],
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
      l10n.lab_band_low,
      l10n.lab_band_body,
      l10n.lab_band_crunch,
      l10n.lab_band_air,
    ];
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      crossAxisAlignment: .center,
      children: [
        Text(
          l10n.lab_level(m.levelDb.toStringAsFixed(1)),
          style: small,
        ),
        for (final (i, share) in m.bands.indexed)
          Tooltip(
            message: l10n.lab_band_tooltip,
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
            message: l10n.lab_closest_tooltip,
            child: Text(
              l10n.lab_closest(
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
        Text(l10n.lab_took(cut.took.inSeconds), style: small),
      ],
    );
  }
}

/// Saved when it loses focus or on Enter.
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
        hintText: context.l10n.lab_notes,
        isDense: true,
      ),
      onSubmitted: widget.onNote,
      onTapOutside: (_) => _focus.unfocus(),
    );
  }
}
