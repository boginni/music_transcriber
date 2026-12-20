import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../app/extensions/context_extensions.dart';

class OwnPartsComponent extends StatelessWidget {
  const OwnPartsComponent({
    super.key,
    required this.parts,
    required this.labels,
    required this.name,
    required this.prompt,
    required this.draftLabel,
    required this.canAdd,
    required this.onLabel,
    required this.onAdd,
    required this.onRemove,
  });

  final List<PartRequestEntity> parts;
  final List<InstrumentHintEntity> labels;
  final TextEditingController name;
  final TextEditingController prompt;
  final String? draftLabel;
  final bool canAdd;
  final ValueChanged<String?> onLabel;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  String _labelName(BuildContext context, String? label) => label == null
      ? context.l10n.any_instrument
      : labels
            .firstWhere(
              (l) => l.id == label,
              orElse: () => InstrumentHintEntity(id: label, name: label),
            )
            .name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: .stretch,
      spacing: 8,
      children: [
        Text(l10n.your_instruments, style: context.textTheme.titleSmall),
        Text(
          l10n.describe_any_sound_in_your_own_words,
          style: context.textTheme.bodySmall,
        ),

        for (final part in parts)
          ListTile(
            key: ValueKey('own-${part.id}'),
            dense: true,
            title: Text(part.name),
            subtitle: Text(
              l10n.x_transcribed_as_y(
                part.prompt,
                _labelName(context, part.label),
              ),
            ),
            trailing: IconButton(
              tooltip: l10n.remove,
              onPressed: () => onRemove(part.id),
              icon: const Icon(Icons.close),
            ),
          ),

        TextField(
          key: const ValueKey('own-prompt'),
          controller: prompt,
          decoration: InputDecoration(
            labelText: l10n.description_for_sam,
            hintText: l10n.eg_the_guitar_on_the_left_string_chords,
            isDense: true,
          ),
          onSubmitted: (_) => canAdd ? onAdd() : null,
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('own-name'),
                controller: name,
                decoration: InputDecoration(
                  labelText: l10n.name,
                  hintText: prompt.text,
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.transcribe_as,
                  isDense: true,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    key: const ValueKey('own-label'),
                    value: draftLabel,
                    isExpanded: true,
                    isDense: true,
                    items: [
                      DropdownMenuItem(child: Text(l10n.any_instrument)),

                      for (final label in labels)
                        DropdownMenuItem(
                          value: label.id,
                          child: Text(label.name),
                        ),
                    ],
                    onChanged: onLabel,
                  ),
                ),
              ),
            ),
            FilledButton.tonalIcon(
              key: const ValueKey('own-add'),
              onPressed: canAdd ? onAdd : null,
              icon: const Icon(Icons.add),
              label: Text(l10n.add_instrument),
            ),
          ],
        ),
      ],
    );
  }
}
