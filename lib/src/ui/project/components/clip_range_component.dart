import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';

class ClipRangeComponent extends StatelessWidget {
  const ClipRangeComponent({
    super.key,
    required this.selection,
    required this.position,
    required this.total,
    required this.onSelect,
  });

  final ClipEntity selection;
  final Duration position;
  final Duration total;
  final void Function(Duration start, Duration end) onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: .center,
      children: [
        Text(
          l10n.x_y_z(
            selection.start.clipTime,
            selection.end.clipTime,
            selection.length.clipTime,
          ),
          style: context.textTheme.titleMedium,
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () => onSelect(position, selection.end),
          child: Text(l10n.start_here),
        ),
        OutlinedButton(
          onPressed: () => onSelect(selection.start, position),
          child: Text(l10n.end_here),
        ),
        TextButton(
          onPressed: () => onSelect(Duration.zero, total),
          child: Text(l10n.whole_recording),
        ),
      ],
    );
  }
}
