import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:green_pocket/core/design_system/widgets/neo_card.dart';

void main() {
  testWidgets('NeoCard muestra su contenido', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NeoCard(child: Text('Hola GreenPocket')),
        ),
      ),
    );

    expect(find.text('Hola GreenPocket'), findsOneWidget);
  });
}