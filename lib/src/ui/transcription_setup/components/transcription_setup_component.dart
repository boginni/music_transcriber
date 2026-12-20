import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../../app/extensions/separation_mode_extensions.dart';
import '../controllers/transcription_setup_store.dart';
import 'default_labels_widget.dart';
import 'setup_instrument_tile.dart';
import 'transcriber_choice_component.dart';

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
            TranscriberChoiceComponent(
              state: state,
              onTranscriber: onTranscriber,
              onFast: onFast,
              onIsolator: onIsolator,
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
                DefaultLabelsWidget(
                  value: state.defaultLabels,
                  onChanged: state.labelling ? onDefaultLabels : null,
                )
              else
                Text(
                  l10n.instruments_named_to_the_engine,
                  style: context.textTheme.titleSmall,
                ),

              for (final instrument in state.instruments)
                SetupInstrumentTile(
                  key: ValueKey('setup-${instrument.id}'),
                  state: state,
                  instrument: instrument,
                  onLabels: onLabels,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
