import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../controllers/transcribe_store.dart';

/// Shown while transcribing (minutes) or loading a sheet (seconds).
class TranscribeProgressComponent extends StatelessWidget {
  const TranscribeProgressComponent({super.key, this.transcribing});

  /// null: just loading a sheet.
  final TranscribeTranscribingState? transcribing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = transcribing;
    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          const CircularProgressIndicator(),
          if (t == null)
            Text(l10n.loading_sheet)
          else ...[
            Text(l10n.transcribing_x(t.title)),
            Text(
              [
                if (t.options.separate) l10n.step_separating,
                if (t.options.engine == TranscriptionEngine.muscriptor)
                  l10n.step_muscriptor(t.options.fast ? 15 : 35)
                else
                  l10n.step_piano,
              ].join(l10n.steps_then),
            ),
          ],
        ],
      ),
    );
  }
}
