import 'package:dompetku/app.dart';
import 'package:dompetku/app_security_service.dart';
import 'package:dompetku/finance_storage.dart';
import 'package:dompetku/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _MemoryFinanceStorage implements FinanceStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}

class _TestAppSecurityService extends AppSecurityService {
  @override
  Future<String?> readPin() async => null;

  @override
  Future<bool> readBiometricEnabled() async => false;

  @override
  Future<bool> canAuthenticateBiometrically() async => false;
}

Widget _testApp() => ProviderScope(
  overrides: [
    financeStorageProvider.overrideWithValue(_MemoryFinanceStorage()),
    appSecurityServiceProvider.overrideWithValue(_TestAppSecurityService()),
  ],
  child: const DompetKuApp(),
);

void main() {
  testWidgets('Aplikasi menampilkan dashboard', (tester) async {
    await initializeDateFormatting('id_ID', null);
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('DompetKU'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
  });

  testWidgets('Filter transaksi membuka pilihan yang berfungsi', (
    tester,
  ) async {
    await initializeDateFormatting('id_ID', null);
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Transaksi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    expect(find.text('Filter transaksi'), findsOneWidget);
    expect(find.text('Semua kategori'), findsOneWidget);
    expect(find.text('Terapkan'), findsOneWidget);
  });

  testWidgets('Chat assistant text stays readable when theme changes', (
    tester,
  ) async {
    await initializeDateFormatting('id_ID', null);
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asisten AI').last);
    await tester.pumpAndSettle();

    for (final darkMode in [true, false]) {
      await tester.tap(find.text('Pengaturan').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mode gelap'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asisten AI').last);
      await tester.pumpAndSettle();

      final messageFinder = find.text(
        'Halo! Saya bisa membantu mencatat transaksi atau menjawab pertanyaan keuanganmu.',
      );
      final theme = Theme.of(tester.element(messageFinder));
      final bubbleFinder = find
          .ancestor(of: messageFinder, matching: find.byType(Container))
          .first;
      final bubble = tester.widget<Container>(bubbleFinder);
      final decoration = bubble.decoration! as BoxDecoration;
      final text = tester.widget<Text>(messageFinder);

      expect(theme.brightness == Brightness.dark, darkMode);
      expect(decoration.color, theme.colorScheme.surfaceContainerHighest);
      expect(text.style?.color, theme.colorScheme.onSurface);
    }
  });
}
