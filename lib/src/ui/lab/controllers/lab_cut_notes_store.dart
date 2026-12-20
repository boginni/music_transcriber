import 'package:flutter/widgets.dart';

class LabCutNotesStore {
  LabCutNotesStore(String notes) : text = TextEditingController(text: notes);

  final TextEditingController text;

  final focus = FocusNode();

  void show(String notes) {
    if (focus.hasFocus == false && text.text != notes) {
      text.text = notes;
    }
  }

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}
