import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../controllers/sheet_panel_enum.dart';

class SheetPanelRailComponent extends StatelessWidget {
  const SheetPanelRailComponent({
    super.key,
    required this.openPanel,
    required this.onPanel,
  });

  final SheetPanelEnum? openPanel;
  final ValueChanged<SheetPanelEnum> onPanel;

  @override
  Widget build(BuildContext context) {
    final openPanel = this.openPanel;
    final l10n = context.l10n;
    const panels = SheetPanelEnum.values;

    return NavigationRail(
      selectedIndex: openPanel == null ? null : panels.indexOf(openPanel),
      labelType: NavigationRailLabelType.all,
      onDestinationSelected: (i) => onPanel(panels[i]),
      destinations: [
        for (final panel in panels)
          switch (panel) {
            SheetPanelEnum.instruments => NavigationRailDestination(
              icon: const Icon(Icons.piano_outlined),
              selectedIcon: const Icon(Icons.piano),
              label: Text(l10n.instruments),
            ),
            SheetPanelEnum.cleanup => NavigationRailDestination(
              icon: const Icon(Icons.auto_fix_high_outlined),
              selectedIcon: const Icon(Icons.auto_fix_high),
              label: Text(l10n.post_processing),
            ),
            SheetPanelEnum.info => NavigationRailDestination(
              icon: const Icon(Icons.info_outline),
              selectedIcon: const Icon(Icons.info),
              label: Text(l10n.info),
            ),
          },
      ],
    );
  }
}
