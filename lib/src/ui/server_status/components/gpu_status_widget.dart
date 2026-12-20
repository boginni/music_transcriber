import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';

class GpuStatusWidget extends StatelessWidget {
  const GpuStatusWidget({super.key, required this.status, this.onFree});

  final ServerStatusEntity? status;

  final VoidCallback? onFree;

  static String _gigabytesText(int mb) => (mb / 1024).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final gpu = status?.gpu;

    if (status == null) {
      return Tooltip(
        message: l10n.the_transcription_server_is_not_running,
        child: Row(
          mainAxisSize: .min,
          spacing: 6,
          children: [
            Icon(Icons.cloud_off, size: 18, color: context.colorScheme.error),
            Text(
              l10n.server_offline,
              style: TextStyle(color: context.colorScheme.error),
            ),
          ],
        ),
      );
    }

    if (gpu == null) {
      return const SizedBox.shrink();
    }

    final isAlmostFull = gpu.memoryFraction > 0.9;
    final isIdle = gpu.models.isNotEmpty && status?.task == null;

    return Tooltip(
      message: l10n.x_y_of_z_gb_in_use(
        gpu.name,
        _gigabytesText(gpu.usedMb),
        _gigabytesText(gpu.totalMb),
        _gigabytesText(gpu.serverMb),
        gpu.utilization,
        gpu.models.isEmpty ? l10n.none : gpu.models.join(', '),
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          const Icon(Icons.memory, size: 18),
          SizedBox(
            width: 72,
            child: LinearProgressIndicator(
              value: gpu.memoryFraction,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: isAlmostFull ? context.colorScheme.error : null,
            ),
          ),
          Text(
            l10n.x_of_y_gb(
              _gigabytesText(gpu.usedMb),
              _gigabytesText(gpu.totalMb),
            ),
            style: context.textTheme.bodySmall,
          ),
          SizedBox(
            width: 40,
            child: Text(
              '${gpu.utilization}%',
              textAlign: .end,
              style: context.textTheme.bodySmall,
            ),
          ),
          if (onFree != null && isIdle)
            IconButton(
              tooltip:
                  '${l10n.free_gpu_memory}: ${l10n.unload_the_ai_models_now}',
              visualDensity: VisualDensity.compact,
              onPressed: onFree,
              icon: const Icon(Icons.eject, size: 18),
            ),
        ],
      ),
    );
  }
}
