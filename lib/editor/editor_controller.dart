import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'domain_box.dart';
import 'palette.dart';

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
  String? _selectedId;
  final List<DomainBox> _boxes = [];

  int get cols => _cols;
  int get rows => _rows;
  List<DomainBox> get boxes => List.unmodifiable(_boxes);
  String? get selectedId => _selectedId;

  DomainBox? get selected {
    for (final b in _boxes) {
      if (b.id == _selectedId) return b;
    }
    return null;
  }

  // ------------------------------------------------------------------ grid

  /// Smallest column / row count that still contains every box.
  int get _minCols => _boxes.fold(minGrid, (m, b) => b.col + b.w > m ? b.col + b.w : m);
  int get _minRows => _boxes.fold(minGrid, (m, b) => b.row + b.h > m ? b.row + b.h : m);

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
          _boxes.add(DomainBox(
            id: id,
            col: c,
            row: r,
            w: w,
            h: h,
            title: 'Domain $_nextId',
            color: domainPalette.first,
          ));
          _nextId++;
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

  void remove(String id) {
    _boxes.removeWhere((b) => b.id == id);
    if (_selectedId == id) _selectedId = null;
    notifyListeners();
  }

  void select(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }
}
