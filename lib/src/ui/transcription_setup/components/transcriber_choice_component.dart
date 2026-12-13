import 'package:app_design_system/app_design_system.dart';
import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../app/extensions/model_size_extensions.dart';
import '../../app/extensions/transcription_engine_extensions.dart';
import '../controllers/transcription_setup_store.dart';
import '../records/transcriber_record.dart';

const _transcribers = [
  TranscriberRecord(
    TranscriptionEngineEnum.muscriptor,
    MuscriptorSizeEnum.large,
  ),
  TranscriberRecord(
    TranscriptionEngineEnum.muscriptor,
    MuscriptorSizeEnum.medium,
  ),
  TranscriberRecord(
    TranscriptionEngineEnum.muscriptor,
    MuscriptorSizeEnum.small,
  ),
  TranscriberRecord(TranscriptionEngineEnum.piano),
];

class TranscriberChoiceComponent extends StatelessWidget {
  const TranscriberChoiceComponent({
    super.key,
    required this.state,
    required this.onTranscriber,
    required this.onFast,
    required this.onIsolator,
  });

  final TranscriptionSetupStoreSetupState state;
  final void Function(TranscriptionEngineEnum engine, MuscriptorSizeEnum? size)
  onTranscriber;
  final ValueChanged<bool> onFast;
  final ValueChanged<ModelSizeEnum> onIsolator;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Wrap(
      spacing: 24,
      runSpacing: 8,
      crossAxisAlignment: .center,
      children: [
        if (state.isolating)
          LabeledDropdownField<ModelSizeEnum>(
            key: const ValueKey('isolator'),
            label: l10n.isolator,
            tooltip: l10n.which_sam_audio_cuts_each_instrument_out,
            value: state.isolator,
            values: ModelSizeEnum.values,
            nameOf: (size) => size.isolatorName(context),
            onChanged: onIsolator,
          ),
        LabeledDropdownField<TranscriberRecord>(
          key: const ValueKey('transcriber'),
          label: l10n.transcriber,
          tooltip: l10n.which_model_writes_the_notes,
          value: TranscriberRecord(
            state.engine,
            state.usesMuscriptor ? state.muscriptor : null,
          ),
          values: _transcribers,
          nameOf: (transcriber) =>
              transcriber.engine.transcriberName(context, transcriber.size),
          onChanged: (transcriber) =>
              onTranscriber(transcriber.engine, transcriber.size),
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
    );
  }
}
