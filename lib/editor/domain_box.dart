import 'dart:ui';

/// A domain panel placed on the grid. Position and size are in grid cells,
/// not pixels, so boxes scale with the window and with the grid.
class DomainBox {
  const DomainBox({
    required this.id,
    required this.col,
    required this.row,
    required this.w,
    required this.h,
    required this.title,
    required this.color,
  });

  final String id;

  /// Zero-based column / row of the top-left cell.
  final int col;
  final int row;

  /// Size in cells (always >= 1).
  final int w;
  final int h;

  final String title;
  final Color color;

  DomainBox copyWith({
    int? col,
    int? row,
    int? w,
    int? h,
    String? title,
    Color? color,
  }) =>
      DomainBox(
        id: id,
        col: col ?? this.col,
        row: row ?? this.row,
        w: w ?? this.w,
        h: h ?? this.h,
        title: title ?? this.title,
        color: color ?? this.color,
      );
}
