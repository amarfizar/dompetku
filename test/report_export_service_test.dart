import 'package:dompetku/models.dart';
import 'package:dompetku/providers.dart';
import 'package:dompetku/report_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV export includes wallet, category, transfer, and note fields', () {
    final state = FinanceState(
      wallets: const [
        Wallet(id: 'cash', name: 'Tunai', type: 'Tunai', balance: 0),
        Wallet(id: 'bank', name: 'BCA', type: 'Bank', balance: 0),
      ],
      categories: const [
        Category(
          id: 'food',
          name: 'Makan',
          type: TransactionType.expense,
          color: 0,
          icon: 'restaurant',
        ),
      ],
      transactions: [
        Transaction(
          id: 'transaction',
          type: TransactionType.expense,
          amount: 25000,
          categoryId: 'food',
          walletId: 'cash',
          date: DateTime(2026, 12, 2),
          note: 'Makan siang',
          source: 'manual',
        ),
        Transaction(
          id: 'transfer',
          type: TransactionType.transfer,
          amount: 100000,
          categoryId: '',
          walletId: 'cash',
          destinationWalletId: 'bank',
          date: DateTime(2026, 12, 2),
          note: 'Pindah saldo',
          source: 'manual',
        ),
      ],
      budgets: const [],
      goals: const [],
      credits: const [],
      darkMode: false,
      aiConsent: false,
    );

    final csv = ReportExportService().csvContents(state, state.transactions);

    expect(csv, contains('Makan siang'));
    expect(csv, contains('Tunai'));
    expect(csv, contains('BCA'));
    expect(csv, contains('transfer'));
  });
}
