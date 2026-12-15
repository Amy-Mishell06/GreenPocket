import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/core/utils/expense_text_parser.dart';

void main() {
  const parser = ExpenseTextParser();

  test('"Gasté 4 dólares con 50 en almuerzo"', () {
    final r = parser.parse('Gasté 4 dólares con 50 en almuerzo');
    expect(r.amount, 4.5);
    expect(r.category, ExpenseCategory.food);
    expect(r.description, 'Almuerzo');
  });

  test('"Café 2.75" y "café 2,75"', () {
    expect(parser.parse('Café 2.75').amount, 2.75);
    expect(parser.parse('café 2,75').amount, 2.75);
    expect(parser.parse('Café 2.75').category, ExpenseCategory.food);
  });

  test('moneda después del número', () {
    final r = parser.parse('taxi 3 dólares');
    expect(r.amount, 3);
    expect(r.category, ExpenseCategory.transport);
  });

  test('símbolo de dólar', () {
    expect(parser.parse(r'pagué $12.30 en el cine').amount, 12.3);
  });

  test('solo centavos', () {
    final r = parser.parse('copias cincuenta centavos');
    expect(r.amount, 0.5);
    expect(r.category, ExpenseCategory.study);
  });

  test('números en palabras', () {
    expect(parser.parse('almuerzo tres con veinticinco').amount, 3.25);
    expect(parser.parse('gasté treinta y cinco en la farmacia').amount, 35);
    expect(parser.parse('un dólar de pan').amount, 1);
  });

  group('jerga ecuatoriana: "dos cincuenta" son \$2.50', () {
    test('en palabras', () {
      expect(parser.parse('pasaje dos cincuenta').amount, 2.5);
      expect(parser.parse('almuerzo tres veinticinco').amount, 3.25);
      expect(parser.parse('uno cincuenta de pan').amount, 1.5);
      expect(parser.parse('cola dos noventa y nueve').amount, 2.99);
      expect(parser.parse('un dólar cincuenta').amount, 1.5);
      expect(parser.parse('tres dólares veinticinco en el bus').amount, 3.25);
    });

    test('como lo escribe el dictado', () {
      expect(parser.parse('pasaje 2 50').amount, 2.5);
      expect(parser.parse('pasaje 2:50').amount, 2.5);
      expect(parser.parse('gasté 2 50 dólares en el bus').amount, 2.5);
    });

    test('la descripción no se queda con los números', () {
      final r = parser.parse('pasaje dos cincuenta');
      expect(r.description, 'Pasaje');
      expect(r.category, ExpenseCategory.transport);
    });

    test('no confunde otros montos', () {
      expect(parser.parse('cincuenta dólares de zapatos').amount, 50);
      expect(parser.parse('copias cincuenta centavos').amount, 0.5);
      expect(parser.parse('gasté treinta y cinco en la farmacia').amount, 35);
      expect(parser.parse('Café 2.75').amount, 2.75);
      expect(parser.parse('dos cinco').amount, 5); // no es jerga: el último número
    });

    test('centenas en palabras no se confunden con la jerga', () {
      expect(parser.parse('arriendo ciento cincuenta').amount, 150);
      expect(parser.parse('doscientos treinta y cinco en ropa').amount, 235);
      expect(parser.parse('cien dólares').amount, 100);
      expect(parser.parse('ciento cincuenta').alternativeAmount, isNull);
    });

    test('"250" del dictado: propone \$2.50 y deja \$250 como opción', () {
      final r = parser.parse('pasaje 250');
      expect(r.amount, 2.5);
      expect(r.alternativeAmount, 250);
    });

    test('sin ambigüedad cuando hay moneda, decimales o termina en 00', () {
      expect(parser.parse(r'pagué $250').alternativeAmount, isNull);
      expect(parser.parse(r'pagué $250').amount, 250);
      expect(parser.parse('250 dólares de arriendo').alternativeAmount, isNull);
      expect(parser.parse('celular 300').amount, 300);
      expect(parser.parse('celular 300').alternativeAmount, isNull);
      expect(parser.parse('almuerzo 4').alternativeAmount, isNull);
      expect(parser.parse('Café 2.75').alternativeAmount, isNull);
    });
  });

  test('sin monto', () {
    final r = parser.parse('almuerzo');
    expect(r.hasAmount, isFalse);
    expect(r.category, ExpenseCategory.food);
  });

  test('categoría desconocida → Otros', () {
    expect(parser.parse('regalo 10').category, ExpenseCategory.other);
  });
}