import '../transcription/model_size.dart';

/// A SAM description lab experiment in the list (see
/// docs/sam-description-lab.md).
class LabExperimentSummaryEntity {
  final String id;
  final String name;
  final String projectTitle;
  final Duration start;
  final Duration end;
  final ModelSize isolator;
  final DateTime created;

  /// Descriptions in it, extracted, rated.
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

/// A clip of a project's recording and the descriptions SAM cut out of it.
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

  /// Every cut after the one it's made from, with its depth (0: made from
  /// the clip): the tree, top to bottom.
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

/// How a cut is made from its source.
enum LabCutOp {
  /// SAM Audio cuts out its description.
  sam,

  /// Demucs takes the drum kit out.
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

/// What SAM cut out for one description, and how the user rated it.
class LabCutEntity {
  final String id;
  final String description;
  final LabCutStatus status;

  /// The cut it's made from (null: the clip).
  final String? parent;
  final LabCutOp op;
  final String error;

  /// 1..5; 0: not rated.
  final int rating;
  final String notes;

  /// Extraction time.
  final Duration took;

  /// Its audio (null until extracted).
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
  /// Loudness against the clip (0: as loud).
  final double levelDb;

  /// % of the clip's energy in 40–250 Hz, 250 Hz–1 kHz, 1–4 kHz, 4–10 kHz.
  final List<double> bands;

  /// The most similar other cut (a copy of it if near 1).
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

  /// Nearly the same audio as another cut.
  bool get isCopy => (closestCorrelation ?? 0) >= 0.9;
}

/// A new experiment.
class CreateLabExperimentParamsEntity {
  final String projectId;
  final Duration start;
  final Duration end;
  final String name;
  final ModelSize isolator;
  final List<String> descriptions;

  const CreateLabExperimentParamsEntity({
    required this.projectId,
    required this.start,
    required this.end,
    required this.isolator,
    required this.descriptions,
    this.name = '',
  });
}
