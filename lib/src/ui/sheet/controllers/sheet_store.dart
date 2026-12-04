import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';

class SheetStore extends ChangeNotifier
    implements ValueListenable<SheetStoreState> {
  SheetStoreState _state = SheetStoreState.loading();

  SheetStoreState get state => _state;

  set state(SheetStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  SheetStoreState get value => _state;
}

sealed class SheetStoreState {
  const SheetStoreState();

  factory SheetStoreState.loading() = SheetStoreLoadingState;

  factory SheetStoreState.invalidParams() = SheetStoreInvalidParamsState;

  factory SheetStoreState.failure(Failure failure) = SheetStoreFailureState;

  factory SheetStoreState.ready(
    SheetEntity sheet, {
    required List<StepEntity> steps,
    Set<String>? selection,
    bool? simplify,
  }) = SheetStoreReadyState;

  factory SheetStoreState.busy(
    SheetStoreReadyState ready, {
    required String task,
    bool cancelling,
  }) = SheetStoreBusyState;
}

class SheetStoreLoadingState extends SheetStoreState {
  const SheetStoreLoadingState();
}

class SheetStoreInvalidParamsState extends SheetStoreState {
  const SheetStoreInvalidParamsState();
}

class SheetStoreFailureState extends SheetStoreState {
  const SheetStoreFailureState(this.failure);

  final Failure failure;
}

class SheetStoreReadyState extends SheetStoreState {
  SheetStoreReadyState(
    this.sheet, {
    required this.steps,
    Set<String>? selection,
    bool? simplify,
  }) : selection = selection ?? {for (final p in sheet.includedParts) p.id},
       simplify = simplify ?? sheet.simplify;

  final SheetEntity sheet;
  final List<StepEntity> steps;
  final Set<String> selection;
  final bool simplify;

  bool get changed {
    final included = {for (final p in sheet.includedParts) p.id};
    return simplify != sheet.simplify || !setEquals(included, selection);
  }

  bool get canRescore => changed && selection.isNotEmpty;

  List<String> get orderedSelection => [
    for (final p in sheet.parts)
      if (selection.contains(p.id)) p.id,
  ];

  SheetStoreReadyState copyWith({Set<String>? selection, bool? simplify}) {
    return SheetStoreReadyState(
      sheet,
      steps: steps,
      selection: selection ?? this.selection,
      simplify: simplify ?? this.simplify,
    );
  }
}

// Another GPU task was running, so the server refused this one.
class SheetStoreBusyState extends SheetStoreState {
  const SheetStoreBusyState(
    this.ready, {
    required this.task,
    this.cancelling = false,
  });

  final SheetStoreReadyState ready;
  final String task;
  final bool cancelling;
}
