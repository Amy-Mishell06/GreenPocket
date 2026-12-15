// A3.2: convierte lo que imprime el OCR en modo debug en recibos de prueba.
//
// 1. Conecta el teléfono y corre la app en modo debug: `flutter run`.
// 2. Guarda la consola:  adb logcat -s flutter > ocr.log
// 3. En la app, escanea los recibos (cámara o galería).
// 4. dart run tool/ocr_logcat_to_fixtures.dart ocr.log
// 5. En cada archivo nuevo de test/fixtures/receipts/ escribe el total
//    impreso en el recibo ("# total:") y una descripción ("# recibo:").
// 6. flutter test test/core/receipt_fixtures_test.dart
//
// Los datos personales (cédulas, RUC, teléfonos, correos y lo que sigue a
// CLIENTE, NOMBRE, DIRECCIÓN…) se tapan antes de guardar.
import 'dart:io';

final _start = RegExp(r'===== OCR recibo \(total detectado: (.*)\) =====');
final _end = RegExp(r'===== fin OCR =====');
final _line = RegExp(r"line\('.*\),\s*$");

/// Etiquetas cuyo valor es de la persona, no del recibo.
final _personal = RegExp(
  r"^(line\(')((?:SR\.?|SRA\.?|CLIENTE|NOMBRE|RAZON SOCIAL|RAZÓN SOCIAL|"
  r"DIRECCION|DIRECCIÓN|DIR\.?|TEL[EÉ]FONO|TELF\.?|CELULAR|E-?MAIL|CORREO|"
  r"C\.?I\.?|C[EÉ]DULA|IDENTIFICACI[OÓ]N)\s*[:.]?)([^']*)(')",
  caseSensitive: false,
);

String _anonymize(String entry) {
  var out = entry.replaceAllMapped(_personal, (m) {
    final value = m[3]!.trim().isEmpty ? '' : ' XXXX';
    return '${m[1]}${m[2]}$value${m[4]}';
  });
  // Cédula (10), RUC (13) y teléfonos: los dígitos se cambian por ceros.
  out = out.replaceAllMapped(
    RegExp(r'(?<!\d)\d{9,13}(?!\d)'),
    (m) => '0' * m[0]!.length,
  );
  return out.replaceAll(
    RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+'),
    'correo@ejemplo.com',
  );
}

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Uso: dart run tool/ocr_logcat_to_fixtures.dart ocr.log');
    exit(64);
  }
  final out = Directory('test/fixtures/receipts')..createSync(recursive: true);
  var next = out
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.txt'))
          .length +
      1;

  String? detected;
  List<String>? current;
  var written = 0;

  for (final raw in File(args.first).readAsLinesSync()) {
    // Quita el prefijo de logcat ("I/flutter (1234): ").
    final text = raw.replaceFirst(RegExp(r'^.*?flutter\s*\(\s*\d+\):\s?'), '');
    if (_start.firstMatch(text) case final m?) {
      detected = m[1];
      current = [];
    } else if (_end.hasMatch(text) && current != null) {
      final name = 'recibo_${next.toString().padLeft(2, '0')}.txt';
      File('${out.path}/$name').writeAsStringSync(
        [
          '# recibo: (describe el local o tipo de recibo)',
          '# total: (escribe el total impreso en el recibo)',
          '# detectado por la app: $detected',
          ...current.map(_anonymize),
          '',
        ].join('\n'),
      );
      stdout.writeln('$name  (la app detectó: $detected)');
      next++;
      written++;
      current = null;
    } else if (current != null && _line.hasMatch(text.trim())) {
      current.add(text.trim());
    }
  }
  stdout.writeln(written == 0
      ? 'No se encontraron recibos en el archivo.'
      : '$written recibos guardados en ${out.path}.');
}
