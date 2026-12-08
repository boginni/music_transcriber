import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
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
  final void Function(TranscriptionEngineEnum engine, MuscriptorSizeEnum? size)
  onTranscriber;
  final ValueChanged<bool> onFast;
  final ValueChanged<ModelSizeEnum> onIsolator;
  final ValueChanged<LabelModeEnum> onDefaultLabels;
  final void Function(String instrumentId, LabelModeEnum? mode) onLabels;
  final VoidCallback onStart;
  final VoidCallback onBack;

  static const _transcribers = [
    (TranscriptionEngineEnum.muscriptor, MuscriptorSizeEnum.large),
    (TranscriptionEngineEnum.muscriptor, MuscriptorSizeEnum.medium),
    (TranscriptionEngineEnum.muscriptor, MuscriptorSizeEnum.small),
    (TranscriptionEngineEnum.piano, null),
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
              l10n.transcribe,
              style: context.textTheme.titleLarge,
            ),
            Text(
              [
                l10n.x_y_z(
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
                  LabeledDropdown<ModelSizeEnum>(
                    key: const ValueKey('isolator'),
                    label: l10n.isolator,
                    tooltip: l10n.which_sam_audio_cuts_each_instrument_out,
                    value: state.isolator,
                    values: ModelSizeEnum.values,
                    nameOf: (size) => size.isolatorName(context),
                    onChanged: onIsolator,
                  ),
                LabeledDropdown<(TranscriptionEngineEnum, MuscriptorSizeEnum?)>(
                  key: const ValueKey('transcriber'),
                  label: l10n.transcriber,
                  tooltip: l10n.which_model_writes_the_notes,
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
                    message: l10n.transcribes_4_chunks_at_once,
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
                  child: Text(l10n.transcribe),
                ),
              ],
            ),
            if (state.instruments.isNotEmpty) ...[
              const SizedBox(height: 24),
              if (state.isolating)
                Tooltip(
                  message: l10n.what_muscriptor_is_told,
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.labels_for_every_instrument,
                        style: context.textTheme.titleSmall,
                      ),
                      DropdownButton<LabelModeEnum>(
                        key: const ValueKey('labels-default'),
                        value: state.defaultLabels,
                        onChanged: state.labelling
                            ? (mode) => onDefaultLabels(mode!)
                            : null,
                        items: [
                          for (final mode in LabelModeEnum.values)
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
                  l10n.instruments_named_to_the_engine,
                  style: context.textTheme.titleSmall,
                ),
              for (final i in state.instruments)
                ListTile(
                  key: ValueKey('setup-${i.id}'),
                  dense: true,
                  title: Row(
                    children: [
                      Expanded(flex: 2, child: Text(i.name)),
                      if (state.isolating && state.transcribedAsAny(i.id))
                        Flexible(
                          flex: 3,
                          child: Text(
                            l10n.any_instrument,
                            style: context.textTheme.bodySmall,
                          ),
                        )
                      else if (state.isolating && !i.isDrums)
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
                            l10n.written_on_a_percussion_staff,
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
