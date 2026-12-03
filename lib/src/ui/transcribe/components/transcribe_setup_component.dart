import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/transcribe_options_store.dart';
import '../controllers/transcribe_store.dart';
import 'model_pickers_component.dart';
import 'recording_clip_component.dart';
import 'separation_mode_l10n.dart';

/// Before transcribing: which models (and fast mode) and, isolating, how
/// each chosen instrument is labelled to MuScriptor: a default on top, each
/// instrument following it or set apart. Then the start button.
class TranscribeSetupComponent extends StatefulWidget {
  const TranscribeSetupComponent({
    super.key,
    required this.state,
    required this.options,
    required this.onStart,
    required this.onBack,
  });

  final TranscribeSetupState state;
  final TranscribeOptionsStore options;
  final void Function({Map<String, LabelMode> labels}) onStart;
  final VoidCallback onBack;

  @override
  State<TranscribeSetupComponent> createState() =>
      _TranscribeSetupComponentState();
}

class _TranscribeSetupComponentState extends State<TranscribeSetupComponent> {
  /// How every isolated instrument is labelled, unless set apart.
  LabelMode _defaultLabels = LabelMode.all;

  /// Instruments labelled differently from [_defaultLabels].
  final Map<String, LabelMode> _labels = {};

  /// Each pitched instrument's labelling.
  Map<String, LabelMode> get _sentLabels => {
    for (final i in widget.state.instruments)
      if (!i.isDrums) i.id: _labels[i.id] ?? _defaultLabels,
  };

  void _setDefaultLabels(LabelMode mode) => setState(() {
    _defaultLabels = mode;
    _labels.removeWhere((_, m) => m == mode);
  });

  void _setLabels(String id, LabelMode? mode) => setState(() {
    mode == null || mode == _defaultLabels
        ? _labels.remove(id)
        : _labels[id] = mode;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.options,
    builder: (context, child) => _build(context),
  );

  Widget _build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final clip = state.choice.clip;
    // Only MuScriptor is told instruments; the piano model hears notes.
    final labelling =
        state.isolating &&
        widget.options.engine == TranscriptionEngine.muscriptor;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const .all(24),
          children: [
            Text(
              l10n.transcribe_setup_title,
              style: context.textTheme.titleLarge,
            ),
            Text(
              [
                l10n.clip_range(
                  formatClipTime(clip.start),
                  formatClipTime(clip.end),
                  formatClipTime(clip.length),
                ),
                state.separation.label(context),
              ].join(' · '),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              crossAxisAlignment: .center,
              children: [
                if (state.isolating)
                  IsolatorPickerComponent(store: widget.options),
                TranscriberPickerComponent(store: widget.options),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: .end,
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: widget.onBack,
                  child: Text(l10n.back),
                ),
                FilledButton(
                  key: const ValueKey('start-transcription'),
                  onPressed: () => widget.onStart(
                    labels: state.isolating ? _sentLabels : const {},
                  ),
                  child: Text(l10n.start_transcription),
                ),
              ],
            ),
            if (state.instruments.isNotEmpty) ...[
              const SizedBox(height: 24),
              if (state.isolating)
                Tooltip(
                  message: l10n.labels_tooltip,
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.labels_default,
                        style: context.textTheme.titleSmall,
                      ),
                      DropdownButton<LabelMode>(
                        key: const ValueKey('labels-default'),
                        value: _defaultLabels,
                        onChanged: labelling
                            ? (m) => _setDefaultLabels(m!)
                            : null,
                        items: [
                          for (final m in LabelMode.values)
                            DropdownMenuItem(
                              value: m,
                              child: Text(labelModeName(context, m)),
                            ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                Text(
                  l10n.instruments_named_title,
                  style: context.textTheme.titleSmall,
                ),
              for (final i in state.instruments)
                ListTile(
                  key: ValueKey('setup-${i.id}'),
                  dense: true,
                  title: Row(
                    children: [
                      Expanded(flex: 2, child: Text(i.name)),
                      if (state.isolating && !i.isDrums)
                        Flexible(
                          flex: 3,
                          child: _LabelsDropdown(
                            key: ValueKey('labels-${i.id}'),
                            value: _labels[i.id],
                            byDefault: _defaultLabels,
                            onChanged: labelling
                                ? (m) => _setLabels(i.id, m)
                                : null,
                          ),
                        )
                      else if (i.isDrums)
                        Flexible(
                          flex: 3,
                          child: Text(
                            l10n.drums_playback_only,
                            style: context.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "All chosen instruments" / "Only itself" / "No labels".
String labelModeName(BuildContext context, LabelMode mode) => switch (mode) {
  LabelMode.all => context.l10n.labels_all,
  LabelMode.own => context.l10n.labels_own,
  LabelMode.none => context.l10n.labels_none,
};

/// An instrument's labelling: the default (null) or its own, which stands
/// out.
class _LabelsDropdown extends StatelessWidget {
  const _LabelsDropdown({
    super.key,
    required this.value,
    required this.byDefault,
    required this.onChanged,
  });

  final LabelMode? value;
  final LabelMode byDefault;

  /// null: disabled.
  final ValueChanged<LabelMode?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = value != null;
    final style = changed
        ? TextStyle(
            color: context.colorScheme.primary,
            fontWeight: FontWeight.w600,
          )
        : null;
    return DropdownButton<LabelMode?>(
      value: value,
      isDense: true,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      icon: Icon(changed ? Icons.label_important : Icons.arrow_drop_down),
      onChanged: onChanged,
      items: [
        DropdownMenuItem(
          child: Text(
            context.l10n.labels_by_default(labelModeName(context, byDefault)),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final m in LabelMode.values)
          if (m != byDefault)
            DropdownMenuItem(
              value: m,
              child: Text(
                labelModeName(context, m),
                style: style,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      ],
    );
  }
}
