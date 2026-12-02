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

  test('credit due dates retain their selected calendar day across months', () {
    final credit = Credit(
      id: 'credit',
      name: 'Laptop',
      price: 12000000,
      downPayment: 0,
      tenor: 3,
      monthlyPayment: 4000000,
      interest: 0,
      startDate: DateTime(2026, 1, 1),
      firstDueDate: DateTime(2026, 1, 31),
      dueDay: 31,
      provider: 'Toko',
    );

    expect(credit.nextDueDate, DateTime(2026, 1, 31));
    final nextMonth = Credit.fromJson({
      ...credit.toJson(),
      'paidCount': 1,
    });
    expect(nextMonth.nextDueDate, DateTime(2026, 2, 28));
  });
}
