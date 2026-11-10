import 'dart:ui' show Color;

import '../schema/models.dart' show LinkKind;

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

/// An arrow from a parent entity to a child entity.
class ArrowLink {
  const ArrowLink({
    required this.id,
    required this.from,
    required this.to,
    required this.kind,
  });

  final String id;

  /// Parent entity id (the arrow starts here).
  final String from;

  /// Child entity id (the arrowhead points here).
  final String to;
  final LinkKind kind;

  ArrowLink copyWith({LinkKind? kind}) =>
      ArrowLink(id: id, from: from, to: to, kind: kind ?? this.kind);
}
