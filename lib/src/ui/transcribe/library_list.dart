import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Saved transcriptions on the server (`GET /jobs`), newest first.
/// Tap one to reopen it instantly; the bin deletes it (after confirming).
class LibraryList extends StatefulWidget {
  const LibraryList({
    required this.dio,
    required this.onOpen,
    required this.revision,
    this.currentId,
    this.onDeleted,
    super.key,
  });

  final Dio dio;
  final ValueChanged<String> onOpen;

  /// Bump to make the list reload (e.g. after a new transcription).
  final int revision;
  final String? currentId;
  final ValueChanged<String>? onDeleted;

  @override
  State<LibraryList> createState() => _LibraryListState();
}

class _LibraryListState extends State<LibraryList> {
  List<Map<String, dynamic>>? _jobs;
  String? _error;

  static const _engineNames = {
    'muscriptor': 'MuScriptor',
    'piano': 'Piano model',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LibraryList old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision) _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.dio.get<List<dynamic>>('/jobs');
      if (!mounted) return;
      setState(() {
        _jobs = res.data!.cast<Map<String, dynamic>>();
        _error = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not load saved scores: ${e.message}');
    }
  }

  Future<void> _delete(Map<String, dynamic> job) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this score?'),
        content: Text(
          '"${job['title']}" and its audio will be removed from the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final id = job['id'] as String;
    try {
      await widget.dio.delete<void>('/jobs/$id');
      widget.onDeleted?.call(id);
    } on DioException catch (e) {
      if (mounted) setState(() => _error = 'Could not delete: ${e.message}');
    }
    await _load();
  }

  String _subtitle(Map<String, dynamic> job) {
    final created = DateTime.fromMillisecondsSinceEpoch(
      ((job['created'] as num) * 1000).round(),
    );
    final duration = job['duration'] as num?;
    return [
      [
        _engineNames[job['engine']] ?? job['engine'],
        if (job['separated'] == true) 'separated' else 'raw',
        if (job['fast'] == true) 'fast',
      ].join(', '),
      (job['parts'] as List).join(', ') +
          ((job['hints'] as List?)?.isNotEmpty ?? false
              ? '  (told: ${(job['hints'] as List).join(', ')})'
              : ''),
      [
        DateFormat('d MMM, HH:mm').format(created),
        if (duration != null)
          '${duration ~/ 60}:${(duration % 60).round().toString().padLeft(2, '0')}',
      ].join(' · '),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _jobs;
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (jobs == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (jobs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No saved scores yet.', textAlign: TextAlign.center),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      itemCount: jobs.length,
      itemBuilder: (context, i) {
        final job = jobs[i];
        return ListTile(
          selected: job['id'] == widget.currentId,
          leading: const Icon(Icons.library_music_outlined),
          title: Text(job['title'] as String),
          subtitle: Text(_subtitle(job)),
          isThreeLine: true,
          onTap: () => widget.onOpen(job['id'] as String),
          trailing: IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(job),
          ),
        );
      },
    );
  }
}
