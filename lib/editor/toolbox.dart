import 'package:flutter/material.dart';

import '../schema/models.dart' show LinkKind;
import 'editor_controller.dart';

/// Arrow kinds offered in the toolbox and in the arrow context menu.
const List<(LinkKind, IconData, String)> kLinkKindOptions = [
  (LinkKind.elbow, Icons.subdirectory_arrow_right, 'Elbow (tree)'),
  (LinkKind.straight, Icons.arrow_right_alt, 'Straight'),
  (LinkKind.vertical, Icons.south, 'Vertical'),
  (LinkKind.curve, Icons.moving, 'Curve'),
];

const Color _accent = Color(0xFF5B1FA6);
const double toolboxWidth = 164;

/// Floating palette over the canvas: tools, arrow style, delete, add domain.
/// The header is a drag handle; [onDrag] receives the pointer movement.
class Toolbox extends StatelessWidget {
  const Toolbox({
    super.key,
    required this.controller,
    required this.onAddDomain,
    required this.onDrag,
  });

  final EditorController controller;
  final VoidCallback onAddDomain;
  final ValueChanged<Offset> onDrag;

  String get _hint {
    switch (controller.tool) {
      case EditorTool.select:
        return 'Click to select, drag to move.';
      case EditorTool.box:
        return 'Click inside a domain to drop a box.';
      case EditorTool.arrow:
        return controller.isLinking
            ? 'Now click the child box.'
            : 'Click the parent box.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final shownKind = c.selectedLink?.kind ?? c.newLinkKind;
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: Colors.white,
      child: SizedBox(
        width: toolboxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => onDrag(d.delta),
                child: const SizedBox(
                  height: 26,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.drag_indicator,
                        size: 16,
                        color: Color(0xFF9A9AA3),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Tools',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6A6A73),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            _ToolButton(
              icon: Icons.near_me_outlined,
              label: 'Select',
              tooltip: 'Select and move (Esc)',
              active: c.tool == EditorTool.select,
              onTap: () => c.setTool(EditorTool.select),
            ),
            _ToolButton(
              icon: Icons.add_box_outlined,
              label: 'Box',
              tooltip: 'Click inside a domain to drop a box',
              active: c.tool == EditorTool.box,
              onTap: () => c.setTool(EditorTool.box),
            ),
            _ToolButton(
              icon: Icons.arrow_right_alt,
              label: 'Arrow',
              tooltip: 'Click a parent box, then a child box',
              active: c.tool == EditorTool.arrow,
              onTap: () => c.setTool(EditorTool.arrow),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Text(
                'Arrow style',
                style: TextStyle(fontSize: 11, color: Color(0xFF6A6A73)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  for (final (kind, icon, tip) in kLinkKindOptions)
                    Expanded(
                      child: IconButton(
                        tooltip: tip,
                        icon: Icon(icon, size: 18),
                        color: shownKind == kind ? _accent : null,
                        style: shownKind == kind
                            ? IconButton.styleFrom(
                                backgroundColor: const Color(0x1F5B1FA6),
                              )
                            : null,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => c.setArrowStyle(kind),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            _ToolButton(
              icon: Icons.delete_outline,
              label: 'Delete',
              tooltip: 'Delete the selected domain, box or arrow',
              onTap: c.hasSelection ? c.deleteSelection : null,
            ),
            _ToolButton(
              icon: Icons.add,
              label: 'Add domain',
              tooltip: 'Add a domain in the first free spot',
              onTap: onAddDomain,
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Text(
                _hint,
                style: const TextStyle(fontSize: 11, color: Color(0xFF6A6A73)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = !enabled
        ? const Color(0xFFB8B8C0)
        : active
        ? _accent
        : const Color(0xFF2B2B33);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: active ? const Color(0x1F5B1FA6) : null,
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
