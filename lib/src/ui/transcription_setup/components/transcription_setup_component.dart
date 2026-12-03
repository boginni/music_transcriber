import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode.dart';
import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/label_mode_extensions.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../../app/extensions/transcription_engine_extensions.dart';
import '../controllers/transcription_setup_store.dart';
import 'labels_dropdown_widget.dart';

class TranscriptionSetupComponent extends StatelessWidget {
  const TranscriptionSetupComponent({
    super.key,
    required this.state,
    required this.onTranscriber,
    required this.onFast,
    required this.onIsolator,
    required this.onDefaultLabels,
    required this.onLabels,
    required this.onStart,
    required this.onBack,
  });

  final TranscriptionSetupStoreSetupState state;
  final void Function(TranscriptionEngine engine, MuscriptorSize? size)
  onTranscriber;
  final ValueChanged<bool> onFast;
  final ValueChanged<ModelSize> onIsolator;
  final ValueChanged<LabelMode> onDefaultLabels;
  final void Function(String instrumentId, LabelMode? mode) onLabels;
  final VoidCallback onStart;
  final VoidCallback onBack;

  static const _transcribers = [
    (TranscriptionEngine.muscriptor, MuscriptorSize.large),
    (TranscriptionEngine.muscriptor, MuscriptorSize.medium),
    (TranscriptionEngine.muscriptor, MuscriptorSize.small),
    (TranscriptionEngine.piano, null),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final range = state.range;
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
                  range.start.clipTime,
                  range.end.clipTime,
                  range.length.clipTime,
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
                  LabeledDropdown<ModelSize>(
                    key: const ValueKey('isolator'),
                    label: l10n.isolator_label,
                    tooltip: l10n.isolator_tooltip,
                    value: state.isolator,
                    values: ModelSize.values,
                    nameOf: (size) => size.isolatorName(context),
                    onChanged: onIsolator,
                  ),
                LabeledDropdown<(TranscriptionEngine, MuscriptorSize?)>(
                  key: const ValueKey('transcriber'),
                  label: l10n.transcriber_label,
                  tooltip: l10n.transcriber_tooltip,
                  value: (
                    state.engine,
                    state.usesMuscriptor ? state.muscriptor : null,
                  ),
                  values: _transcribers,
                  nameOf: (v) => v.$1.transcriberName(context, v.$2),
                  onChanged: (v) => onTranscriber(v.$1, v.$2),
                ),
                if (state.usesMuscriptor)
                  Tooltip(
                    message: l10n.fast_mode_tooltip,
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        Text(l10n.fast_mode),
                        Switch(
                          key: const ValueKey('fast'),
                          value: state.fast,
                          onChanged: onFast,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: .end,
              spacing: 8,
              children: [
                OutlinedButton(onPressed: onBack, child: Text(l10n.back)),
                FilledButton(
                  key: const ValueKey('start-transcription'),
                  onPressed: onStart,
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
                        value: state.defaultLabels,
                        onChanged: state.labelling
                            ? (mode) => onDefaultLabels(mode!)
                            : null,
                        items: [
                          for (final mode in LabelMode.values)
                            DropdownMenuItem(
                              value: mode,
                              child: Text(mode.label(context)),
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
                          child: LabelsDropdownWidget(
                            key: ValueKey('labels-${i.id}'),
                            value: state.labels[i.id],
                            byDefault: state.defaultLabels,
                            onChanged: state.labelling
                                ? (mode) => onLabels(i.id, mode)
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
