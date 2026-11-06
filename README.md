# Schema Studio

A standalone Flutter/Dart (Windows desktop) application for viewing, and eventually
maintaining, a schema diagram of an installation's entities: rounded domain panels
containing entity boxes, joined by relationship lines.

## Status: domain box editor (v0)

The app opens on an **empty grid canvas** where domain boxes can be created and
edited. Entities, arrows and JSON open/save are not built yet.

Built:
- **Grid canvas:** starts at 10 x 10; Columns (X) and Rows (Y) are set independently
  from the top toolbar (`-` / `+` or a typed value, min 1, max 50). The grid stretches
  to fill the window with a 16 px margin, so cells are rectangles. Growing is always
  allowed; shrinking is allowed only when the last column/row is empty (the `-` button
  is disabled with a tooltip, and a typed smaller value snaps to the smallest allowed).
  Shrinking never moves boxes.
- **Domain boxes** are stored in grid units (col, row, w, h in cells). "Add domain"
  places a 3 x 2 box in the first free spot and selects it.
- **Move:** drag the box body; snaps to cells, cannot overlap another box or leave the
  grid. **Resize:** 8 handles (4 corners, 4 edge midpoints) on the selected box, same
  rules, minimum 1 x 1 cell.
- **Mini-menu** above the selected box (flips below near the top): title field, 8 color
  swatches, delete. Double-click a box to jump to the title field. Click empty canvas to
  deselect. Color styles the title text, a 3 px top accent line and the selection ring.

Decisions taken when building (these were open questions; change them if wrong):
color = title + top accent line; fixed 8-color palette (no full picker); overlap is
blocked; grid maximum 50.

Not built yet (deferred):
- Entities, relationship arrows, and a toolbox for them
- JSON open/save (JSON is the intended persistence format; see docs/SCHEMA.md)
- Undo/redo, keyboard shortcuts (e.g. Delete key), pan/zoom, export (PNG/SVG/PDF)
- Riverpod or other state management (a plain `ChangeNotifier` is used for now)

The earlier static prototype (the reference screenshot drawn one-to-one) is still in
`lib/schema/` but is no longer shown by the app.

## Run

```
flutter run -d windows
flutter test
```

## Schema

See [docs/SCHEMA.md](docs/SCHEMA.md) for the meta-model, the full seed content
(every domain, entity and relationship) and the planned JSON format.

## Structure

- `lib/main.dart` - app shell; opens `EditorPage`.
- `lib/editor/editor_controller.dart` - `ChangeNotifier` holding grid size, boxes and
  selection; all rules (bounds, overlap, shrink-only-when-empty) live here.
- `lib/editor/domain_box.dart` - immutable `DomainBox` (grid units, title, color).
- `lib/editor/palette.dart` - the fixed color palette.
- `lib/editor/editor_page.dart` - toolbar (grid steppers, Add domain).
- `lib/editor/canvas_view.dart` - grid painter, box widgets, resize handles, mini-menu.
- `lib/schema/` - the earlier static prototype: `models.dart` (Domain, Entity,
  Relationship, Timebox), `schema_data.dart` (seed schema from the reference image, in
  its ~1260 x 742 pixel space), `schema_painter.dart` (CustomPainter).
- `test/widget_test.dart` - controller rules, widget and gesture tests, seed-data checks.

## Design notes

- Relationship kinds: `elbow` (tree trunk down the parent's left edge), `straight`,
  `vertical`, `curve`. Routing is computed from entity rectangles, so moving a box
  moves its lines.
- The font is `Segoe UI` (Windows system font); panel titles are meant to be bold.
- The screenshot carries no layout data, so coordinates and colours were estimated
  by eye. Some connector routes are best guesses: the budget curves to
  Rate/Cost/Expense, Agile Release Train to Cost Per Point, and the Test Management
  diagonals. Headcount (Capacity Planning) has no link because the image was
  unclear. "Availability", "Day On" and "Job Profile" are faint labels, and the
  Milestone flag and the three rotated time-box labels are approximations.
