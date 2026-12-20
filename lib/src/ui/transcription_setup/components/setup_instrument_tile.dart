import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../controllers/transcription_setup_store.dart';
import 'labels_dropdown_widget.dart';

class SetupInstrumentTile extends StatelessWidget {
  const SetupInstrumentTile({
    super.key,
    required this.state,
    required this.instrument,
    required this.onLabels,
  });

  final TranscriptionSetupStoreSetupState state;
  final DetectedInstrumentEntity instrument;
  final void Function(String instrumentId, LabelModeEnum? mode) onLabels;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isTranscribedAsAny =
        state.isolating && state.transcribedAsAny(instrument.id);

    return ListTile(
      dense: true,
      title: Row(
        children: [
          Expanded(flex: 2, child: Text(instrument.name)),
          if (isTranscribedAsAny)
            Flexible(
              flex: 3,
              child: Text(
                l10n.any_instrument,
                style: context.textTheme.bodySmall,
              ),
            )
          else if (state.isolating && instrument.isDrums == false)
            Flexible(
              flex: 3,
              child: LabelsDropdownWidget(
                key: ValueKey('labels-${instrument.id}'),
                value: state.labels[instrument.id],
                byDefault: state.defaultLabels,
                onChanged: state.labelling
                    ? (mode) => onLabels(instrument.id, mode)
                    : null,
              ),
            )
          else if (instrument.isDrums)
            Flexible(
              flex: 3,
              child: Text(
                l10n.written_on_a_percussion_staff,
                style: context.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
