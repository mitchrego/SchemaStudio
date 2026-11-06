import 'package:flutter/material.dart';

import 'schema/schema_data.dart';
import 'schema/schema_painter.dart';

void main() {
  runApp(const SchemaStudioApp());
}

class SchemaStudioApp extends StatelessWidget {
  const SchemaStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Schema Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3A1A6E)),
      ),
      home: const SchemaCanvasPage(),
    );
  }
}

/// Static prototype: renders the reference schema on a canvas.
class SchemaCanvasPage extends StatelessWidget {
  const SchemaCanvasPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F4F8),
      body: SizedBox.expand(
        child: CustomPaint(painter: SchemaPainter(referenceSchema)),
      ),
    );
  }
}
