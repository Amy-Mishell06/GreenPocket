import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:green_pocket/core/design_system/widgets/neo_button.dart';
import 'package:green_pocket/core/design_system/widgets/neo_pill_tab_bar.dart';

/// Pantalla angosta (360 dp, como un teléfono de gama de entrada).
Future<void> _pumpNarrow(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('"¿Y si compro?" entra completo junto a "Registrar"', (tester) async {
    await _pumpNarrow(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(child: NeoButton(label: 'Registrar', icon: Icons.add, onPressed: () {})),
            const SizedBox(width: 12),
            Expanded(
              child: NeoButton(label: '¿Y si compro?', icon: Icons.science, onPressed: () {}),
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    // El texto no se corta: se dibuja entero (como mucho, más pequeño).
    final text = tester.widget<Text>(find.text('¿Y si compro?'));
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(find.byType(FittedBox), findsNWidgets(2));
  });

  testWidgets('la píldora no se desborda con muchas pestañas y títulos largos', (tester) async {
    const tabs = [
      NeoPillTab(icon: Icons.wb_sunny_outlined, label: 'Hoy'),
      NeoPillTab(icon: Icons.receipt_long_outlined, label: 'Movimientos y estadísticas del mes'),
      NeoPillTab(icon: Icons.donut_large_outlined, label: 'Presupuesto'),
      NeoPillTab(icon: Icons.bar_chart_rounded, label: 'Estadísticas'),
      NeoPillTab(icon: Icons.savings_outlined, label: 'Metas de ahorro'),
    ];

    for (var selected = 0; selected < tabs.length; selected++) {
      await _pumpNarrow(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NeoPillTabBar(tabs: tabs, selectedIndex: selected, onSelected: (_) {}),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'pestaña $selected elegida');
      final bar = tester.getRect(find.byType(NeoPillTabBar));
      expect(bar.left, greaterThanOrEqualTo(0));
      expect(bar.right, lessThanOrEqualTo(360));
    }
  });

  testWidgets('cambiar de pestaña sigue funcionando', (tester) async {
    var selected = 0;
    await _pumpNarrow(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Center(
          child: NeoPillTabBar(
            tabs: const [
              NeoPillTab(icon: Icons.wb_sunny_outlined, label: 'Hoy'),
              NeoPillTab(icon: Icons.receipt_long_outlined, label: 'Movimientos'),
              NeoPillTab(icon: Icons.donut_large_outlined, label: 'Presupuesto'),
            ],
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );

    expect(find.text('Hoy'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.donut_large_outlined));
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(find.text('Presupuesto'), findsOneWidget);
  });
}
