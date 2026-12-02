import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:printing/printing.dart';

import 'models.dart';
import 'providers.dart';

class ReportExportService {
  String csvContents(FinanceState state, List<Transaction> transactions) {
    final rows = <List<Object?>>[
      [
        'Tanggal',
        'Jenis',
        'Nominal',
        'Kategori',
        'Dompet',
        'Dompet tujuan',
        'Catatan',
        'Sumber',
      ],
      ...transactions.map((transaction) {
        final category = _categoryName(state, transaction.categoryId);
        final wallet = _walletName(state, transaction.walletId);
        final destinationWallet = transaction.destinationWalletId == null
            ? null
            : _walletName(state, transaction.destinationWalletId!);
        return [
          transaction.date.toIso8601String(),
          transaction.type.name,
          transaction.amount.toStringAsFixed(0),
          category ??
              (transaction.type == TransactionType.transfer ? 'Transfer' : ''),
          wallet ?? '',
          destinationWallet ?? '',
          transaction.note,
          transaction.source,
        ];
      }),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  Future<bool> exportCsv(
    FinanceState state,
    List<Transaction> transactions,
  ) async {
    final bytes = Uint8List.fromList([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode(csvContents(state, transactions)),
    ]);
    final fileName =
        'dompetku-transaksi-${DateTime.now().millisecondsSinceEpoch}.csv';
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Ekspor transaksi CSV',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: const ['csv'],
      bytes: bytes,
    );
    return path != null;
  }

  Future<void> exportPdf(
    FinanceState state,
    List<Transaction> transactions,
  ) async {
    final document = pdf.Document();
    final rows = transactions.map((transaction) {
      final category = _categoryName(state, transaction.categoryId);
      final wallet = _walletName(state, transaction.walletId);
      return [
        '${transaction.date.day}/${transaction.date.month}/${transaction.date.year}',
        transaction.type.name,
        transaction.note,
        category ?? 'Transfer',
        wallet ?? '',
        transaction.amount.toStringAsFixed(0),
      ];
    }).toList();
    document.addPage(
      pdf.MultiPage(
        build: (_) => [
          pdf.Header(level: 0, text: 'Laporan DompetKU'),
          pdf.Paragraph(text: 'Dibuat ${DateTime.now().toIso8601String()}'),
          pdf.TableHelper.fromTextArray(
            headers: const [
              'Tanggal',
              'Jenis',
              'Catatan',
              'Kategori',
              'Dompet',
              'Nominal',
            ],
            data: rows,
          ),
        ],
      ),
    );
    final fileName =
        'dompetku-laporan-${DateTime.now().millisecondsSinceEpoch}.pdf';
    await Printing.sharePdf(bytes: await document.save(), filename: fileName);
  }

  String? _categoryName(FinanceState state, String categoryId) {
    for (final category in state.categories) {
      if (category.id == categoryId) return category.name;
    }
    return null;
  }

  String? _walletName(FinanceState state, String walletId) {
    for (final wallet in state.wallets) {
      if (wallet.id == walletId) return wallet.name;
    }
    return null;
  }
}
