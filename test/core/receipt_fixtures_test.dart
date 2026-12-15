import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/utils/receipt_total_extractor.dart';

/// A3.2: recibos reales leídos por ML Kit en el teléfono.
///
/// Cada archivo de `test/fixtures/receipts/` es un recibo: el total impreso
/// (`# total: 12.40`) y las líneas que leyó el OCR, tal como las imprime la
/// app en modo debug. Para agregar uno, ver `tool/ocr_logcat_to_fixtures.dart`.
void main() {
  const extractor = ReceiptTotalExtractor();
  final dir = Directory('test/fixtures/receipts');
  final files = dir.existsSync()
      ? (dir.listSync().whereType<File>().where((f) => f.path.endsWith('.txt')).toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];

  if (files.isEmpty) {
    test('recibos reales', () {}, skip: 'Todavía no hay recibos reales.');
    return;
  }

  for (final file in files) {
    final receipt = ReceiptFixture.parse(file.readAsStringSync());
    final name = file.uri.pathSegments.last;
    test('$name: ${receipt.description}', () {
      expect(
        receipt.expected,
        isNotNull,
        reason: 'Escribe el total impreso en "# total:" de $name',
      );
      expect(extractor.extractLines(receipt.lines), receipt.expected);
    });
  }
}

/// Un recibo guardado como prueba.
class ReceiptFixture {
  final String description;
  final double? expected;
  final List<OcrLine> lines;

  const ReceiptFixture(this.description, this.expected, this.lines);

  static final _line = RegExp(
    r"^line\('(.*)', (-?\d+), x: (-?\d+), width: (\d+)(?:, height: (\d+))?\),?\s*$",
  );

  static ReceiptFixture parse(String source) {
    var description = '';
    double? expected;
    final lines = <OcrLine>[];
    for (final raw in source.split('\n')) {
      final text = raw.trim();
      if (text.startsWith('# total:')) {
        expected = double.tryParse(text.substring(8).trim());
      } else if (text.startsWith('# recibo:')) {
        description = text.substring(9).trim();
      } else if (_line.firstMatch(text) case final m?) {
        final top = double.parse(m[2]!);
        final left = double.parse(m[3]!);
        lines.add(
          OcrLine(
            m[1]!,
            top: top,
            bottom: top + double.parse(m[5] ?? '16'),
            left: left,
            right: left + double.parse(m[4]!),
          ),
        );
      }
    }
    return ReceiptFixture(description, expected, lines);
  }
}
