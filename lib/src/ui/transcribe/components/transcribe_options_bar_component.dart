import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../controllers/transcribe_options_store.dart';
import 'separation_mode_l10n.dart';
import 'transcription_engine_l10n.dart';

/// How the next transcription runs: engine, what it hears, instrument hints,
/// fast mode, and re-running with them.
class TranscribeOptionsBarComponent extends StatelessWidget {
  const TranscribeOptionsBarComponent({
    super.key,
    required this.store,
    required this.enabled,
    required this.canTranscribeAgain,
    required this.onTranscribeAgain,
  });

  final TranscribeOptionsStore store;
  final bool enabled;
  final bool canTranscribeAgain;
  final VoidCallback onTranscribeAgain;

  String _hintLabel(BuildContext context) {
    final hints = store.hints;
    if (hints.isEmpty) {
      return context.l10n.instruments_auto;
    }
    final names = [
      for (final h in store.availableHints)
        if (hints.contains(h.id)) h.name,
    ];
    return context.l10n.instruments_named(
      names.length <= 3
          ? names.join(', ')
          : '${names.take(2).join(', ')} +${names.length - 2}',
    );
  }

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
          if (store.hintsApply)
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  leadingIcon: const Icon(Icons.auto_awesome),
                  onPressed: store.clearHints,
                  child: Text(context.l10n.instruments_auto_option),
                ),
                const Divider(height: 1),
                for (final h in store.availableHints)
                  CheckboxMenuButton(
                    value: store.hints.contains(h.id),
                    closeOnActivate: false,
                    onChanged: (on) =>
                        store.setHint(h.id, selected: on ?? false),
                    child: Text(h.name),
                  ),
              ],
              builder: (context, controller, _) => Tooltip(
                message: context.l10n.instruments_tooltip,
                child: OutlinedButton.icon(
                  onPressed: enabled
                      ? () => controller.isOpen
                            ? controller.close()
                            : controller.open()
                      : null,
                  icon: const Icon(Icons.piano),
                  label: Text(_hintLabel(context)),
                ),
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
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: enabled && canTranscribeAgain ? onTranscribeAgain : null,
            icon: const Icon(Icons.refresh),
            label: Text(context.l10n.transcribe_again),
          ),
        ],
      ),
    );
  }
}
