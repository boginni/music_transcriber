import '../transcription/model_size.dart';

class LabExperimentSummaryEntity {
  final String id;
  final String name;
  final String projectTitle;
  final Duration start;
  final Duration end;
  final ModelSize isolator;
  final DateTime created;

  final int cuts;
  final int done;
  final int rated;

  const LabExperimentSummaryEntity({
    required this.id,
    required this.name,
    required this.projectTitle,
    required this.start,
    required this.end,
    required this.isolator,
    required this.created,
    required this.cuts,
    required this.done,
    required this.rated,
  });
}

class LabExperimentEntity {
  final String id;
  final String name;
  final String projectId;
  final String projectTitle;
  final Duration start;
  final Duration end;
  final ModelSize isolator;
  final String clipUrl;
  final List<LabCutEntity> cuts;

  const LabExperimentEntity({
    required this.id,
    required this.name,
    required this.projectId,
    required this.projectTitle,
    required this.start,
    required this.end,
    required this.isolator,
    required this.clipUrl,
    required this.cuts,
  });

  Duration get length => end - start;

  Iterable<LabCutEntity> get pending =>
      cuts.where((c) => c.status != LabCutStatus.done);

  List<(LabCutEntity, int)> get tree {
    final out = <(LabCutEntity, int)>[];
    final ids = {for (final c in cuts) c.id};
    void add(String? parent, int depth) {
      for (final c in cuts) {
        final root = c.parent == null || !ids.contains(c.parent);
        if (parent == null ? root : c.parent == parent) {
          out.add((c, depth));
          add(c.id, depth + 1);
        }
      }
    }

    add(null, 0);
    return out;
  }

  LabCutEntity? cut(String? id) => cuts.where((c) => c.id == id).firstOrNull;
}

enum LabCutOp {
  sam,

  removeDrums;

  static LabCutOp fromJson(Object? value) =>
      value == 'remove_drums' ? removeDrums : sam;

  String toJson() => this == removeDrums ? 'remove_drums' : 'sam';
}

enum LabCutStatus {
  pending,
  done,
  failed;

  static LabCutStatus fromJson(Object? value) => switch (value) {
    'done' => done,
    'failed' => failed,
    _ => pending,
  };
}

class LabCutEntity {
  final String id;
  final String description;
  final LabCutStatus status;

  final String? parent;
  final LabCutOp op;
  final String error;

  // 1..5; 0: not rated.
  final int rating;
  final String notes;

  final Duration took;

  final String? url;
  final LabCutMetricsEntity? metrics;

  const LabCutEntity({
    required this.id,
    required this.description,
    required this.status,
    this.parent,
    this.op = LabCutOp.sam,
    this.error = '',
    this.rating = 0,
    this.notes = '',
    this.took = Duration.zero,
    this.url,
    this.metrics,
  });
}

class LabCutMetricsEntity {
  // Loudness against the clip (0: as loud).
  final double levelDb;

  // % of the clip's energy in 40–250 Hz, 250 Hz–1 kHz, 1–4 kHz, 4–10 kHz.
  final List<double> bands;

  final String? closestId;
  final String? closestDescription;
  final double? closestCorrelation;

  const LabCutMetricsEntity({
    required this.levelDb,
    required this.bands,
    this.closestId,
    this.closestDescription,
    this.closestCorrelation,
  });

  // Nearly the same audio as another cut.
  bool get isCopy => (closestCorrelation ?? 0) >= 0.9;
}
