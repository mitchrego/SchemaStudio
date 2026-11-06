import 'package:flutter_test/flutter_test.dart';

import 'package:schema_studio/main.dart';
import 'package:schema_studio/schema/schema_data.dart';

void main() {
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

  testWidgets('app renders the schema canvas', (tester) async {
    await tester.pumpWidget(const SchemaStudioApp());
    expect(find.byType(SchemaCanvasPage), findsOneWidget);
  });
}
