import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';

class SheetStore extends ChangeNotifier
    implements ValueListenable<SheetStoreState> {
  final stepSetting = ValueNotifier<double>(0);

  SheetStoreState _state = SheetStoreState.initial();

  SheetStoreState get state => _state;

  set state(SheetStoreState value) {
    _state = value;
    notifyListeners();
  }

  @override
  SheetStoreState get value => _state;

  @override
  void dispose() {
    stepSetting.dispose();
    super.dispose();
  }
}

sealed class SheetStoreState {
  const SheetStoreState();

  factory SheetStoreState.initial() = SheetStoreInitialState;

  factory SheetStoreState.loading() = SheetStoreLoadingState;

  factory SheetStoreState.failure(Failure failure) = SheetStoreFailureState;

  factory SheetStoreState.ready(
    SheetEntity sheet, {
    required List<StepEntity> steps,
    required Set<String> selection,
    required bool simplify,
  }) = SheetStoreReadyState;

  factory SheetStoreState.busy(
    SheetStoreReadyState ready, {
    required String task,
    bool cancelling,
  }) = SheetStoreBusyState;
}

class SheetStoreInitialState extends SheetStoreState {
  const SheetStoreInitialState();
}

class SheetStoreLoadingState extends SheetStoreState {
  const SheetStoreLoadingState();
}

class SheetStoreFailureState extends SheetStoreState {
  const SheetStoreFailureState(this.failure);

  final Failure failure;
}

sealed class SheetStoreSuccessState extends SheetStoreState {
  const SheetStoreSuccessState();
}

class SheetStoreReadyState extends SheetStoreSuccessState {
  const SheetStoreReadyState(
    this.sheet, {
    required this.steps,
    required this.selection,
    required this.simplify,
  });

  final SheetEntity sheet;
  final List<StepEntity> steps;
  final Set<String> selection;
  final bool simplify;

  bool get changed {
    final included = {for (final part in sheet.includedParts) part.id};

    return simplify != sheet.simplify || !setEquals(included, selection);
  }

  bool get canRescore => changed && selection.isNotEmpty;

  List<String> get orderedSelection => [
    for (final part in sheet.parts) part.id,
  ].where(selection.contains).toList();

  SheetStoreReadyState copyWith({Set<String>? selection, bool? simplify}) {
    return SheetStoreReadyState(
      sheet,
      steps: steps,
      selection: selection ?? this.selection,
      simplify: simplify ?? this.simplify,
    );
  }
}

/// The [SheetStoreReadyState] the server refused while another GPU task ran.
class SheetStoreBusyState extends SheetStoreSuccessState {
  const SheetStoreBusyState(
    this.ready, {
    required this.task,
    this.cancelling = false,
  });

  final SheetStoreReadyState ready;
  final String task;
  final bool cancelling;
}
