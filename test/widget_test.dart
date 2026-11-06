import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:schema_studio/editor/editor_controller.dart';
import 'package:schema_studio/editor/editor_page.dart';
import 'package:schema_studio/main.dart';
import 'package:schema_studio/schema/schema_data.dart';

void main() {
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

  group('EditorPage', () {
    testWidgets('Add domain creates a box; columns stepper works',
        (tester) async {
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

    testWidgets('drag moves a box and a handle resizes it, snapped to cells',
        (tester) async {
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
          find.byKey(const ValueKey('handle_1_0')), const Offset(cw, 0));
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
