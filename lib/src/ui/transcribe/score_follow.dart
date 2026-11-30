import 'package:flutter/material.dart';

import 'mix_player.dart';

/// Where/when every note is on the rendered pages (from the server's
/// verovio timemap). Coordinates are fractions of the page image.
class FollowData {
  FollowData._(this.notesByPage, this.cursor);

  factory FollowData.fromJson(Map<String, dynamic> json) {
    final byPage = <int, List<FollowNote>>{};
    for (final n in (json['notes'] as List).cast<List>()) {
      final note = FollowNote(
        page: n[0] as int,
        rect: Rect.fromLTWH(_d(n[1]), _d(n[2]), _d(n[3]), _d(n[4])),
        start: _d(n[5]),
        end: _d(n[6]),
      );
      byPage.putIfAbsent(note.page, () => []).add(note);
    }
    final cursor = [
      for (final c in (json['cursor'] as List).cast<List>())
        CursorEvent(
          time: _d(c[0]),
          page: c[1] as int,
          x: _d(c[2]),
          top: _d(c[3]),
          bottom: _d(c[4]),
        ),
    ];
    return FollowData._(byPage, cursor);
  }

  final Map<int, List<FollowNote>> notesByPage;
  final List<CursorEvent> cursor; // sorted by time

  /// The last cursor event at or before [seconds] (binary search).
  CursorEvent? cursorAt(double seconds) {
    var lo = 0;
    var hi = cursor.length - 1;
    var found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (cursor[mid].time <= seconds) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found < 0 ? null : cursor[found];
  }

  /// The beat closest to a click on [page] at fractional position [pos].
  CursorEvent? eventNear(int page, Offset pos) {
    CursorEvent? best;
    var bestDx = double.infinity;
    for (final c in cursor) {
      if (c.page != page || pos.dy < c.top || pos.dy > c.bottom) continue;
      final dx = (c.x - pos.dx).abs();
      if (dx < bestDx) {
        bestDx = dx;
        best = c;
      }
    }
    return best;
  }

  static double _d(Object? v) => (v! as num).toDouble();
}

class FollowNote {
  const FollowNote({
    required this.page,
    required this.rect,
    required this.start,
    required this.end,
  });

  final int page;
  final Rect rect;
  final double start;
  final double end;
}

class CursorEvent {
  const CursorEvent({
    required this.time,
    required this.page,
    required this.x,
    required this.top,
    required this.bottom,
  });

  final double time;
  final int page;
  final double x;
  final double top;
  final double bottom;

  /// Identifies the line of music (system) this event is on.
  (int, double) get system => (page, top);
}

/// A sheet music page with the playback cursor and sounding notes drawn on
/// top, MuseScore style. Clicking the page seeks to that beat.
class FollowedPage extends StatelessWidget {
  const FollowedPage({
    required this.imageUrl,
    required this.pageIndex,
    required this.follow,
    required this.player,
    super.key,
  });

  final String imageUrl;
  final int pageIndex;
  final FollowData follow;
  final MixPlayer player;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTapUp: (d) {
            final size = context.size;
            if (size == null) return;
            final hit = follow.eventNear(
              pageIndex,
              Offset(
                d.localPosition.dx / size.width,
                d.localPosition.dy / size.height,
              ),
            );
            if (hit != null) {
              player.seek(
                Duration(microseconds: (hit.time * 1e6).round()),
              );
            }
          },
          child: Stack(
            children: [
              Image.network(imageUrl),
              Positioned.fill(
                child: CustomPaint(
                  painter: _FollowPainter(
                    player: player,
                    follow: follow,
                    pageIndex: pageIndex,
                    cursorColor: colors.primary,
                    noteColor: colors.tertiary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FollowPainter extends CustomPainter {
  _FollowPainter({
    required this.player,
    required this.follow,
    required this.pageIndex,
    required this.cursorColor,
    required this.noteColor,
  }) : super(repaint: player);

  final MixPlayer player;
  final FollowData follow;
  final int pageIndex;
  final Color cursorColor;
  final Color noteColor;

  @override
  void paint(Canvas canvas, Size size) {
    final t = player.audiblePositionSeconds;
    if (t <= 0 && !player.playing) return;

    final cursor = follow.cursorAt(t);
    if (cursor != null && cursor.page == pageIndex) {
      final x = cursor.x * size.width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            x - 3,
            cursor.top * size.height,
            x + 3,
            cursor.bottom * size.height,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = cursorColor.withValues(alpha: 0.55),
      );
    }

    final notes = follow.notesByPage[pageIndex];
    if (notes == null) return;
    final fill = Paint()..color = noteColor.withValues(alpha: 0.45);
    final stroke = Paint()
      ..color = noteColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final n in notes) {
      if (n.start > t || n.end <= t) continue;
      final r = Rect.fromLTWH(
        n.rect.left * size.width,
        n.rect.top * size.height,
        n.rect.width * size.width,
        n.rect.height * size.height,
      ).inflate(n.rect.height * size.height * 0.35);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
      canvas
        ..drawRRect(rr, fill)
        ..drawRRect(rr, stroke);
    }
  }

  @override
  bool shouldRepaint(_FollowPainter old) =>
      old.pageIndex != pageIndex || old.follow != follow;
}
