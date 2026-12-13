import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

class RenameDeleteMenuWidget extends StatelessWidget {
  const RenameDeleteMenuWidget({
    super.key,
    required this.onRename,
    required this.onDelete,
  });

  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      onSelected: (action) => action(),
      itemBuilder: (context) {
        return [
          PopupMenuItem(value: onRename, child: Text(context.l10n.rename)),
          PopupMenuItem(value: onDelete, child: Text(context.l10n.delete)),
        ];
      },
    );
  }
}
