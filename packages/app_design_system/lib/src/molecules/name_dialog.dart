import 'package:flutter/material.dart';

class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.initial,
    required this.label,
    required this.saveLabel,
    required this.cancelLabel,
    this.hint,
    this.isRequired = false,
  });

  final String title;
  final String initial;
  final String label;
  final String saveLabel;
  final String cancelLabel;
  final String? hint;
  final bool isRequired;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String initial,
    required String label,
    required String saveLabel,
    required String cancelLabel,
    String? hint,
    bool isRequired = false,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) {
        return NameDialog(
          title: title,
          initial: initial,
          label: label,
          saveLabel: saveLabel,
          cancelLabel: cancelLabel,
          hint: hint,
          isRequired: isRequired,
        );
      },
    );
  }

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  bool get _valid => !widget.isRequired || _text.text.trim().isNotEmpty;

  void _saveName() {
    if (_valid) {
      Navigator.pop(context, _text.text.trim());
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: ListenableBuilder(
          listenable: _text,
          builder: (context, child) {
            return TextField(
              key: const ValueKey('name-field'),
              controller: _text,
              autofocus: true,
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
              ),
              onSubmitted: (_) => _saveName(),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.cancelLabel),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, child) {
            return FilledButton(
              key: const ValueKey('name-save'),
              onPressed: _valid ? _saveName : null,
              child: Text(widget.saveLabel),
            );
          },
        ),
      ],
    );
  }
}
