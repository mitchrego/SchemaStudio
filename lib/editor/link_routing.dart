import 'dart:math' as math;
import 'dart:ui';

import 'entity_box.dart' show Anchor, ArrowLink;

/// A routed arrow: the stroke path, its end points, which way the last
/// segment points (unit vector, for the arrowhead) and the corner, which is
/// the arrow's control point.
class LinkRoute {
  const LinkRoute({
    required this.path,
    required this.start,
    required this.end,
    required this.dir,
    required this.corner,
    required this.vertical,
  });

  final Path path;
  final Offset start;
  final Offset end;
  final Offset dir;

  /// The single 90 degree bend. Dragging it to the opposite corner of the
  /// rectangle spanned by the end points flips the arrow.
  final Offset corner;

  /// True when the first segment is vertical (the arrow leaves up / down).
  final bool vertical;

  /// The bend the arrow would have if it were flipped.
  Offset get altCorner =>
      vertical ? Offset(end.dx, start.dy) : Offset(start.dx, end.dy);
}

Offset _unit(Offset v) {
  final d = v.distance;
  return d == 0 ? const Offset(1, 0) : v / d;
}

/// Default end points, always on snap points (edge middles), chosen so one
/// 90 degree bend joins them without cutting through either box.
///
/// - side by side: straight across between the facing edges;
/// - one box clearly above / below and off to the side: leave sideways, enter
///   the child from above / below;
/// - stacked: leave the bottom / top, enter the child's side.
({Offset p0, Offset p1, bool vertical}) _auto(
  Rect a,
  Rect b, {
  bool mirror = false,
}) {
  final hSep = b.left >= a.right || b.right <= a.left;
  final vSep = b.top >= a.bottom || b.bottom <= a.top;
  final right = b.center.dx >= a.center.dx;
  final down = b.center.dy >= a.center.dy;
  final sideA = Offset(right ? a.right : a.left, a.center.dy);
  final topA = Offset(a.center.dx, down ? a.bottom : a.top);

  if (mirror) {
    // The opposite L between the same two boxes: leave the other axis and
    // enter the other side of the child.
    if (hSep && vSep) {
      return (
        p0: topA,
        p1: Offset(right ? b.left : b.right, b.center.dy),
        vertical: true,
      );
    }
    if (vSep && (right ? b.center.dx > a.right : b.center.dx < a.left)) {
      return (
        p0: sideA,
        p1: Offset(b.center.dx, down ? b.top : b.bottom),
        vertical: false,
      );
    }
    // No clean second L (boxes in a row or stacked): run alongside the first
    // arrow, between the corners instead of the edge middles.
    if (hSep) {
      return (
        p0: Offset(sideA.dx, a.bottom),
        p1: Offset(right ? b.left : b.right, b.bottom),
        vertical: false,
      );
    }
    return (
      p0: Offset(a.right, topA.dy),
      p1: Offset(b.right, down ? b.top : b.bottom),
      vertical: true,
    );
  }

  if (hSep && !vSep) {
    return (
      p0: sideA,
      p1: Offset(right ? b.left : b.right, b.center.dy),
      vertical: false,
    );
  }
  if (hSep) {
    return (
      p0: sideA,
      p1: Offset(b.center.dx, down ? b.top : b.bottom),
      vertical: false,
    );
  }
  if (vSep) {
    // Enter the child's side only if that side is clear of the parent's
    // centre line; otherwise the bend would cut through the child.
    final sideB = right ? b.left > a.center.dx : b.right < a.center.dx;
    if (sideB) {
      return (
        p0: topA,
        p1: Offset(right ? b.left : b.right, b.center.dy),
        vertical: true,
      );
    }
    return (
      p0: topA,
      p1: Offset(b.center.dx, down ? b.top : b.bottom),
      vertical: true,
    );
  }
  return (p0: a.center, p1: b.center, vertical: false);
}

/// Whether an edge-middle anchor sits on a left / right edge (true) or a
/// top / bottom edge (false); null for corners and no anchor.
bool? _onSideEdge(Anchor? an) {
  if (an == null) return null;
  if (an.ay == 0.5) return true;
  if (an.ax == 0.5) return false;
  return null;
}

/// Path through [pts] with the corners rounded by up to [r].
Path _rounded(List<Offset> pts, double r) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length - 1; i++) {
    final prev = pts[i - 1], cur = pts[i], next = pts[i + 1];
    final rr = math.min(
      r,
      math.min((cur - prev).distance, (next - cur).distance) / 2,
    );
    final a = cur + _unit(prev - cur) * rr;
    final b = cur + _unit(next - cur) * rr;
    path
      ..lineTo(a.dx, a.dy)
      ..quadraticBezierTo(cur.dx, cur.dy, b.dx, b.dy);
  }
  path.lineTo(pts.last.dx, pts.last.dy);
  return path;
}

/// Routes an arrow from [a] (parent) to [b] (child) with a single 90 degree
/// bend. A pinned end ([fromAnchor] / [toAnchor]) fixes that end point and,
/// when it is an edge middle, the direction the arrow leaves / enters in.
/// [firstVertical] forces which way the first segment runs (the two possible
/// bends are the opposite corners of the rectangle between the end points);
/// null picks it automatically. [mirror] takes the opposite default route
/// (see [mirroredLinks]); it only affects ends that are not pinned.
LinkRoute routeLink(
  Rect a,
  Rect b, {
  Anchor? fromAnchor,
  Anchor? toAnchor,
  bool? firstVertical,
  bool mirror = false,
}) {
  final auto = _auto(a, b, mirror: mirror);
  final p0 = fromAnchor != null ? anchorPoint(a, fromAnchor) : auto.p0;
  final p1 = toAnchor != null ? anchorPoint(b, toAnchor) : auto.p1;

  final bool vertical;
  if (firstVertical != null) {
    vertical = firstVertical;
  } else if (fromAnchor == null && toAnchor == null) {
    vertical = auto.vertical;
  } else {
    final leavesSideways = _onSideEdge(fromAnchor);
    final entersSideways = _onSideEdge(toAnchor);
    if (leavesSideways != null) {
      vertical = !leavesSideways;
    } else if (entersSideways != null) {
      vertical = entersSideways;
    } else {
      vertical = (p1.dy - p0.dy).abs() > (p1.dx - p0.dx).abs();
    }
  }

  final corner = vertical ? Offset(p0.dx, p1.dy) : Offset(p1.dx, p0.dy);

  // Drop repeated points so zero-length segments do not confuse the corner.
  final clean = <Offset>[p0];
  for (final p in [corner, p1]) {
    if ((p - clean.last).distance > 0.01) clean.add(p);
  }
  if (clean.length == 1) clean.add(p0 + const Offset(1, 0));

  return LinkRoute(
    path: _rounded(clean, 6),
    start: p0,
    end: p1,
    dir: _unit(clean.last - clean[clean.length - 2]),
    corner: corner,
    vertical: vertical,
  );
}

/// Ids of the unpinned arrows that must take the mirrored default route
/// because an earlier arrow between the same two boxes (in either direction)
/// already lies on their normal one. This keeps a second arrow, or a reverse
/// arrow, from being drawn on top of the first. Derived from the arrows'
/// order and the current box positions; nothing is stored.
Map<String, bool> mirroredLinks(
  List<ArrowLink> links,
  Map<String, Rect> rects,
) {
  String f(Offset o) => '${o.dx.round()},${o.dy.round()}';
  // Direction-independent description of the drawn polyline.
  String sig(LinkRoute r) {
    final pts = {f(r.start), f(r.end), f(r.corner)}.toList()..sort();
    return pts.join('|');
  }

  final used = <String, Set<String>>{};
  final out = <String, bool>{};
  for (final l in links) {
    final a = rects[l.from], b = rects[l.to];
    if (a == null || b == null) continue;
    final key = l.from.compareTo(l.to) < 0
        ? '${l.from}|${l.to}'
        : '${l.to}|${l.from}';
    final taken = used.putIfAbsent(key, () => {});
    LinkRoute route(bool mirror) => routeLink(
      a,
      b,
      fromAnchor: l.fromAnchor,
      toAnchor: l.toAnchor,
      firstVertical: l.firstVertical,
      mirror: mirror,
    );
    final normal = route(false);
    final pinned = l.fromAnchor != null || l.toAnchor != null;
    if (pinned || !taken.contains(sig(normal))) {
      taken.add(sig(normal));
      continue;
    }
    final mirrored = route(true);
    if (!taken.contains(sig(mirrored))) {
      taken.add(sig(mirrored));
      out[l.id] = true;
    }
  }
  return out;
}

/// The point on [r] that [a] refers to.
Offset anchorPoint(Rect r, Anchor a) =>
    Offset(r.left + a.ax * r.width, r.top + a.ay * r.height);

/// The eight snap points of a box: four corners and four edge middles.
const List<Anchor> kSnapAnchors = [
  Anchor(0, 0),
  Anchor(0.5, 0),
  Anchor(1, 0),
  Anchor(1, 0.5),
  Anchor(1, 1),
  Anchor(0.5, 1),
  Anchor(0, 1),
  Anchor(0, 0.5),
];

/// Strokes [path] with dashes.
void paintDashed(Canvas canvas, Path path, Paint paint) {
  const dash = 6.0, gap = 4.0;
  for (final m in path.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += dash + gap) {
      canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
    }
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
