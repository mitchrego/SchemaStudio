import 'dart:ui' show Color;

/// An entity box inside a domain. Its position is stored as a fraction
/// (0..1) of the free space inside the owning domain, so it stays inside the
/// domain when the domain is moved, resized or the window changes size.
class EntityBox {
  const EntityBox({
    required this.id,
    required this.domainId,
    required this.label,
    required this.fx,
    required this.fy,
    this.color,
  });

  final String id;
  final String domainId;
  final String label;

  /// Horizontal / vertical position within the domain, 0 = left / top,
  /// 1 = right / bottom.
  final double fx;
  final double fy;

  /// Border / accent colour; null follows the owning domain's colour.
  final Color? color;

  EntityBox copyWith({String? label, double? fx, double? fy, Color? color}) =>
      EntityBox(
        id: id,
        domainId: domainId,
        label: label ?? this.label,
        fx: fx ?? this.fx,
        fy: fy ?? this.fy,
        color: color ?? this.color,
      );
}

/// A snap point on a box outline: a corner or the middle of an edge, as
/// fractions of the box (0 = left / top, 0.5 = middle, 1 = right / bottom).
class Anchor {
  const Anchor(this.ax, this.ay);

  final double ax;
  final double ay;

  @override
  bool operator ==(Object other) =>
      other is Anchor && other.ax == ax && other.ay == ay;

  @override
  int get hashCode => Object.hash(ax, ay);
}

const Object _keep = Object();

/// An arrow from a parent entity to a child entity, routed with a single
/// 90 degree bend.
class ArrowLink {
  const ArrowLink({
    required this.id,
    required this.from,
    required this.to,
    this.fromAnchor,
    this.toAnchor,
    this.firstVertical,
    this.dashed = false,
    this.color,
    this.head = true,
  });

  final String id;

  /// Parent entity id (the arrow starts here).
  final String from;

  /// Child entity id (the arrowhead points here).
  final String to;

  /// Where the arrow is pinned on its boxes; null = automatic.
  final Anchor? fromAnchor;
  final Anchor? toAnchor;

  /// Which of the two possible bends the arrow takes: true = first segment
  /// vertical, false = horizontal, null = chosen automatically.
  final bool? firstVertical;

  /// Dashed rather than solid line.
  final bool dashed;

  /// Line colour; null = the default arrow colour.
  final Color? color;

  /// Whether the line ends in an arrowhead.
  final bool head;

  /// Pass `null` explicitly to clear [fromAnchor], [toAnchor],
  /// [firstVertical] or [color];
  /// leave a parameter out to keep it.
  ArrowLink copyWith({
    String? from,
    String? to,
    Object? fromAnchor = _keep,
    Object? toAnchor = _keep,
    Object? firstVertical = _keep,
    bool? dashed,
    Object? color = _keep,
    bool? head,
  }) => ArrowLink(
    id: id,
    from: from ?? this.from,
    to: to ?? this.to,
    fromAnchor: identical(fromAnchor, _keep)
        ? this.fromAnchor
        : fromAnchor as Anchor?,
    toAnchor: identical(toAnchor, _keep) ? this.toAnchor : toAnchor as Anchor?,
    firstVertical: identical(firstVertical, _keep)
        ? this.firstVertical
        : firstVertical as bool?,
    dashed: dashed ?? this.dashed,
    color: identical(color, _keep) ? this.color : color as Color?,
    head: head ?? this.head,
  );
}
