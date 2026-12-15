// Rasteriza los SVG de branding/ a los PNG maestros (1024 px) con flutter_svg.
// Uso, desde la raíz del repo:  flutter test branding/render_masters_test.dart
// Después:                      python branding/generate_icons.py
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024;

Future<void> _render(String svg, String png, {ui.Color? background}) async {
  final info = await vg.loadPicture(
    SvgStringLoader(File('branding/$svg').readAsStringSync()),
    null,
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (background != null) canvas.drawColor(background, ui.BlendMode.src);
  canvas.scale(_size / info.size.width, _size / info.size.height);
  canvas.drawPicture(info.picture);
  final image = await recorder.endRecording().toImage(_size, _size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File('branding/$png').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('renderizar maestros del ícono', (tester) async {
    await tester.runAsync(() async {
      // Ícono completo: Android antiguo y web.
      await _render('icono.svg', 'icon_legacy.png');
      // Solo Mochi, dentro de la zona segura del ícono adaptativo.
      await _render('icono_foreground.svg', 'icon_foreground.png');
      // iOS: Mochi más grande sobre menta, sin transparencia.
      await _render('icono_ios.svg', 'icon_ios.png',
          background: const ui.Color(0xFFA7F3D0));
    });
  });
}
