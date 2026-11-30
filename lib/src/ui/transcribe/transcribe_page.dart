import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../domain/environment.dart';
import 'mix_player.dart';
import 'player_panel.dart';
import 'score_follow.dart';

/// Instruments the server can separate (Demucs) and put on their own staff,
/// in score order.
const _instruments = {
  'vocals': 'Vocals (melody)',
  'other': 'Synth / Other',
  'guitar': 'Guitar',
  'piano': 'Piano',
  'bass': 'Bass',
};

/// Proof of concept: pick an audio file, send it to the local transcription
/// server and show the rendered sheet music pages.
class TranscribePage extends StatefulWidget {
  const TranscribePage({super.key});

  @override
  State<TranscribePage> createState() => _TranscribePageState();
}

class _TranscribePageState extends State<TranscribePage> {
  final _dio = Dio(
    BaseOptions(
      baseUrl: Environment.transcriberUrl,
      receiveTimeout: const Duration(minutes: 10),
    ),
  );

  bool _loading = false;
  XFile? _file;
  String? _error;
  Map<String, dynamic>? _result;
  final Set<String> _selected = {..._instruments.keys};
  bool _simplify = true;
  MixPlayer? _player;
  FollowData? _follow;
  final _scroll = ScrollController();
  final _viewportKey = GlobalKey();
  List<GlobalKey> _pageKeys = const [];
  (int, double)? _followedSystem;

  @override
  void dispose() {
    _player?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// While playing, keeps the line of music under the cursor in view.
  void _autoScroll() {
    final player = _player;
    final follow = _follow;
    if (player == null || follow == null || !player.playing) return;
    final cursor = follow.cursorAt(player.audiblePositionSeconds);
    if (cursor == null || cursor.system == _followedSystem) return;
    _followedSystem = cursor.system;

    final pageBox =
        _pageKeys[cursor.page].currentContext?.findRenderObject() as RenderBox?;
    final viewBox =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (pageBox == null || viewBox == null || !_scroll.hasClients) {
      // Page not built yet (far away in the list): jump roughly there first.
      if (_scroll.hasClients) {
        _scroll.jumpTo(
          (_scroll.position.maxScrollExtent * cursor.page / _pageKeys.length)
              .clamp(0, _scroll.position.maxScrollExtent),
        );
        _followedSystem = null; // retry precisely on the next tick
      }
      return;
    }
    final pageTop = pageBox.localToGlobal(Offset.zero, ancestor: viewBox).dy;
    final systemTop = pageTop + cursor.top * pageBox.size.height;
    final target = (_scroll.offset + systemTop - 24).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  void _setUpPlayer(Map<String, dynamic> result) {
    final parts = (result['parts'] as List).cast<Map<String, dynamic>>();
    final player = MixPlayer(_dio, [
      for (final p in parts)
        MixTrack(
          id: p['stem'] as String,
          name: p['name'] as String,
          originalUrl: p['audio'] as String,
          synthUrl: p['synth'] as String,
          program: p['program'] as int,
        ),
      MixTrack(
        id: 'drums',
        name: 'Drums (original only)',
        originalUrl: result['drums'] as String,
        source: TrackSource.off,
      ),
    ]);
    _player = player;
    _follow = FollowData.fromJson(result['follow'] as Map<String, dynamic>);
    _pageKeys = [for (final _ in result['pages'] as List) GlobalKey()];
    _followedSystem = null;
    player
      ..addListener(_autoScroll)
      ..loadActive();
  }

  Future<void> _changeInstrument(MixTrack track, int program) async {
    final player = _player;
    final jobId = _result?['id'];
    if (player == null || jobId == null) return;
    player.setLoading(track, true);
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/jobs/$jobId/instrument',
        data: FormData.fromMap({'stem': track.id, 'program': program}),
      );
      await player.replaceSynth(track, res.data!['synth'] as String, program);
    } on DioException catch (e) {
      player.error = 'Could not change instrument: ${e.message}';
      player.setLoading(track, false);
    }
  }

  Future<void> _pickFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Audio',
          extensions: ['mp3', 'wav', 'flac', 'ogg', 'm4a'],
        ),
      ],
    );
    if (file == null) return;
    setState(() => _file = file);
    await _transcribe();
  }

  Future<void> _transcribe() async {
    final file = _file;
    if (file == null || _selected.isEmpty) return;

    _player?.dispose();
    setState(() {
      _player = null;
      _follow = null;
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/transcribe',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(file.path, filename: file.name),
          // Keep score order regardless of click order.
          'instruments': _instruments.keys.where(_selected.contains).join(','),
          'simplify': _simplify.toString(),
        }),
      );
      setState(() {
        _result = response.data;
        _setUpPlayer(response.data!);
      });
    } on DioException catch (e) {
      setState(() {
        _error =
            e.response?.data?.toString() ??
            '${e.message}\n\nIs the server running at ${Environment.transcriberUrl}?';
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  // Opens the stem in the system's default player for http audio.
  void _listen(String path) =>
      Process.run('xdg-open', ['${Environment.transcriberUrl}$path']);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Transcriber (POC)'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _loading ? null : _pickFile,
              icon: const Icon(Icons.library_music),
              label: const Text('Pick audio file'),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _OptionsBar(
            selected: _selected,
            simplify: _simplify,
            enabled: !_loading,
            canRerun: _file != null && _selected.isNotEmpty,
            onToggle: (stem, on) => setState(
              () => on ? _selected.add(stem) : _selected.remove(stem),
            ),
            onSimplify: (v) => setState(() => _simplify = v),
            onRerun: _transcribe,
          ),
          const Divider(height: 1),
          if (_player case final player? when !_loading) ...[
            PlayerPanel(
              player: player,
              bpm: (_result!['bpm'] as num).toDouble(),
              programs: {
                for (final e in (_result!['programs'] as Map).entries)
                  int.parse(e.key as String): e.value as String,
              },
              onProgram: _changeInstrument,
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: KeyedSubtree(key: _viewportKey, child: _body(context)),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            const CircularProgressIndicator(),
            Text('Transcribing ${_file?.name}...'),
            const Text('(separating instruments, then transcribing each one)'),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    final result = _result;
    if (result == null) {
      return const Center(
        child: Text(
          'Pick the instruments above, then an MP3.\n'
          'Tip: only "Vocals" gives you just the melody.',
          textAlign: TextAlign.center,
        ),
      );
    }

    const base = Environment.transcriberUrl;
    final pages = (result['pages'] as List).cast<String>();
    final parts = (result['parts'] as List).cast<Map<String, dynamic>>();
    final skipped = (result['skipped'] as List).cast<Map<String, dynamic>>();

    final player = _player;
    final follow = _follow;
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      children: [
        SelectableText(
          '${_file?.name} — ~${result['bpm']} BPM, ${result['key']}\n'
          'MIDI: $base${result['midi']}\n'
          'MusicXML (open in MuseScore): $base${result['musicxml']}\n'
          'Tip: click anywhere on the sheet to play from there.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in parts)
              Chip(label: Text('${p['name']} · ${p['notes']} notes')),
            for (final s in skipped)
              ActionChip(
                avatar: const Icon(Icons.block, size: 18),
                label: Text(
                  '${_instruments[s['stem']]}: skipped (${s['reason']})',
                ),
                tooltip: 'Listen anyway',
                onPressed: () => _listen(s['audio'] as String),
              ),
          ],
        ),
        const SizedBox(height: 16),
        for (final (i, page) in pages.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Material(
                  key: i < _pageKeys.length ? _pageKeys[i] : null,
                  elevation: 2,
                  child: player != null && follow != null
                      ? FollowedPage(
                          imageUrl: '$base$page',
                          pageIndex: i,
                          follow: follow,
                          player: player,
                        )
                      : Image.network('$base$page'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _OptionsBar extends StatelessWidget {
  const _OptionsBar({
    required this.selected,
    required this.simplify,
    required this.enabled,
    required this.canRerun,
    required this.onToggle,
    required this.onSimplify,
    required this.onRerun,
  });

  final Set<String> selected;
  final bool simplify;
  final bool enabled;
  final bool canRerun;
  final void Function(String stem, bool on) onToggle;
  final ValueChanged<bool> onSimplify;
  final VoidCallback onRerun;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Instruments:'),
          for (final e in _instruments.entries)
            FilterChip(
              label: Text(e.value),
              selected: selected.contains(e.key),
              onSelected: enabled ? (on) => onToggle(e.key, on) : null,
            ),
          const SizedBox(width: 16),
          const Text('Simplify'),
          Switch(value: simplify, onChanged: enabled ? onSimplify : null),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: enabled && canRerun ? onRerun : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Re-run with these options'),
          ),
        ],
      ),
    );
  }
}
