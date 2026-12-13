import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';
import '../controllers/note_naming_enum.dart';

class NoteNamingField extends StatelessWidget {
  const NoteNamingField({
    super.key,
    required this.naming,
    required this.onNaming,
  });

  final NoteNamingEnum naming;
  final ValueChanged<NoteNamingEnum> onNaming;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return SegmentedButton<NoteNamingEnum>(
      key: const ValueKey('note-naming'),
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(
          value: NoteNamingEnum.letters,
          label: Text(l10n.c_d_e),
        ),
        ButtonSegment(
          value: NoteNamingEnum.solfege,
          label: Text(l10n.do_re_mi),
        ),
      ],
      selected: {naming},
      onSelectionChanged: (s) => onNaming(s.first),
    );
  }
}
