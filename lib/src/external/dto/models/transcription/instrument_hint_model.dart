import '../../../../domain/dto/entities/transcription/instrument_hint_entity.dart';

class InstrumentHintModel extends InstrumentHintEntity {
  const InstrumentHintModel({required super.id, required super.name});

  factory InstrumentHintModel.fromJson(Map<String, dynamic> json) {
    return InstrumentHintModel(
      id: json['id'] as String,
      name: json['name'] as String,
    );
  }
}
