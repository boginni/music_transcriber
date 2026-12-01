import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../domain/environment.dart';
import 'mix_player.dart';
import 'library_list.dart';
import 'player_panel.dart';
import 'score_follow.dart';

/// Transcription engines the server offers.
const _engines = {
  'muscriptor': 'MuScriptor (2026, any instruments)',
  'piano': 'Piano model (2020, piano only)',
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
      receiveTimeout: const Duration(minutes: 30),
    ),
  );

  // Transcription options (applied when a file is transcribed).
  String _engine = 'muscriptor';
  bool _separate = false;
  bool _fast = false;

  /// MuScriptor raw only: instruments the song contains (empty = detect any).
  final Set<String> _hints = {};

  /// MuScriptor's instrument labels, from the server: id -> display name.
  Map<String, String> _instrumentChoices = const {};

  @override
  void initState() {
    super.initState();
    _dio
        .get<List<dynamic>>('/instruments')
        .then((res) {
          if (!mounted) return;
          setState(() {
            _instrumentChoices = {
              for (final i in res.data!.cast<Map<String, dynamic>>())
                i['id'] as String: i['name'] as String,
            };
          });
        })
        .catchError((Object _) {}); // server not up yet: picker stays hidden
  }

  // Sheet options (applied by "Update sheet", no re-transcription).
  final Set<String> _selection = {};
  bool _simplify = true;

  bool _loading = false;
  bool _rescoring = false;
  XFile? _file;

  /// Title of what's being transcribed or shown (file name or saved title).
  String? _title;
  int _libraryRevision = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String? _error;
  Map<String, dynamic>? _result;
  MixPlayer? _player;
  FollowData? _follow;
  final _scroll = ScrollController();
  final _viewportKey = GlobalKey();
  List<GlobalKey> _pageKeys = const [];
  (int, double)? _followedSystem;

  bool get _busy => _loading || _rescoring;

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

  List<Map<String, dynamic>> get _parts =>
      ((_result?['parts'] as List?) ?? const []).cast<Map<String, dynamic>>();

  /// Shows a (new) server result: sheet, sheet options and the player.
  void _show(Map<String, dynamic> result, {Duration? keepPosition}) {
    _player?.dispose();
    _result = result;
    _selection
      ..clear()
      ..addAll([
        for (final p in _parts)
          if (p['included'] == true) p['id'] as String,
      ]);
    _simplify = result['simplify'] as bool;

    final player = MixPlayer(_dio, [
      for (final p in _parts)
        if (p['included'] == true)
          MixTrack(
            id: p['id'] as String,
            name: p['name'] as String,
            originalUrl: p['original'] as String?,
            synthUrl: p['synth'] as String,
            program: p['program'] as int,
          ),
      MixTrack(
        id: 'mix',
        name: 'Full recording',
        originalUrl: result['mix'] as String,
        source: TrackSource.off,
      ),
      if (result['drums'] case final String drums)
        MixTrack(
          id: 'drums',
          name: 'Drums',
          originalUrl: drums,
          source: TrackSource.off,
        ),
    ]);
    _player = player;
    _follow = FollowData.fromJson(result['follow'] as Map<String, dynamic>);
    _pageKeys = [for (final _ in result['pages'] as List) GlobalKey()];
    _followedSystem = null;
    player.addListener(_autoScroll);
    player.loadActive().then((_) {
      if (keepPosition != null) player.seek(keepPosition);
    });
  }

  Future<void> _changeInstrument(MixTrack track, int program) async {
    final player = _player;
    final jobId = _result?['id'];
    if (player == null || jobId == null) return;
    player.setLoading(track, true);
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/jobs/$jobId/instrument',
        data: FormData.fromMap({'part': track.id, 'program': program}),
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
    setState(() {
      _file = file;
      _title = file.name;
    });
    await _transcribe(reuseSaved: false);
  }

  /// Reopens a saved transcription from the library (instant, no AI).
  Future<void> _open(String jobId) async {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    _player?.dispose();
    setState(() {
      _player = null;
      _follow = null;
      _result = null;
      _error = null;
      _file = null;
      _rescoring = true;
    });
    try {
      final res = await _dio.get<Map<String, dynamic>>('/jobs/$jobId');
      setState(() {
        _title = res.data!['title'] as String;
        _show(res.data!);
      });
    } on DioException catch (e) {
      setState(() => _error = _errorText(e));
    } finally {
      setState(() => _rescoring = false);
    }
  }

  void _onDeleted(String jobId) {
    if (_result?['id'] != jobId) return;
    _player?.dispose();
    setState(() {
      _player = null;
      _follow = null;
      _result = null;
    });
  }

  String _errorText(DioException e) =>
      e.response?.data?.toString() ??
      '${e.message}\n\nIs the server running at ${Environment.transcriberUrl}?';

  /// Transcribes with the current engine options. With [reuseSaved] (the
  /// "Transcribe again" button) the server reuses the shown job's recording
  /// instead of uploading the file again.
  Future<void> _transcribe({bool reuseSaved = true}) async {
    final file = _file;
    final savedId = reuseSaved ? (_result?['id'] as String?) : null;
    if (file == null && savedId == null) return;

    _player?.dispose();
    setState(() {
      _player = null;
      _follow = null;
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      final options = {
        'engine': _engine,
        'separate': _separate.toString(),
        'simplify': _simplify.toString(),
        'fast': _fast.toString(),
        if (_engine == 'muscriptor' && !_separate)
          'instruments': _hints.join(','),
      };
      final response = savedId != null
          ? await _dio.post<Map<String, dynamic>>(
              '/jobs/$savedId/transcribe',
              data: FormData.fromMap(options),
            )
          : await _dio.post<Map<String, dynamic>>(
              '/transcribe',
              data: FormData.fromMap({
                'file': await MultipartFile.fromFile(
                  file!.path,
                  filename: file.name,
                ),
                ...options,
              }),
            );
      setState(() {
        _show(response.data!);
        _libraryRevision++;
      });
    } on DioException catch (e) {
      setState(() => _error = _errorText(e));
    } finally {
      setState(() => _loading = false);
    }
  }

  /// Rebuilds the sheet from the saved notes (no AI, takes seconds).
  Future<void> _rescore() async {
    final jobId = _result?['id'];
    if (jobId == null || _selection.isEmpty) return;
    final position = _player?.position;
    _player?.pause();
    setState(() => _rescoring = true);
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/jobs/$jobId/score',
        data: FormData.fromMap({
          // Keep score order regardless of click order.
          'parts': [
            for (final p in _parts)
              if (_selection.contains(p['id'])) p['id'],
          ].join(','),
          'simplify': _simplify.toString(),
        }),
      );
      setState(() => _show(response.data!, keepPosition: position));
    } on DioException catch (e) {
      setState(() => _error = _errorText(e));
    } finally {
      setState(() => _rescoring = false);
    }
  }

  bool get _sheetOptionsChanged {
    final result = _result;
    if (result == null) return false;
    final included = {
      for (final p in _parts)
        if (p['included'] == true) p['id'],
    };
    return _simplify != result['simplify'] ||
        included.length != _selection.length ||
        !included.containsAll(_selection);
  }

  // Opens audio in the system's default player.
  void _listen(String path) =>
      Process.run('xdg-open', ['${Environment.transcriberUrl}$path']);

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        width: 420,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Saved scores',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: LibraryList(
                  dio: _dio,
                  revision: _libraryRevision,
                  currentId: result?['id'] as String?,
                  onOpen: _open,
                  onDeleted: _onDeleted,
                ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: const Text('Music Transcriber (POC)'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _busy ? null : _pickFile,
              icon: const Icon(Icons.library_music),
              label: const Text('Pick audio file'),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TranscribeOptionsBar(
            engine: _engine,
            separate: _separate,
            fast: _fast,
            hints: _hints,
            instrumentChoices: _instrumentChoices,
            onHint: (id, on) =>
                setState(() => on ? _hints.add(id) : _hints.remove(id)),
            onClearHints: () => setState(_hints.clear),
            enabled: !_busy,
            canRerun: _file != null || result != null,
            onEngine: (v) => setState(() => _engine = v),
            onSeparate: (v) => setState(() => _separate = v),
            onFast: (v) => setState(() => _fast = v),
            onRerun: _transcribe,
          ),
          if (result != null && !_loading) ...[
            const Divider(height: 1),
            _SheetOptionsBar(
              parts: _parts,
              selection: _selection,
              simplify: _simplify,
              enabled: !_busy,
              changed: _sheetOptionsChanged,
              rescoring: _rescoring,
              onToggle: (id, on) => setState(
                () => on ? _selection.add(id) : _selection.remove(id),
              ),
              onSimplify: (v) => setState(() => _simplify = v),
              onApply: _rescore,
            ),
          ],
          const Divider(height: 1),
          if (_player case final player? when !_busy) ...[
            PlayerPanel(
              player: player,
              timing: result!['timing'] as Map<String, dynamic>,
              programs: {
                for (final e in (result['programs'] as Map).entries)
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
    if (_busy) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            const CircularProgressIndicator(),
            if (_rescoring)
              const Text('Loading the sheet...')
            else ...[
              Text('Transcribing $_title...'),
              Text(
                [
                  if (_separate) 'separating instruments',
                  if (_engine == 'muscriptor')
                    'MuScriptor: about ${_fast ? 15 : 35} s per minute '
                        'of busy music'
                  else
                    'piano model: a few seconds',
                ].join(', then '),
              ),
            ],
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
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 24),
              const Text(
                'Choose an engine above, then pick a recording.\n'
                'Leave "Separate instruments first" off to give the engine '
                'the raw recording (best for solo pieces).',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Text(
                'Or reopen a saved score',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Flexible(
                child: LibraryList(
                  dio: _dio,
                  revision: _libraryRevision,
                  onOpen: _open,
                ),
              ),
            ],
          ),
        ),
      );
    }

    const base = Environment.transcriberUrl;
    final pages = (result['pages'] as List).cast<String>();
    final skipped = (result['skipped'] as List).cast<Map<String, dynamic>>();
    final timing = result['timing'] as Map<String, dynamic>;

    final player = _player;
    final follow = _follow;
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      children: [
        SelectableText(
          '$_title — ${_engines[result['engine']]}'
          '${result['separated'] == true ? ', separated' : ', raw'}\n'
          '~${timing['bpm']} BPM'
          '${timing['steady'] == true ? '' : ' (tempo varies)'}, '
          '${timing['beatsPerBar']}/4, ${result['key']}\n'
          'MIDI: $base${result['midi']}\n'
          'MusicXML (open in MuseScore): $base${result['musicxml']}\n'
          'Tip: click anywhere on the sheet to play from there.',
        ),
        if (skipped.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in skipped)
                ActionChip(
                  avatar: const Icon(Icons.block, size: 18),
                  label: Text('${s['name']}: skipped (${s['reason']})'),
                  tooltip: s['original'] != null ? 'Listen anyway' : null,
                  onPressed: s['original'] != null
                      ? () => _listen(s['original'] as String)
                      : null,
                ),
            ],
          ),
        ],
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

class _TranscribeOptionsBar extends StatelessWidget {
  const _TranscribeOptionsBar({
    required this.engine,
    required this.separate,
    required this.fast,
    required this.enabled,
    required this.canRerun,
    required this.onEngine,
    required this.onSeparate,
    required this.onFast,
    required this.hints,
    required this.instrumentChoices,
    required this.onHint,
    required this.onClearHints,
    required this.onRerun,
  });

  final String engine;
  final bool separate;
  final bool fast;
  final ValueChanged<bool> onFast;
  final Set<String> hints;
  final Map<String, String> instrumentChoices;
  final void Function(String id, bool on) onHint;
  final VoidCallback onClearHints;

  String get _hintLabel {
    if (hints.isEmpty) return 'Instruments: auto-detect';
    final names = [
      for (final e in instrumentChoices.entries)
        if (hints.contains(e.key)) e.value,
    ];
    return names.length <= 3
        ? 'Instruments: ${names.join(', ')}'
        : 'Instruments: ${names.take(2).join(', ')} +${names.length - 2}';
  }

  final bool enabled;
  final bool canRerun;
  final ValueChanged<String> onEngine;
  final ValueChanged<bool> onSeparate;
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
          const Text('Engine:'),
          DropdownButton<String>(
            value: engine,
            onChanged: enabled ? (v) => onEngine(v!) : null,
            items: [
              for (final e in _engines.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
          ),
          const SizedBox(width: 16),
          Tooltip(
            message:
                'Off: the engine hears the raw recording.\n'
                'On: Demucs splits it into vocals/guitar/piano/bass/other '
                'first and each is transcribed on its own.',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Separate instruments first'),
                Switch(
                  value: separate,
                  onChanged: enabled ? onSeparate : null,
                ),
              ],
            ),
          ),
          if (engine == 'muscriptor' &&
              !separate &&
              instrumentChoices.isNotEmpty)
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  leadingIcon: const Icon(Icons.auto_awesome),
                  onPressed: onClearHints,
                  child: const Text('Auto-detect (any instrument)'),
                ),
                const Divider(height: 1),
                for (final e in instrumentChoices.entries)
                  CheckboxMenuButton(
                    value: hints.contains(e.key),
                    closeOnActivate: false,
                    onChanged: (on) => onHint(e.key, on ?? false),
                    child: Text(e.value),
                  ),
              ],
              builder: (context, controller, _) => Tooltip(
                message:
                    'Tell MuScriptor which instruments the song has. '
                    'It often hears a part but labels it inconsistently '
                    '(a synth as strings, guitar or bass); naming the '
                    'instruments puts those notes on the right staff.',
                child: OutlinedButton.icon(
                  onPressed: enabled
                      ? () => controller.isOpen
                            ? controller.close()
                            : controller.open()
                      : null,
                  icon: const Icon(Icons.piano),
                  label: Text(_hintLabel),
                ),
              ),
            ),
          if (engine == 'muscriptor')
            Tooltip(
              message:
                  'Transcribes 4 chunks at once: ~2.5x faster, slightly '
                  'worse where the 5-second chunks meet.',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Fast mode'),
                  Switch(value: fast, onChanged: enabled ? onFast : null),
                ],
              ),
            ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: enabled && canRerun ? onRerun : null,
            icon: const Icon(Icons.refresh),
            label: const Text('Transcribe again'),
          ),
        ],
      ),
    );
  }
}

class _SheetOptionsBar extends StatelessWidget {
  const _SheetOptionsBar({
    required this.parts,
    required this.selection,
    required this.simplify,
    required this.enabled,
    required this.changed,
    required this.rescoring,
    required this.onToggle,
    required this.onSimplify,
    required this.onApply,
  });

  final List<Map<String, dynamic>> parts;
  final Set<String> selection;
  final bool simplify;
  final bool enabled;
  final bool changed;
  final bool rescoring;
  final void Function(String id, bool on) onToggle;
  final ValueChanged<bool> onSimplify;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('On the sheet:'),
          for (final p in parts)
            FilterChip(
              label: Text('${p['name']} · ${p['notes']}'),
              tooltip: '${p['notes']} notes detected',
              selected: selection.contains(p['id']),
              onSelected: enabled
                  ? (on) => onToggle(p['id'] as String, on)
                  : null,
            ),
          const SizedBox(width: 16),
          const Text('Simplify'),
          Switch(value: simplify, onChanged: enabled ? onSimplify : null),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: enabled && changed && selection.isNotEmpty
                ? onApply
                : null,
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('Update sheet'),
          ),
        ],
      ),
    );
  }
}
