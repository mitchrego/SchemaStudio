import 'dart:convert';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'diagram_json.dart';

const XTypeGroup _jsonType = XTypeGroup(
  label: 'Schema Studio diagram',
  extensions: ['json'],
);
const XTypeGroup _pngType = XTypeGroup(label: 'PNG image', extensions: ['png']);

String _withExt(String path, String ext) =>
    path.toLowerCase().endsWith('.$ext') ? path : '$path.$ext';

/// File name without folder or extension, for suggesting the next name.
String stemOf(String path) {
  final name = path.split(RegExp(r'[\\/]')).last;
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// Asks for a location and writes [data] as JSON. Returns the path, or null
/// if the user cancelled.
Future<String?> saveDiagramJson(
  DiagramData data, {
  required String suggestedName,
}) async {
  if (kIsWeb) {
    // Browsers have no save dialog: the file goes to the downloads folder.
    final name = _withExt(suggestedName, 'json');
    await XFile.fromData(
      Uint8List.fromList(utf8.encode(encodeDiagram(data))),
      mimeType: 'application/json',
      name: name,
    ).saveTo(name);
    return name;
  }
  final loc = await getSaveLocation(
    acceptedTypeGroups: const [_jsonType],
    suggestedName: '$suggestedName.json',
    confirmButtonText: 'Save',
  );
  if (loc == null) return null;
  final path = _withExt(loc.path, 'json');
  await File(path).writeAsString(encodeDiagram(data));
  return path;
}

/// Asks for a file and parses it. Returns null if cancelled; throws
/// [FormatException] if the file is not a valid diagram.
Future<({String path, DiagramData data})?> openDiagramJson() async {
  final file = await openFile(acceptedTypeGroups: const [_jsonType]);
  if (file == null) return null;
  final data = parseDiagram(await file.readAsString());
  return (path: kIsWeb ? file.name : file.path, data: data);
}

/// Asks for a location and writes [png]. Returns the path, or null if the
/// user cancelled.
Future<String?> savePng(Uint8List png, {required String suggestedName}) async {
  if (kIsWeb) {
    final name = _withExt(suggestedName, 'png');
    await XFile.fromData(png, mimeType: 'image/png', name: name).saveTo(name);
    return name;
  }
  final loc = await getSaveLocation(
    acceptedTypeGroups: const [_pngType],
    suggestedName: '$suggestedName.png',
    confirmButtonText: 'Export',
  );
  if (loc == null) return null;
  final path = _withExt(loc.path, 'png');
  await File(path).writeAsBytes(png);
  return path;
}
