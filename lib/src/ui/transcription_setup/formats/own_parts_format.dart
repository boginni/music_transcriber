import 'dart:convert';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/part_request_entity.dart';

/// The format of [PartRequestEntity] lists in a link.
///
/// ```json
/// [{"id": "…", "name": "…", "prompt": "…", "label": "…"}]
/// ```
class OwnPartsFormat {
  const OwnPartsFormat();

  String write(List<PartRequestEntity> parts) => jsonEncode([
    for (final part in parts)
      {
        'id': part.id,
        'name': part.name,
        'prompt': part.prompt,
        'label': part.label,
      },
  ]);

  /// Reads the parts in [text], leaving out whatever doesn't parse.
  List<PartRequestEntity> read(String? text) {
    final decodeResult = _decodeJson(text ?? '[]');
    final json = decodeResult.isSuccess ? decodeResult.success : null;

    if (json is! List) {
      return const [];
    }

    return json.map(_partFrom).nonNulls.toList();
  }

  PartRequestEntity? _partFrom(Object? part) {
    if (part case {
      'id': final String id,
      'name': final String name,
      'prompt': final String prompt,
    }) {
      final label = part['label'];

      return PartRequestEntity(
        id: id,
        name: name,
        prompt: prompt,
        label: label is String ? label : null,
      );
    }

    return null;
  }

  Result<Object?> _decodeJson(String text) {
    try {
      return Result.success(jsonDecode(text));
    } on FormatException catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
