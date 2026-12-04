import 'package:dompetku/assistant_service.dart';
import 'package:dompetku/models.dart';
import 'package:dompetku/providers.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';

FinanceState _state({List<Transaction> transactions = const []}) =>
    FinanceState(
      wallets: [Wallet(id: 'cash', name: 'Tunai', type: 'Tunai', balance: 0)],
      categories: [
        Category(
          id: 'food',
          name: 'Makanan',
          type: TransactionType.expense,
          color: 0,
          icon: 'restaurant',
        ),
        Category(
          id: 'salary',
          name: 'Gaji',
          type: TransactionType.income,
          color: 0,
          icon: 'payments',
        ),
      ],
      transactions: transactions,
      budgets: [],
      goals: [],
      credits: [],
      darkMode: false,
      aiConsent: true,
    );

void main() {
  test(
    'assistant transaction response parses every proposal without saving it',
    () {
      final response = AssistantResponse.fromJson({
        'type': 'transactions',
        'text': 'Periksa transaksi ini.',
        'transactions': [
          {
            'amount': 20000,
            'type': 'expense',
            'categoryId': 'food',
            'walletId': 'cash',
            'note': 'Kopi',
            'date': '2026-12-02',
          },
          {
            'amount': 5000000,
            'type': 'income',
            'categoryId': 'salary',
            'walletId': 'cash',
            'note': 'Gaji',
            'date': '2026-12-02',
          },
        ],
      }, _state());

      expect(response.transactions, hasLength(2));
      expect(response.transactions.first.type, TransactionType.expense);
      expect(response.transactions.last.amount, 5000000);
      expect(
        response.transactions.every((item) => item.source == 'bot'),
        isTrue,
      );
    },
  );

  test('assistant rejects non-positive proposed transaction amounts', () {
    expect(
      () => AssistantResponse.fromJson({
        'type': 'transactions',
        'text': 'Konfirmasi transaksi.',
        'transactions': [
          {
            'amount': 0,
            'type': 'expense',
            'categoryId': 'food',
            'walletId': 'cash',
            'note': '',
            'date': '2026-12-02',
          },
        ],
      }, _state()),
      throwsFormatException,
    );
  });

  test('assistant rejects a category that does not match transaction type', () {
    expect(
      () => AssistantResponse.fromJson({
        'type': 'transactions',
        'text': 'Periksa transaksi ini.',
        'transactions': [
          {
            'amount': 20000,
            'type': 'expense',
            'categoryId': 'salary',
            'walletId': 'cash',
            'note': 'Belanja',
            'date': '2026-12-02',
          },
        ],
      }, _state()),
      throwsFormatException,
    );
  });

  test('assistant can propose a new transaction for confirmation', () {
    final response = AssistantResponse.fromJson({
      'type': 'actions',
      'text': 'Pratinjau pembelian HP.',
      'operations': [
        {
          'action': 'create',
          'amount': 3599000,
          'type': 'expense',
          'categoryId': 'food',
          'walletId': 'cash',
          'note': 'Pembelian HP',
          'date': '2026-12-02',
        },
      ],
    }, _state());

    expect(response.actions, hasLength(1));
    expect(response.actions.single.type, AssistantTransactionActionType.create);
    expect(response.actions.single.transaction?.amount, 3599000);
  });

  test(
    'assistant update proposals preserve omitted fields from the transaction',
    () {
      final original = Transaction(
        id: 'existing-expense',
        type: TransactionType.expense,
        amount: 20000,
        categoryId: 'food',
        walletId: 'cash',
        date: DateTime(2026, 12, 1),
        note: 'Kopi',
        source: 'manual',
      );
      final response = AssistantResponse.fromJson({
        'type': 'actions',
        'text': 'Pratinjau perubahan nominal.',
        'operations': [
          {'action': 'update', 'transactionId': original.id, 'amount': 25000},
        ],
      }, _state(transactions: [original]));

      final action = response.actions.single;
      expect(action.type, AssistantTransactionActionType.update);
      expect(action.transaction?.amount, 25000);
      expect(action.transaction?.note, 'Kopi');
      expect(action.transaction?.categoryId, 'food');
      expect(action.transaction?.walletId, 'cash');
      expect(action.transaction?.date, original.date);
    },
  );

  test('assistant cannot propose deleting a transfer', () {
    final transfer = Transaction(
      id: 'transfer',
      type: TransactionType.transfer,
      amount: 100000,
      categoryId: '',
      walletId: 'cash',
      destinationWalletId: 'cash2',
      date: DateTime(2026, 12, 1),
      note: 'Transfer',
      source: 'manual',
    );
    expect(
      () => AssistantResponse.fromJson({
        'type': 'actions',
        'text': 'Pratinjau penghapusan.',
        'operations': [
          {'action': 'delete', 'transactionId': transfer.id},
        ],
      }, _state(transactions: [transfer])),
      throwsFormatException,
    );
  });

  test('quota message explains short and daily reset windows', () {
    final message = assistantErrorMessage(
      FirebaseAIException('quota exceeded'),
    );

    expect(message, contains('1 menit'));
    expect(message, contains('00.00 waktu Pasifik'));
    expect(message, contains('14.00 WIB'));
    expect(message, contains('15.00 WIB'));
  });

  test('App Check errors give setup guidance for the current platform', () {
    final message = assistantErrorMessage(
      FirebaseAIException('App Check token is invalid'),
    );

    expect(message, contains('App Check'));
    expect(message, contains('Play Integrity untuk Android'));
    expect(message, contains('DeviceCheck untuk iOS'));
    expect(message, contains('reCAPTCHA untuk Web'));
    expect(message, contains('token debug'));
    expect(message, isNot(contains('Chrome')));
  });
}
