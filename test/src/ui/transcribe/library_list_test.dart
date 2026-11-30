import 'dart:convert';
import 'dart:typed_data';

import 'package:app_template/src/ui/transcribe/library_list.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers GET /jobs with [jobs] and records DELETEs.
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.jobs);

  final List<Map<String, dynamic>> jobs;
  final deleted = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'DELETE') {
      final id = options.path.split('/').last;
      deleted.add(id);
      jobs.removeWhere((j) => j['id'] == id);
      return ResponseBody.fromString('{}', 200, headers: _json);
    }
    return ResponseBody.fromString(jsonEncode(jobs), 200, headers: _json);
  }

  static const _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _job(String id, String title) => {
  'id': id,
  'title': title,
  'created': 1764500000,
  'duration': 151.5,
  'engine': 'muscriptor',
  'separated': false,
  'fast': false,
  'parts': ['Piano'],
};

void main() {
  testWidgets('lists saved scores, opens and deletes them', (tester) async {
    final server = _FakeServer([_job('aaa', 'Toccata'), _job('bbb', 'Song')]);
    final dio = Dio()..httpClientAdapter = server;
    String? opened;
    String? deletedCallback;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryList(
            dio: dio,
            revision: 0,
            onOpen: (id) => opened = id,
            onDeleted: (id) => deletedCallback = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Toccata'), findsOneWidget);
    expect(find.textContaining('MuScriptor, raw'), findsNWidgets(2));
    expect(find.textContaining('2:32'), findsNWidgets(2));

    await tester.tap(find.text('Song'));
    expect(opened, 'bbb');

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(server.deleted, ['aaa']);
    expect(deletedCallback, 'aaa');
    expect(find.text('Toccata'), findsNothing);
    expect(find.text('Song'), findsOneWidget);
  });
}
