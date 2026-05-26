import 'package:flutter_test/flutter_test.dart';

String? validate({int? s, int? d, int? h}) {
  if ((s == null) != (d == null)) return 'pair';
  if (s != null && d != null) {
    if (s <= d) return 'order';
    if (s < 70 || s > 260) return 'range';
    if (d < 40 || d > 160) return 'range';
  }
  if (h != null && (h < 30 || h > 220)) return 'range';
  return null;
}

void main() {
  test('sistolica sin diastolica => error', () => expect(validate(s: 120), 'pair'));
  test('diastolica sin sistolica => error', () => expect(validate(d: 80), 'pair'));
  test('sistolica <= diastolica => error', () => expect(validate(s: 80, d: 80), 'order'));
  test('sistolica fuera de rango => error', () => expect(validate(s: 69, d: 40), 'range'));
  test('diastolica fuera de rango => error', () => expect(validate(s: 120, d: 39), 'range'));
  test('pulso fuera de rango => error', () => expect(validate(h: 221), 'range'));
  test('no imputar 120/80', () => expect(validate(), isNull));
}
