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

  const AssistantResponse({
    required this.type,
    required this.text,
    this.transactions = const [],
  });

  factory AssistantResponse.fromJson(
    Map<String, dynamic> json,
    FinanceState state,
  ) {
    final type = json['type'];
    if (type is! String ||
        !{'answer', 'clarification', 'transactions'}.contains(type)) {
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

    return AssistantResponse(
      type: type,
      text: text,
      transactions: transactions,
    );
  }
}

class FirebaseAssistantService {
  static const _modelName = 'gemini-3.5-flash-lite';
  final FirebaseAI _ai = FirebaseAI.googleAI(
    appCheck: FirebaseAppCheck.instance,
  );

  Future<AssistantResponse> sendMessage(
    String message,
    FinanceState state,
  ) async {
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
    final context = {
      'today': now.toIso8601String().substring(0, 10),
      'month': '${now.year}-${now.month.toString().padLeft(2, '0')}',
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
          .map((item) => {'id': item.id, 'name': item.name})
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
      'transactions': monthlyTransactions
          .take(10)
          .map(
            (item) => {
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
    final responseSchema = Schema.object(
      properties: {
        'type': Schema.enumString(
          enumValues: ['answer', 'clarification', 'transactions'],
        ),
        'text': Schema.string(),
        'transactions': Schema.array(
          items: transactionSchema,
          minItems: 1,
          maxItems: 10,
        ),
      },
      optionalProperties: ['transactions'],
      propertyOrdering: ['type', 'text', 'transactions'],
    );
    final model = _ai.generativeModel(
      model: _modelName,
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 512,
        responseMimeType: 'application/json',
        responseSchema: responseSchema,
      ),
    );
    final prompt = [
      'Kamu adalah asisten keuangan DompetKU. Jawab ringkas dalam Bahasa Indonesia.',
      'Jawab pertanyaan data pribadi hanya dari konteks dan jangan mengarang.',
      'Saran harus netral, informatif, dan bukan nasihat keuangan profesional.',
      'Untuk permintaan pencatatan, usulkan transaksi dan jangan menyatakan transaksi telah disimpan.',
      'Jika nominal atau informasi wajib tidak jelas, pilih type clarification dan tanyakan.',
      'Gunakan hanya ID kategori dan dompet yang tersedia pada konteks; kategori harus cocok dengan jenis transaksi.',
      'Tanggal relatif dihitung dari today. Semua nominal adalah Rupiah.',
      'Jika menjawab atau bertanya, isi type dengan answer atau clarification dan jangan sertakan transactions.',
      'Jika mengusulkan transaksi, isi type transactions dan sertakan 1 sampai 10 transaksi lengkap.',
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
