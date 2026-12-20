import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../controllers/instruments_store.dart';

class InstrumentsFooterComponent extends StatelessWidget {
  const InstrumentsFooterComponent({
    super.key,
    required this.state,
    required this.onContinue,
    required this.onBack,
  });

  final InstrumentsStoreSuccessState state;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canContinue = state.canContinue;
    final isManual = state.detection.manual;
    final progressText = isManual
        ? l10n.x_chosen(state.chosen.length + state.own.length)
        : l10n.estimated_time_x(state.estimate.clockTime);

    return Row(
      children: [
        Expanded(
          child: Text(
            canContinue
                ? progressText
                : l10n.choose_at_least_one_instrument_besides_drums,
            style: canContinue
                ? null
                : TextStyle(color: context.colorScheme.error),
          ),
        ),
        OutlinedButton(onPressed: onBack, child: Text(l10n.back)),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('continue'),
          onPressed: canContinue ? onContinue : null,
          child: Text(l10n.transcribe),
        ),
      ],
    );
  }
}
