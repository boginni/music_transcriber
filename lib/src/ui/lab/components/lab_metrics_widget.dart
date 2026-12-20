import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../app/extensions/context_extensions.dart';

class LabMetricsWidget extends StatelessWidget {
  const LabMetricsWidget({super.key, required this.cut});

  final LabCutEntity cut;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final metrics = cut.metrics;
    final small = context.textTheme.bodySmall?.copyWith(
      color: context.colorScheme.onSurfaceVariant,
    );

    if (metrics == null) {
      return const SizedBox.shrink();
    }

    final closestDescription = metrics.closestDescription;
    final names = [
      l10n.low,
      l10n.body,
      l10n.crunch,
      l10n.air,
    ];

    return Wrap(
      spacing: 16,
      runSpacing: 6,
      crossAxisAlignment: .center,
      children: [
        Text(
          l10n.x_db_vs_the_clip(metrics.levelDb.toStringAsFixed(1)),
          style: small,
        ),

        for (var i = 0; i < metrics.bands.length; i++)
          Tooltip(
            message: l10n.share_of_the_clips_energy_in_this_band,
            child: Row(
              mainAxisSize: .min,
              spacing: 4,
              children: [
                Text(names[i], style: small),
                SizedBox(
                  width: 48,
                  child: LinearProgressIndicator(
                    value: (metrics.bands[i] / 100).clamp(0, 1),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Text('${metrics.bands[i].round()}%', style: small),
              ],
            ),
          ),

        if (closestDescription != null)
          Tooltip(
            message: l10n.the_most_similar_other_cut,
            child: Text(
              l10n.approximately_x_y(
                closestDescription,
                (metrics.closestCorrelation ?? 0).toStringAsFixed(2),
              ),
              style: metrics.isCopy
                  ? small?.copyWith(
                      color: context.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    )
                  : small,
            ),
          ),
        Text(l10n.x_s(cut.took.inSeconds), style: small),
      ],
    );
  }
}
