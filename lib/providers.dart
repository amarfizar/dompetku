import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

class FinanceState {
  final List<Wallet> wallets;
  final List<Category> categories;
  final List<Transaction> transactions;
  final List<Budget> budgets;
  final List<SavingGoal> goals;
  final List<Credit> credits;
  final bool darkMode;
  final bool aiConsent;

  const FinanceState({
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.goals,
    required this.credits,
    required this.darkMode,
    required this.aiConsent,
  });

  FinanceState copyWith({bool? darkMode, bool? aiConsent}) => FinanceState(
        wallets: wallets,
        categories: categories,
        transactions: transactions,
        budgets: budgets,
        goals: goals,
        credits: credits,
        darkMode: darkMode ?? this.darkMode,
        aiConsent: aiConsent ?? this.aiConsent,
      );
}

class FinanceNotifier extends Notifier<FinanceState> {
  static const _storageKey = 'dompetku_data';
  final _uuid = const Uuid();

  @override
  FinanceState build() {
    final now = DateTime.now();
    state = FinanceState(
      wallets: const [Wallet(id: 'cash', name: 'Tunai', type: 'Tunai', balance: 1250000)],
      categories: [
        const Category(id: 'food', name: 'Makan & Minum', type: TransactionType.expense, color: 0xFFFF9800, icon: 'restaurant'),
        const Category(id: 'transport', name: 'Transportasi', type: TransactionType.expense, color: 0xFF42A5F5, icon: 'directions_bus'),
        const Category(id: 'shopping', name: 'Belanja', type: TransactionType.expense, color: 0xFFAB47BC, icon: 'shopping_bag'),
        const Category(id: 'bill', name: 'Tagihan', type: TransactionType.expense, color: 0xFFEF5350, icon: 'receipt'),
        const Category(id: 'salary', name: 'Gaji', type: TransactionType.income, color: 0xFF26A69A, icon: 'payments'),
        const Category(id: 'other', name: 'Lain-lain', type: TransactionType.expense, color: 0xFF78909C, icon: 'category'),
      ],
      transactions: [
        Transaction(id: 't1', type: TransactionType.expense, amount: 30000, categoryId: 'food', walletId: 'cash', date: now, note: 'Makan siang', source: 'manual'),
        Transaction(id: 't2', type: TransactionType.expense, amount: 18000, categoryId: 'transport', walletId: 'cash', date: now.subtract(const Duration(days: 1)), note: 'Kartu perjalanan', source: 'manual'),
        Transaction(id: 't3', type: TransactionType.income, amount: 5000000, categoryId: 'salary', walletId: 'cash', date: DateTime(now.year, now.month, 1), note: 'Gaji bulanan', source: 'manual'),
      ],
      budgets: [Budget(id: 'b1', categoryId: 'food', limit: 1000000, month: now.month, year: now.year)],
      goals: [SavingGoal(id: 'g1', name: 'Dana Darurat', target: 10000000, saved: 3600000, deadline: DateTime(now.year + 1, now.month, 1))],
      credits: [Credit(id: 'c1', name: 'HP Baru', price: 5400000, downPayment: 600000, tenor: 12, monthlyPayment: 450000, interest: 480000, startDate: now.subtract(const Duration(days: 15)), provider: 'Paylater', paidCount: 2)],
      darkMode: false,
      aiConsent: false,
    );
    _load();
    return state;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    state = FinanceState(
      wallets: (data['wallets'] as List).map((e) => Wallet.fromJson(e)).toList(),
      categories: (data['categories'] as List).map((e) => Category.fromJson(e)).toList(),
      transactions: (data['transactions'] as List).map((e) => Transaction.fromJson(e)).toList(),
      budgets: (data['budgets'] as List).map((e) => Budget.fromJson(e)).toList(),
      goals: (data['goals'] as List).map((e) => SavingGoal.fromJson(e)).toList(),
      credits: (data['credits'] as List).map((e) => Credit.fromJson(e)).toList(),
      darkMode: data['darkMode'] ?? false,
      aiConsent: data['aiConsent'] ?? false,
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode({
      'wallets': state.wallets.map((e) => e.toJson()).toList(),
      'categories': state.categories.map((e) => e.toJson()).toList(),
      'transactions': state.transactions.map((e) => e.toJson()).toList(),
      'budgets': state.budgets.map((e) => e.toJson()).toList(),
      'goals': state.goals.map((e) => e.toJson()).toList(),
      'credits': state.credits.map((e) => e.toJson()).toList(),
      'darkMode': state.darkMode,
      'aiConsent': state.aiConsent,
    }));
  }

  void setDarkMode(bool value) {
    state = state.copyWith(darkMode: value);
    _save();
  }

  void setAiConsent(bool value) {
    state = state.copyWith(aiConsent: value);
    _save();
  }

  void addTransaction(Transaction item) {
    state = FinanceState(
      wallets: state.wallets,
      categories: state.categories,
      transactions: [item, ...state.transactions],
      budgets: state.budgets,
      goals: state.goals,
      credits: state.credits,
      darkMode: state.darkMode,
      aiConsent: state.aiConsent,
    );
    _save();
  }

  void deleteTransaction(String id) {
    state = FinanceState(
      wallets: state.wallets,
      categories: state.categories,
      transactions: state.transactions.where((e) => e.id != id).toList(),
      budgets: state.budgets,
      goals: state.goals,
      credits: state.credits,
      darkMode: state.darkMode,
      aiConsent: state.aiConsent,
    );
    _save();
  }

  void addGoal(SavingGoal goal) {
    state = FinanceState(wallets: state.wallets, categories: state.categories, transactions: state.transactions, budgets: state.budgets, goals: [goal, ...state.goals], credits: state.credits, darkMode: state.darkMode, aiConsent: state.aiConsent);
    _save();
  }

  void addCredit(Credit credit) {
    state = FinanceState(wallets: state.wallets, categories: state.categories, transactions: state.transactions, budgets: state.budgets, goals: state.goals, credits: [credit, ...state.credits], darkMode: state.darkMode, aiConsent: state.aiConsent);
    _save();
  }

  void payCredit(Credit credit) {
    if (credit.paidCount >= credit.tenor) return;
    credit.paidCount++;
    addTransaction(Transaction(id: _uuid.v4(), type: TransactionType.expense, amount: credit.monthlyPayment, categoryId: 'bill', walletId: 'cash', date: DateTime.now(), note: 'Cicilan ${credit.name}', source: 'cicilan'));
    _save();
  }

  String newId() => _uuid.v4();
}

final financeProvider = NotifierProvider<FinanceNotifier, FinanceState>(FinanceNotifier.new);
