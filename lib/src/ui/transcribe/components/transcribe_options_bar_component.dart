import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/isolator_model_size.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../controllers/transcribe_options_store.dart';
import 'separation_mode_l10n.dart';
import 'transcription_engine_l10n.dart';

/// How the next transcription runs: engine, what it hears, which model
/// isolates instruments, fast mode (the project page).
class TranscribeOptionsBarComponent extends StatelessWidget {
  const TranscribeOptionsBarComponent({
    super.key,
    required this.store,
    required this.enabled,
  });

  final TranscribeOptionsStore store;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: .center,
        children: [
          Text(context.l10n.engine_label),
          DropdownButton<TranscriptionEngine>(
            value: store.engine,
            onChanged: enabled ? (v) => store.engine = v! : null,
            items: [
              for (final e in TranscriptionEngine.values)
                DropdownMenuItem(value: e, child: Text(e.label(context))),
            ],
          ),
          const SizedBox(width: 16),
          Tooltip(
            message: context.l10n.separation_tooltip,
            child: Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                Text(context.l10n.separation_label),
                DropdownButton<SeparationMode>(
                  value: store.separation,
                  onChanged: enabled ? (v) => store.separation = v! : null,
                  items: [
                    for (final s in SeparationMode.values)
                      DropdownMenuItem(value: s, child: Text(s.label(context))),
                  ],
                ),
              ],
            ),
          ),
          Tooltip(
            message: context.l10n.isolator_tooltip,
            child: Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                Text(context.l10n.isolator_label),
                DropdownButton<IsolatorModelSize>(
                  key: const ValueKey('isolator'),
                  value: store.isolator,
                  onChanged: enabled ? (v) => store.isolator = v! : null,
                  items: [
                    for (final size in IsolatorModelSize.values)
                      DropdownMenuItem(
                        value: size,
                        child: Text(isolatorLabel(context, size)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (store.engine == TranscriptionEngine.muscriptor)
            Tooltip(
              message: context.l10n.fast_mode_tooltip,
              child: Row(
                mainAxisSize: .min,
                children: [
                  Text(context.l10n.fast_mode),
                  Switch(
                    value: store.fast,
                    onChanged: enabled ? (v) => store.fast = v : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// SAM Audio large / base / small.
String isolatorLabel(BuildContext context, IsolatorModelSize size) =>
    switch (size) {
      IsolatorModelSize.large => context.l10n.isolator_large,
      IsolatorModelSize.base => context.l10n.isolator_base,
      IsolatorModelSize.small => context.l10n.isolator_small,
    };
