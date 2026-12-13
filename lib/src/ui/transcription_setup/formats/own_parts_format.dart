import 'dart:convert';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/part_request_entity.dart';

/// The user's own parts in a link: `[{"id", "name", "prompt", "label"}]`.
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

  /// Whatever doesn't parse is left out.
  List<PartRequestEntity> read(String? text) {
    final decodeResult = _decodeJson(text ?? '[]');
    final json = decodeResult.isSuccess ? decodeResult.success : null;

    return [
      if (json is List)
        for (final part in json)
          if (part case {
            'id': final String id,
            'name': final String name,
            'prompt': final String prompt,
          })
            PartRequestEntity(
              id: id,
              name: name,
              prompt: prompt,
              label: part['label'] is String ? part['label'] as String : null,
            ),
    ];
  }

  Result<Object?> _decodeJson(String text) {
    try {
      return Result.success(jsonDecode(text));
    } on FormatException catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
