import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'finance_storage.dart';
import 'models.dart';

final financeStorageProvider = Provider<FinanceStorage>(
  (ref) => PlatformFinanceStorage(),
);

class FinanceState {
  final List<Wallet> wallets;
  final List<Category> categories;
  final List<Transaction> transactions;
  final List<Budget> budgets;
  final List<SavingGoal> goals;
  final List<Credit> credits;
  final List<RecurringTransaction> recurringTransactions;
  final bool darkMode;
  final bool aiConsent;
  final bool dailyReminderEnabled;
  final bool creditRemindersEnabled;
  final int dailyReminderHour;
  final int dailyReminderMinute;
  final int creditReminderHour;
  final int creditReminderMinute;

  const FinanceState({
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.goals,
    required this.credits,
    this.recurringTransactions = const [],
    required this.darkMode,
    required this.aiConsent,
    this.dailyReminderEnabled = false,
    this.creditRemindersEnabled = false,
    this.dailyReminderHour = 20,
    this.dailyReminderMinute = 0,
    this.creditReminderHour = 9,
    this.creditReminderMinute = 0,
  });

  FinanceState copyWith({
    List<Wallet>? wallets,
    List<Category>? categories,
    List<Transaction>? transactions,
    List<Budget>? budgets,
    List<SavingGoal>? goals,
    List<Credit>? credits,
    List<RecurringTransaction>? recurringTransactions,
    bool? darkMode,
    bool? aiConsent,
    bool? dailyReminderEnabled,
    bool? creditRemindersEnabled,
    int? dailyReminderHour,
    int? dailyReminderMinute,
    int? creditReminderHour,
    int? creditReminderMinute,
  }) => FinanceState(
    wallets: wallets ?? this.wallets,
    categories: categories ?? this.categories,
    transactions: transactions ?? this.transactions,
    budgets: budgets ?? this.budgets,
    goals: goals ?? this.goals,
    credits: credits ?? this.credits,
    recurringTransactions: recurringTransactions ?? this.recurringTransactions,
    darkMode: darkMode ?? this.darkMode,
    aiConsent: aiConsent ?? this.aiConsent,
    dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
    creditRemindersEnabled:
        creditRemindersEnabled ?? this.creditRemindersEnabled,
    dailyReminderHour: dailyReminderHour ?? this.dailyReminderHour,
    dailyReminderMinute: dailyReminderMinute ?? this.dailyReminderMinute,
    creditReminderHour: creditReminderHour ?? this.creditReminderHour,
    creditReminderMinute: creditReminderMinute ?? this.creditReminderMinute,
  );
}

class FinanceNotifier extends Notifier<FinanceState> {
  static const _recurringProcessingLimit = 600;
  final _uuid = const Uuid();

  @override
  FinanceState build() {
    final now = DateTime.now();
    state = FinanceState(
      wallets: const [
        Wallet(id: 'cash', name: 'Tunai', type: 'Tunai', balance: 1250000),
        Wallet(id: 'bank', name: 'Rekening Bank', type: 'Bank', balance: 0),
        Wallet(id: 'ewallet', name: 'E-wallet', type: 'E-wallet', balance: 0),
      ],
      categories: _defaultCategories(),
      transactions: [
        Transaction(
          id: 't1',
          type: TransactionType.expense,
          amount: 30000,
          categoryId: 'food',
          walletId: 'cash',
          date: now,
          note: 'Makan siang',
          source: 'manual',
        ),
        Transaction(
          id: 't2',
          type: TransactionType.expense,
          amount: 18000,
          categoryId: 'transport',
          walletId: 'cash',
          date: now.subtract(const Duration(days: 1)),
          note: 'Kartu perjalanan',
          source: 'manual',
        ),
        Transaction(
          id: 't3',
          type: TransactionType.income,
          amount: 5000000,
          categoryId: 'salary',
          walletId: 'cash',
          date: DateTime(now.year, now.month, 1),
          note: 'Gaji bulanan',
          source: 'manual',
        ),
      ],
      budgets: [
        Budget(
          id: 'b1',
          categoryId: 'food',
          limit: 1000000,
          month: now.month,
          year: now.year,
        ),
      ],
      goals: [
        SavingGoal(
          id: 'g1',
          name: 'Dana Darurat',
          target: 10000000,
          saved: 3600000,
          deadline: DateTime(now.year + 1, now.month, 1),
        ),
      ],
      credits: [
        Credit(
          id: 'c1',
          name: 'HP Baru',
          price: 5400000,
          downPayment: 600000,
          tenor: 12,
          monthlyPayment: 450000,
          interest: 480000,
          startDate: now.subtract(const Duration(days: 15)),
          provider: 'Paylater',
          paidCount: 2,
        ),
      ],
      darkMode: false,
      aiConsent: false,
    );
    unawaited(_load());
    return state;
  }

  static List<Category> _defaultCategories() => const [
    Category(
      id: 'food',
      name: 'Makan & Minum',
      type: TransactionType.expense,
      color: 0xFFFFB81C,
      icon: 'restaurant',
    ),
    Category(
      id: 'transport',
      name: 'Transportasi',
      type: TransactionType.expense,
      color: 0xFF087F4B,
      icon: 'directions_bus',
    ),
    Category(
      id: 'shopping',
      name: 'Belanja',
      type: TransactionType.expense,
      color: 0xFF55B96A,
      icon: 'shopping_bag',
    ),
    Category(
      id: 'bill',
      name: 'Tagihan',
      type: TransactionType.expense,
      color: 0xFFB78103,
      icon: 'receipt',
    ),
    Category(
      id: 'salary',
      name: 'Gaji',
      type: TransactionType.income,
      color: 0xFF087F4B,
      icon: 'payments',
    ),
    Category(
      id: 'other',
      name: 'Lain-lain',
      type: TransactionType.expense,
      color: 0xFF56926C,
      icon: 'category',
    ),
    Category(
      id: 'savings',
      name: 'Setoran Tabungan',
      type: TransactionType.expense,
      color: 0xFF087F4B,
      icon: 'savings',
    ),
    Category(
      id: 'savings_withdrawal',
      name: 'Penarikan Tabungan',
      type: TransactionType.income,
      color: 0xFF55B96A,
      icon: 'savings',
    ),
  ];

  Future<void> _load() async {
    final raw = await ref.read(financeStorageProvider).read();
    if (raw == null) return;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Data DompetKU tidak valid.');
    }
    state = _stateFromJson(decoded);
    await processDueRecurringTransactions();
  }

  Future<void> _save() async {
    await ref.read(financeStorageProvider).write(jsonEncode(_stateToJson()));
  }

  String exportBackup() => jsonEncode({
    ..._stateToJson(),
    'schemaVersion': 1,
    'exportedAt': DateTime.now().toIso8601String(),
  });

  Future<void> importBackup(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('File backup DompetKU tidak valid.');
    }
    final imported = _stateFromJson(decoded);
    state = imported;
    await _save();
  }

  Map<String, dynamic> _stateToJson() => {
    'wallets': state.wallets.map((item) => item.toJson()).toList(),
    'categories': state.categories.map((item) => item.toJson()).toList(),
    'transactions': state.transactions.map((item) => item.toJson()).toList(),
    'budgets': state.budgets.map((item) => item.toJson()).toList(),
    'goals': state.goals.map((item) => item.toJson()).toList(),
    'credits': state.credits.map((item) => item.toJson()).toList(),
    'recurringTransactions': state.recurringTransactions
        .map((item) => item.toJson())
        .toList(),
    'darkMode': state.darkMode,
    'aiConsent': state.aiConsent,
    'dailyReminderEnabled': state.dailyReminderEnabled,
    'creditRemindersEnabled': state.creditRemindersEnabled,
    'dailyReminderHour': state.dailyReminderHour,
    'dailyReminderMinute': state.dailyReminderMinute,
    'creditReminderHour': state.creditReminderHour,
    'creditReminderMinute': state.creditReminderMinute,
  };

  FinanceState _stateFromJson(Map<String, dynamic> data) {
    List<T> decodeList<T>(String key, T Function(Map<String, dynamic>) decode) {
      final items = data[key];
      if (items is! List) {
        throw FormatException('Data backup "$key" tidak valid.');
      }
      return items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw FormatException('Item pada "$key" tidak valid.');
        }
        return decode(item);
      }).toList();
    }

    final categories = decodeList('categories', Category.fromJson);
    for (final category in _defaultCategories()) {
      if (!categories.any((saved) => saved.id == category.id)) {
        categories.add(category);
      }
    }
    return FinanceState(
      wallets: decodeList('wallets', Wallet.fromJson),
      categories: categories,
      transactions: decodeList('transactions', Transaction.fromJson),
      budgets: decodeList('budgets', Budget.fromJson),
      goals: decodeList('goals', SavingGoal.fromJson),
      credits: decodeList('credits', Credit.fromJson),
      recurringTransactions: data['recurringTransactions'] == null
          ? const []
          : decodeList('recurringTransactions', RecurringTransaction.fromJson),
      darkMode: data['darkMode'] as bool? ?? false,
      aiConsent: data['aiConsent'] as bool? ?? false,
      dailyReminderEnabled: data['dailyReminderEnabled'] as bool? ?? false,
      creditRemindersEnabled: data['creditRemindersEnabled'] as bool? ?? false,
      dailyReminderHour: data['dailyReminderHour'] as int? ?? 20,
      dailyReminderMinute: data['dailyReminderMinute'] as int? ?? 0,
      creditReminderHour: data['creditReminderHour'] as int? ?? 9,
      creditReminderMinute: data['creditReminderMinute'] as int? ?? 0,
    );
  }

  void _persist() => unawaited(_save());

  void setDarkMode(bool value) {
    state = state.copyWith(darkMode: value);
    _persist();
  }

  void setAiConsent(bool value) {
    state = state.copyWith(aiConsent: value);
    _persist();
  }

  void setDailyReminderEnabled(bool value) {
    state = state.copyWith(dailyReminderEnabled: value);
    _persist();
  }

  void setCreditRemindersEnabled(bool value) {
    state = state.copyWith(creditRemindersEnabled: value);
    _persist();
  }

  void setDailyReminderTime(int hour, int minute) {
    state = state.copyWith(
      dailyReminderHour: hour,
      dailyReminderMinute: minute,
    );
    _persist();
  }

  void setCreditReminderTime(int hour, int minute) {
    state = state.copyWith(
      creditReminderHour: hour,
      creditReminderMinute: minute,
    );
    _persist();
  }

  List<int> addTransaction(Transaction item) {
    final crossedThresholds = budgetThresholdsFor(item);
    state = state.copyWith(transactions: [item, ...state.transactions]);
    _persist();
    return crossedThresholds;
  }

  List<int> budgetThresholdsFor(Transaction item) {
    if (item.type != TransactionType.expense) return const [];
    final month = item.date.month;
    final year = item.date.year;
    final alerts = <int>[];
    for (final budget in state.budgets.where(
      (budget) =>
          budget.categoryId == item.categoryId &&
          budget.month == month &&
          budget.year == year,
    )) {
      final before = state.transactions
          .where(
            (transaction) =>
                transaction.type == TransactionType.expense &&
                transaction.categoryId == item.categoryId &&
                transaction.date.month == month &&
                transaction.date.year == year,
          )
          .fold<double>(0, (total, transaction) => total + transaction.amount);
      final after = before + item.amount;
      if (before < budget.limit * 0.8 && after >= budget.limit * 0.8) {
        alerts.add(80);
      }
      if (before < budget.limit && after >= budget.limit) {
        alerts.add(100);
      }
    }
    return alerts;
  }

  void updateTransaction(Transaction item) {
    state = state.copyWith(
      transactions: [
        for (final current in state.transactions)
          if (current.id == item.id) item else current,
      ],
    );
    _persist();
  }

  void deleteTransaction(String id) {
    state = state.copyWith(
      transactions: state.transactions.where((item) => item.id != id).toList(),
    );
    _persist();
  }

  void addWallet(Wallet wallet) {
    state = state.copyWith(wallets: [wallet, ...state.wallets]);
    _persist();
  }

  void updateWallet(Wallet wallet) {
    state = state.copyWith(
      wallets: [
        for (final current in state.wallets)
          if (current.id == wallet.id) wallet else current,
      ],
    );
    _persist();
  }

  bool deleteWallet(String id) {
    if (state.wallets.length <= 1 ||
        state.transactions.any(
          (item) => item.walletId == id || item.destinationWalletId == id,
        )) {
      return false;
    }
    state = state.copyWith(
      wallets: state.wallets.where((wallet) => wallet.id != id).toList(),
    );
    _persist();
    return true;
  }

  double walletBalance(String walletId) {
    final wallet = state.wallets.firstWhere((item) => item.id == walletId);
    return state.transactions.fold<double>(wallet.balance, (balance, item) {
      if (item.type == TransactionType.transfer) {
        if (item.walletId == walletId) return balance - item.amount;
        if (item.destinationWalletId == walletId) return balance + item.amount;
        return balance;
      }
      if (item.walletId != walletId) return balance;
      return item.type == TransactionType.income
          ? balance + item.amount
          : balance - item.amount;
    });
  }

  void addCategory(Category category) {
    state = state.copyWith(categories: [category, ...state.categories]);
    _persist();
  }

  void updateCategory(Category category) {
    final existing = state.categories.firstWhere(
      (item) => item.id == category.id,
    );
    final updated = _defaultCategories().any((item) => item.id == category.id)
        ? Category(
            id: category.id,
            name: category.name,
            type: existing.type,
            color: category.color,
            icon: category.icon,
          )
        : category;
    state = state.copyWith(
      categories: [
        for (final current in state.categories)
          if (current.id == updated.id) updated else current,
      ],
    );
    _persist();
  }

  bool deleteCategory(String id) {
    if (_defaultCategories().any((item) => item.id == id) ||
        state.transactions.any((item) => item.categoryId == id) ||
        state.budgets.any((item) => item.categoryId == id)) {
      return false;
    }
    state = state.copyWith(
      categories: state.categories
          .where((category) => category.id != id)
          .toList(),
    );
    _persist();
    return true;
  }

  void saveBudget(Budget budget) {
    final budgets = state.budgets
        .where(
          (item) =>
              item.categoryId != budget.categoryId ||
              item.month != budget.month ||
              item.year != budget.year,
        )
        .toList();
    state = state.copyWith(budgets: [budget, ...budgets]);
    _persist();
  }

  void deleteBudget(String id) {
    state = state.copyWith(
      budgets: state.budgets.where((item) => item.id != id).toList(),
    );
    _persist();
  }

  double budgetSpent(Budget budget) => state.transactions
      .where(
        (item) =>
            item.type == TransactionType.expense &&
            item.categoryId == budget.categoryId &&
            item.date.month == budget.month &&
            item.date.year == budget.year,
      )
      .fold<double>(0, (total, item) => total + item.amount);

  void addGoal(SavingGoal goal) {
    state = state.copyWith(goals: [goal, ...state.goals]);
    _persist();
  }

  void updateGoal(SavingGoal goal) {
    state = state.copyWith(
      goals: [
        for (final current in state.goals)
          if (current.id == goal.id) goal else current,
      ],
    );
    _persist();
  }

  bool deleteGoal(String id) {
    state = state.copyWith(
      goals: state.goals.where((goal) => goal.id != id).toList(),
    );
    _persist();
    return true;
  }

  void contributeToGoal({
    required String goalId,
    required double amount,
    required String walletId,
    required bool deposit,
  }) {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount');
    final goalIndex = state.goals.indexWhere((goal) => goal.id == goalId);
    if (goalIndex < 0) throw ArgumentError.value(goalId, 'goalId');
    final goal = state.goals[goalIndex];
    if (!deposit && amount > goal.saved) {
      throw ArgumentError('Penarikan melebihi saldo target tabungan.');
    }
    final updatedGoal = SavingGoal(
      id: goal.id,
      name: goal.name,
      target: goal.target,
      saved: goal.saved + (deposit ? amount : -amount),
      deadline: goal.deadline,
    );
    final transaction = Transaction(
      id: newId(),
      type: deposit ? TransactionType.expense : TransactionType.income,
      amount: amount,
      categoryId: deposit ? 'savings' : 'savings_withdrawal',
      walletId: walletId,
      date: DateTime.now(),
      note: '${deposit ? 'Setor ke' : 'Tarik dari'} ${goal.name}',
      source: 'tabungan',
    );
    final goals = [...state.goals]..[goalIndex] = updatedGoal;
    state = state.copyWith(
      goals: goals,
      transactions: [transaction, ...state.transactions],
    );
    _persist();
  }

  void addCredit(Credit credit) {
    state = state.copyWith(credits: [credit, ...state.credits]);
    _persist();
  }

  bool payCredit(String creditId) {
    final index = state.credits.indexWhere((credit) => credit.id == creditId);
    if (index < 0) throw ArgumentError.value(creditId, 'creditId');
    final credit = state.credits[index];
    if (credit.paidCount >= credit.tenor) return false;
    final updatedCredit = Credit(
      id: credit.id,
      name: credit.name,
      price: credit.price,
      downPayment: credit.downPayment,
      tenor: credit.tenor,
      monthlyPayment: credit.monthlyPayment,
      interest: credit.interest,
      startDate: credit.startDate,
      firstDueDate: credit.firstDueDate,
      provider: credit.provider,
      dueDay: credit.dueDay,
      paidCount: credit.paidCount + 1,
    );
    final credits = [...state.credits]..[index] = updatedCredit;
    final transaction = Transaction(
      id: newId(),
      type: TransactionType.expense,
      amount: credit.monthlyPayment,
      categoryId: 'bill',
      walletId: state.wallets.first.id,
      date: DateTime.now(),
      note: 'Cicilan ${credit.name}',
      source: 'cicilan',
    );
    state = state.copyWith(
      credits: credits,
      transactions: [transaction, ...state.transactions],
    );
    _persist();
    return true;
  }

  double remainingCreditDebt(Credit credit) =>
      (max(0, credit.tenor - credit.paidCount) * credit.monthlyPayment)
          .toDouble();

  void addRecurringTransaction(RecurringTransaction item) {
    if (item.amount <= 0 || item.intervalMonths < 1) {
      throw ArgumentError('Jadwal transaksi berulang tidak valid.');
    }
    state = state.copyWith(
      recurringTransactions: [item, ...state.recurringTransactions],
    );
    _persist();
  }

  void deleteRecurringTransaction(String id) {
    state = state.copyWith(
      recurringTransactions: state.recurringTransactions
          .where((item) => item.id != id)
          .toList(),
    );
    _persist();
  }

  Future<void> processDueRecurringTransactions({DateTime? today}) async {
    final currentDate = today ?? DateTime.now();
    final generated = <Transaction>[];
    final updatedRules = <RecurringTransaction>[];

    for (final rule in state.recurringTransactions) {
      var nextDate = rule.nextDate;
      var processed = 0;
      while (!nextDate.isAfter(currentDate) &&
          processed < _recurringProcessingLimit) {
        generated.add(
          Transaction(
            id: newId(),
            type: rule.type,
            amount: rule.amount,
            categoryId: rule.categoryId,
            walletId: rule.walletId,
            date: nextDate,
            note: rule.note,
            source: 'berulang',
          ),
        );
        nextDate = _addMonths(nextDate, rule.intervalMonths);
        processed++;
      }
      if (!nextDate.isAfter(currentDate)) {
        throw StateError(
          'Jadwal transaksi berulang tertunda terlalu lama: ${rule.id}',
        );
      }
      updatedRules.add(
        RecurringTransaction(
          id: rule.id,
          type: rule.type,
          amount: rule.amount,
          categoryId: rule.categoryId,
          walletId: rule.walletId,
          note: rule.note,
          nextDate: nextDate,
          intervalMonths: rule.intervalMonths,
        ),
      );
    }

    if (generated.isEmpty) return;
    state = state.copyWith(
      transactions: [...generated.reversed, ...state.transactions],
      recurringTransactions: updatedRules,
    );
    _persist();
  }

  DateTime _addMonths(DateTime date, int months) {
    final monthIndex = date.month - 1 + months;
    final year = date.year + monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(
      year,
      month,
      min(date.day, lastDay),
      date.hour,
      date.minute,
    );
  }

  String newId() => _uuid.v4();
}

final financeProvider = NotifierProvider<FinanceNotifier, FinanceState>(
  FinanceNotifier.new,
);
