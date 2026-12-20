import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../../app/extensions/context_extensions.dart';
import '../../app/extensions/duration_extensions.dart';
import '../controllers/instruments_store.dart';

class IsolatedInstrumentsComponent extends StatelessWidget {
  const IsolatedInstrumentsComponent({
    super.key,
    required this.state,
    required this.filter,
    required this.ownParts,
    required this.onChoose,
  });

  final InstrumentsStoreSuccessState state;
  final TextEditingController filter;
  final Widget ownParts;
  final void Function(String id, bool chosen) onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detection = state.detection;
    final isManual = detection.manual;

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        ownParts,
        const SizedBox(height: 24),
        Text(
          isManual
              ? l10n.instruments_to_isolate
              : l10n.instruments_to_isolate_about_x_each(
                  detection.estimate.isolate.clockTime,
                ),
          style: context.textTheme.titleSmall,
        ),
        if (isManual)
          Padding(
            padding: const .only(top: 8),
            child: TextField(
              key: const ValueKey('instrument-filter'),
              controller: filter,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l10n.filter_instruments,
                isDense: true,
              ),
            ),
          )
        else
          Text(
            l10n.the_detector_also_hears_instruments_not_there,
            style: context.textTheme.bodySmall,
          ),

        for (final instrument in state.listedFor(filter.text))
          CheckboxListTile(
            key: ValueKey('instrument-${instrument.id}'),
            value: state.chosen.contains(instrument.id),
            onChanged: (isChecked) =>
                onChoose(instrument.id, isChecked ?? false),
            title: Text(instrument.name),
            subtitle: Text(
              [
                if (instrument.share > 0)
                  l10n.heard_in_x_percent_of_the_song(
                    (instrument.share * 100).round(),
                  ),
                if (instrument.isDrums) l10n.written_on_a_percussion_staff,
              ].join(' · '),
            ),
            secondary: isManual
                ? null
                : SizedBox(
                    width: 48,
                    child: LinearProgressIndicator(
                      value: instrument.share,
                      minHeight: 4,
                    ),
                  ),
          ),
      ],
    );
  }
}
