import 'package:app_l10n/app_l10n.dart';
import 'package:flutter/material.dart';

import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../controllers/transcribe_options_store.dart';

/// PE-A-Frame large / base / small.
String detectorLabel(BuildContext context, ModelSize size) => switch (size) {
  ModelSize.large => context.l10n.detector_large,
  ModelSize.base => context.l10n.detector_base,
  ModelSize.small => context.l10n.detector_small,
};

/// SAM Audio large / base / small.
String isolatorLabel(BuildContext context, ModelSize size) => switch (size) {
  ModelSize.large => context.l10n.isolator_large,
  ModelSize.base => context.l10n.isolator_base,
  ModelSize.small => context.l10n.isolator_small,
};

/// MuScriptor large / medium / small, or the piano model ([size] null).
String transcriberLabel(
  BuildContext context,
  TranscriptionEngine engine,
  MuscriptorSize? size,
) => switch (engine) {
  TranscriptionEngine.piano => context.l10n.transcriber_piano,
  TranscriptionEngine.muscriptor => context.l10n.transcriber_muscriptor(
    (size ?? MuscriptorSize.large).name,
  ),
};

/// A labelled dropdown with a tooltip.
class _Picker<T> extends StatelessWidget {
  const _Picker({
    super.key,
    required this.label,
    required this.tooltip,
    required this.value,
    required this.values,
    required this.name,
    required this.onChanged,
  });

  final String label;
  final String tooltip;
  final T value;
  final List<T> values;
  final String Function(T) name;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: .min,
        spacing: 8,
        children: [
          Text(label),
          DropdownButton<T>(
            value: value,
            onChanged: (v) => onChanged(v as T),
            items: [
              for (final v in values)
                DropdownMenuItem(value: v, child: Text(name(v))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Which PE-A-Frame analyzes.
class DetectorPickerComponent extends StatelessWidget {
  const DetectorPickerComponent({super.key, required this.store});

  final TranscribeOptionsStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, child) => _Picker<ModelSize>(
      key: const ValueKey('detector'),
      label: context.l10n.detector_label,
      tooltip: context.l10n.detector_tooltip,
      value: store.detector,
      values: ModelSize.values,
      name: (v) => detectorLabel(context, v),
      onChanged: (v) => store.detector = v,
    ),
  );
}

/// Which SAM Audio isolates.
class IsolatorPickerComponent extends StatelessWidget {
  const IsolatorPickerComponent({super.key, required this.store});

  final TranscribeOptionsStore store;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, child) => _Picker<ModelSize>(
      key: const ValueKey('isolator'),
      label: context.l10n.isolator_label,
      tooltip: context.l10n.isolator_tooltip,
      value: store.isolator,
      values: ModelSize.values,
      name: (v) => isolatorLabel(context, v),
      onChanged: (v) => store.isolator = v,
    ),
  );
}

/// Which model writes the notes (MuScriptor by size, or the piano model),
/// and MuScriptor's fast mode.
class TranscriberPickerComponent extends StatelessWidget {
  const TranscriberPickerComponent({super.key, required this.store});

  final TranscribeOptionsStore store;

  static const _choices = [
    (TranscriptionEngine.muscriptor, MuscriptorSize.large),
    (TranscriptionEngine.muscriptor, MuscriptorSize.medium),
    (TranscriptionEngine.muscriptor, MuscriptorSize.small),
    (TranscriptionEngine.piano, null),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, child) {
      final muscriptor = store.engine == TranscriptionEngine.muscriptor;
      return Wrap(
        spacing: 24,
        crossAxisAlignment: .center,
        children: [
          _Picker<(TranscriptionEngine, MuscriptorSize?)>(
            key: const ValueKey('transcriber'),
            label: context.l10n.transcriber_label,
            tooltip: context.l10n.transcriber_tooltip,
            value: (store.engine, muscriptor ? store.muscriptor : null),
            values: _choices,
            name: (v) => transcriberLabel(context, v.$1, v.$2),
            onChanged: (v) {
              store.engine = v.$1;
              if (v.$2 case final size?) {
                store.muscriptor = size;
              }
            },
          ),
          if (muscriptor)
            Tooltip(
              message: context.l10n.fast_mode_tooltip,
              child: Row(
                mainAxisSize: .min,
                children: [
                  Text(context.l10n.fast_mode),
                  Switch(
                    key: const ValueKey('fast'),
                    value: store.fast,
                    onChanged: (v) => store.fast = v,
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
