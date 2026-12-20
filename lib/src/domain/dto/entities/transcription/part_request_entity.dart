/// A part the user describes when isolating, cut out by its [prompt].
///
/// SAM Audio cuts out whatever matches [prompt], in any words, and MuScriptor
/// transcribes it as the instrument [label], or as any instrument when null.
class PartRequestEntity {
  final String id;
  final String name;
  final String prompt;
  final String? label;

  const PartRequestEntity({
    required this.id,
    required this.name,
    required this.prompt,
    required this.label,
  });

  /// Returns a snake_case id from [name] that isn't among [taken].
  static String idFor(String name, Iterable<String> taken) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final base = slug.isEmpty
        ? 'part'
        : slug.substring(0, slug.length.clamp(0, 30));
    final takenIds = taken.toSet();
    var id = base;

    for (var suffix = 2; takenIds.contains(id); suffix++) {
      id = '${base}_$suffix';
    }

    return id;
  }
}
