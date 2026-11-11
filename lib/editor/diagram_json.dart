import 'dart:convert';
import 'dart:ui' show Color;

import 'domain_box.dart';
import 'entity_box.dart';
import 'link_routing.dart' show kSnapAnchors;

/// Version written to, and required from, saved diagram files.
const int diagramVersion = 1;

/// Everything that is saved: the grid, its domains, the boxes and the arrows.
/// Selection and the active tool are editor state and are not saved.
class DiagramData {
  const DiagramData({
    required this.cols,
    required this.rows,
    required this.boxes,
    required this.entities,
    required this.links,
  });

  final int cols;
  final int rows;
  final List<DomainBox> boxes;
  final List<EntityBox> entities;
  final List<ArrowLink> links;
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Serialises [d] as pretty-printed JSON.
String encodeDiagram(DiagramData d) {
  final map = <String, Object?>{
    'version': diagramVersion,
    'grid': {'cols': d.cols, 'rows': d.rows},
    'domains': [
      for (final b in d.boxes)
        {
          'id': b.id,
          'title': b.title,
          'col': b.col,
          'row': b.row,
          'w': b.w,
          'h': b.h,
          'color': _hex(b.color),
        },
    ],
    'entities': [
      for (final e in d.entities)
        {
          'id': e.id,
          'domain': e.domainId,
          'label': e.label,
          'fx': e.fx,
          'fy': e.fy,
          'color': e.color == null ? null : _hex(e.color!),
        },
    ],
    'links': [
      for (final l in d.links)
        {
          'id': l.id,
          'from': l.from,
          'to': l.to,
          if (l.fromAnchor != null)
            'fromAnchor': [l.fromAnchor!.ax, l.fromAnchor!.ay],
          if (l.toAnchor != null) 'toAnchor': [l.toAnchor!.ax, l.toAnchor!.ay],
          if (l.firstVertical != null) 'firstVertical': l.firstVertical,
          if (l.dashed) 'dashed': true,
          if (l.color != null) 'color': _hex(l.color!),
          if (!l.head) 'head': false,
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(map);
}

// ------------------------------------------------------------------ parsing

T _req<T>(Map<String, Object?> m, String key) {
  final v = m[key];
  if (v is! T) {
    throw FormatException('"$key" is missing or has the wrong type.');
  }
  return v;
}

Map<String, Object?> _asMap(Object? v, String where) {
  if (v is! Map<String, Object?>) {
    throw FormatException('$where must be an object.');
  }
  return v;
}

int _int(Map<String, Object?> m, String key, int min, int max) {
  final v = _req<int>(m, key);
  if (v < min || v > max) {
    throw FormatException('"$key" must be between $min and $max (got $v).');
  }
  return v;
}

double _unit(Map<String, Object?> m, String key) {
  final v = _req<num>(m, key).toDouble();
  if (v.isNaN || v < 0 || v > 1) {
    throw FormatException('"$key" must be between 0 and 1.');
  }
  return v;
}

/// Optional `[ax, ay]` snap point; each value must be 0, 0.5 or 1 and the
/// point must lie on the box outline.
Anchor? _anchor(Map<String, Object?> m, String key, String linkId) {
  final v = m[key];
  if (v == null) return null;
  const ok = [0.0, 0.5, 1.0];
  if (v is List<Object?> && v.length == 2 && v[0] is num && v[1] is num) {
    final a = Anchor((v[0] as num).toDouble(), (v[1] as num).toDouble());
    if (kSnapAnchors.contains(a) && ok.contains(a.ax) && ok.contains(a.ay)) {
      return a;
    }
  }
  throw FormatException('Arrow "$linkId" has an invalid "$key".');
}

final RegExp _hexColor = RegExp(r'^#[0-9A-Fa-f]{6}$');

Color _color(String s) {
  if (!_hexColor.hasMatch(s)) {
    throw FormatException('"$s" is not a #RRGGBB colour.');
  }
  return Color(0xFF000000 | int.parse(s.substring(1), radix: 16));
}

List<Map<String, Object?>> _items(Map<String, Object?> root, String key) {
  final v = _req<List<Object?>>(root, key);
  return [for (final x in v) _asMap(x, 'Each entry of "$key"')];
}

/// Parses and validates a saved diagram. Throws [FormatException] with a
/// readable message for anything malformed, so a bad file never half-loads.
DiagramData parseDiagram(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const FormatException('The file is not valid JSON.');
  }
  final root = _asMap(decoded, 'The file');
  final version = root['version'];
  if (version != diagramVersion) {
    throw FormatException('Unsupported diagram version: $version.');
  }

  final grid = _asMap(root['grid'], '"grid"');
  final cols = _int(grid, 'cols', 1, 50);
  final rows = _int(grid, 'rows', 1, 50);

  final boxes = <DomainBox>[];
  for (final m in _items(root, 'domains')) {
    final id = _req<String>(m, 'id');
    if (id.isEmpty || boxes.any((b) => b.id == id)) {
      throw FormatException('Domain id "$id" is empty or duplicated.');
    }
    final col = _int(m, 'col', 0, cols - 1);
    final row = _int(m, 'row', 0, rows - 1);
    final w = _int(m, 'w', 1, cols);
    final h = _int(m, 'h', 1, rows);
    if (col + w > cols || row + h > rows) {
      throw FormatException('Domain "$id" lies outside the grid.');
    }
    for (final o in boxes) {
      if (col < o.col + o.w &&
          o.col < col + w &&
          row < o.row + o.h &&
          o.row < row + h) {
        throw FormatException('Domains "$id" and "${o.id}" overlap.');
      }
    }
    boxes.add(
      DomainBox(
        id: id,
        col: col,
        row: row,
        w: w,
        h: h,
        title: _req<String>(m, 'title'),
        color: _color(_req<String>(m, 'color')),
      ),
    );
  }

  final entities = <EntityBox>[];
  for (final m in _items(root, 'entities')) {
    final id = _req<String>(m, 'id');
    if (id.isEmpty || entities.any((e) => e.id == id)) {
      throw FormatException('Box id "$id" is empty or duplicated.');
    }
    final domain = _req<String>(m, 'domain');
    if (!boxes.any((b) => b.id == domain)) {
      throw FormatException('Box "$id" is in unknown domain "$domain".');
    }
    final c = m['color'];
    if (c != null && c is! String) {
      throw const FormatException('"color" must be a string or null.');
    }
    entities.add(
      EntityBox(
        id: id,
        domainId: domain,
        label: _req<String>(m, 'label'),
        fx: _unit(m, 'fx'),
        fy: _unit(m, 'fy'),
        color: c == null ? null : _color(c as String),
      ),
    );
  }

  final links = <ArrowLink>[];
  for (final m in _items(root, 'links')) {
    final id = _req<String>(m, 'id');
    final from = _req<String>(m, 'from');
    final to = _req<String>(m, 'to');
    if (id.isEmpty || links.any((l) => l.id == id)) {
      throw FormatException('Arrow id "$id" is empty or duplicated.');
    }
    if (from == to ||
        !entities.any((e) => e.id == from) ||
        !entities.any((e) => e.id == to)) {
      throw FormatException(
        'Arrow "$id" must join two different, existing boxes.',
      );
    }
    // 'aux' is the name an earlier version of this file format used.
    final dashed = m['dashed'] ?? m['aux'] ?? false;
    final fv = m['firstVertical'];
    final head = m['head'] ?? true;
    final lc = m['color'];
    if (dashed is! bool ||
        head is! bool ||
        (fv != null && fv is! bool) ||
        (lc != null && lc is! String)) {
      throw FormatException(
        'Arrow "$id" has a malformed dashed, head, firstVertical or color.',
      );
    }
    links.add(
      ArrowLink(
        id: id,
        from: from,
        to: to,
        fromAnchor: _anchor(m, 'fromAnchor', id),
        toAnchor: _anchor(m, 'toAnchor', id),
        dashed: dashed,
        firstVertical: fv as bool?,
        head: head,
        color: lc == null ? null : _color(lc as String),
      ),
    );
  }

  return DiagramData(
    cols: cols,
    rows: rows,
    boxes: boxes,
    entities: entities,
    links: links,
  );
}
