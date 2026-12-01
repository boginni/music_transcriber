import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../app/extensions/context_extensions.dart';

/// The server's GPU at a glance: memory in use and load, or that the server
/// is offline. Details in the tooltip.
class GpuStatusComponent extends StatelessWidget {
  const GpuStatusComponent({super.key, required this.status, this.onFree});

  /// null: not connected.
  final ServerStatusEntity? status;

  /// Unloads the models; offered while some are loaded and nothing runs.
  final VoidCallback? onFree;

  static String _gb(int mb) => (mb / 1024).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final gpu = status?.gpu;
    if (status == null) {
      return Tooltip(
        message: l10n.server_offline_tooltip,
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
    final full = gpu.memoryFraction > 0.9;
    return Tooltip(
      message: l10n.gpu_tooltip(
        gpu.name,
        _gb(gpu.usedMb),
        _gb(gpu.totalMb),
        _gb(gpu.serverMb),
        gpu.utilization,
        gpu.models.isEmpty ? l10n.gpu_no_models : gpu.models.join(', '),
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
              color: full ? context.colorScheme.error : null,
            ),
          ),
          Text(
            l10n.gpu_memory(_gb(gpu.usedMb), _gb(gpu.totalMb)),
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
          if (onFree != null && gpu.models.isNotEmpty && status?.task == null)
            IconButton(
              tooltip: '${l10n.free_gpu}: ${l10n.free_gpu_tooltip}',
              visualDensity: VisualDensity.compact,
              onPressed: onFree,
              icon: const Icon(Icons.eject, size: 18),
            ),
        ],
      ),
    );
  }
}
