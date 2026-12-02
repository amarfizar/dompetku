import 'dart:convert';

enum TransactionType { income, expense }

class Wallet {
  final String id;
  final String name;
  final String type;
  final double balance;

  const Wallet({required this.id, required this.name, required this.type, required this.balance});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'type': type, 'balance': balance};
  factory Wallet.fromJson(Map<String, dynamic> json) =>
      Wallet(id: json['id'], name: json['name'], type: json['type'], balance: (json['balance'] as num).toDouble());
}

class Category {
  static const _brandColors = <String, int>{
    'food': 0xFFFFB81C,
    'transport': 0xFF087F4B,
    'shopping': 0xFF55B96A,
    'bill': 0xFFB78103,
    'salary': 0xFF087F4B,
    'other': 0xFF56926C,
  };

  final String id;
  final String name;
  final TransactionType type;
  final int color;
  final String icon;

  const Category({required this.id, required this.name, required this.type, required this.color, required this.icon});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'type': type.name, 'color': color, 'icon': icon};
  factory Category.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    return Category(
      id: id,
      name: json['name'],
      type: json['type'] == 'income' ? TransactionType.income : TransactionType.expense,
      color: _brandColors[id] ?? (json['color'] as int),
      icon: json['icon'],
    );
  }
}

class Transaction {
  final String id;
  final TransactionType type;
  final double amount;
  final String categoryId;
  final String walletId;
  final DateTime date;
  final String note;
  final String source;

  const Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.walletId,
    required this.date,
    required this.note,
    required this.source,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'categoryId': categoryId,
        'walletId': walletId,
        'date': date.toIso8601String(),
        'note': note,
        'source': source,
      };
  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
        id: json['id'],
        type: json['type'] == 'income' ? TransactionType.income : TransactionType.expense,
        amount: (json['amount'] as num).toDouble(),
        categoryId: json['categoryId'],
        walletId: json['walletId'],
        date: DateTime.parse(json['date']),
        note: json['note'] ?? '',
        source: json['source'] ?? 'manual',
      );
}

class Budget {
  final String id;
  final String categoryId;
  final double limit;
  final int month;
  final int year;

  const Budget({required this.id, required this.categoryId, required this.limit, required this.month, required this.year});

  Map<String, dynamic> toJson() => {'id': id, 'categoryId': categoryId, 'limit': limit, 'month': month, 'year': year};
  factory Budget.fromJson(Map<String, dynamic> json) =>
      Budget(id: json['id'], categoryId: json['categoryId'], limit: (json['limit'] as num).toDouble(), month: json['month'], year: json['year']);
}

class SavingGoal {
  final String id;
  final String name;
  final double target;
  final double saved;
  final DateTime deadline;

  const SavingGoal({required this.id, required this.name, required this.target, required this.saved, required this.deadline});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'target': target, 'saved': saved, 'deadline': deadline.toIso8601String()};
  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'],
        name: json['name'],
        target: (json['target'] as num).toDouble(),
        saved: (json['saved'] as num).toDouble(),
        deadline: DateTime.parse(json['deadline']),
      );
}

class Credit {
  final String id;
  final String name;
  final double price;
  final double downPayment;
  final int tenor;
  final double monthlyPayment;
  final double interest;
  final DateTime startDate;
  final String provider;
  int paidCount;

  Credit({
    required this.id,
    required this.name,
    required this.price,
    required this.downPayment,
    required this.tenor,
    required this.monthlyPayment,
    required this.interest,
    required this.startDate,
    required this.provider,
    this.paidCount = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'downPayment': downPayment,
        'tenor': tenor,
        'monthlyPayment': monthlyPayment,
        'interest': interest,
        'startDate': startDate.toIso8601String(),
        'provider': provider,
        'paidCount': paidCount,
      };
  factory Credit.fromJson(Map<String, dynamic> json) => Credit(
        id: json['id'],
        name: json['name'],
        price: (json['price'] as num).toDouble(),
        downPayment: (json['downPayment'] as num).toDouble(),
        tenor: json['tenor'],
        monthlyPayment: (json['monthlyPayment'] as num).toDouble(),
        interest: (json['interest'] as num).toDouble(),
        startDate: DateTime.parse(json['startDate']),
        provider: json['provider'],
        paidCount: json['paidCount'] ?? 0,
      );
}

String encodeList(List<dynamic> items) => jsonEncode(items.map((item) => item.toJson()).toList());
