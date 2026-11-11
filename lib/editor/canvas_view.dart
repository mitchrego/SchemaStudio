import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'domain_box.dart';
import 'editor_controller.dart';
import 'entity_box.dart';
import 'link_routing.dart';
import 'palette.dart';

const double _margin = 16;
const double _menuWidth = 244;
const double _menuHeight = 96;

// Entity boxes: fixed pixel size, placed inside the free area of a domain
// (below its title strip).
const double _entMinW = 48;
const double _entH = 26;
const double _entPad = 8;
const double _entTop = 27;
const Color _arrowColor = Color(0xFF8A8A98);
const Color _arrowSelected = Color(0xFFE02424);
const Color _linkSourceColor = Color(0xFFF0802B);

const TextStyle _entLabelStyle = TextStyle(
  fontFamily: 'Segoe UI',
  fontSize: 11,
  fontWeight: FontWeight.w600,
);

/// Width an entity box needs to show its whole label (accent bar, padding and
/// border included), capped to what fits inside [domain].
double _entityWidth(String label, Rect domain) {
  final tp = TextPainter(
    text: TextSpan(
      text: label.trim().isEmpty ? 'Untitled' : label,
      style: _entLabelStyle,
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final cap = math.max(0.0, domain.width - 2 * _entPad);
  return math.min(math.max(_entMinW, tp.width + 38), cap);
}

/// Boxes snap to multiples of this many pixels inside their domain.
const double _entSnap = 20;

/// Snaps [px] (distance from the start of an axis whose free space is [range]
/// pixels long) to the box grid and returns it as a 0..1 fraction. The far end
/// of the range is also a snap point, so a box can always sit against it.
double _snapFraction(double px, double range) {
  if (range <= 0) return 0;
  final v = px.clamp(0.0, range).toDouble();
  var s = (v / _entSnap).round() * _entSnap;
  if (range - v < _entSnap / 2 || s > range) s = range;
  return s / range;
}

/// Free space (in pixels) an entity's top-left can travel inside [domain].
Size _entityRange(Rect domain, double width) => Size(
  math.max(0, domain.width - 2 * _entPad - width),
  math.max(0, domain.height - _entTop - _entPad - _entH),
);

Rect _entityRect(Rect domain, EntityBox e) {
  final w = _entityWidth(e.label, domain);
  final r = _entityRange(domain, w);
  return Rect.fromLTWH(
    domain.left + _entPad + e.fx * r.width,
    domain.top + _entTop + e.fy * r.height,
    w,
    _entH,
  );
}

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

  int _entityCount = 0;
  int _domainCount = 0;

  @override
  void initState() {
    super.initState();
    _entityCount = _c.entities.length;
    _domainCount = _c.boxes.length;
    _c.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _c.removeListener(_onControllerChanged);
    _titleFocus.dispose();
    super.dispose();
  }

  /// A newly added box (entity or domain) opens its edit popup straight away.
  /// Set before the builder rebuilds, so no extra setState is needed.
  void _onControllerChanged() {
    final entityAdded = _c.entities.length > _entityCount;
    final domainAdded = _c.boxes.length > _domainCount;
    _entityCount = _c.entities.length;
    _domainCount = _c.boxes.length;
    final e = _c.selectedEntity;
    final d = _c.selected;
    if (entityAdded && e != null) {
      _menuKey = 'e:${e.id}';
    } else if (domainAdded && d != null) {
      _menuKey = 'd:${d.id}';
    } else {
      return;
    }
    _requestTitleFocus();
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
    final col = _clampInt(
      s.col + (_dragAccum.dx / cw).round(),
      0,
      _c.cols - s.w,
    );
    final row = _clampInt(
      s.row + (_dragAccum.dy / ch).round(),
      0,
      _c.rows - s.h,
    );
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
    DomainBox? before;
    for (final x in _c.boxes) {
      if (x.id == s.id) before = x;
    }
    if (_c.tryPlace(s.id, l, t, r - l, b - t) && before != null) {
      _keepEntitiesInPlace(before, cw, ch);
    }
  }

  /// Resizing a domain must not shuffle the boxes inside it. Entity positions
  /// are stored as fractions of the domain's free space, so after the shape
  /// changes they are recomputed to keep each box at the same spot on screen
  /// (only squeezed in when the new domain no longer has room for it).
  void _keepEntitiesInPlace(DomainBox before, double cw, double ch) {
    DomainBox? after;
    for (final x in _c.boxes) {
      if (x.id == before.id) after = x;
    }
    if (after == null) return;
    Rect rectOf(DomainBox b) => Rect.fromLTWH(
      _margin + b.col * cw,
      _margin + b.row * ch,
      b.w * cw,
      b.h * ch,
    ).deflate(_gutter);
    final oldDomain = rectOf(before);
    final newDomain = rectOf(after);
    if (oldDomain == newDomain) return;
    for (final e in List.of(_c.entities)) {
      if (e.domainId != before.id) continue;
      final old = _entityRect(oldDomain, e);
      final range = _entityRange(newDomain, _entityWidth(e.label, newDomain));
      _c.moveEntity(
        e.id,
        range.width > 0
            ? (old.left - newDomain.left - _entPad) / range.width
            : 0,
        range.height > 0
            ? (old.top - newDomain.top - _entTop) / range.height
            : 0,
      );
    }
  }

  /// Key of the item whose edit popup is open ('d:', 'e:' or 'l:' + id).
  /// The popup only opens on double-click and closes when the selection
  /// moves elsewhere.
  String? _menuKey;
  String? _tappedLinkId;

  void _openMenu(String key) {
    setState(() => _menuKey = key);
    _requestTitleFocus();
  }

  void _closeMenu() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _menuKey = null);
  }

  void _focusTitle(String id) {
    _c.select(id);
    _openMenu('d:$id');
  }

  void _requestTitleFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  void _entityTap(EntityBox e) {
    switch (_c.tool) {
      case EditorTool.select:
        _c.selectEntity(e.id);
      case EditorTool.arrow:
        _c.arrowToolTap(e.id);
      case EditorTool.box:
        break;
    }
  }

  /// Box tool: drops a box centred on the click, inside domain [b].
  void _placeBox(DomainBox b, Offset local, Rect domainRect) {
    final w = _entityWidth(_c.nextEntityLabel, domainRect);
    final r = _entityRange(domainRect, w);
    _c.placeEntityAt(
      b.id,
      _snapFraction(local.dx - _entPad - w / 2, r.width),
      _snapFraction(local.dy - _entTop - _entH / 2, r.height),
    );
  }

  /// Where the dragged box's top-left would be (pixels from the domain's
  /// free-space origin) if it were not snapped, so small drags still add up.
  Offset _entityDragRaw = Offset.zero;

  /// Box being dragged; the snap grid shows in its domain meanwhile.
  String? _draggingEntityId;

  void _entityMoveEnd() {
    if (_draggingEntityId != null) setState(() => _draggingEntityId = null);
  }

  void _entityMoveStart(EntityBox e, Rect domainRect) {
    setState(() => _draggingEntityId = e.id);
    _c.selectEntity(e.id);
    final range = _entityRange(domainRect, _entityWidth(e.label, domainRect));
    _entityDragRaw = Offset(e.fx * range.width, e.fy * range.height);
  }

  void _entityMove(String id, Offset delta, Rect domainRect) {
    final e = _c.entityById(id);
    if (e == null) return;
    final range = _entityRange(domainRect, _entityWidth(e.label, domainRect));
    _entityDragRaw += delta;
    _c.moveEntity(
      id,
      _snapFraction(_entityDragRaw.dx, range.width),
      _snapFraction(_entityDragRaw.dy, range.height),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => LayoutBuilder(
        builder: (context, cons) {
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
          final tool = _c.tool;

          final domainRects = {for (final b in _c.boxes) b.id: rectOf(b)};
          final domainColors = {for (final b in _c.boxes) b.id: b.color};
          final entRects = <String, Rect>{};
          for (final e in _c.entities) {
            final d = domainRects[e.domainId];
            if (d != null) entRects[e.id] = _entityRect(d, e);
          }
          final mirrors = mirroredLinks(_c.links, entRects);
          final arrows = _ArrowPainter(
            entRects,
            _c.links,
            _c.selectedLinkId,
            mirrors,
          );
          final selEntity = _c.selectedEntity;
          final selLink = _c.selectedLink;
          final selKey = sel != null
              ? 'd:${sel.id}'
              : selEntity != null
              ? 'e:${selEntity.id}'
              : selLink != null
              ? 'l:${selLink.id}'
              : null;
          if (_menuKey != selKey) _menuKey = null;
          final menuOpen = _menuKey != null;

          final snapGrids = <_SnapGrid>[];
          final dragged = _draggingEntityId == null
              ? null
              : _c.entityById(_draggingEntityId!);
          for (final b in _c.boxes) {
            final d = domainRects[b.id]!;
            if (!(dragged != null && dragged.domainId == b.id) &&
                tool != EditorTool.box) {
              continue;
            }
            snapGrids.add(
              _SnapGrid(Offset(d.left + _entPad, d.top + _entTop), d, b.color),
            );
          }

          return Stack(
            key: _stackKey,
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
                    painter: _GridPainter(
                      grid,
                      _c.cols,
                      _c.rows,
                      _c.gridVisible,
                    ),
                  ),
                ),
              ),
              for (final b in _c.boxes)
                Positioned.fromRect(
                  key: ValueKey(b.id),
                  rect: rectOf(b),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) {
                      switch (tool) {
                        case EditorTool.select:
                          _c.select(b.id);
                        case EditorTool.box:
                          _placeBox(b, d.localPosition, rectOf(b));
                        case EditorTool.arrow:
                          break;
                      }
                    },
                    onDoubleTap: tool == EditorTool.select
                        ? () => _focusTitle(b.id)
                        : null,
                    onPanStart: tool == EditorTool.select
                        ? (_) => _beginDrag(b)
                        : null,
                    onPanUpdate: tool == EditorTool.select
                        ? (d) => _moveUpdate(d.delta, cw, ch)
                        : null,
                    onPanEnd: tool == EditorTool.select
                        ? (_) => _dragStart = null
                        : null,
                    child: MouseRegion(
                      cursor: switch (tool) {
                        EditorTool.select => SystemMouseCursors.move,
                        EditorTool.box => SystemMouseCursors.precise,
                        EditorTool.arrow => SystemMouseCursors.basic,
                      },
                      child: _DomainBoxView(
                        box: b,
                        selected: b.id == sel?.id,
                        editing: menuOpen && b.id == sel?.id,
                      ),
                    ),
                  ),
                ),
              // Snap grid for box positions: shown in the domain a box is being
              // dragged in, and in every domain while the Box tool is active.
              if (snapGrids.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _SnapGridPainter(snapGrids)),
                  ),
                ),
              // Arrows sit above the domains and below the entity boxes. They
              // only take part in hit testing right next to a line.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.deferToChild,
                  onTapDown: (d) {
                    final id = arrows.linkAt(d.localPosition);
                    _tappedLinkId = id;
                    if (id != null) _c.selectLink(id);
                  },
                  onDoubleTap: () {
                    final id = _tappedLinkId;
                    if (id == null) return;
                    _c.selectLink(id);
                    _openMenu('l:$id');
                  },
                  child: CustomPaint(painter: arrows),
                ),
              ),
              for (final e in _c.entities)
                if (entRects[e.id] != null)
                  Positioned.fromRect(
                    key: ValueKey('ent_${e.id}'),
                    rect: entRects[e.id]!,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => _entityTap(e),
                      onDoubleTap: tool == EditorTool.select
                          ? () {
                              _c.selectEntity(e.id);
                              _openMenu('e:${e.id}');
                            }
                          : null,
                      onPanStart: tool == EditorTool.select
                          ? (_) => _entityMoveStart(e, domainRects[e.domainId]!)
                          : null,
                      onPanEnd: (_) => _entityMoveEnd(),
                      onPanCancel: _entityMoveEnd,
                      onPanUpdate: tool == EditorTool.select
                          ? (d) => _entityMove(
                              e.id,
                              d.delta,
                              domainRects[e.domainId]!,
                            )
                          : null,
                      child: MouseRegion(
                        cursor: switch (tool) {
                          EditorTool.select => SystemMouseCursors.move,
                          EditorTool.arrow => SystemMouseCursors.click,
                          EditorTool.box => SystemMouseCursors.basic,
                        },
                        child: _EntityBoxView(
                          entity: e,
                          color: e.color ?? domainColors[e.domainId]!,
                          selected: e.id == selEntity?.id,
                          editing: menuOpen && e.id == selEntity?.id,
                          linkSource: e.id == _c.linkFromId,
                        ),
                      ),
                    ),
                  ),
              if (tool == EditorTool.select &&
                  selLink != null &&
                  entRects[selLink.from] != null &&
                  entRects[selLink.to] != null) ...[
                if (_draggingEnd)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _SnapMarkerPainter(entRects.values.toList()),
                      ),
                    ),
                  ),
                ..._linkEndHandles(
                  selLink,
                  entRects,
                  mirrors[selLink.id] ?? false,
                ),
              ],
              if (sel != null) ...[
                for (final h in _handles)
                  _buildHandle(sel, rectOf(sel), h, cw, ch),
                if (menuOpen)
                  _placeMenu(
                    key: 'menu_${sel.id}',
                    anchor: rectOf(sel),
                    height: _menuHeight,
                    cons: cons,
                    child: _MiniMenu(
                      key: ValueKey('menu_body_${sel.id}'),
                      box: sel,
                      controller: _c,
                      titleFocus: _titleFocus,
                      onClose: _closeMenu,
                    ),
                  ),
              ],
              if (menuOpen &&
                  selEntity != null &&
                  entRects[selEntity.id] != null)
                _placeMenu(
                  key: 'emenu_${selEntity.id}',
                  anchor: entRects[selEntity.id]!,
                  height: _menuHeight,
                  cons: cons,
                  child: _EntityMenu(
                    key: ValueKey('emenu_body_${selEntity.id}'),
                    entity: selEntity,
                    color: selEntity.color ?? domainColors[selEntity.domainId]!,
                    controller: _c,
                    titleFocus: _titleFocus,
                    onClose: _closeMenu,
                  ),
                ),
              if (menuOpen &&
                  selLink != null &&
                  entRects[selLink.from] != null &&
                  entRects[selLink.to] != null)
                _placeMenu(
                  key: 'lmenu_${selLink.id}',
                  anchor: Rect.fromPoints(
                    entRects[selLink.from]!.center,
                    entRects[selLink.to]!.center,
                  ),
                  height: _linkMenuHeight,
                  cons: cons,
                  child: _LinkMenu(
                    key: ValueKey('lmenu_body_${selLink.id}'),
                    link: selLink,
                    controller: _c,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  bool _draggingEnd = false;
  final GlobalKey _stackKey = GlobalKey();

  /// Pointer position in the canvas stack's coordinates. (A drag's own
  /// localPosition is measured against where the handle was when the drag
  /// began, so it goes wrong once the handle snaps somewhere else.)
  Offset _toCanvas(Offset global) {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? global : box.globalToLocal(global);
  }

  /// Radius within which a dragged arrow end snaps to a corner / edge middle.
  static const double _snapRadius = 60;
  static const double _endHandle = 16;
  static const double _endDot = 10;

  /// Drag handles on the selected arrow: both ends (round, snap to box
  /// corners / edge middles) and the control point (square, slides the middle
  /// segment).
  List<Widget> _linkEndHandles(
    ArrowLink link,
    Map<String, Rect> rects,
    bool mirror,
  ) {
    final route = routeLink(
      rects[link.from]!,
      rects[link.to]!,
      fromAnchor: link.fromAnchor,
      toAnchor: link.toAnchor,
      firstVertical: link.firstVertical,
      mirror: mirror,
    );
    Widget handle(
      String name,
      Offset at,
      void Function(Offset pointer) onMove, {
      bool square = false,
      bool snapping = false,
    }) {
      final topLeft = at - const Offset(_endHandle / 2, _endHandle / 2);
      void setDragging(bool v) {
        if (snapping) setState(() => _draggingEnd = v);
      }

      return Positioned(
        key: ValueKey('lh_${link.id}_$name'),
        left: topLeft.dx,
        top: topLeft.dy,
        width: _endHandle,
        height: _endHandle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => setDragging(true),
          onPanEnd: (_) => setDragging(false),
          onPanCancel: () => setDragging(false),
          onPanUpdate: (d) => onMove(_toCanvas(d.globalPosition)),
          child: MouseRegion(
            cursor: square
                ? SystemMouseCursors.move
                : SystemMouseCursors.precise,
            // The grab area stays 16px; only the drawn dot is small.
            child: Center(
              child: SizedBox(
                width: _endDot,
                height: _endDot,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: square ? _arrowSelected : Colors.white,
                    shape: square ? BoxShape.rectangle : BoxShape.circle,
                    borderRadius: square ? BorderRadius.circular(2) : null,
                    border: Border.all(color: _arrowSelected, width: 1.5),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return [
      handle(
        'from',
        route.start,
        (p) => _dragLinkEnd(link.id, true, p, rects),
        snapping: true,
      ),
      handle(
        'to',
        route.end,
        (p) => _dragLinkEnd(link.id, false, p, rects),
        snapping: true,
      ),
      handle('ctrl', route.corner, (p) {
        // Flip when the pointer is nearer the other possible bend.
        if ((p - route.altCorner).distance < (p - route.corner).distance) {
          _c.setLinkFirstVertical(link.id, !route.vertical);
        }
      }, square: true),
    ];
  }

  /// Moves one end of [linkId] to the snap point nearest [pointer], if one is
  /// close enough.
  void _dragLinkEnd(
    String linkId,
    bool isFrom,
    Offset pointer,
    Map<String, Rect> rects,
  ) {
    String? bestId;
    Anchor? bestAnchor;
    var best = _snapRadius;
    rects.forEach((id, r) {
      for (final a in kSnapAnchors) {
        final dist = (anchorPoint(r, a) - pointer).distance;
        if (dist <= best) {
          best = dist;
          bestId = id;
          bestAnchor = a;
        }
      }
    });
    if (bestId == null) return;
    _c.setLinkEnd(
      linkId,
      isFrom: isFrom,
      entityId: bestId!,
      anchor: bestAnchor!,
    );
  }

  Widget _buildHandle(
    DomainBox box,
    Rect rect,
    _HandleSpec h,
    double cw,
    double ch,
  ) {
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

  /// Floats a mini-menu above [anchor] (below it when there is no room),
  /// kept inside the canvas.
  Widget _placeMenu({
    required String key,
    required Rect anchor,
    required double height,
    required BoxConstraints cons,
    required Widget child,
  }) {
    var top = anchor.top - height - 10;
    if (top < 0) top = anchor.bottom + 10;
    top = top.clamp(0.0, math.max(0.0, cons.maxHeight - height)).toDouble();
    final left = anchor.left
        .clamp(0.0, math.max(0.0, cons.maxWidth - _menuWidth))
        .toDouble();
    return Positioned(
      key: ValueKey(key),
      left: left,
      top: top,
      width: _menuWidth,
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: child,
      ),
    );
  }
}

const double _linkMenuHeight = 88;

// ------------------------------------------------------------- entity boxes

/// Hatch strength when a box is merely selected, and while its popup is open
/// (quieter, so the popup is what the eye lands on).
const double _hatchSelected = 0.22;
const double _hatchEditing = 0.07;

/// Diagonal hatch drawn inside a selected box, in the box's own colour.
class _HatchPainter extends CustomPainter {
  const _HatchPainter(this.color, {this.spacing = 7, this.alpha = 0.22});

  final Color color;
  final double spacing;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter old) =>
      old.color != color || old.spacing != spacing || old.alpha != alpha;
}

class _EntityBoxView extends StatelessWidget {
  const _EntityBoxView({
    required this.entity,
    required this.color,
    required this.selected,
    required this.editing,
    required this.linkSource,
  });

  final EntityBox entity;
  final Color color;
  final bool selected;
  final bool editing;
  final bool linkSource;

  @override
  Widget build(BuildContext context) {
    final empty = entity.label.trim().isEmpty;
    final outline = linkSource ? _linkSourceColor : color;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: outline,
          width: (selected || linkSource) ? 2.5 : 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Stack(
          children: [
            if (selected)
              Positioned.fill(
                child: CustomPaint(
                  painter: _HatchPainter(
                    color,
                    spacing: 5,
                    alpha: editing ? _hatchEditing : _hatchSelected,
                  ),
                ),
              ),
            Row(
              children: [
                Container(
                  width: 3,
                  margin: const EdgeInsets.symmetric(vertical: 1),
                  color: color,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      empty ? 'Untitled' : entity.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Segoe UI',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontStyle: empty ? FontStyle.italic : FontStyle.normal,
                        color: empty ? const Color(0xFF9A9AA3) : color,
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

// ------------------------------------------------------------------- arrows

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.rects, this.links, this.selectedId, this.mirrors);

  final Map<String, Rect> rects;
  final List<ArrowLink> links;
  final String? selectedId;

  /// Arrows drawn on the mirrored side (see mirroredLinks).
  final Map<String, bool> mirrors;

  LinkRoute? _route(ArrowLink l) {
    final a = rects[l.from];
    final b = rects[l.to];
    if (a == null || b == null) return null;
    return routeLink(
      a,
      b,
      fromAnchor: l.fromAnchor,
      toAnchor: l.toAnchor,
      firstVertical: l.firstVertical,
      mirror: mirrors[l.id] ?? false,
    );
  }

  /// Id of the arrow closest to [p] within a few pixels, or null.
  String? linkAt(Offset p) {
    String? best;
    var bestDist = 7.0;
    for (final l in links) {
      final r = _route(l);
      if (r == null) continue;
      final d = distanceToRoute(r, p);
      if (d <= bestDist) {
        bestDist = d;
        best = l.id;
      }
    }
    return best;
  }

  @override
  bool? hitTest(Offset position) => linkAt(position) != null;

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in links) {
      final r = _route(l);
      if (r == null) continue;
      final selected = l.id == selectedId;
      final color = selected ? _arrowSelected : (l.color ?? _arrowColor);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.5 : 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      if (l.dashed) {
        paintDashed(canvas, r.path, stroke);
      } else {
        canvas.drawPath(r.path, stroke);
      }
      if (l.head) paintArrowHead(canvas, r, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) => true;
}

/// Small dots on every box's corners and edge middles, shown while an arrow
/// end is being dragged.
class _SnapMarkerPainter extends CustomPainter {
  _SnapMarkerPainter(this.rects);

  final List<Rect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = _arrowSelected.withValues(alpha: 0.55);
    for (final r in rects) {
      for (final a in kSnapAnchors) {
        canvas.drawCircle(anchorPoint(r, a), 3, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnapMarkerPainter old) => true;
}

// -------------------------------------------------------------- entity menu

class _EntityMenu extends StatefulWidget {
  const _EntityMenu({
    super.key,
    required this.entity,
    required this.color,
    required this.controller,
    required this.titleFocus,
    required this.onClose,
  });

  final VoidCallback onClose;
  final EntityBox entity;

  /// Effective colour (own colour, else the domain's).
  final Color color;
  final EditorController controller;
  final FocusNode titleFocus;

  @override
  State<_EntityMenu> createState() => _EntityMenuState();
}

class _EntityMenuState extends State<_EntityMenu> {
  late final TextEditingController _label = TextEditingController(
    text: widget.entity.label,
  );

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entity;
    final c = widget.controller;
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
                    controller: _label,
                    focusNode: widget.titleFocus,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Box name',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (v) => c.setEntityLabel(e.id, v),
                    onSubmitted: (_) => widget.onClose(),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete box (and its arrows)',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => c.removeEntity(e.id),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final sw in domainPalette)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tooltip(
                      message: 'Set border color',
                      child: GestureDetector(
                        onTap: () => c.setEntityColor(e.id, sw),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: sw,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: sw == widget.color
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

// ---------------------------------------------------------------- link menu

class _LinkMenu extends StatelessWidget {
  const _LinkMenu({super.key, required this.link, required this.controller});

  final ArrowLink link;
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Reset route (automatic ends and bend)',
                  icon: const Icon(Icons.restart_alt, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.resetLinkRouting(link.id),
                ),
                IconButton(
                  tooltip: link.head ? 'Hide arrowhead' : 'Show arrowhead',
                  icon: Icon(
                    link.head ? Icons.arrow_right_alt : Icons.remove,
                    size: 18,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.setLinkHead(link.id, !link.head),
                ),
                IconButton(
                  tooltip: link.dashed
                      ? 'Dashed - click for solid'
                      : 'Solid - click for dashed',
                  icon: Icon(
                    Icons.more_horiz,
                    size: 18,
                    color: link.dashed ? _arrowSelected : null,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      controller.setLinkDashed(link.id, !link.dashed),
                ),
                IconButton(
                  tooltip: 'Delete arrow',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => controller.removeLink(link.id),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Default color',
                  child: GestureDetector(
                    onTap: () => controller.setLinkColor(link.id, null),
                    child: _swatch(_arrowColor, link.color == null),
                  ),
                ),
                for (final sw in domainPalette)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Tooltip(
                      message: 'Arrow color',
                      child: GestureDetector(
                        onTap: () => controller.setLinkColor(link.id, sw),
                        child: _swatch(sw, link.color == sw),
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

  static Widget _swatch(Color c, bool on) => Container(
    width: 18,
    height: 18,
    decoration: BoxDecoration(
      color: c,
      shape: BoxShape.circle,
      border: Border.all(
        color: on ? const Color(0xFF2B2B33) : Colors.transparent,
        width: 2,
      ),
    ),
  );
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
  const _DomainBoxView({
    required this.box,
    required this.selected,
    required this.editing,
  });

  final DomainBox box;
  final bool selected;
  final bool editing;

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
            if (selected)
              Positioned.fill(
                child: CustomPaint(
                  painter: _HatchPainter(
                    box.color,
                    alpha: editing ? _hatchEditing : _hatchSelected,
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 3,
              child: ColoredBox(color: box.color),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              // Full width so the title can be right-justified.
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  empty ? 'Untitled domain' : box.title,
                  textAlign: TextAlign.right,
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
    required this.onClose,
  });

  final VoidCallback onClose;
  final DomainBox box;
  final EditorController controller;
  final FocusNode titleFocus;

  @override
  State<_MiniMenu> createState() => _MiniMenuState();
}

class _MiniMenuState extends State<_MiniMenu> {
  late final TextEditingController _title = TextEditingController(
    text: widget.box.title,
  );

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
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                    ),
                    onChanged: (v) => widget.controller.setTitle(box.id, v),
                    onSubmitted: (_) => widget.onClose(),
                  ),
                ),
                IconButton(
                  tooltip: 'Add box',
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.controller.addEntity(box.id),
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

/// The snap lattice of one domain: [origin] is where a box's top-left sits at
/// its smallest position, and the dots fill all of [area] on that lattice.
class _SnapGrid {
  const _SnapGrid(this.origin, this.area, this.color);

  final Offset origin;
  final Rect area;
  final Color color;
}

class _SnapGridPainter extends CustomPainter {
  _SnapGridPainter(this.grids);

  final List<_SnapGrid> grids;

  @override
  void paint(Canvas canvas, Size size) {
    for (final g in grids) {
      final p = Paint()..color = g.color.withValues(alpha: 0.28);
      final first = Offset(
        g.origin.dx -
            ((g.origin.dx - g.area.left) / _entSnap).floor() * _entSnap,
        g.origin.dy -
            ((g.origin.dy - g.area.top) / _entSnap).floor() * _entSnap,
      );
      for (var x = first.dx; x <= g.area.right; x += _entSnap) {
        for (var y = first.dy; y <= g.area.bottom; y += _entSnap) {
          canvas.drawCircle(Offset(x, y), 1.3, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnapGridPainter old) => true;
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.grid, this.cols, this.rows, this.showLines);

  final Rect grid;
  final int cols;
  final int rows;
  final bool showLines;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(grid, Paint()..color = const Color(0xFFFAFAFD));
    if (!showLines) return;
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
      old.grid != grid ||
      old.cols != cols ||
      old.rows != rows ||
      old.showLines != showLines;
}
