import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/utils/receipt_total_extractor.dart';

void main() {
  const extractor = ReceiptTotalExtractor();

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

  test('sin montos devuelve null', () {
    expect(extractor.extract(['GRACIAS POR SU COMPRA']), isNull);
  });
}