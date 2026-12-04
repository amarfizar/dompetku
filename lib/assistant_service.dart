import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';
import 'providers.dart';

final assistantServiceProvider = Provider((ref) => FirebaseAssistantService());

const assistantQuotaMessage =
    'Kuota obrolan AI sudah tercapai. Batas per menit biasanya pulih sekitar '
    '1 menit. Kuota harian Gemini biasanya direset pukul 00.00 waktu Pasifik '
    '(sekitar 14.00 WIB saat daylight saving atau 15.00 WIB saat waktu '
    'standar, pada tanggal yang sama). Coba lagi setelah reset.';

String assistantErrorMessage(Object error) {
  if (error is FormatException) return error.message.toString();
  if (error is InvalidApiKey) {
    return 'Konfigurasi Firebase aplikasi tidak valid. Hubungi pengelola aplikasi.';
  }
  if (error is UnsupportedUserLocation) {
    return 'Layanan AI belum tersedia di wilayah perangkat ini.';
  }
  if (error is FirebaseAIException) {
    final message = error.message.toLowerCase();
    if (message.contains('quota')) return assistantQuotaMessage;
    if (message.contains('app check') ||
        message.contains('appcheck') ||
        message.contains('permission denied')) {
      return 'Permintaan AI ditolak App Check. Di Firebase Console > App Check '
          '> Apps, pastikan penyedia untuk platform ini sudah aktif: Play '
          'Integrity untuk Android, DeviceCheck untuk iOS, atau reCAPTCHA untuk '
          'Web. Untuk build debug, daftarkan token debug dari platform yang '
          'digunakan.';
    }
    if (message.contains('firebasevertexai.googleapis.com')) {
      return 'Firebase AI Logic belum diaktifkan. Buka Firebase Console > '
          'AI Services > AI Logic, lalu pilih Get started dan Gemini Developer API.';
    }
    return 'Asisten AI sedang mengalami kendala. Periksa koneksi internet '
        'dan coba lagi nanti.';
  }
  if (error is FirebaseException) {
    if (error.code == 'no-app') {
      return 'Firebase belum dikonfigurasi untuk platform ini. Pastikan '
          'aplikasi Web terdaftar di Firebase.';
    }
    return 'Asisten AI tidak dapat terhubung ke Firebase (${error.code}). '
        'Periksa koneksi internet dan App Check.';
  }
  return 'Asisten mengalami kendala jaringan. Periksa koneksi internet lalu coba lagi.';
}

class AssistantResponse {
  final String type;
  final String text;
  final List<Transaction> transactions;
  final List<AssistantTransactionAction> actions;

  const AssistantResponse({
    required this.type,
    required this.text,
    this.transactions = const [],
    this.actions = const [],
  });

  factory AssistantResponse.fromJson(
    Map<String, dynamic> json,
    FinanceState state,
  ) {
    final type = json['type'];
    if (type is! String ||
        !{'answer', 'clarification', 'transactions', 'actions'}.contains(
          type,
        )) {
      throw const FormatException('Respons asisten tidak dikenali.');
    }
    final text = json['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException('Asisten mengirim jawaban kosong.');
    }

    final rawTransactions = json['transactions'];
    final transactions = <Transaction>[];
    if (type == 'transactions') {
      if (rawTransactions is! List ||
          rawTransactions.isEmpty ||
          rawTransactions.length > 10) {
        throw const FormatException(
          'Data transaksi dari asisten tidak lengkap atau terlalu banyak.',
        );
      }

      final categories = {for (final item in state.categories) item.id: item};
      final walletIds = state.wallets.map((item) => item.id).toSet();
      for (final raw in rawTransactions) {
        if (raw is! Map) {
          throw const FormatException('Format transaksi asisten tidak valid.');
        }
        final item = Map<String, dynamic>.from(raw);
        final amount = item['amount'];
        final typeValue = item['type'];
        final categoryId = item['categoryId'];
        final walletId = item['walletId'];
        final note = item['note'];
        final dateValue = item['date'];
        final date = dateValue is String ? DateTime.tryParse(dateValue) : null;

        if (amount is! num ||
            !amount.isFinite ||
            amount <= 0 ||
            amount > 1000000000000 ||
            !{'income', 'expense'}.contains(typeValue) ||
            categoryId is! String ||
            categories[categoryId]?.type.name != typeValue ||
            walletId is! String ||
            !walletIds.contains(walletId) ||
            note is! String ||
            note.length > 250 ||
            date == null ||
            date.toIso8601String().substring(0, 10) != dateValue) {
          throw const FormatException(
            'Nominal, kategori, dompet, atau tanggal transaksi asisten tidak valid.',
          );
        }

        transactions.add(
          Transaction(
            id: const Uuid().v4(),
            type: typeValue == 'income'
                ? TransactionType.income
                : TransactionType.expense,
            amount: amount.toDouble(),
            categoryId: categoryId,
            walletId: walletId,
            date: date,
            note: note,
            source: 'bot',
          ),
        );
      }
    } else if (rawTransactions != null) {
      throw const FormatException(
        'Respons non-transaksi tidak boleh berisi transaksi.',
      );
    }

    final rawActions = json['operations'];
    final actions = <AssistantTransactionAction>[];
    if (type == 'actions') {
      if (rawActions is! List ||
          rawActions.isEmpty ||
          rawActions.length > 10) {
        throw const FormatException(
          'Perubahan transaksi dari asisten tidak lengkap atau terlalu banyak.',
        );
      }
      final existingTransactions = {
        for (final item in state.transactions) item.id: item,
      };
      final categories = {for (final item in state.categories) item.id: item};
      final walletIds = state.wallets.map((item) => item.id).toSet();
      for (final raw in rawActions) {
        if (raw is! Map) {
          throw const FormatException('Format aksi transaksi tidak valid.');
        }
        final item = Map<String, dynamic>.from(raw);
        final actionValue = item['action'];
        if (!{'create', 'update', 'delete'}.contains(actionValue)) {
          throw const FormatException('Jenis aksi transaksi tidak dikenali.');
        }
        final transactionId = item['transactionId'];
        if (actionValue == 'delete') {
          if (transactionId is! String ||
              !existingTransactions.containsKey(transactionId)) {
            throw const FormatException(
              'Transaksi yang akan dihapus tidak ditemukan.',
            );
          }
          final original = existingTransactions[transactionId]!;
          if (original.type == TransactionType.transfer) {
            throw const FormatException(
              'Asisten hanya dapat mengubah pemasukan dan pengeluaran.',
            );
          }
          actions.add(
            AssistantTransactionAction.delete(
              transactionId: transactionId,
              original: original,
            ),
          );
          continue;
        }

        final original = actionValue == 'update' &&
                transactionId is String
            ? existingTransactions[transactionId]
            : null;
        if (actionValue == 'update' &&
            (original == null ||
                original.type == TransactionType.transfer)) {
          throw const FormatException(
            'Transaksi yang akan diubah tidak ditemukan atau bukan pemasukan/pengeluaran.',
          );
        }
        final amount = item['amount'] ?? original?.amount;
        final typeValue = item['type'] ?? original?.type.name;
        final categoryId = item['categoryId'] ?? original?.categoryId;
        final walletId = item['walletId'] ?? original?.walletId;
        final note = item['note'] ?? original?.note;
        final dateValue =
            item['date'] ?? original?.date.toIso8601String().substring(0, 10);
        final date = dateValue is String ? DateTime.tryParse(dateValue) : null;
        if (amount is! num ||
            !amount.isFinite ||
            amount <= 0 ||
            amount > 1000000000000 ||
            !{'income', 'expense'}.contains(typeValue) ||
            categoryId is! String ||
            categories[categoryId]?.type.name != typeValue ||
            walletId is! String ||
            !walletIds.contains(walletId) ||
            note is! String ||
            note.length > 250 ||
            date == null ||
            date.toIso8601String().substring(0, 10) != dateValue) {
          throw const FormatException(
            'Nominal, kategori, dompet, atau tanggal perubahan transaksi tidak valid.',
          );
        }

        final transaction = Transaction(
          id: original?.id ?? const Uuid().v4(),
          type: typeValue == 'income'
              ? TransactionType.income
              : TransactionType.expense,
          amount: amount.toDouble(),
          categoryId: categoryId,
          walletId: walletId,
          date: date,
          note: note,
          source: original?.source ?? 'bot',
        );
        actions.add(
          actionValue == 'create'
              ? AssistantTransactionAction.create(transaction: transaction)
              : AssistantTransactionAction.update(
                  transactionId: transactionId as String,
                  transaction: transaction,
                  original: original!,
                ),
        );
      }
    } else if (rawActions != null) {
      throw const FormatException(
        'Respons tanpa aksi tidak boleh berisi perubahan transaksi.',
      );
    }

    return AssistantResponse(
      type: type,
      text: text,
      transactions: transactions,
      actions: actions,
    );
  }
}

enum AssistantTransactionActionType { create, update, delete }

class AssistantTransactionAction {
  final AssistantTransactionActionType type;
  final String? transactionId;
  final Transaction? transaction;
  final Transaction? original;

  const AssistantTransactionAction._({
    required this.type,
    this.transactionId,
    this.transaction,
    this.original,
  });

  const AssistantTransactionAction.create({required Transaction transaction})
    : this._(
        type: AssistantTransactionActionType.create,
        transaction: transaction,
      );

  const AssistantTransactionAction.update({
    required String transactionId,
    required Transaction transaction,
    required Transaction original,
  }) : this._(
         type: AssistantTransactionActionType.update,
         transactionId: transactionId,
         transaction: transaction,
         original: original,
       );

  const AssistantTransactionAction.delete({
    required String transactionId,
    required Transaction original,
  }) : this._(
         type: AssistantTransactionActionType.delete,
         transactionId: transactionId,
         original: original,
       );

  AssistantTransactionAction withTransaction(Transaction updated) {
    if (type == AssistantTransactionActionType.create) {
      return AssistantTransactionAction.create(transaction: updated);
    }
    if (type == AssistantTransactionActionType.update) {
      return AssistantTransactionAction.update(
        transactionId: transactionId!,
        transaction: updated,
        original: original!,
      );
    }
    throw StateError('A delete action cannot be edited.');
  }
}

class FirebaseAssistantService {
  static const _modelName = 'gemini-3.5-flash-lite';
  final FirebaseAI _ai = FirebaseAI.googleAI(
    appCheck: FirebaseAppCheck.instance,
  );

  Future<AssistantResponse> sendMessage(
    String message,
    FinanceState state, {
    List<Map<String, String>> conversationHistory = const [],
  }) async {
    final trimmedMessage = message.trim();
    if (trimmedMessage.isEmpty || trimmedMessage.length > 1000) {
      throw const FormatException(
        'Pesan harus diisi dan maksimal 1.000 karakter.',
      );
    }
    if (state.categories.isEmpty || state.wallets.isEmpty) {
      throw const FormatException(
        'Tambahkan minimal satu kategori dan dompet sebelum memakai asisten.',
      );
    }

    final now = DateTime.now();
    final monthlyTransactions =
        state.transactions
            .where(
              (item) =>
                  item.date.year == now.year && item.date.month == now.month,
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final walletBalances = {
      for (final wallet in state.wallets)
        wallet.id: state.transactions.fold<double>(
          wallet.balance,
          (balance, transaction) {
            if (transaction.type == TransactionType.transfer) {
              if (transaction.walletId == wallet.id) {
                return balance - transaction.amount;
              }
              if (transaction.destinationWalletId == wallet.id) {
                return balance + transaction.amount;
              }
              return balance;
            }
            if (transaction.walletId != wallet.id) return balance;
            return transaction.type == TransactionType.income
                ? balance + transaction.amount
                : balance - transaction.amount;
          },
        ),
    };
    final context = {
      'today': now.toIso8601String().substring(0, 10),
      'month': '${now.year}-${now.month.toString().padLeft(2, '0')}',
      'totalBalance': walletBalances.values.fold<double>(
        0,
        (total, balance) => total + balance,
      ),
      'categories': state.categories
          .map(
            (item) => {
              'id': item.id,
              'name': item.name,
              'type': item.type.name,
            },
          )
          .toList(),
      'wallets': state.wallets
          .map((item) => {
            'id': item.id,
            'name': item.name,
            'balance': walletBalances[item.id],
          })
          .toList(),
      'monthlyTotals': {
        'income': monthlyTransactions
            .where((item) => item.type == TransactionType.income)
            .fold<double>(0, (total, item) => total + item.amount),
        'expense': monthlyTransactions
            .where((item) => item.type == TransactionType.expense)
            .fold<double>(0, (total, item) => total + item.amount),
      },
      'budgets': state.budgets
          .where(
            (budget) => budget.month == now.month && budget.year == now.year,
          )
          .map(
            (budget) => {
              'categoryId': budget.categoryId,
              'limit': budget.limit,
              'spent': monthlyTransactions
                  .where(
                    (item) =>
                        item.type == TransactionType.expense &&
                        item.categoryId == budget.categoryId,
                  )
                  .fold<double>(0, (total, item) => total + item.amount),
            },
          )
          .toList(),
      'transactions': (state.transactions
            .where((item) => item.type != TransactionType.transfer)
            .toList()
            ..sort((first, second) => second.date.compareTo(first.date)))
          .take(50)
          .map(
            (item) => {
              'id': item.id,
              'type': item.type.name,
              'amount': item.amount,
              'categoryId': item.categoryId,
              'walletId': item.walletId,
              'date': item.date.toIso8601String().substring(0, 10),
              'note': item.note,
            },
          )
          .toList(),
      'goals': state.goals
          .take(5)
          .map(
            (goal) => {
              'name': goal.name,
              'target': goal.target,
              'saved': goal.saved,
              'deadline': goal.deadline.toIso8601String().substring(0, 10),
            },
          )
          .toList(),
      'credits': state.credits
          .take(5)
          .map(
            (credit) => {
              'name': credit.name,
              'monthlyPayment': credit.monthlyPayment,
              'remainingPayments': credit.tenor - credit.paidCount,
            },
          )
          .toList(),
    };
    final categoryTypes = {
      for (final item in state.categories) item.id: item.type.name,
    };
    final transactionSchema = Schema.object(
      properties: {
        'amount': Schema.number(minimum: 1.0, maximum: 1000000000000.0),
        'type': Schema.enumString(enumValues: ['income', 'expense']),
        'categoryId': Schema.enumString(
          enumValues: categoryTypes.keys.toList(),
        ),
        'walletId': Schema.enumString(
          enumValues: state.wallets.map((item) => item.id).toList(),
        ),
        'note': Schema.string(),
        'date': Schema.string(description: 'Tanggal format YYYY-MM-DD.'),
      },
      propertyOrdering: [
        'amount',
        'type',
        'categoryId',
        'walletId',
        'note',
        'date',
      ],
    );
    final operationSchema = Schema.object(
      properties: {
        'action': Schema.enumString(
          enumValues: ['create', 'update', 'delete'],
        ),
        'transactionId': Schema.string(),
        'amount': Schema.number(minimum: 1.0, maximum: 1000000000000.0),
        'type': Schema.enumString(enumValues: ['income', 'expense']),
        'categoryId': Schema.string(),
        'walletId': Schema.string(),
        'note': Schema.string(),
        'date': Schema.string(description: 'Tanggal format YYYY-MM-DD.'),
      },
      optionalProperties: [
        'transactionId',
        'amount',
        'type',
        'categoryId',
        'walletId',
        'note',
        'date',
      ],
      propertyOrdering: [
        'action',
        'transactionId',
        'amount',
        'type',
        'categoryId',
        'walletId',
        'note',
        'date',
      ],
    );
    final responseSchema = Schema.object(
      properties: {
        'type': Schema.enumString(
          enumValues: [
            'answer',
            'clarification',
            'transactions',
            'actions',
          ],
        ),
        'text': Schema.string(),
        'transactions': Schema.array(
          items: transactionSchema,
          minItems: 1,
          maxItems: 10,
        ),
        'operations': Schema.array(
          items: operationSchema,
          minItems: 1,
          maxItems: 10,
        ),
      },
      optionalProperties: ['transactions', 'operations'],
      propertyOrdering: ['type', 'text', 'transactions', 'operations'],
    );
    final model = _ai.generativeModel(
      model: _modelName,
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 1024,
        responseMimeType: 'application/json',
        responseSchema: responseSchema,
      ),
    );
    final normalizedHistory = conversationHistory
        .where(
          (item) =>
              {'user', 'assistant'}.contains(item['role']) &&
              (item['text']?.trim().isNotEmpty ?? false),
        )
        .toList();
    final boundedHistory = normalizedHistory.length > 12
        ? normalizedHistory.sublist(normalizedHistory.length - 12)
        : normalizedHistory;
    final prompt = [
      'Kamu adalah asisten keuangan DompetKU. Jawab ringkas dalam Bahasa Indonesia.',
      'Jawab pertanyaan data pribadi hanya dari konteks dan jangan mengarang.',
      'Saran harus netral, informatif, dan bukan nasihat keuangan profesional.',
      'Pahami seluruh riwayat percakapan. Jawaban singkat seperti "belanja, tunai" atau "3.599.000" melengkapi permintaan transaksi terakhir yang masih dibahas. Jangan menanyakan ulang informasi yang sudah disebutkan. Gabungkan informasi dari pesan-pesan sebelumnya; jika semua field sudah diketahui, langsung berikan preview transaksi.',
      'Untuk pemasukan/pengeluaran baru, kembalikan type actions dan operations dengan action create. Jangan pernah mengklaim data tersimpan sebelum pengguna menekan konfirmasi.',
      'Untuk mengubah transaksi yang sudah ada, hanya usulkan action update jika satu transaksi dapat diidentifikasi dengan jelas dari daftar transaksi dan riwayat. Pakai transactionId yang persis ada di konteks dan kirim semua nilai akhir transaksi. Jika target ambigu atau tidak ada dalam daftar, tanyakan detail dan jangan memilih sendiri.',
      'Untuk menghapus transaksi yang sudah ada, hanya usulkan action delete jika satu transaksi dapat diidentifikasi dengan jelas. Pakai transactionId yang persis ada di konteks.',
      'Kewenangan mutasi hanya create/update/delete pemasukan dan pengeluaran. Jangan mengubah dompet, kategori, saldo awal, transfer, anggaran, tabungan, cicilan, pengaturan, atau data lain. Saldo berubah otomatis hanya sebagai hasil transaksi yang pengguna konfirmasi.',
      'Jika nominal atau informasi wajib transaksi tidak jelas, pilih type clarification, jelaskan bagian yang masih diperlukan, dan pertahankan informasi yang sudah diketahui untuk balasan berikutnya.',
      'Gunakan hanya ID kategori dan dompet yang tersedia pada konteks; kategori harus cocok dengan jenis transaksi. Semua nominal adalah Rupiah.',
      'Tanggal relatif dihitung dari today. Semua nominal adalah Rupiah.',
      'Jika menjawab atau bertanya, isi type dengan answer atau clarification dan jangan sertakan transactions atau operations.',
      'Untuk create/update/delete, isi type actions dan operations dengan 1 sampai 10 aksi. Untuk create dan update isi semua field transaksi akhir. Untuk update/delete sertakan transactionId yang valid. Preview akan ditampilkan kepada pengguna sebelum konfirmasi.',
      'Riwayat percakapan terbaru: ${jsonEncode(boundedHistory)}',
      'Konteks keuangan terbatas: ${jsonEncode(context)}',
      'Pesan pengguna: $trimmedMessage',
    ].join('\n\n');

    final response = await model.generateContent([Content.text(prompt)]);
    final responseText = response.text;
    if (responseText == null || responseText.trim().isEmpty) {
      throw const FormatException('Asisten mengirim jawaban kosong.');
    }
    final decoded = jsonDecode(responseText);
    if (decoded is! Map) {
      throw const FormatException('Respons asisten tidak valid.');
    }
    return AssistantResponse.fromJson(
      Map<String, dynamic>.from(decoded),
      state,
    );
  }
}
