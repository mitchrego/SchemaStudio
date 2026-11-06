import 'package:flutter/material.dart';

import 'editor/editor_page.dart';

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
        fontFamily: 'Segoe UI',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3A1A6E)),
      ),
      home: const EditorPage(),
    );
  }
}
