import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'diagram_json.dart';
import 'domain_box.dart';
import 'entity_box.dart';
import 'palette.dart';

/// What a click on the canvas does.
enum EditorTool {
  /// Select, move and resize (default).
  select,

  /// Click inside a domain to drop a box there.
  box,

  /// Click a parent box, then a child box, to draw an arrow.
  arrow,
}

/// State and rules for the grid canvas and its domain boxes.
///
/// The UI never mutates boxes directly; every change goes through here so the
/// rules (bounds, no overlap, shrink only when empty) live in one place.
class EditorController extends ChangeNotifier {
  static const int minGrid = 1;
  static const int maxGrid = 50;

  int _cols = 10;
  int _rows = 10;
  int _nextId = 1;
  int _nextEntityId = 1;
  int _nextLinkId = 1;
  EditorTool _tool = EditorTool.select;
  bool _newLinkDashed = false;

  // At most one of these is set at a time (see select / selectEntity /
  // selectLink); _linkFromId is the pending parent while drawing an arrow.
  String? _selectedId;
  String? _selectedEntityId;
  String? _selectedLinkId;
  String? _linkFromId;

  final List<DomainBox> _boxes = [];
  final List<EntityBox> _entities = [];
  final List<ArrowLink> _links = [];

  bool _gridVisible = true;

  /// Whether the canvas draws its grid lines. Turned off while exporting a PNG.
  bool get gridVisible => _gridVisible;
  set gridVisible(bool v) {
    if (_gridVisible == v) return;
    _gridVisible = v;
    notifyListeners();
  }

  int get cols => _cols;
  int get rows => _rows;
  List<DomainBox> get boxes => List.unmodifiable(_boxes);
  List<EntityBox> get entities => List.unmodifiable(_entities);
  List<ArrowLink> get links => List.unmodifiable(_links);
  String? get selectedId => _selectedId;
  String? get selectedEntityId => _selectedEntityId;
  String? get selectedLinkId => _selectedLinkId;

  /// Parent entity of the arrow being drawn, or null when not linking.
  String? get linkFromId => _linkFromId;
  bool get isLinking => _linkFromId != null;

  EntityBox? get selectedEntity =>
      _selectedEntityId == null ? null : entityById(_selectedEntityId!);
  ArrowLink? get selectedLink =>
      _selectedLinkId == null ? null : linkById(_selectedLinkId!);

  DomainBox? get selected {
    for (final b in _boxes) {
      if (b.id == _selectedId) return b;
    }
    return null;
  }

  // ----------------------------------------------------------- save / load

  /// Everything that gets saved (selection and tool are not part of it).
  DiagramData snapshot() => DiagramData(
    cols: _cols,
    rows: _rows,
    boxes: List.of(_boxes),
    entities: List.of(_entities),
    links: List.of(_links),
  );

  /// Replaces the whole diagram with [d] (already validated by
  /// [parseDiagram]) and resets selection, tool and id counters.
  void replaceDiagram(DiagramData d) {
    _cols = d.cols;
    _rows = d.rows;
    _boxes
      ..clear()
      ..addAll(d.boxes);
    _entities
      ..clear()
      ..addAll(d.entities);
    _links
      ..clear()
      ..addAll(d.links);
    _nextId = _nextAfter(_boxes.map((b) => b.id));
    _nextEntityId = _nextAfter(_entities.map((e) => e.id));
    _nextLinkId = _nextAfter(_links.map((l) => l.id));
    _tool = EditorTool.select;
    _selectedId = null;
    _selectedEntityId = null;
    _selectedLinkId = null;
    _linkFromId = null;
    notifyListeners();
  }

  /// One more than the highest trailing number among ids like `domain_7`.
  static int _nextAfter(Iterable<String> ids) {
    var max = 0;
    for (final id in ids) {
      final m = RegExp(r'(\d+)$').firstMatch(id);
      final n = m == null ? 0 : int.parse(m.group(1)!);
      if (n > max) max = n;
    }
    return max + 1;
  }

  // ------------------------------------------------------------------ grid

  /// Smallest column / row count that still contains every box.
  int get _minCols =>
      _boxes.fold(minGrid, (m, b) => b.col + b.w > m ? b.col + b.w : m);
  int get _minRows =>
      _boxes.fold(minGrid, (m, b) => b.row + b.h > m ? b.row + b.h : m);

  /// Why the last column cannot be removed, or null if it can.
  String? get colsShrinkBlocked {
    if (_cols <= minGrid) return 'Minimum is $minGrid column';
    if (_cols <= _minCols) return 'Column $_cols is occupied';
    return null;
  }

  /// Why the last row cannot be removed, or null if it can.
  String? get rowsShrinkBlocked {
    if (_rows <= minGrid) return 'Minimum is $minGrid row';
    if (_rows <= _minRows) return 'Row $_rows is occupied';
    return null;
  }

  bool get canGrowCols => _cols < maxGrid;
  bool get canGrowRows => _rows < maxGrid;

  /// Sets the column count. Growing is always allowed (up to [maxGrid]);
  /// shrinking stops at the last occupied column. Returns the resulting count.
  int setCols(int n) {
    final target = n.clamp(minGrid, maxGrid).clamp(_minCols, maxGrid);
    if (target != _cols) {
      _cols = target;
      notifyListeners();
    }
    return _cols;
  }

  /// Sets the row count; same rules as [setCols]. Returns the resulting count.
  int setRows(int n) {
    final target = n.clamp(minGrid, maxGrid).clamp(_minRows, maxGrid);
    if (target != _rows) {
      _rows = target;
      notifyListeners();
    }
    return _rows;
  }

  // ----------------------------------------------------------------- boxes

  /// Whether a w x h box at (col, row) is inside the grid and overlaps no
  /// other box (ignoring [ignoreId]).
  bool fits(int col, int row, int w, int h, {String? ignoreId}) {
    if (w < 1 || h < 1 || col < 0 || row < 0) return false;
    if (col + w > _cols || row + h > _rows) return false;
    for (final b in _boxes) {
      if (b.id == ignoreId) continue;
      if (col < b.col + b.w &&
          b.col < col + w &&
          row < b.row + b.h &&
          b.row < row + h) {
        return false;
      }
    }
    return true;
  }

  /// Adds a default-sized box in the first free spot (row-major) and selects
  /// it. Returns false when there is no free space.
  bool addDomain() {
    final w = _cols < 3 ? _cols : 3;
    final h = _rows < 2 ? _rows : 2;
    for (var r = 0; r + h <= _rows; r++) {
      for (var c = 0; c + w <= _cols; c++) {
        if (fits(c, r, w, h)) {
          final id = 'domain_$_nextId';
          _boxes.add(
            DomainBox(
              id: id,
              col: c,
              row: r,
              w: w,
              h: h,
              title: 'Domain $_nextId',
              color: domainPalette.first,
            ),
          );
          _nextId++;
          _tool = EditorTool.select;
          _selectedEntityId = null;
          _selectedLinkId = null;
          _linkFromId = null;
          _selectedId = id;
          notifyListeners();
          return true;
        }
      }
    }
    return false;
  }

  /// Moves / resizes a box if the new placement is valid. Returns whether it
  /// was applied.
  bool tryPlace(String id, int col, int row, int w, int h) {
    final i = _boxes.indexWhere((b) => b.id == id);
    if (i < 0 || !fits(col, row, w, h, ignoreId: id)) return false;
    final b = _boxes[i];
    if (b.col == col && b.row == row && b.w == w && b.h == h) return true;
    _boxes[i] = b.copyWith(col: col, row: row, w: w, h: h);
    notifyListeners();
    return true;
  }

  void setTitle(String id, String title) {
    final i = _boxes.indexWhere((b) => b.id == id);
    if (i < 0) return;
    _boxes[i] = _boxes[i].copyWith(title: title);
    notifyListeners();
  }

  void setColor(String id, Color color) {
    final i = _boxes.indexWhere((b) => b.id == id);
    if (i < 0) return;
    _boxes[i] = _boxes[i].copyWith(color: color);
    notifyListeners();
  }

  /// Deletes a domain together with its entity boxes and their arrows.
  void remove(String id) {
    final gone = _entities
        .where((e) => e.domainId == id)
        .map((e) => e.id)
        .toSet();
    _entities.removeWhere((e) => gone.contains(e.id));
    _links.removeWhere((l) => gone.contains(l.from) || gone.contains(l.to));
    _boxes.removeWhere((b) => b.id == id);
    if (_selectedId == id) _selectedId = null;
    if (gone.contains(_selectedEntityId)) _selectedEntityId = null;
    if (gone.contains(_linkFromId)) _linkFromId = null;
    if (_selectedLinkId != null && linkById(_selectedLinkId!) == null) {
      _selectedLinkId = null;
    }
    notifyListeners();
  }

  /// Selects a domain (or clears the whole selection with null).
  void select(String? id) {
    if (_selectedId == id &&
        _selectedEntityId == null &&
        _selectedLinkId == null &&
        _linkFromId == null) {
      return;
    }
    _selectedId = id;
    _selectedEntityId = null;
    _selectedLinkId = null;
    _linkFromId = null;
    notifyListeners();
  }

  // -------------------------------------------------------------- entities

  EntityBox? entityById(String id) {
    for (final e in _entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Adds an entity box inside [domainId], cascaded so new boxes do not sit
  /// exactly on top of each other, and selects it.
  void addEntity(String domainId) {
    if (!_boxes.any((b) => b.id == domainId)) return;
    final n = _entities.where((e) => e.domainId == domainId).length;
    final id = 'entity_$_nextEntityId';
    _entities.add(
      EntityBox(
        id: id,
        domainId: domainId,
        label: 'Entity $_nextEntityId',
        fx: (0.05 + 0.15 * (n % 6)).clamp(0.0, 1.0),
        fy: (0.1 + 0.22 * (n % 4)).clamp(0.0, 1.0),
      ),
    );
    _nextEntityId++;
    _selectedId = null;
    _selectedLinkId = null;
    _linkFromId = null;
    _selectedEntityId = id;
    notifyListeners();
  }

  void selectEntity(String id) {
    if (_selectedEntityId == id &&
        _selectedId == null &&
        _selectedLinkId == null &&
        _linkFromId == null) {
      return;
    }
    _selectedId = null;
    _selectedLinkId = null;
    _linkFromId = null;
    _selectedEntityId = id;
    notifyListeners();
  }

  void moveEntity(String id, double fx, double fy) {
    final i = _entities.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final nx = fx.clamp(0.0, 1.0).toDouble();
    final ny = fy.clamp(0.0, 1.0).toDouble();
    if (_entities[i].fx == nx && _entities[i].fy == ny) return;
    _entities[i] = _entities[i].copyWith(fx: nx, fy: ny);
    notifyListeners();
  }

  void setEntityLabel(String id, String label) {
    final i = _entities.indexWhere((e) => e.id == id);
    if (i < 0) return;
    _entities[i] = _entities[i].copyWith(label: label);
    notifyListeners();
  }

  void setEntityColor(String id, Color color) {
    final i = _entities.indexWhere((e) => e.id == id);
    if (i < 0) return;
    _entities[i] = _entities[i].copyWith(color: color);
    notifyListeners();
  }

  void removeEntity(String id) {
    _entities.removeWhere((e) => e.id == id);
    _links.removeWhere((l) => l.from == id || l.to == id);
    _selectedEntityId = null;
    _linkFromId = null;
    notifyListeners();
  }

  // ----------------------------------------------------------------- arrows

  ArrowLink? linkById(String id) {
    for (final l in _links) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// Arrow tool: first click picks the parent, second click the child (which
  /// snaps back to the select tool). Clicking the parent again cancels.
  void arrowToolTap(String entityId) {
    final from = _linkFromId;
    if (from == null) {
      _linkFromId = entityId;
      notifyListeners();
    } else if (from == entityId) {
      _linkFromId = null;
      notifyListeners();
    } else {
      completeLink(entityId);
    }
  }

  // ------------------------------------------------------------------ tools

  EditorTool get tool => _tool;

  bool get hasSelection =>
      _selectedId != null ||
      _selectedEntityId != null ||
      _selectedLinkId != null;

  /// Switches tool. Leaving the select tool clears the selection so no
  /// context menu or handles linger.
  void setTool(EditorTool t) {
    if (_tool == t) return;
    _tool = t;
    _linkFromId = null;
    if (t != EditorTool.select) {
      _selectedId = null;
      _selectedEntityId = null;
      _selectedLinkId = null;
    }
    notifyListeners();
  }

  /// Esc: abandon a half-drawn arrow, otherwise return to the select tool.
  void cancelTool() {
    if (_linkFromId != null) {
      _linkFromId = null;
      notifyListeners();
    } else {
      setTool(EditorTool.select);
    }
  }

  /// Whether new arrows are dashed; also applies to the selected arrow.
  bool get newLinkDashed => _newLinkDashed;
  void setNewLinkDashed(bool dashed) {
    _newLinkDashed = dashed;
    final l = selectedLink;
    if (l != null) {
      setLinkDashed(l.id, dashed);
      return;
    }
    notifyListeners();
  }

  /// Deletes whatever is selected (domain, box or arrow).
  void deleteSelection() {
    if (_selectedId != null) {
      remove(_selectedId!);
    } else if (_selectedEntityId != null) {
      removeEntity(_selectedEntityId!);
    } else if (_selectedLinkId != null) {
      removeLink(_selectedLinkId!);
    }
  }

  /// Label the next new box will get (lets the canvas size it up front).
  String get nextEntityLabel => 'Entity $_nextEntityId';

  /// Box tool: drops a new box in [domainId] at the given fractional
  /// position, selects it and snaps back to the select tool.
  void placeEntityAt(String domainId, double fx, double fy) {
    if (!_boxes.any((b) => b.id == domainId)) return;
    final id = 'entity_$_nextEntityId';
    _entities.add(
      EntityBox(
        id: id,
        domainId: domainId,
        label: nextEntityLabel,
        fx: fx.clamp(0.0, 1.0).toDouble(),
        fy: fy.clamp(0.0, 1.0).toDouble(),
      ),
    );
    _nextEntityId++;
    _tool = EditorTool.select;
    _selectedId = null;
    _selectedLinkId = null;
    _linkFromId = null;
    _selectedEntityId = id;
    notifyListeners();
  }

  /// Finishes link mode: draws an arrow from the pending parent to [toId] and
  /// selects it. Several arrows may join the same two boxes; the canvas routes
  /// them on opposite sides (see mirroredLinks).
  void completeLink(String toId) {
    final from = _linkFromId;
    if (from == null || from == toId || entityById(toId) == null) return;
    final link = ArrowLink(
      id: 'link_$_nextLinkId',
      from: from,
      to: toId,
      dashed: _newLinkDashed,
    );
    _nextLinkId++;
    _links.add(link);
    _linkFromId = null;
    _tool = EditorTool.select;
    _selectedId = null;
    _selectedEntityId = null;
    _selectedLinkId = link.id;
    notifyListeners();
  }

  void selectLink(String id) {
    if (_selectedLinkId == id &&
        _selectedId == null &&
        _selectedEntityId == null &&
        _linkFromId == null) {
      return;
    }
    _selectedId = null;
    _selectedEntityId = null;
    _linkFromId = null;
    _selectedLinkId = id;
    notifyListeners();
  }

  /// Returns the arrow to automatic end points and bend.
  void resetLinkRouting(String id) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _links[i] = _links[i].copyWith(
      fromAnchor: null,
      toAnchor: null,
      firstVertical: null,
    );
    notifyListeners();
  }

  /// Picks which way the arrow's single bend goes (null = automatic).
  void setLinkFirstVertical(String id, bool? firstVertical) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0 || _links[i].firstVertical == firstVertical) return;
    _links[i] = _links[i].copyWith(firstVertical: firstVertical);
    notifyListeners();
  }

  /// Colour for the arrow; null restores the default.
  void setLinkColor(String id, Color? color) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _links[i] = _links[i].copyWith(color: color);
    notifyListeners();
  }

  void setLinkHead(String id, bool head) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _links[i] = _links[i].copyWith(head: head);
    notifyListeners();
  }

  /// Makes the arrow dashed or solid.
  void setLinkDashed(String id, bool dashed) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0) return;
    _links[i] = _links[i].copyWith(dashed: dashed);
    notifyListeners();
  }

  /// Pins one end of the arrow to [anchor] on [entityId] (which may be a
  /// different box than before). Ignored if it would join a box to itself.
  void setLinkEnd(
    String id, {
    required bool isFrom,
    required String entityId,
    required Anchor anchor,
  }) {
    final i = _links.indexWhere((l) => l.id == id);
    if (i < 0 || entityById(entityId) == null) return;
    final l = _links[i];
    final from = isFrom ? entityId : l.from;
    final to = isFrom ? l.to : entityId;
    if (from == to) return;
    final next = isFrom
        ? l.copyWith(from: from, fromAnchor: anchor)
        : l.copyWith(to: to, toAnchor: anchor);
    if (next.from == l.from &&
        next.to == l.to &&
        next.fromAnchor == l.fromAnchor &&
        next.toAnchor == l.toAnchor) {
      return;
    }
    _links[i] = next;
    notifyListeners();
  }

  void removeLink(String id) {
    _links.removeWhere((l) => l.id == id);
    if (_selectedLinkId == id) _selectedLinkId = null;
    notifyListeners();
  }
}
