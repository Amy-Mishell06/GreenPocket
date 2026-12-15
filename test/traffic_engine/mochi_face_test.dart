import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/presentation/mochi/mochi_director.dart';
import 'package:green_pocket/features/traffic_engine/presentation/widgets/mochi_peek.dart';

/// Mochi debe QUEDARSE con la cara del semáforo, no solo mientras reacciona.
void main() {
  Widget app(TrafficStatus status, {ExpenseRegistered? expense}) => MaterialApp(
        home: Center(child: MochiPeek(status: status, lastExpense: expense)),
      );

  /// Carga el Lottie (asset real) y deja terminar todas las reacciones.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opacidad que el código le da a cada cara en la copia de la cabeza.
  Map<String, int?> faces(WidgetTester tester) {
    final head = tester.widgetList<Lottie>(find.byType(Lottie)).first;
    return {
      for (final v in head.delegates!.values!)
        if (v.keyPath.first == 'cabeza') v.keyPath.join('/'): v.value as int?,
    };
  }

  testWidgets('en rojo se queda alarmado al abrir la app', (tester) async {
    await tester.pumpWidget(app(TrafficStatus.red));
    await settle(tester);
    expect(faces(tester)['cabeza/cara_alarmada'], 100);
    expect(faces(tester)['cabeza/ojos'], 0);
  });

  testWidgets('pasa de feliz a alarmado con un gasto y se queda así', (tester) async {
    await tester.pumpWidget(app(TrafficStatus.green));
    await settle(tester);
    expect(faces(tester)['cabeza/ojos'], 100);

    await tester.pumpWidget(app(
      TrafficStatus.red,
      expense: const ExpenseRegistered('g1', brokeMargin: true),
    ));
    await settle(tester); // termina el susto y vuelve al reposo
    expect(faces(tester)['cabeza/cara_alarmada'], 100);
    expect(faces(tester)['cabeza/ojos'], 0);
  });

  testWidgets('en amarillo se queda preocupado', (tester) async {
    await tester.pumpWidget(app(TrafficStatus.yellow));
    await settle(tester);
    expect(faces(tester)['cabeza/cara_preocupada'], 100);
    expect(faces(tester)['cabeza/ojos'], 0);
  });
}
