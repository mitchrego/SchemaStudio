import 'dart:math' as math;
import 'dart:ui';

import '../schema/models.dart' show LinkKind;

/// A routed arrow: the stroke path plus where it ends and which way it points
/// (unit vector), so the arrowhead can be drawn.
class LinkRoute {
  const LinkRoute(this.path, this.end, this.dir);

  final Path path;
  final Offset end;
  final Offset dir;
}

Offset _unit(Offset v) {
  final d = v.distance;
  return d == 0 ? const Offset(1, 0) : v / d;
}

LinkRoute _line(Offset p0, Offset p1) => LinkRoute(
  Path()
    ..moveTo(p0.dx, p0.dy)
    ..lineTo(p1.dx, p1.dy),
  p1,
  _unit(p1 - p0),
);

LinkRoute _vertical(Rect a, Rect b) {
  final down = b.center.dy >= a.center.dy;
  return _line(
    Offset(a.center.dx, down ? a.bottom : a.top),
    Offset(b.center.dx, down ? b.top : b.bottom),
  );
}

LinkRoute _straight(Rect a, Rect b) {
  if (b.left >= a.right) {
    return _line(Offset(a.right, a.center.dy), Offset(b.left, b.center.dy));
  }
  if (b.right <= a.left) {
    return _line(Offset(a.left, a.center.dy), Offset(b.right, b.center.dy));
  }
  return _vertical(a, b);
}

LinkRoute _curve(Rect a, Rect b) {
  final Offset p0, p1;
  if (b.left >= a.right) {
    p0 = Offset(a.right, a.center.dy);
    p1 = Offset(b.left, b.center.dy);
  } else if (b.right <= a.left) {
    p0 = Offset(a.left, a.center.dy);
    p1 = Offset(b.right, b.center.dy);
  } else {
    return _vertical(a, b);
  }
  final mx = (p0.dx + p1.dx) / 2;
  final path = Path()
    ..moveTo(p0.dx, p0.dy)
    ..cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
  return LinkRoute(path, p1, Offset(p1.dx >= p0.dx ? 1 : -1, 0));
}

/// Routes an arrow from [a] (parent) to [b] (child), following the same
/// conventions as the schema renderer: elbow = down the parent's left edge
/// then across, straight, vertical, curve. When a kind does not suit the
/// relative position of the two boxes (e.g. an elbow to a box that is not
/// below the parent) it falls back to a straight line.
LinkRoute routeLink(Rect a, Rect b, LinkKind kind, {double dx = 10}) {
  switch (kind) {
    case LinkKind.elbow:
      final x = a.left + dx;
      if (b.top >= a.bottom + 4 && b.left > x + 2) {
        final y = b.center.dy;
        final path = Path()
          ..moveTo(x, a.bottom)
          ..lineTo(x, y - 4)
          ..quadraticBezierTo(x, y, x + 4, y)
          ..lineTo(b.left, y);
        return LinkRoute(path, Offset(b.left, y), const Offset(1, 0));
      }
      return _straight(a, b);
    case LinkKind.straight:
      return _straight(a, b);
    case LinkKind.vertical:
      return _vertical(a, b);
    case LinkKind.curve:
      return _curve(a, b);
  }
}

/// Draws a filled arrowhead with its tip at [route].end.
void paintArrowHead(
  Canvas canvas,
  LinkRoute route,
  Paint paint, {
  double size = 8,
}) {
  final tip = route.end;
  final d = route.dir;
  final perp = Offset(-d.dy, d.dx);
  final base = tip - d * size;
  final head = Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(base.dx + perp.dx * size * 0.5, base.dy + perp.dy * size * 0.5)
    ..lineTo(base.dx - perp.dx * size * 0.5, base.dy - perp.dy * size * 0.5)
    ..close();
  canvas.drawPath(head, paint..style = PaintingStyle.fill);
}

/// Shortest distance from [p] to the routed path (sampled).
double distanceToRoute(LinkRoute route, Offset p) {
  var best = double.infinity;
  for (final m in route.path.computeMetrics()) {
    for (var d = 0.0; d <= m.length; d += 4) {
      final t = m.getTangentForOffset(d);
      if (t == null) continue;
      best = math.min(best, (t.position - p).distance);
    }
    final end = m.getTangentForOffset(m.length);
    if (end != null) best = math.min(best, (end.position - p).distance);
  }
  return best;
}
