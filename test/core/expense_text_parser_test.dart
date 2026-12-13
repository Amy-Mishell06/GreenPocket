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

  test('sin monto', () {
    final r = parser.parse('almuerzo');
    expect(r.hasAmount, isFalse);
    expect(r.category, ExpenseCategory.food);
  });

  test('categoría desconocida → Otros', () {
    expect(parser.parse('regalo 10').category, ExpenseCategory.other);
  });
}