import '../transcription/model_size_enum.dart';
import 'lab_cut_op_enum.dart';
import 'lab_cut_status_enum.dart';

class LabExperimentSummaryEntity {
  final String id;
  final String name;
  final String projectTitle;
  final Duration start;
  final Duration end;
  final ModelSizeEnum isolator;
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
  final ModelSizeEnum isolator;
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
      cuts.where((c) => c.status != LabCutStatusEnum.done);

  List<LabCutBranchEntity> get tree {
    final branches = <LabCutBranchEntity>[];
    final ids = {for (final cut in cuts) cut.id};

    void add(String? parent, int depth) {
      for (final cut in cuts) {
        final isRoot = cut.parent == null || !ids.contains(cut.parent);

        if (parent == null ? isRoot : cut.parent == parent) {
          branches.add(LabCutBranchEntity(cut: cut, depth: depth));
          add(cut.id, depth + 1);
        }
      }
    }

    add(null, 0);

    return branches;
  }

  LabCutEntity? cut(String? id) => cuts.where((c) => c.id == id).firstOrNull;
}

class LabCutEntity {
  final String id;
  final String description;
  final LabCutStatusEnum status;

  final String? parent;
  final LabCutOpEnum op;
  final String error;

  /// The [LabCutEntity]'s stars, 1 to 5, or 0 when unrated.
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
    this.op = LabCutOpEnum.sam,
    this.error = '',
    this.rating = 0,
    this.notes = '',
    this.took = Duration.zero,
    this.url,
    this.metrics,
  });
}

class LabCutMetricsEntity {
  /// The [LabCutEntity]'s loudness against the clip, 0 meaning as loud.
  final double levelDb;

  /// The percent of the clip's energy per band in this [LabCutEntity].
  ///
  /// MEASURED: by the server in 40–250 Hz, 250 Hz–1 kHz, 1–4 kHz and 4–10 kHz.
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

  /// Whether this [LabCutEntity] is nearly the same audio as another cut.
  bool get isCopy => (closestCorrelation ?? 0) >= 0.9;
}

/// A [LabCutEntity] in the tree of cuts made from one another.
class LabCutBranchEntity {
  final LabCutEntity cut;
  final int depth;

  const LabCutBranchEntity({required this.cut, required this.depth});
}
