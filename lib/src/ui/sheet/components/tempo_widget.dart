import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../app/extensions/context_extensions.dart';

class TempoWidget extends StatelessWidget {
  const TempoWidget({
    super.key,
    required this.bpm,
    required this.originalBpm,
    required this.onSlower,
    required this.onFaster,
    required this.onType,
    required this.onReset,
    this.enabled = true,
  });

  final int bpm;
  final int originalBpm;
  final bool enabled;
  final VoidCallback onSlower;
  final VoidCallback onFaster;
  final VoidCallback onType;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isChanged = bpm != originalBpm;
    final color = isChanged ? context.colorScheme.primary : null;

    return Row(
      mainAxisSize: .min,
      children: [
        IconButton(
          key: const ValueKey('tempo-slower'),
          tooltip: l10n.one_bpm_slower,
          onPressed: enabled ? onSlower : null,
          icon: const Icon(Icons.remove, size: 18),
        ),
        Tooltip(
          message: l10n.type_the_tempo_to_play_at,
          child: TextButton.icon(
            key: const ValueKey('tempo-type'),
            onPressed: enabled ? onType : null,
            icon: Icon(Icons.speed, size: 20, color: color),
            label: Text(
              l10n.quarter_note_equals_x(bpm),
              style: TextStyle(color: color),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('tempo-faster'),
          tooltip: l10n.one_bpm_faster,
          onPressed: enabled ? onFaster : null,
          icon: const Icon(Icons.add, size: 18),
        ),
        if (isChanged)
          IconButton(
            key: const ValueKey('tempo-reset'),
            tooltip: l10n.back_to_the_original_tempo_x_bpm(originalBpm),
            onPressed: enabled ? onReset : null,
            icon: const Icon(Icons.restart_alt, size: 18),
          ),
      ],
    );
  }
}
