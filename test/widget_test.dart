import 'package:dompetku/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Aplikasi menampilkan dashboard', (tester) async {
    await initializeDateFormatting('id_ID', null);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: DompetKuApp()));
    await tester.pumpAndSettle();

    expect(find.text('DompetKu'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
  });
}
