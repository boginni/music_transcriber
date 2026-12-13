import 'package:flutter/material.dart';

class LabeledDropdownField<T> extends StatelessWidget {
  const LabeledDropdownField({
    super.key,
    required this.label,
    required this.tooltip,
    required this.value,
    required this.values,
    required this.nameOf,
    required this.onChanged,
  });

  final String label;
  final String tooltip;
  final T value;
  final List<T> values;
  final String Function(T value) nameOf;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;

    return Tooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          Text(label),
          DropdownButton<T>(
            value: value,
            onChanged: onChanged == null ? null : (v) => onChanged(v as T),
            items: [
              for (final option in values)
                DropdownMenuItem(value: option, child: Text(nameOf(option))),
            ],
          ),
        ],
      ),
    );
  }
}
