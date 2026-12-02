import 'package:dompetku/finance_storage.dart';
import 'package:dompetku/models.dart';
import 'package:dompetku/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryFinanceStorage implements FinanceStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}

ProviderContainer _container(_MemoryFinanceStorage storage) =>
    ProviderContainer(
      overrides: [financeStorageProvider.overrideWithValue(storage)],
    );

void main() {
  test('wallet balances include opening balances, transactions, and transfers', () {
    final container = _container(_MemoryFinanceStorage());
    addTearDown(container.dispose);
    final notifier = container.read(financeProvider.notifier);

    final cashBefore = notifier.walletBalance('cash');
    notifier.addTransaction(
      Transaction(
        id: 'transfer-test',
        type: TransactionType.transfer,
        amount: 125000,
        categoryId: '',
        walletId: 'cash',
        destinationWalletId: 'bank',
        date: DateTime.now(),
        note: '',
        source: 'manual',
      ),
    );

    expect(notifier.walletBalance('cash'), cashBefore - 125000);
    expect(notifier.walletBalance('bank'), 125000);
  });

  test('budget alerts fire only when a new transaction crosses a threshold', () {
    final container = _container(_MemoryFinanceStorage());
    addTearDown(container.dispose);
    final notifier = container.read(financeProvider.notifier);

    final nearLimit = notifier.addTransaction(
      Transaction(
        id: 'near-limit',
        type: TransactionType.expense,
        amount: 770000,
        categoryId: 'food',
        walletId: 'cash',
        date: DateTime.now(),
        note: '',
        source: 'manual',
      ),
    );
    final overLimit = notifier.addTransaction(
      Transaction(
        id: 'over-limit',
        type: TransactionType.expense,
        amount: 230000,
        categoryId: 'food',
        walletId: 'cash',
        date: DateTime.now(),
        note: '',
        source: 'manual',
      ),
    );

    expect(nearLimit, [80]);
    expect(overLimit, [100]);
  });

  test('savings withdrawals cannot exceed saved amount', () {
    final container = _container(_MemoryFinanceStorage());
    addTearDown(container.dispose);
    final notifier = container.read(financeProvider.notifier);

    expect(
      () => notifier.contributeToGoal(
        goalId: 'g1',
        amount: 3600001,
        walletId: 'cash',
        deposit: false,
      ),
      throwsArgumentError,
    );
  });

  test('backup restores the previous financial state', () async {
    final storage = _MemoryFinanceStorage();
    final container = _container(storage);
    addTearDown(container.dispose);
    final notifier = container.read(financeProvider.notifier);
    final backup = notifier.exportBackup();
    final originalCount = container.read(financeProvider).transactions.length;
    notifier.deleteTransaction('t1');

    await notifier.importBackup(backup);

    expect(container.read(financeProvider).transactions, hasLength(originalCount));
    expect(
      container.read(financeProvider).transactions.any((item) => item.id == 't1'),
      isTrue,
    );
    expect(storage.value, isNotNull);
  });
}
