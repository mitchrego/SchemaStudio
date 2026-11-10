import 'dart:ui';

/// Visual style of an entity box.
enum EntityStyle {
  /// Standard white box with a coloured accent bar.
  box,

  /// Smaller box used for "version" / "key result" style entities.
  small,

  /// Fully rounded pill with a person icon (actors such as Team, User).
  pill,

  /// White box with a black outline (Work Item).
  outline,

  /// Pennant shaped marker (Milestone).
  flag,
}

/// How a relationship line is routed between two entities.
enum LinkKind {
  /// Down from the parent's left edge, then across into the child (tree).
  elbow,

  /// Straight line, right edge of `from` to left edge of `to`.
  straight,

  /// Straight line, bottom-centre of `from` to top-centre of `to`.
  vertical,

  /// Smooth S-curve, right edge of `from` to left edge of `to`.
  curve,
}

/// A titled panel that groups related entities (e.g. "Budgeting").
class Domain {
  const Domain(this.id, this.title, this.rect, {this.nested = false});

  final String id;
  final String title;

  /// Position and size in canvas coordinates.
  final Rect rect;

  /// Nested groups (e.g. "Portfolio") are drawn as a lightweight outline
  /// inside another domain instead of a full panel.
  final bool nested;
}

/// A single entity of the schema.
class Entity {
  const Entity({
    required this.id,
    required this.label,
    required this.domain,
    required this.x,
    required this.cy,
    required this.color,
    this.style = EntityStyle.box,
    this.width,
  });

  final String id;
  final String label;
  final String domain;

  /// Left edge, in canvas coordinates.
  final double x;

  /// Vertical centre, in canvas coordinates.
  final double cy;
  final Color color;
  final EntityStyle style;

  /// Fixed width; when null the width is derived from the label.
  final double? width;
}

/// A line between two entities.
class Relationship {
  const Relationship(this.from, this.to, this.kind, {this.dx = 8});

  final String from;
  final String to;
  final LinkKind kind;

  /// For [LinkKind.elbow]: offset of the vertical trunk from the parent's
  /// left edge.
  final double dx;
}

/// A rotated, bracketed time-box label (Work and Plans panel).
class Timebox {
  const Timebox(
    this.label,
    this.lineX,
    this.top,
    this.bottom,
    this.textY,
    this.color,
  );

  final String label;
  final double lineX;
  final double top;
  final double bottom;
  final double textY;
  final Color color;
}

class SchemaModel {
  const SchemaModel({
    required this.canvasSize,
    required this.domains,
    required this.entities,
    required this.relationships,
    required this.timeboxes,
  });

  final Size canvasSize;
  final List<Domain> domains;
  final List<Entity> entities;
  final List<Relationship> relationships;
  final List<Timebox> timeboxes;
}
