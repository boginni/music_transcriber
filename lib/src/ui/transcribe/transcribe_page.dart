import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../domain/environment.dart';

/// Which part of the song the server isolates (Demucs) before transcribing.
const _stems = {
  'piano': 'Piano',
  'vocals': 'Vocals (melody)',
  'guitar': 'Guitar',
  'bass': 'Bass',
  'other': 'Other (synths, etc.)',
  'no_drums': 'Everything except drums',
  'full': 'Full mix (no separation)',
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
  String? _fileName;
  String? _error;
  Map<String, dynamic>? _result;
  String _stem = 'piano';
  bool _simplify = true;

  Future<void> _pickAndTranscribe() async {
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
      _loading = true;
      _fileName = file.name;
      _error = null;
      _result = null;
    });

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/transcribe',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(file.path, filename: file.name),
          'stem': _stem,
          'simplify': _simplify.toString(),
        }),
      );
      setState(() => _result = response.data);
    } on DioException catch (e) {
      setState(() {
        _error = e.response?.data?.toString() ??
            '${e.message}\n\nIs the server running at ${Environment.transcriberUrl}?';
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final pages = (result?['pages'] as List?)?.cast<String>() ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Transcriber (POC)'),
        actions: [
          const Text('Transcribe: '),
          DropdownButton<String>(
            value: _stem,
            onChanged: _loading ? null : (v) => setState(() => _stem = v!),
            items: [
              for (final e in _stems.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
          ),
          const SizedBox(width: 16),
          const Text('Simplify'),
          Switch(
            value: _simplify,
            onChanged: _loading ? null : (v) => setState(() => _simplify = v),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _loading ? null : _pickAndTranscribe,
              icon: const Icon(Icons.library_music),
              label: const Text('Pick audio file'),
            ),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (_loading) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  const CircularProgressIndicator(),
                  Text('Transcribing $_fileName...'),
                  if (_stem != 'full')
                    const Text('(separating instruments first, ~30s)'),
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
          if (result == null) {
            return const Center(
              child: Text('Pick an MP3 to turn it into sheet music.'),
            );
          }
          const base = Environment.transcriberUrl;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SelectableText(
                '$_fileName — ${_stems[result['stem']]}: '
                '${result['noteCount']} notes, ~${result['bpm']} BPM, '
                '${result['key']}\n'
                'MIDI: $base${result['midi']}\n'
                'MusicXML: $base${result['musicxml']}',
              ),
              if (result['stemAudio'] != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    // Opens in the system's default player for http audio.
                    onPressed: () => Process.run(
                      'xdg-open',
                      ['$base${result['stemAudio']}'],
                    ),
                    icon: const Icon(Icons.headphones),
                    label: const Text('Listen to the isolated stem'),
                  ),
                ),
              const SizedBox(height: 16),
              for (final page in pages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Material(
                        elevation: 2,
                        child: Image.network('$base$page'),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
