import 'package:flutter/material.dart';

import 'mix_player.dart';

/// Transport (play/seek/bar counter) plus one mixer strip per instrument.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    required this.player,
    required this.timing,
    required this.programs,
    required this.onProgram,
    super.key,
  });

  final MixPlayer player;

  /// Server's beat grid: bpm, beatsPerBar, lead (see pipeline/engines.py).
  final Map<String, dynamic> timing;

  /// General MIDI program -> instrument name, as offered by the server.
  final Map<int, String> programs;
  final Future<void> Function(MixTrack track, int program) onProgram;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final len = player.length;
        final pos = player.position;
        // The sheet is 4/4 at the detected tempo, so this matches its bars.
        final bpm = (timing['bpm'] as num).toDouble();
        final beatsPerBar = timing['beatsPerBar'] as int;
        final lead = (timing['lead'] as num).toDouble();
        final barSeconds = beatsPerBar * 60 / bpm;
        final t = player.audiblePositionSeconds;
        final bar = ((t + lead) / barSeconds).floor() + 1;
        final loading = player.tracks.any((t) => t.loading);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton.filled(
                    iconSize: 32,
                    onPressed: len == Duration.zero
                        ? null
                        : player.playing
                        ? player.pause
                        : player.play,
                    icon: Icon(
                      player.playing ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${_fmt(pos)} / ${_fmt(len)}'),
                  Expanded(
                    child: Slider(
                      value: pos.inMilliseconds
                          .clamp(0, len.inMilliseconds)
                          .toDouble(),
                      max: len.inMilliseconds.toDouble().clamp(
                        1,
                        double.infinity,
                      ),
                      onChanged: len == Duration.zero
                          ? null
                          : (v) => player.seek(
                              Duration(milliseconds: v.round()),
                            ),
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: Text(
                      'Bar $bar',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (loading)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              if (player.error != null)
                Text(
                  player.error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in player.tracks)
                    _TrackStrip(
                      track: t,
                      player: player,
                      programs: programs,
                      onProgram: onProgram,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

class _TrackStrip extends StatelessWidget {
  const _TrackStrip({
    required this.track,
    required this.player,
    required this.programs,
    required this.onProgram,
  });

  final MixTrack track;
  final MixPlayer player;
  final Map<int, String> programs;
  final Future<void> Function(MixTrack track, int program) onProgram;

  @override
  Widget build(BuildContext context) {
    final hasSynth = track.synthUrl != null;
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: 290,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(track.name, style: Theme.of(context).textTheme.titleSmall),
              SegmentedButton<TrackSource>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  const ButtonSegment(
                    value: TrackSource.off,
                    label: Text('Off'),
                  ),
                  if (hasSynth)
                    const ButtonSegment(
                      value: TrackSource.synth,
                      label: Text('Synth'),
                      tooltip: 'Play the transcribed notes',
                    ),
                  if (track.originalUrl != null)
                    const ButtonSegment(
                      value: TrackSource.original,
                      label: Text('Original'),
                      tooltip: 'Play the real recording',
                    ),
                ],
                selected: {track.source},
                onSelectionChanged: (s) => player.setSource(track, s.first),
              ),
              if (hasSynth)
                DropdownButton<int>(
                  isExpanded: true,
                  isDense: true,
                  value: programs.containsKey(track.program)
                      ? track.program
                      : null,
                  hint: const Text('Instrument'),
                  onChanged: track.loading
                      ? null
                      : (p) {
                          if (p != null && p != track.program) {
                            onProgram(track, p);
                          }
                        },
                  items: [
                    for (final e in programs.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                ),
              Row(
                children: [
                  const Icon(Icons.volume_up, size: 18),
                  Expanded(
                    child: Slider(
                      value: track.volume,
                      onChanged: (v) => player.setVolume(track, v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
