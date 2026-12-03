import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';

String labCutName(BuildContext context, LabCutEntity cut) => switch (cut.op) {
  LabCutOp.removeDrums => context.l10n.without_drums_demucs,
  LabCutOp.sam => cut.description,
};

enum LabDerive { sam, removeDrums }

class LabDeriveMenuWidget extends StatelessWidget {
  const LabDeriveMenuWidget({
    super.key,
    required this.enabled,
    required this.onDerive,
  });

  final bool enabled;
  final ValueChanged<LabDerive> onDerive;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<LabDerive>(
      enabled: enabled,
      tooltip: l10n.make_more_cuts_from_this_one,
      icon: const Icon(Icons.call_split),
      onSelected: onDerive,
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const ValueKey('derive-sam'),
          value: LabDerive.sam,
          child: ListTile(
            leading: const Icon(Icons.content_cut),
            title: Text(l10n.sam_descriptions_from_this),
          ),
        ),
        PopupMenuItem(
          key: const ValueKey('derive-drums'),
          value: LabDerive.removeDrums,
          child: ListTile(
            leading: const Icon(Icons.filter_alt_outlined),
            title: Text(l10n.remove_drums),
          ),
        ),
      ],
    );
  }
}
