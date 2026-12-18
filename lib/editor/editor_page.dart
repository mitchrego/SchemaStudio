import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'canvas_view.dart';
import 'diagram_files.dart';
import 'diagram_json.dart';
import 'editor_controller.dart';
import 'server_storage.dart';
import 'toolbox.dart';

/// Toolbar (grid size, Add domain) above the grid canvas.
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final EditorController _controller = EditorController();
  // Null until first layout; then defaults to the top-right corner so it
  // does not cover the first domains, which fill from the top-left.
  Offset? _toolboxPos;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _controller.dispose();
    super.dispose();
  }

  // Esc leaves the current tool / abandons a half-drawn arrow. Global so it
  // works whatever has keyboard focus; never consumes the key.
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      _controller.cancelTool();
    } else if (e.logicalKey == LogicalKeyboardKey.keyS &&
        HardwareKeyboard.instance.isControlPressed) {
      _save();
      return true;
    }
    return false;
  }

  // -------------------------------------------------------------- save/load

  final GlobalKey _canvasKey = GlobalKey();
  String _baseName = 'diagram';
  bool _busy = false; // a file dialog is open; ignore re-entrant requests

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _guarded(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } on FormatException catch (e) {
      _toast('Not a valid diagram: ${e.message}');
    } catch (e) {
      _toast('Failed: $e');
    } finally {
      _busy = false;
    }
  }

  Future<void> _save() => _guarded(() async {
    final path = await saveDiagramJson(
      _controller.snapshot(),
      suggestedName: _baseName,
    );
    if (path == null) return;
    _baseName = stemOf(path);
    _toast('Saved $path');
  });

  /// Asks before a loaded diagram replaces a non-empty one.
  Future<bool> _confirmReplace() async {
    if (_controller.boxes.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Open a diagram?'),
          content: const Text(
            'This replaces the current diagram. Unsaved changes are lost.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      return ok == true;
    }
    return true;
  }

  Future<void> _open() => _guarded(() async {
    if (!await _confirmReplace()) return;
    final opened = await openDiagramJson();
    if (opened == null) return;
    _controller.replaceDiagram(opened.data);
    _baseName = stemOf(opened.path);
    _toast('Opened ${opened.path}');
  });

  /// The canvas as a PNG, without selection handles, menus or grid lines.
  Future<Uint8List> _capturePng() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _controller
      ..setTool(EditorTool.select)
      ..select(null);
    // Grid lines are an editing aid, so they are left out of the image.
    _controller.gridVisible = false;
    final ui.Image image;
    final ByteData? data;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _canvasKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('canvas not ready');
      image = await boundary.toImage(pixelRatio: 2);
      data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
    } finally {
      _controller.gridVisible = true;
    }
    if (data == null) throw StateError('could not encode PNG');
    return data.buffer.asUint8List();
  }

  Future<void> _exportPng() => _guarded(() async {
    final png = await _capturePng();
    final path = await savePng(png, suggestedName: _baseName);
    if (path == null) return;
    _toast('Exported $path');
  });

  // ------------------------------------------------------------ server store

  /// Access token for the server: TP_TOKEN, else typed in once per session.
  /// It is only kept in memory, never written to disk.
  String? _token = _fromEnv('TP_TOKEN');
  final String _serverUrl = _fromEnv('TP_BASE_URL') ?? defaultServerUrl;

  static String? _fromEnv(String name) {
    if (kIsWeb) return null; // browsers have no environment variables
    final v = Platform.environment[name]?.trim();
    return v == null || v.isEmpty ? null : v;
  }

  Future<ServerStorage?> _server() async {
    if (_token == null) {
      final ctl = TextEditingController();
      final entered = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Targetprocess access token'),
          content: SizedBox(
            width: 380,
            child: TextField(
              controller: ctl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                helperText: 'Kept in memory for this session only.',
                helperMaxLines: 2,
              ),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctl.text),
              child: const Text('Connect'),
            ),
          ],
        ),
      );
      ctl.dispose();
      if (entered == null || entered.trim().isEmpty) return null;
      _token = entered.trim();
    }
    return ServerStorage(baseUrl: _serverUrl, token: _token!);
  }

  /// Runs a server call; a rejected token is forgotten so the next attempt
  /// asks for it again.
  Future<void> _serverGuarded(Future<void> Function() action) =>
      _guarded(() async {
        try {
          await action();
        } on ServerStorageException catch (e) {
          if (e.unauthorized) _token = null;
          rethrow;
        }
      });

  Future<String?> _askName() async {
    final ctl = TextEditingController(text: _baseName);
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Save to server'),
          content: SizedBox(
            width: 380,
            child: TextField(
              controller: ctl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Diagram name',
                helperText:
                    'Saved as private to your Targetprocess user. An existing '
                    'diagram with this name is overwritten.',
                helperMaxLines: 3,
              ),
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctl.text),
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      ctl.dispose();
    }
  }

  Future<void> _saveToServer() => _serverGuarded(() async {
    final server = await _server();
    if (server == null) return;
    final name = await _askName();
    if (name == null) return;
    final key = ServerStorage.keyFor(name);
    final json = encodeDiagram(_controller.snapshot());
    final png = await _capturePng();
    final withPng = await server.save(key, json, png: png);
    _baseName = key;
    _toast(
      withPng
          ? 'Saved "$key" to the server'
          : 'Saved "$key" to the server (image too large, left out)',
    );
  });

  Future<void> _openFromServer() => _serverGuarded(() async {
    final server = await _server();
    if (server == null) return;
    final keys = await server.list();
    if (keys.isEmpty) {
      _toast('Nothing saved on the server yet');
      return;
    }
    if (!mounted) return;
    final key = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Open from server'),
        children: [
          for (final k in keys)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, k),
              child: Text(k),
            ),
        ],
      ),
    );
    if (key == null) return;
    if (!await _confirmReplace()) return;
    final stored = await server.load(key);
    _controller.replaceDiagram(parseDiagram(stored.json));
    _baseName = key;
    _toast('Opened "$key" from the server');
  });

  void _addDomain() {
    if (!_controller.addDomain()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No free space: enlarge the grid or remove a domain.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F4F8),
      body: Column(
        children: [
          _Toolbar(
            controller: _controller,
            onOpen: _open,
            onSave: _save,
            onExportPng: _exportPng,
            onOpenServer: _openFromServer,
            onSaveServer: _saveToServer,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, cons) {
                final maxX = (cons.maxWidth - toolboxWidth).clamp(
                  0.0,
                  double.infinity,
                );
                final maxY = (cons.maxHeight - 340).clamp(0.0, double.infinity);
                final pos = _toolboxPos ?? Offset(maxX - 24, 24);
                final shown = Offset(
                  pos.dx.clamp(0.0, maxX).toDouble(),
                  pos.dy.clamp(0.0, maxY).toDouble(),
                );
                void drag(Offset d) => setState(() => _toolboxPos = shown + d);

                return Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        key: _canvasKey,
                        child: ColoredBox(
                          color: const Color(0xFFF4F4F8),
                          child: CanvasView(controller: _controller),
                        ),
                      ),
                    ),
                    Positioned(
                      left: shown.dx,
                      top: shown.dy,
                      child: ListenableBuilder(
                        listenable: _controller,
                        builder: (context, _) => Toolbox(
                          controller: _controller,
                          onAddDomain: _addDomain,
                          onDrag: drag,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.controller,
    required this.onOpen,
    required this.onSave,
    required this.onExportPng,
    required this.onOpenServer,
    required this.onSaveServer,
  });

  final EditorController controller;
  final VoidCallback onOpen;
  final VoidCallback onSave;
  final VoidCallback onExportPng;
  final VoidCallback onOpenServer;
  final VoidCallback onSaveServer;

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
                const Spacer(),
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.folder_open, size: 18),
                  label: const Text('Open'),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Open a diagram stored in Targetprocess',
                  onPressed: onOpenServer,
                  icon: const Icon(Icons.cloud_download_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Save the diagram (JSON + image) to Targetprocess',
                  onPressed: onSaveServer,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 20),
                ),
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Save diagram as JSON (Ctrl+S)',
                  child: TextButton.icon(
                    onPressed: onSave,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save'),
                  ),
                ),
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Export the canvas as a PNG image',
                  child: TextButton.icon(
                    onPressed: onExportPng,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: const Text('Export PNG'),
                  ),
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
  late final TextEditingController _text = TextEditingController(
    text: '${widget.value}',
  );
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
