import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../app/extensions/context_extensions.dart';

class OwnPartsComponent extends StatefulWidget {
  const OwnPartsComponent({
    super.key,
    required this.parts,
    required this.labels,
    required this.draftName,
    required this.draftPrompt,
    required this.draftLabel,
    required this.canAdd,
    required this.onName,
    required this.onPrompt,
    required this.onLabel,
    required this.onAdd,
    required this.onRemove,
  });

  final List<PartRequestEntity> parts;
  final List<InstrumentHintEntity> labels;
  final String draftName;
  final String draftPrompt;
  final String? draftLabel;
  final bool canAdd;
  final ValueChanged<String> onName;
  final ValueChanged<String> onPrompt;
  final ValueChanged<String?> onLabel;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  State<OwnPartsComponent> createState() => _OwnPartsComponentState();
}

class _OwnPartsComponentState extends State<OwnPartsComponent> {
  late final _name = TextEditingController(text: widget.draftName);
  late final _prompt = TextEditingController(text: widget.draftPrompt);

  @override
  void didUpdateWidget(OwnPartsComponent old) {
    super.didUpdateWidget(old);
    if (_name.text != widget.draftName) _name.text = widget.draftName;
    if (_prompt.text != widget.draftPrompt) _prompt.text = widget.draftPrompt;
  }

  @override
  void dispose() {
    _name.dispose();
    _prompt.dispose();
    super.dispose();
  }

  String _labelName(BuildContext context, String? label) => label == null
      ? context.l10n.any_instrument
      : widget.labels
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
        for (final p in widget.parts)
          ListTile(
            key: ValueKey('own-${p.id}'),
            dense: true,
            title: Text(p.name),
            subtitle: Text(
              l10n.x_transcribed_as_y(p.prompt, _labelName(context, p.label)),
            ),
            trailing: IconButton(
              tooltip: l10n.remove,
              onPressed: () => widget.onRemove(p.id),
              icon: const Icon(Icons.close),
            ),
          ),
        TextField(
          key: const ValueKey('own-prompt'),
          controller: _prompt,
          decoration: InputDecoration(
            labelText: l10n.description_for_sam,
            hintText: l10n.eg_the_guitar_on_the_left_string_chords,
            isDense: true,
          ),
          onChanged: widget.onPrompt,
          onSubmitted: (_) => widget.canAdd ? widget.onAdd() : null,
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('own-name'),
                controller: _name,
                decoration: InputDecoration(
                  labelText: l10n.name,
                  hintText: widget.draftPrompt,
                  isDense: true,
                ),
                onChanged: widget.onName,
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
                    value: widget.draftLabel,
                    isExpanded: true,
                    isDense: true,
                    items: [
                      DropdownMenuItem(child: Text(l10n.any_instrument)),
                      for (final l in widget.labels)
                        DropdownMenuItem(value: l.id, child: Text(l.name)),
                    ],
                    onChanged: widget.onLabel,
                  ),
                ),
              ),
            ),
            FilledButton.tonalIcon(
              key: const ValueKey('own-add'),
              onPressed: widget.canAdd ? widget.onAdd : null,
              icon: const Icon(Icons.add),
              label: Text(l10n.add_instrument),
            ),
          ],
        ),
      ],
    );
  }
}
