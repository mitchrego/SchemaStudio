import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:schema_studio/editor/diagram_json.dart';
import 'package:schema_studio/editor/editor_controller.dart';
import 'package:schema_studio/editor/editor_page.dart';
import 'package:schema_studio/editor/entity_box.dart';
import 'package:schema_studio/editor/link_routing.dart';
import 'package:schema_studio/main.dart';
import 'package:schema_studio/schema/schema_data.dart';

void main() {
  routingTests();
  group('reference schema data', () {
    test('every relationship references existing entities', () {
      final ids = referenceSchema.entities.map((e) => e.id).toSet();
      expect(ids.length, referenceSchema.entities.length, reason: 'unique ids');
      for (final r in referenceSchema.relationships) {
        expect(ids, contains(r.from));
        expect(ids, contains(r.to));
      }
      final domains = referenceSchema.domains.map((d) => d.id).toSet();
      for (final e in referenceSchema.entities) {
        expect(domains, contains(e.domain));
      }
    });
  });

  group('EditorController', () {
    test('starts as an empty 10 x 10 grid', () {
      final c = EditorController();
      expect(c.cols, 10);
      expect(c.rows, 10);
      expect(c.boxes, isEmpty);
    });

    test('addDomain places boxes in free space without overlap', () {
      final c = EditorController();
      expect(c.addDomain(), isTrue);
      expect(c.addDomain(), isTrue);
      final a = c.boxes[0], b = c.boxes[1];
      expect((a.col, a.row), (0, 0));
      expect((b.col, b.row), (3, 0));
      expect(c.selectedId, b.id);
    });

    test('addDomain fails when the grid is full', () {
      final c = EditorController()
        ..setCols(3)
        ..setRows(2);
      expect(c.addDomain(), isTrue);
      expect(c.addDomain(), isFalse);
    });

    test('tryPlace rejects overlap and out-of-bounds', () {
      final c = EditorController()
        ..addDomain()
        ..addDomain();
      final a = c.boxes[0], b = c.boxes[1];
      expect(c.tryPlace(b.id, 2, 0, 3, 2), isFalse, reason: 'overlaps a');
      expect(c.tryPlace(b.id, 8, 0, 3, 2), isFalse, reason: 'past last column');
      expect(c.tryPlace(b.id, 3, 0, 0, 2), isFalse, reason: 'zero width');
      expect(c.tryPlace(a.id, 0, 4, 3, 2), isTrue);
    });

    test('shrinking is allowed only when the last row/column is empty', () {
      final c = EditorController()..addDomain();
      // box occupies columns 0-2, rows 0-1
      expect(c.colsShrinkBlocked, isNull);
      expect(c.setCols(3), 3);
      expect(c.colsShrinkBlocked, 'Column 3 is occupied');
      expect(c.setCols(2), 3, reason: 'blocked: snaps to smallest allowed');
      expect(c.setRows(1), 2, reason: 'rows 0-1 occupied');
      expect(c.rowsShrinkBlocked, 'Row 2 is occupied');
    });

    test('grid size is clamped to 1..50 and growing is always allowed', () {
      final c = EditorController();
      expect(c.setCols(999), EditorController.maxGrid);
      expect(c.canGrowCols, isFalse);
      expect(c.setCols(0), EditorController.minGrid);
      expect(c.colsShrinkBlocked, 'Minimum is 1 column');
    });

    test('shrinking never moves boxes', () {
      final c = EditorController()..addDomain();
      c.setCols(5);
      final before = c.boxes.single;
      expect((before.col, before.row, before.w, before.h), (0, 0, 3, 2));
    });

    test('remove deletes the box and clears the selection', () {
      final c = EditorController()..addDomain();
      c.remove(c.boxes.single.id);
      expect(c.boxes, isEmpty);
      expect(c.selectedId, isNull);
    });
  });

  group('EditorController tools', () {
    EditorController twoBoxes() {
      final c = EditorController()..addDomain();
      final d = c.boxes.single.id;
      c
        ..placeEntityAt(d, 0.1, 0.1)
        ..placeEntityAt(d, 0.8, 0.8);
      return c;
    }

    test('box tool drops a box, selects it and snaps back to select', () {
      final c = EditorController()..addDomain();
      c.setTool(EditorTool.box);
      expect(c.selectedId, isNull, reason: 'leaving select clears selection');
      c.placeEntityAt(c.boxes.single.id, 2.0, -1.0);
      final e = c.entities.single;
      expect((e.fx, e.fy), (1.0, 0.0), reason: 'clamped inside the domain');
      expect(c.tool, EditorTool.select);
      expect(c.selectedEntityId, e.id);
    });

    test('arrow tool: parent, then child; snaps back to select', () {
      final c = twoBoxes()..setTool(EditorTool.arrow);
      final a = c.entities[0].id, b = c.entities[1].id;
      c.setNewLinkDashed(true);
      c.arrowToolTap(a);
      expect(c.linkFromId, a);
      c.arrowToolTap(b);
      expect(c.linkFromId, isNull);
      expect(c.tool, EditorTool.select);
      final l = c.links.single;
      expect((l.from, l.to, l.dashed), (a, b, true));
      expect(c.selectedLinkId, l.id);
    });

    test('tapping the parent again cancels; Esc leaves the tool', () {
      final c = twoBoxes()..setTool(EditorTool.arrow);
      c.arrowToolTap(c.entities[0].id);
      c.arrowToolTap(c.entities[0].id);
      expect(c.linkFromId, isNull);
      c.arrowToolTap(c.entities[0].id);
      c.cancelTool();
      expect(c.linkFromId, isNull);
      expect(c.tool, EditorTool.arrow, reason: 'first Esc only drops the link');
      c.cancelTool();
      expect(c.tool, EditorTool.select);
    });

    test('dashed restyles the selected arrow; delete + cascade', () {
      final c = twoBoxes()..setTool(EditorTool.arrow);
      c.arrowToolTap(c.entities[0].id);
      c.arrowToolTap(c.entities[1].id);
      c.setNewLinkDashed(true);
      expect(c.links.single.dashed, isTrue);
      c.deleteSelection();
      expect(c.links, isEmpty);

      c.setTool(EditorTool.arrow);
      c.arrowToolTap(c.entities[0].id);
      c.arrowToolTap(c.entities[1].id);
      c.setTool(EditorTool.select);
      c.remove(c.boxes.single.id);
      expect(c.entities, isEmpty);
      expect(c.links, isEmpty);
    });
  });

  group('diagram JSON', () {
    EditorController sample() {
      final c = EditorController()
        ..addDomain()
        ..addDomain();
      final d = c.boxes.first.id;
      c
        ..placeEntityAt(d, 0.25, 0.5)
        ..placeEntityAt(d, 0.75, 0.5);
      c.setEntityColor(c.entities.first.id, const Color(0xFFD0312D));
      c.setNewLinkDashed(true);
      c.setTool(EditorTool.arrow);
      c.arrowToolTap(c.entities[0].id);
      c.arrowToolTap(c.entities[1].id);
      final id = c.links.single.id;
      c.setLinkEnd(
        id,
        isFrom: true,
        entityId: c.entities[0].id,
        anchor: const Anchor(1, 0.5),
      );
      c.setLinkFirstVertical(id, true);
      c.setLinkColor(id, const Color(0xFF1E6FD0));
      c.setLinkHead(id, false);
      c.setTitle(d, 'Budget "Q1"');
      return c;
    }

    test('round trip keeps everything', () {
      final a = sample();
      final b = EditorController()
        ..replaceDiagram(parseDiagram(encodeDiagram(a.snapshot())));
      expect(b.cols, a.cols);
      expect(b.rows, a.rows);
      expect(
        b.boxes.map((x) => (x.id, x.title, x.col, x.row, x.w, x.h, x.color)),
        a.boxes.map((x) => (x.id, x.title, x.col, x.row, x.w, x.h, x.color)),
      );
      expect(
        b.entities.map((x) => (x.id, x.domainId, x.label, x.fx, x.fy, x.color)),
        a.entities.map((x) => (x.id, x.domainId, x.label, x.fx, x.fy, x.color)),
      );
      expect(b.entities[1].color, isNull, reason: 'follows the domain');
      final l = b.links.single;
      expect(l.dashed, isTrue);
      expect(l.head, isFalse);
      expect(l.firstVertical, isTrue);
      expect(l.color, const Color(0xFF1E6FD0));
      expect(l.fromAnchor, const Anchor(1, 0.5));
      expect(l.toAnchor, isNull);
      expect(b.hasSelection, isFalse);
    });

    test('loading continues id numbering instead of reusing ids', () {
      final b = EditorController()
        ..replaceDiagram(parseDiagram(encodeDiagram(sample().snapshot())));
      b.addDomain();
      expect(b.boxes.map((x) => x.id).toSet().length, b.boxes.length);
      expect(b.boxes.last.id, 'domain_3');
      b.placeEntityAt(b.boxes.first.id, 0, 0);
      expect(b.entities.last.id, 'entity_3');
    });

    test('malformed files are rejected with a message', () {
      final good = encodeDiagram(sample().snapshot());
      void bad(String text, Pattern msg) => expect(
        () => parseDiagram(text),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            matches(msg),
          ),
        ),
      );
      bad('not json', 'not valid JSON');
      bad('[]', 'must be an object');
      bad(good.replaceFirst('"version": 1', '"version": 2'), 'Unsupported');
      bad(good.replaceFirst('"cols": 10', '"cols": 99'), 'cols');
      bad(
        good.replaceFirst('"domain": "domain_1"', '"domain": "nope"'),
        'unknown domain',
      );
      bad(
        good.replaceFirst('"from": "entity_1"', '"from": "entity_9"'),
        'existing boxes',
      );
      bad(
        good.replaceFirst('"firstVertical": true', '"firstVertical": "wavy"'),
        'malformed',
      );
      bad(
        good.replaceFirst('"color": "#5B1FA6"', '"color": "purple"'),
        'colour',
      );
      bad(good.replaceFirst('"fx": 0.25', '"fx": 7'), 'fx');
    });
  });

  group('EditorPage', () {
    testWidgets('Add domain creates a box; columns stepper works', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const SchemaStudioApp());
      expect(find.byType(EditorPage), findsOneWidget);
      expect(find.text('Domain 1'), findsNothing);

      await tester.tap(find.text('Add domain'));
      await tester.pump();
      expect(find.text('Domain 1'), findsWidgets);

      await tester.tap(find.byTooltip('Add column'));
      await tester.pump();
      expect(find.text('11'), findsWidgets);
    });

    testWidgets('drag moves a box and a handle resizes it, snapped to cells', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const SchemaStudioApp());
      await tester.tap(find.text('Add domain'));
      await tester.pump();

      // Grid: (1400-32)/10 wide, (900-52-32)/10 tall.
      const cw = (1400 - 32) / 10;
      const ch = (900 - 52 - 32) / 10;
      final box = find.byKey(const ValueKey('domain_1'));
      final start = tester.getTopLeft(box);
      final size0 = tester.getSize(box);

      // Move one cell right and one cell down.
      await tester.drag(box, const Offset(cw, ch));
      await tester.pump();
      final moved = tester.getTopLeft(box);
      expect(moved.dx - start.dx, closeTo(cw, 0.5));
      expect(moved.dy - start.dy, closeTo(ch, 0.5));

      // Widen by one cell using the right-edge handle.
      await tester.drag(
        find.byKey(const ValueKey('handle_1_0')),
        const Offset(cw, 0),
      );
      await tester.pump();
      expect(tester.getSize(box).width - size0.width, closeTo(cw, 0.5));
      expect(tester.getSize(box).height, closeTo(size0.height, 0.5));

      // Dragging past the grid edge is clamped, never out of bounds.
      await tester.drag(box, const Offset(5000, 0));
      await tester.pump();
      expect(tester.getTopRight(box).dx, lessThanOrEqualTo(1400 - 16));
      await tester.pump(const Duration(milliseconds: 500)); // flush timers
    });
  });
}

void routingTests() {
  group('arrow routing', () {
    const a = Rect.fromLTWH(0, 0, 100, 26);

    test('side by side: straight across between facing edges', () {
      const b = Rect.fromLTWH(200, 0, 100, 26);
      final r = routeLink(a, b);
      expect(r.start, const Offset(100, 13));
      expect(r.end, const Offset(200, 13));
      expect(r.dir, const Offset(1, 0));
    });

    test('off to the side and below: one bend, enters from above', () {
      const b = Rect.fromLTWH(200, 100, 100, 26);
      final r = routeLink(a, b);
      expect(r.start, const Offset(100, 13));
      expect(r.end, const Offset(250, 100));
      expect(r.corner, const Offset(250, 13));
      expect(r.dir, const Offset(0, 1));
      expect(r.vertical, isFalse);
    });

    test('flipping takes the opposite corner', () {
      const b = Rect.fromLTWH(200, 100, 100, 26);
      final r = routeLink(a, b, firstVertical: true);
      expect(r.corner, const Offset(100, 100));
      expect(r.altCorner, const Offset(250, 13));
    });

    test('a second arrow between the same boxes takes the mirrored side', () {
      const b = Rect.fromLTWH(200, 100, 100, 26);
      final rects = {'a': a, 'b': b};
      const first = ArrowLink(id: 'l1', from: 'a', to: 'b');
      const second = ArrowLink(id: 'l2', from: 'a', to: 'b');
      const third = ArrowLink(id: 'l3', from: 'a', to: 'b');
      final m = mirroredLinks([first, second, third], rects);
      expect(m['l1'], isNull);
      expect(m['l2'], isTrue);
      expect(m['l3'], isNull, reason: 'both sides taken: stacks on the first');
      final r = routeLink(a, b, mirror: true);
      expect(r.start, const Offset(50, 26));
      expect(r.end, const Offset(200, 113));
      expect(r.corner, const Offset(50, 113));
    });

    test('a reverse arrow already lands on the other side', () {
      const b = Rect.fromLTWH(200, 100, 100, 26);
      final rects = {'a': a, 'b': b};
      final m = mirroredLinks(const [
        ArrowLink(id: 'l1', from: 'a', to: 'b'),
        ArrowLink(id: 'l2', from: 'b', to: 'a'),
      ], rects);
      expect(m, isEmpty);
      final fwd = routeLink(a, b, mirror: true);
      final back = routeLink(b, a);
      expect(
        (back.start, back.end, back.corner),
        (fwd.end, fwd.start, fwd.corner),
      );
    });

    test('boxes in a row: the second arrow runs along the bottom corners', () {
      const b = Rect.fromLTWH(200, 0, 100, 26);
      final m = mirroredLinks(
        const [
          ArrowLink(id: 'l1', from: 'a', to: 'b'),
          ArrowLink(id: 'l2', from: 'a', to: 'b'),
        ],
        {'a': a, 'b': b},
      );
      expect(m['l2'], isTrue);
      final r = routeLink(a, b, mirror: true);
      expect((r.start, r.end), (const Offset(100, 26), const Offset(200, 26)));
    });

    test('pinned ends sit on corners / edge middles', () {
      const b = Rect.fromLTWH(200, 100, 100, 26);
      final r = routeLink(
        a,
        b,
        fromAnchor: const Anchor(0, 0),
        toAnchor: const Anchor(0, 0.5),
      );
      expect(r.start, const Offset(0, 0));
      expect(r.end, const Offset(200, 113));
      expect(r.vertical, isTrue, reason: 'enters the left edge sideways');
    });
  });
}
