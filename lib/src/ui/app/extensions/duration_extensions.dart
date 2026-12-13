extension DurationFormatting on Duration {
  String get clipTime {
    final tenths = (inMilliseconds / 100).round();
    final minutes = tenths ~/ 600;
    final seconds = (tenths % 600) / 10;

    return '$minutes:${seconds.toStringAsFixed(1).padLeft(4, '0')}';
  }

  String get clockTime {
    final hours = inHours;
    final minutes = inMinutes.remainder(60);
    final seconds = inSeconds.remainder(60).toString().padLeft(2, '0');

    return hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds'
        : '$minutes:$seconds';
  }
}
