import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:green_pocket/features/splash/presentation/splash_screen.dart';

void main() {
  test('el Lottie del splash dura 1.6 s y trae sus tres marcadores', () {
    final json = jsonDecode(File(SplashScreen.asset).readAsStringSync())
        as Map<String, dynamic>;
    final seconds = ((json['op'] as num) - (json['ip'] as num)) / (json['fr'] as num);
    expect(seconds, closeTo(1.6, 0.001));
    final markers = (json['markers'] as List).map((m) => m['cm']).toList();
    expect(markers, ['entrada', 'saludo', 'espera']);
  });

  testWidgets('avisa al terminar la animación, no antes', (tester) async {
    var finished = 0;
    await tester.pumpWidget(MaterialApp(
      home: SplashScreen(onFinished: () => finished++),
    ));
    expect(find.text('GreenPocket'), findsOneWidget);

    // Nunca antes de los 1.6 s de animación, y a más tardar 1.6 s después
    // del respaldo de carga (0.8 s) si el Lottie no avisara.
    var elapsed = 0;
    while (finished == 0 && elapsed < 4000) {
      await tester.pump(const Duration(milliseconds: 50));
      elapsed += 50;
    }
    expect(elapsed, greaterThanOrEqualTo(1600));
    expect(elapsed, lessThanOrEqualTo(2500));
    expect(finished, 1);
  });

  testWidgets('con animaciones reducidas termina rápido y sin moverse', (tester) async {
    var finished = 0;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: SplashScreen(onFinished: () => finished++),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    expect(finished, 1);
  });
}
