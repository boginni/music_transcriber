import '../../../../domain/dto/entities/transcription/timing_entity.dart';

class TimingModel extends TimingEntity {
  const TimingModel({
    required super.bpm,
    required super.beatsPerBar,
    required super.lead,
    required super.steady,
  });

  factory TimingModel.fromJson(Map<String, dynamic> json) {
    return TimingModel(
      bpm: (json['bpm'] as num).toDouble(),
      beatsPerBar: json['beatsPerBar'] as int,
      lead: (json['lead'] as num).toDouble(),
      steady: json['steady'] as bool? ?? true,
    );
  }
}
