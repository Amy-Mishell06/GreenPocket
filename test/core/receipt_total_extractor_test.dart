import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/utils/receipt_total_extractor.dart';

/// Línea de OCR con posición: [y] es la altura en la foto, [x] el margen
/// izquierdo y [height] el alto de la línea.
OcrLine line(
  String text,
  double y, {
  double x = 20,
  double width = 150,
  double height = 16,
}) => OcrLine(text, top: y, bottom: y + height, left: x, right: x + width);

void main() {
  const extractor = ReceiptTotalExtractor();

  group('Recibos en orden (sin posición)', () {
    test('ignora SUBTOTAL e IVA y toma el TOTAL', () {
      final lines = [
        'CAFETERIA POLI',
        'RUC 1790012345001',
        'Almuerzo ejecutivo   3.50',
        'Jugo                 1.00',
        'SUBTOTAL 4.50',
        'IVA 15%  0.68',
        'TOTAL   5.18',
        'EFECTIVO 10.00',
        'CAMBIO   4.82',
      ];
      expect(extractor.extract(lines), 5.18);
    });

    test('etiqueta y monto en líneas separadas', () {
      expect(extractor.extract(['VALOR TOTAL', '\$ 12,40']), 12.40);
    });

    test('formato con miles', () {
      expect(extractor.extract(['TOTAL A PAGAR: 1.234,56']), 1234.56);
    });

    test('sin palabra TOTAL usa el monto mayor', () {
      expect(extractor.extract(['pan 0.50', 'leche 1.10']), 1.10);
    });

    test('sin palabra TOTAL no confunde el EFECTIVO con el total', () {
      expect(
        extractor.extract(['ALMUERZO 3.50', 'EFECTIVO 10.00', 'CAMBIO 6.50']),
        3.50,
      );
    });

    test('VALOR TOTAL gana a un TOTAL suelto aunque esté más arriba', () {
      expect(
        extractor.extract(['VALOR TOTAL 5.18', 'TOTAL ITEMS 2', 'TOTAL 4.50']),
        5.18,
      );
    });

    test('corrige errores típicos del OCR', () {
      expect(extractor.extract(['T0TAL: 5. 18']), 5.18);
    });

    test('sin montos devuelve null', () {
      expect(extractor.extract(['GRACIAS POR SU COMPRA']), isNull);
    });
  });

  group('Recibos en dos columnas (con posición)', () {
    // ML Kit devuelve primero el bloque de etiquetas y después el de montos.
    final twoColumns = [
      line('SUBTOTAL 15%', 400),
      line('IVA 15%', 430),
      line('VALOR TOTAL', 460),
      line('EFECTIVO', 490),
      line('CAMBIO', 520),
      line('4.50', 402, x: 300, width: 60),
      line('0.68', 431, x: 300, width: 60),
      line('5.18', 461, x: 300, width: 60),
      line('10.00', 489, x: 300, width: 60),
      line('4.82', 521, x: 300, width: 60),
    ];

    test('toma el monto que está a la altura de VALOR TOTAL', () {
      expect(extractor.extractLines(twoColumns), 5.18);
    });

    test('sin TOTAL, descarta los montos de la fila de EFECTIVO y CAMBIO', () {
      final lines = [
        line('ALMUERZO', 100),
        line('EFECTIVO', 130),
        line('CAMBIO', 160),
        line('3.50', 101, x: 300, width: 60),
        line('10.00', 131, x: 300, width: 60),
        line('6.50', 159, x: 300, width: 60),
      ];
      expect(extractor.extractLines(lines), 3.50);
    });

    test('las líneas pueden llegar desordenadas', () {
      expect(extractor.extractLines(twoColumns.reversed.toList()), 5.18);
    });
  });
}