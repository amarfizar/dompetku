import 'package:dompetku/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('built-in category adopts the DompetKU palette when loaded', () {
    final category = Category.fromJson({
      'id': 'food',
      'name': 'Makan & Minum',
      'type': 'expense',
      'color': 0xFFFF9800,
      'icon': 'restaurant',
    });

    expect(category.color, 0xFFFFB81C);
  });

  test('custom category keeps its saved color', () {
    final category = Category.fromJson({
      'id': 'custom',
      'name': 'Kesehatan',
      'type': 'expense',
      'color': 0xFF123456,
      'icon': 'medical_services',
    });

    expect(category.color, 0xFF123456);
  });
}
