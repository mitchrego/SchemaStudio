import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';

/// Windows system UI font; falls back to the platform default elsewhere.
const _font = 'Segoe UI';

const _panelTitle = Color(0xFF3A1A6E);
const _lineColor = Color(0xFFB4B4BE);
const _curveColor = Color(0xFFCACAD3);

/// Draws a [SchemaModel] on a canvas, scaled uniformly to fit the available
/// size. Everything is positioned in the model's own coordinate space.
class SchemaPainter extends CustomPainter {
  SchemaPainter(this.schema) : _rects = _resolveRects(schema);

  final SchemaModel schema;
  final Map<String, Rect> _rects;

  static TextStyle _styleFor(EntityStyle s, Color color) => TextStyle(
        fontSize: s == EntityStyle.small ? 7.5 : 9,
        fontWeight: FontWeight.w600,
        fontFamily: _font,
        color: color,
        height: 1.0,
      );

  static TextPainter _text(String text, TextStyle style) => TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();

  static double _heightFor(EntityStyle s) {
    switch (s) {
      case EntityStyle.small:
        return 17;
      case EntityStyle.flag:
        return 26;
      case EntityStyle.box:
      case EntityStyle.pill:
      case EntityStyle.outline:
        return 22;
    }
  }

  static Map<String, Rect> _resolveRects(SchemaModel schema) {
    final rects = <String, Rect>{};
    for (final e in schema.entities) {
      final h = _heightFor(e.style);
      final tp = _text(e.label, _styleFor(e.style, e.color));
      final extra = e.style == EntityStyle.pill ? 16.0 : 0.0;
      final w = e.width ?? (tp.width + 18 + extra);
      rects[e.id] = Rect.fromLTWH(e.x, e.cy - h / 2, w, h);
    }
    return rects;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cs = schema.canvasSize;
    final scale = math.min(size.width / cs.width, size.height / cs.height);
    canvas.save();
    canvas.translate(
      (size.width - cs.width * scale) / 2,
      (size.height - cs.height * scale) / 2,
    );
    canvas.scale(scale);

    for (final d in schema.domains) {
      _paintDomain(canvas, d);
    }
    for (final t in schema.timeboxes) {
      _paintTimebox(canvas, t);
    }
    for (final r in schema.relationships) {
      _paintRelationship(canvas, r);
    }
    for (final e in schema.entities) {
      _paintEntity(canvas, e, _rects[e.id]!);
    }
    canvas.restore();
  }

  // ---------------------------------------------------------------- domains

  void _paintDomain(Canvas canvas, Domain d) {
    if (d.nested) {
      final rr = RRect.fromRectAndRadius(d.rect, const Radius.circular(14));
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFFBDBDC6),
      );
      final tp = _text(
        d.title,
        const TextStyle(
            fontFamily: _font,
            fontSize: 10.5,
            color: Color(0xFF55555E),
            height: 1),
      );
      tp.paint(canvas, Offset(d.rect.left + 13, d.rect.top + 17 - tp.height / 2));
      return;
    }
    final rr = RRect.fromRectAndRadius(d.rect, const Radius.circular(9));
    canvas.drawRRect(
      rr.shift(const Offset(0, 2)),
      Paint()
        ..color = const Color(0x26000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    final tp = _text(
      d.title,
      const TextStyle(
        fontFamily: _font,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: _panelTitle,
        height: 1,
      ),
    );
    tp.paint(canvas, Offset(d.rect.left + 15, d.rect.top + 18 - tp.height / 2));
  }

  // --------------------------------------------------------------- timeboxes

  void _paintTimebox(Canvas canvas, Timebox t) {
    const r = 22.0;
    final path = Path()
      ..moveTo(t.lineX + r, t.top)
      ..quadraticBezierTo(t.lineX, t.top, t.lineX, t.top + r)
      ..lineTo(t.lineX, t.bottom - r)
      ..quadraticBezierTo(t.lineX, t.bottom, t.lineX + r, t.bottom);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = t.color,
    );
    final tp = _text(
      t.label,
      TextStyle(fontFamily: _font, fontSize: 7.5, color: t.color, height: 1),
    );
    canvas.save();
    canvas.translate(t.lineX + 7, t.textY);
    canvas.rotate(-math.pi / 2);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  // ----------------------------------------------------------- relationships

  void _paintRelationship(Canvas canvas, Relationship r) {
    final a = _rects[r.from];
    final b = _rects[r.to];
    if (a == null || b == null) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round
      ..color = r.kind == LinkKind.curve ? _curveColor : _lineColor;
    final path = Path();

    switch (r.kind) {
      case LinkKind.elbow:
        final x = a.left + r.dx;
        path.moveTo(x, a.bottom);
        if (b.left > x + 2) {
          path
            ..lineTo(x, b.center.dy - 4)
            ..quadraticBezierTo(x, b.center.dy, x + 4, b.center.dy)
            ..lineTo(b.left, b.center.dy);
        } else {
          path.lineTo(x, b.top);
        }
      case LinkKind.straight:
        if (b.left >= a.right) {
          path
            ..moveTo(a.right, a.center.dy)
            ..lineTo(b.left, b.center.dy);
        } else {
          path
            ..moveTo(a.center.dx, a.bottom)
            ..lineTo(b.center.dx, b.top);
        }
      case LinkKind.vertical:
        path
          ..moveTo(a.center.dx, a.bottom)
          ..lineTo(b.center.dx, b.top);
      case LinkKind.curve:
        final p0 = Offset(a.right, a.center.dy);
        final p1 = Offset(b.left, b.center.dy);
        final mx = (p0.dx + p1.dx) / 2;
        path
          ..moveTo(p0.dx, p0.dy)
          ..cubicTo(mx, p0.dy, mx, p1.dy, p1.dx, p1.dy);
    }
    canvas.drawPath(path, paint);
  }

  // ---------------------------------------------------------------- entities

  void _paintEntity(Canvas canvas, Entity e, Rect rect) {
    final isPill = e.style == EntityStyle.pill;
    final rr = RRect.fromRectAndRadius(
      rect,
      Radius.circular(isPill ? rect.height / 2 : 3),
    );

    if (e.style == EntityStyle.flag) {
      _paintFlag(canvas, e, rect);
      return;
    }

    canvas.drawRRect(
      rr.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawRRect(rr, Paint()..color = Colors.white);

    if (e.style == EntityStyle.outline) {
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = e.color,
      );
    } else if (!isPill) {
      // Accent bar on the left edge.
      canvas.save();
      canvas.clipRRect(rr);
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, 2.5, rect.height),
        Paint()..color = e.color,
      );
      canvas.restore();
    }

    final tp = _text(e.label, _styleFor(e.style, e.color));
    final leftPad = isPill ? 22.0 : 9.0;
    tp.paint(
      canvas,
      Offset(rect.left + leftPad, rect.center.dy - tp.height / 2),
    );

    if (isPill) _paintPersonIcon(canvas, Offset(rect.left + 11, rect.center.dy), e.color);
  }

  void _paintPersonIcon(Canvas canvas, Offset c, Color color) {
    final p = Paint()..color = color;
    canvas.drawCircle(c.translate(0, -2.5), 2.6, p);
    final body = Path()
      ..moveTo(c.dx - 4.5, c.dy + 5)
      ..quadraticBezierTo(c.dx - 4.5, c.dy, c.dx, c.dy)
      ..quadraticBezierTo(c.dx + 4.5, c.dy, c.dx + 4.5, c.dy + 5)
      ..close();
    canvas.drawPath(body, p);
  }

  void _paintFlag(Canvas canvas, Entity e, Rect rect) {
    final path = Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right - 8, rect.center.dy)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
    canvas.drawPath(
      path.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawLine(
      rect.topLeft,
      rect.bottomLeft,
      Paint()
        ..color = e.color
        ..strokeWidth = 2,
    );
    final tp = _text(e.label, _styleFor(EntityStyle.box, e.color));
    tp.paint(
      canvas,
      Offset(rect.left + 14, rect.center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant SchemaPainter old) => old.schema != schema;
}
