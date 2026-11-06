import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'domain_box.dart';
import 'editor_controller.dart';
import 'palette.dart';

const double _margin = 16;
const double _menuWidth = 244;
const double _menuHeight = 96;
const double _handleHit = 16;
const double _handleSize = 9;
const double _gutter = 2;
const Color _gridLine = Color(0xFFE2E2EA);

int _clampInt(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

/// The stretched grid, the domain boxes on it, and the selection overlay
/// (resize handles and mini-menu).
class CanvasView extends StatefulWidget {
  const CanvasView({super.key, required this.controller});

  final EditorController controller;

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  final FocusNode _titleFocus = FocusNode();

  // Drag bookkeeping: the box as it was when the drag began, and the
  // accumulated pointer movement since then.
  DomainBox? _dragStart;
  Offset _dragAccum = Offset.zero;

  EditorController get _c => widget.controller;

  @override
  void dispose() {
    _titleFocus.dispose();
    super.dispose();
  }

  void _beginDrag(DomainBox b) {
    _c.select(b.id);
    _dragStart = b;
    _dragAccum = Offset.zero;
  }

  void _moveUpdate(Offset delta, double cw, double ch) {
    final s = _dragStart;
    if (s == null) return;
    _dragAccum += delta;
    final col = _clampInt(s.col + (_dragAccum.dx / cw).round(), 0, _c.cols - s.w);
    final row = _clampInt(s.row + (_dragAccum.dy / ch).round(), 0, _c.rows - s.h);
    _c.tryPlace(s.id, col, row, s.w, s.h);
  }

  void _resizeUpdate(int ax, int ay, Offset delta, double cw, double ch) {
    final s = _dragStart;
    if (s == null) return;
    _dragAccum += delta;
    final dc = (_dragAccum.dx / cw).round();
    final dr = (_dragAccum.dy / ch).round();
    var l = s.col, r = s.col + s.w, t = s.row, b = s.row + s.h;
    if (ax < 0) l = _clampInt(l + dc, 0, r - 1);
    if (ax > 0) r = _clampInt(r + dc, l + 1, _c.cols);
    if (ay < 0) t = _clampInt(t + dr, 0, b - 1);
    if (ay > 0) b = _clampInt(b + dr, t + 1, _c.rows);
    _c.tryPlace(s.id, l, t, r - l, b - t);
  }

  void _focusTitle(String id) {
    _c.select(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => LayoutBuilder(builder: (context, cons) {
        final grid = Rect.fromLTWH(
          _margin,
          _margin,
          math.max(0, cons.maxWidth - 2 * _margin),
          math.max(0, cons.maxHeight - 2 * _margin),
        );
        final cw = grid.width / _c.cols;
        final ch = grid.height / _c.rows;

        Rect rectOf(DomainBox b) => Rect.fromLTWH(
              grid.left + b.col * cw,
              grid.top + b.row * ch,
              b.w * cw,
              b.h * ch,
            ).deflate(_gutter);

        final sel = _c.selected;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  _c.select(null);
                },
                child: CustomPaint(
                  painter: _GridPainter(grid, _c.cols, _c.rows),
                ),
              ),
            ),
            for (final b in _c.boxes)
              Positioned.fromRect(
                key: ValueKey(b.id),
                rect: rectOf(b),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _c.select(b.id),
                  onDoubleTap: () => _focusTitle(b.id),
                  onPanStart: (_) => _beginDrag(b),
                  onPanUpdate: (d) => _moveUpdate(d.delta, cw, ch),
                  onPanEnd: (_) => _dragStart = null,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: _DomainBoxView(box: b, selected: b.id == sel?.id),
                  ),
                ),
              ),
            if (sel != null) ...[
              for (final h in _handles)
                _buildHandle(sel, rectOf(sel), h, cw, ch),
              _buildMenu(sel, rectOf(sel), cons),
            ],
          ],
        );
      }),
    );
  }

  Widget _buildHandle(
      DomainBox box, Rect rect, _HandleSpec h, double cw, double ch) {
    final px = rect.left + (h.ax + 1) / 2 * rect.width;
    final py = rect.top + (h.ay + 1) / 2 * rect.height;
    return Positioned(
      key: ValueKey('handle_${h.ax}_${h.ay}'),
      left: px - _handleHit / 2,
      top: py - _handleHit / 2,
      width: _handleHit,
      height: _handleHit,
      child: MouseRegion(
        cursor: h.cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _beginDrag(box),
          onPanUpdate: (d) => _resizeUpdate(h.ax, h.ay, d.delta, cw, ch),
          onPanEnd: (_) => _dragStart = null,
          child: Center(
            child: Container(
              width: _handleSize,
              height: _handleSize,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: box.color, width: 1.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(DomainBox box, Rect rect, BoxConstraints cons) {
    var top = rect.top - _menuHeight - 10;
    if (top < 0) top = rect.bottom + 10;
    top = top
        .clamp(0.0, math.max(0.0, cons.maxHeight - _menuHeight))
        .toDouble();
    final left = rect.left
        .clamp(0.0, math.max(0.0, cons.maxWidth - _menuWidth))
        .toDouble();
    return Positioned(
      key: ValueKey('menu_${box.id}'),
      left: left,
      top: top,
      width: _menuWidth,
      height: _menuHeight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: _MiniMenu(
          key: ValueKey('menu_body_${box.id}'),
          box: box,
          controller: _c,
          titleFocus: _titleFocus,
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ handles

class _HandleSpec {
  const _HandleSpec(this.ax, this.ay);

  /// -1 = moves the left / top edge, 1 = right / bottom edge, 0 = neither.
  final int ax;
  final int ay;

  MouseCursor get cursor {
    if (ax != 0 && ay != 0) {
      return ax == ay
          ? SystemMouseCursors.resizeUpLeftDownRight
          : SystemMouseCursors.resizeUpRightDownLeft;
    }
    return ax != 0
        ? SystemMouseCursors.resizeLeftRight
        : SystemMouseCursors.resizeUpDown;
  }
}

const _handles = <_HandleSpec>[
  _HandleSpec(-1, -1),
  _HandleSpec(0, -1),
  _HandleSpec(1, -1),
  _HandleSpec(-1, 0),
  _HandleSpec(1, 0),
  _HandleSpec(-1, 1),
  _HandleSpec(0, 1),
  _HandleSpec(1, 1),
];

// --------------------------------------------------------------- domain box

class _DomainBoxView extends StatelessWidget {
  const _DomainBoxView({required this.box, required this.selected});

  final DomainBox box;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final empty = box.title.trim().isEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(9),
        border: selected ? Border.all(color: box.color, width: 1.5) : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 3,
              child: ColoredBox(color: box.color),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 0),
              child: Text(
                empty ? 'Untitled domain' : box.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Segoe UI',
                  fontSize: 12,
                  fontWeight: empty ? FontWeight.w400 : FontWeight.w700,
                  fontStyle: empty ? FontStyle.italic : FontStyle.normal,
                  color: empty ? const Color(0xFF9A9AA3) : box.color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- mini-menu

class _MiniMenu extends StatefulWidget {
  const _MiniMenu({
    super.key,
    required this.box,
    required this.controller,
    required this.titleFocus,
  });

  final DomainBox box;
  final EditorController controller;
  final FocusNode titleFocus;

  @override
  State<_MiniMenu> createState() => _MiniMenuState();
}

class _MiniMenuState extends State<_MiniMenu> {
  late final TextEditingController _title =
      TextEditingController(text: widget.box.title);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.box;
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _title,
                    focusNode: widget.titleFocus,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Domain title',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                    onChanged: (v) => widget.controller.setTitle(box.id, v),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete domain',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.controller.remove(box.id),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final c in domainPalette)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tooltip(
                      message: 'Set color',
                      child: GestureDetector(
                        onTap: () => widget.controller.setColor(box.id, c),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c == box.color
                                  ? const Color(0xFF2B2B33)
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------- grid

class _GridPainter extends CustomPainter {
  _GridPainter(this.grid, this.cols, this.rows);

  final Rect grid;
  final int cols;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(grid, Paint()..color = const Color(0xFFFAFAFD));
    final p = Paint()
      ..color = _gridLine
      ..strokeWidth = 1;
    for (var i = 0; i <= cols; i++) {
      final x = grid.left + grid.width * i / cols;
      canvas.drawLine(Offset(x, grid.top), Offset(x, grid.bottom), p);
    }
    for (var j = 0; j <= rows; j++) {
      final y = grid.top + grid.height * j / rows;
      canvas.drawLine(Offset(grid.left, y), Offset(grid.right, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.grid != grid || old.cols != cols || old.rows != rows;
}
