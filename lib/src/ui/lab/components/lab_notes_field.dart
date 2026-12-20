import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../controllers/lab_cut_notes_store.dart';

class LabNotesField extends StatelessWidget {
  const LabNotesField({super.key, required this.notes, required this.onNote});

  final LabCutNotesStore notes;
  final ValueChanged<String> onNote;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (isFocused) => isFocused ? null : onNote(notes.text.text),
      child: TextField(
        controller: notes.text,
        focusNode: notes.focus,
        minLines: 1,
        maxLines: 4,
        decoration: InputDecoration(
          hintText: context.l10n.notes_what_you_hear_in_it,
          isDense: true,
        ),
        onSubmitted: onNote,
        onTapOutside: (_) => notes.focus.unfocus(),
      ),
    );
  }
}
