import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'canvas_view.dart';
import 'editor_controller.dart';

/// Toolbar (grid size, Add domain) above the grid canvas.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final EditorController _controller = EditorController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addDomain() {
    if (!_controller.addDomain()) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No free space: enlarge the grid or remove a domain.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F4F8),
      body: Column(
        children: [
          _Toolbar(controller: _controller, onAddDomain: _addDomain),
          Expanded(child: CanvasView(controller: _controller)),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller, required this.onAddDomain});

  final EditorController controller;
  final VoidCallback onAddDomain;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      child: SizedBox(
        height: 52,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Text(
                  'Canvas',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF3A1A6E),
                  ),
                ),
                const SizedBox(width: 16),
                _Stepper(
                  label: 'Columns',
                  value: controller.cols,
                  minusTooltip:
                      controller.colsShrinkBlocked ?? 'Remove last column',
                  plusTooltip: controller.canGrowCols
                      ? 'Add column'
                      : 'Maximum is ${EditorController.maxGrid}',
                  canShrink: controller.colsShrinkBlocked == null,
                  canGrow: controller.canGrowCols,
                  onChanged: controller.setCols,
                ),
                const SizedBox(width: 20),
                _Stepper(
                  label: 'Rows',
                  value: controller.rows,
                  minusTooltip:
                      controller.rowsShrinkBlocked ?? 'Remove last row',
                  plusTooltip: controller.canGrowRows
                      ? 'Add row'
                      : 'Maximum is ${EditorController.maxGrid}',
                  canShrink: controller.rowsShrinkBlocked == null,
                  canGrow: controller.canGrowRows,
                  onChanged: controller.setRows,
                ),
                const SizedBox(width: 24),
                const SizedBox(height: 28, child: VerticalDivider()),
                const SizedBox(width: 16),
                FilledButton.icon(
                  onPressed: onAddDomain,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add domain'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Label [-] 10 [+]" with a typed value. [onChanged] returns the value that
/// was actually applied (it may differ, e.g. when shrinking is blocked).
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.minusTooltip,
    required this.plusTooltip,
    required this.canShrink,
    required this.canGrow,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String minusTooltip;
  final String plusTooltip;
  final bool canShrink;
  final bool canGrow;
  final int Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label),
        const SizedBox(width: 8),
        Tooltip(
          message: minusTooltip,
          child: IconButton(
            icon: const Icon(Icons.remove, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: canShrink ? () => onChanged(value - 1) : null,
          ),
        ),
        _NumberField(value: value, onSubmit: onChanged),
        Tooltip(
          message: plusTooltip,
          child: IconButton(
            icon: const Icon(Icons.add, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: canGrow ? () => onChanged(value + 1) : null,
          ),
        ),
      ],
    );
  }
}

class _NumberField extends StatefulWidget {
  const _NumberField({required this.value, required this.onSubmit});

  final int value;
  final int Function(int) onSubmit;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _text =
      TextEditingController(text: '${widget.value}');
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(covariant _NumberField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _text.text = '${widget.value}';
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _commit() {
    final n = int.tryParse(_text.text) ?? widget.value;
    _text.text = '${widget.onSubmit(n)}';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      child: TextField(
        controller: _text,
        focusNode: _focus,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
          isDense: true,
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(vertical: 8),
        ),
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}
