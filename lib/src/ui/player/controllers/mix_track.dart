import 'dart:typed_data';

enum TrackSource { off, synth, original }

class MixTrack {
  static const mixId = 'mix';
  static const drumsId = 'drums';

  final String id;
  final String name;
  final String? originalUrl;
  // Flat triples: start_s, end_s, midi. null: a recording-only track.
  final Float64List? notes;
  final int? program;
  final TrackSource source;
  final double volume;
  final bool loading;
  final Map<TrackSource, Int16List> pcm;
  final double synthSpeed;
  final bool percussion;

  const MixTrack({
    required this.id,
    required this.name,
    this.originalUrl,
    this.notes,
    this.program,
    this.source = TrackSource.synth,
    this.volume = 0.8,
    this.loading = false,
    this.pcm = const {},
    this.synthSpeed = 1,
    this.percussion = false,
  });

  bool get hasSynth => notes != null;

  // Recordings would need time-stretching (and lose quality) to play at
  // another speed, so they go silent; the synth is rendered at the speed.
  Int16List? activePcmAt(double speed) =>
      source == TrackSource.original && speed != 1 ? null : pcm[source];

  bool silencedAt(double speed) =>
      source == TrackSource.original && speed != 1 && originalUrl != null;

  MixTrack copyWith({
    int? program,
    TrackSource? source,
    double? volume,
    bool? loading,
    Map<TrackSource, Int16List>? pcm,
    double? synthSpeed,
  }) {
    return MixTrack(
      id: id,
      name: name,
      originalUrl: originalUrl,
      notes: notes,
      program: program ?? this.program,
      source: source ?? this.source,
      volume: volume ?? this.volume,
      loading: loading ?? this.loading,
      pcm: pcm ?? this.pcm,
      synthSpeed: synthSpeed ?? this.synthSpeed,
      percussion: percussion,
    );
  }

  MixTrack withPcm(TrackSource source, Int16List data) =>
      copyWith(pcm: {...pcm, source: data});

  MixTrack withoutPcm(TrackSource source) =>
      copyWith(pcm: {...pcm}..remove(source));
}
