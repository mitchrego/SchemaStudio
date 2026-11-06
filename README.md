# Schema Studio

A standalone Flutter/Dart (Windows desktop) application for viewing, and eventually
maintaining, a schema diagram of an installation's entities: rounded domain panels
containing entity boxes, joined by relationship lines.

## Status: static prototype

The current build only **renders** one hard-coded schema on a canvas. It was derived
from a "Data Model Overview" reference screenshot and is laid out one-to-one with it.

Not implemented yet (deliberately deferred):
- Toolbox, add/move/resize/rename/delete of panels, boxes and arrows
- Pan/zoom, selection, undo/redo
- JSON open/save (JSON is the intended persistence format)
- Export (PNG/SVG/PDF)
- State management (Riverpod was the tentative choice)

## Run

```
flutter run -d windows
flutter test
```

## Schema

See [docs/SCHEMA.md](docs/SCHEMA.md) for the meta-model, the full seed content
(every domain, entity and relationship) and the planned JSON format.

## Structure

- `lib/schema/models.dart` - schema model: `Domain` (panel), `Entity` (box),
  `Relationship` (line), `Timebox` (rotated bracket label), `SchemaModel`.
- `lib/schema/schema_data.dart` - the seed schema, in the reference image's pixel
  space (~1260 x 742). Each entity has a left `x` and vertical centre `cy`; its width
  is derived from its label.
- `lib/schema/schema_painter.dart` - `CustomPainter` that draws a `SchemaModel`,
  scaled uniformly to fit the window.
- `lib/main.dart` - app shell showing the canvas full-window.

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
