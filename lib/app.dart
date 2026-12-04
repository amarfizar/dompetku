import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'assistant_service.dart';
import 'app_lock.dart';
import 'app_security_service.dart';
import 'backup_service.dart';
import 'models.dart';
import 'notification_service.dart';
import 'providers.dart';
import 'report_export_service.dart';
import 'update_service.dart';

class DompetKuApp extends ConsumerWidget {
  const DompetKuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    const seed = Color(0xFF087F4B);
    const gold = Color(0xFFFFB81C);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DompetKU',
      themeMode: state.darkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ).copyWith(secondary: gold),
        scaffoldBackgroundColor: const Color(0xFFF5FAF6),
        fontFamily: 'Roboto',
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ).copyWith(secondary: gold),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      home: const AppLockGate(child: MainShell()),
    );
  }
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkForUpdates());
      unawaited(_initializeNotifications());
    });
  }

  Future<void> _initializeNotifications() async {
    try {
      await NotificationService.instance.initialize();
      await NotificationService.instance.syncAll(ref.read(financeProvider));
    } on Exception catch (error) {
      debugPrint('DompetKU notifications failed to initialize: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengingat tidak dapat diaktifkan di perangkat ini.'),
          ),
        );
      }
    }
  }

  Future<void> _checkForUpdates() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final update = await GitHubUpdateService().checkForUpdate(
        packageInfo.version,
      );
      if (!mounted || update == null) return;

      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (preferences.getString('dismissed_update_version') == update.version) {
        return;
      }

      final shouldDownload = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pembaruan DompetKU tersedia'),
          content: Text(
            'Versi ${update.version} sudah tersedia. Unduh APK untuk memasang '
            'pembaruan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Nanti'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Unduh APK'),
            ),
          ],
        ),
      );
      if (shouldDownload != true) {
        await preferences.setString('dismissed_update_version', update.version);
        return;
      }
      if (!mounted) return;
      final opened = await launchUrl(
        update.apkUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Tautan unduhan gagal dibuka.'),
            action: SnackBarAction(
              label: 'Buka rilis',
              onPressed: () => launchUrl(
                update.releaseUrl,
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
        );
      }
    } on Exception catch (error) {
      debugPrint('DompetKU update check failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(financeProvider, (previous, next) {
      unawaited(NotificationService.instance.syncAll(next));
    });
    final pages = const [
      DashboardPage(),
      TransactionsPage(),
      AssistantPage(),
      PlanningPage(),
      SettingsPage(),
    ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: pages),
      ),
      floatingActionButton: _index == 0
          ? FloatingActionButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => const TransactionSheet(),
              ),
              shape: const CircleBorder(),
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_outlined),
            selectedIcon: Icon(Icons.swap_horiz),
            label: 'Transaksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Asisten AI',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Rencana',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}

String rupiah(double value) => NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
).format(value);

String monthName(DateTime date) =>
    DateFormat('MMMM yyyy', 'id_ID').format(date);

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final now = DateTime.now();
    final monthTransactions = state.transactions.where(
      (e) => e.date.year == now.year && e.date.month == now.month,
    );
    final income = monthTransactions
        .where((e) => e.type == TransactionType.income)
        .fold<double>(0, (sum, e) => sum + e.amount);
    final expense = monthTransactions
        .where((e) => e.type == TransactionType.expense)
        .fold<double>(0, (sum, e) => sum + e.amount);
    final savings = state.goals.fold<double>(0, (sum, e) => sum + e.saved);
    final notifier = ref.read(financeProvider.notifier);
    final totalBalance = state.wallets.fold<double>(
      0,
      (total, wallet) => total + notifier.walletBalance(wallet.id),
    );
    final monthBudgets = state.budgets
        .where((budget) => budget.month == now.month && budget.year == now.year)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selamat datang',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    'DompetKU',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/dompetku_logo.png',
                width: 48,
                height: 48,
                fit: BoxFit.cover,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ReportsPage())),
          icon: const Icon(Icons.bar_chart),
          label: const Text('Lihat laporan dan ekspor'),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF05633D), Color(0xFF00A86B)],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Saldo Total',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 6),
              Text(
                rupiah(totalBalance),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _balanceChip(
                      Icons.arrow_downward,
                      'Pemasukan',
                      income,
                      Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _balanceChip(
                      Icons.arrow_upward,
                      'Pengeluaran',
                      expense,
                      Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          monthName(now),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 190,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: SizedBox(
                        width: 110,
                        height: 110,
                        child: Stack(
                          alignment: Alignment.center,
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: expense == 0 ? 0 : 1,
                              strokeWidth: 14,
                              backgroundColor: const Color(0xFFE4EEE7),
                              valueColor: const AlwaysStoppedAnimation(
                                Color(0xFFFFB81C),
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Pengeluaran',
                                  style: TextStyle(fontSize: 10),
                                ),
                                Text(
                                  rupiah(expense),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _legend(const Color(0xFFFFB81C), 'Makan'),
                        _legend(const Color(0xFF087F4B), 'Transport'),
                        _legend(const Color(0xFF55B96A), 'Belanja'),
                        _legend(const Color(0xFFB78103), 'Tagihan'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _miniCard(
                context,
                Icons.savings,
                'Tabungan',
                rupiah(savings),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _miniCard(
                context,
                Icons.credit_card,
                'Cicilan',
                state.credits.isEmpty
                    ? 'Rp 0'
                    : rupiah(
                        state.credits.fold(0, (s, e) => s + e.monthlyPayment),
                      ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Anggaran bulan ini',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            TextButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => const BudgetManagerSheet(),
              ),
              icon: const Icon(Icons.tune),
              label: const Text('Kelola'),
            ),
          ],
        ),
        if (monthBudgets.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada anggaran untuk bulan ini.'),
            ),
          )
        else
          ...monthBudgets.map((budget) {
            final spent = notifier.budgetSpent(budget);
            final category = state.categories.firstWhere(
              (item) => item.id == budget.categoryId,
              orElse: () => state.categories.last,
            );
            final progress = budget.limit <= 0
                ? 0.0
                : (spent / budget.limit).clamp(0.0, 1.0);
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(category.name)),
                        Text(
                          budget.limit <= 0
                              ? '0%'
                              : '${(spent / budget.limit * 100).round()}%',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      color: spent >= budget.limit
                          ? Colors.red
                          : spent >= budget.limit * 0.8
                          ? Colors.orange
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Text('${rupiah(spent)} dari ${rupiah(budget.limit)}'),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _balanceChip(IconData icon, String label, double value, Color color) =>
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  Text(
                    rupiah(value),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _legend(Color color, String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    ),
  );

  Widget _miniCard(
    BuildContext context,
    IconData icon,
    String title,
    String value,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ),
  );
}

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  Future<void> _export(
    BuildContext context,
    WidgetRef ref, {
    required bool asPdf,
  }) async {
    final state = ref.read(financeProvider);
    final service = ReportExportService();
    try {
      if (asPdf) {
        await service.exportPdf(state, state.transactions);
      } else {
        final saved = await service.exportCsv(state, state.transactions);
        if (!saved) return;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(asPdf ? 'Laporan PDF dibuat.' : 'File CSV disimpan.'),
          ),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ekspor laporan gagal: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final now = DateTime.now();
    final months = List.generate(
      6,
      (index) => DateTime(now.year, now.month - 5 + index, 1),
    );
    final monthlyData = months.map((month) {
      final items = state.transactions.where(
        (transaction) =>
            transaction.date.year == month.year &&
            transaction.date.month == month.month,
      );
      return (
        income: items
            .where((item) => item.type == TransactionType.income)
            .fold<double>(0, (total, item) => total + item.amount),
        expense: items
            .where((item) => item.type == TransactionType.expense)
            .fold<double>(0, (total, item) => total + item.amount),
      );
    }).toList();
    final currentMonthTransactions = state.transactions.where(
      (transaction) =>
          transaction.date.year == now.year &&
          transaction.date.month == now.month &&
          transaction.type == TransactionType.expense,
    );
    final categorySpending = <String, double>{};
    for (final transaction in currentMonthTransactions) {
      categorySpending.update(
        transaction.categoryId,
        (amount) => amount + transaction.amount,
        ifAbsent: () => transaction.amount,
      );
    }
    final totalExpense = categorySpending.values.fold<double>(
      0,
      (total, amount) => total + amount,
    );
    final pieSections = categorySpending.entries.map((entry) {
      final category = state.categories.firstWhere(
        (item) => item.id == entry.key,
        orElse: () => state.categories.last,
      );
      final percentage = totalExpense == 0
          ? 0
          : (entry.value / totalExpense * 100).round();
      return PieChartSectionData(
        color: Color(category.color),
        value: entry.value,
        title: '$percentage%',
        radius: 70,
        titleStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      );
    }).toList();
    final maximumValue = monthlyData.fold<double>(
      0,
      (maximum, month) => [
        maximum,
        month.income,
        month.expense,
      ].reduce((first, second) => first > second ? first : second),
    );
    final topTransactions =
        state.transactions
            .where((transaction) => transaction.type == TransactionType.expense)
            .toList()
          ..sort((first, second) => second.amount.compareTo(first.amount));

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan keuangan')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            'Pengeluaran ${monthName(now)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (pieSections.isEmpty)
            const Card(
              child: SizedBox(
                height: 190,
                child: Center(child: Text('Belum ada pengeluaran bulan ini.')),
              ),
            )
          else
            SizedBox(
              height: 230,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: PieChart(
                          PieChartData(
                            sections: pieSections,
                            centerSpaceRadius: 28,
                            sectionsSpace: 2,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: categorySpending.entries.map((entry) {
                            final category = state.categories.firstWhere(
                              (item) => item.id == entry.key,
                              orElse: () => state.categories.last,
                            );
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 5,
                                    backgroundColor: Color(category.color),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      category.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Pemasukan vs pengeluaran (6 bulan)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 250,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 12),
                child: BarChart(
                  BarChartData(
                    maxY: maximumValue == 0 ? 1 : maximumValue * 1.2,
                    barGroups: List.generate(months.length, (index) {
                      final data = monthlyData[index];
                      return BarChartGroupData(
                        x: index,
                        barsSpace: 4,
                        barRods: [
                          BarChartRodData(
                            toY: data.income,
                            color: const Color(0xFF087F4B),
                            width: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          BarChartRodData(
                            toY: data.expense,
                            color: const Color(0xFFFFB81C),
                            width: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      );
                    }),
                    titlesData: FlTitlesData(
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= months.length) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              child: Text(
                                DateFormat(
                                  'MMM',
                                  'id_ID',
                                ).format(months[index]),
                                style: const TextStyle(fontSize: 10),
                              ),
                            );
                          },
                        ),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 42,
                        ),
                      ),
                    ),
                    gridData: const FlGridData(show: true),
                    borderData: FlBorderData(show: false),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ChartLegend(color: Color(0xFF087F4B), label: 'Pemasukan'),
              SizedBox(width: 20),
              _ChartLegend(color: Color(0xFFFFB81C), label: 'Pengeluaran'),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '5 pengeluaran terbesar',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ...topTransactions.take(5).map((transaction) {
            final category = state.categories.firstWhere(
              (item) => item.id == transaction.categoryId,
              orElse: () => state.categories.last,
            );
            return ListTile(
              leading: Icon(
                _categoryIcon(category.icon),
                color: Color(category.color),
              ),
              title: Text(category.name),
              subtitle: Text(
                DateFormat('d MMM yyyy', 'id_ID').format(transaction.date),
              ),
              trailing: Text(rupiah(transaction.amount)),
            );
          }),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _export(context, ref, asPdf: false),
                  icon: const Icon(Icons.table_view),
                  label: const Text('Ekspor CSV'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _export(context, ref, asPdf: true),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Ekspor PDF'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(radius: 5, backgroundColor: color),
      const SizedBox(width: 6),
      Text(label),
    ],
  );
}

class BudgetManagerSheet extends ConsumerWidget {
  const BudgetManagerSheet({super.key});

  Future<void> _editBudget(
    BuildContext context,
    WidgetRef ref, [
    Budget? budget,
  ]) async {
    final result = await showDialog<Budget>(
      context: context,
      builder: (_) => _BudgetEditorDialog(budget: budget),
    );
    if (result != null) {
      ref.read(financeProvider.notifier).saveBudget(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final notifier = ref.read(financeProvider.notifier);
    final budgets = [...state.budgets]
      ..sort((first, second) {
        final firstDate = DateTime(first.year, first.month);
        final secondDate = DateTime(second.year, second.month);
        return secondDate.compareTo(firstDate);
      });
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          children: [
            ListTile(
              title: const Text(
                'Anggaran',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                tooltip: 'Tambah anggaran',
                onPressed: () => _editBudget(context, ref),
                icon: const Icon(Icons.add),
              ),
            ),
            Expanded(
              child: budgets.isEmpty
                  ? const Center(child: Text('Belum ada anggaran.'))
                  : ListView(
                      children: budgets.map((budget) {
                        final category = state.categories.firstWhere(
                          (item) => item.id == budget.categoryId,
                          orElse: () => state.categories.last,
                        );
                        final spent = notifier.budgetSpent(budget);
                        final progress = budget.limit <= 0
                            ? 0.0
                            : (spent / budget.limit).clamp(0.0, 1.0);
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: ListTile(
                            title: Text(category.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${monthName(DateTime(budget.year, budget.month))} • ${rupiah(spent)} / ${rupiah(budget.limit)}',
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: progress,
                                  color: spent >= budget.limit
                                      ? Colors.red
                                      : spent >= budget.limit * 0.8
                                      ? Colors.orange
                                      : null,
                                ),
                              ],
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _editBudget(context, ref, budget);
                                } else {
                                  notifier.deleteBudget(budget.id);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Ubah'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Hapus'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetEditorDialog extends ConsumerStatefulWidget {
  final Budget? budget;

  const _BudgetEditorDialog({this.budget});

  @override
  ConsumerState<_BudgetEditorDialog> createState() =>
      _BudgetEditorDialogState();
}

class _BudgetEditorDialogState extends ConsumerState<_BudgetEditorDialog> {
  late final TextEditingController _limitController;
  String? _categoryId;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _limitController = TextEditingController(
      text: widget.budget?.limit.toStringAsFixed(0) ?? '',
    );
    _categoryId = widget.budget?.categoryId;
    final now = DateTime.now();
    _month = widget.budget == null
        ? DateTime(now.year, now.month, 1)
        : DateTime(widget.budget!.year, widget.budget!.month, 1);
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref
        .watch(financeProvider)
        .categories
        .where((item) => item.type == TransactionType.expense)
        .toList();
    _categoryId ??= categories.isEmpty ? null : categories.first.id;
    return AlertDialog(
      title: Text(widget.budget == null ? 'Tambah anggaran' : 'Ubah anggaran'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (categories.isNotEmpty)
            DropdownButtonFormField<String>(
              value: _categoryId,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: categories
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _categoryId = value),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _limitController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Batas anggaran',
              prefixText: 'Rp ',
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bulan anggaran'),
            subtitle: Text(monthName(_month)),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final selected = await showDatePicker(
                context: context,
                initialDate: _month,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (selected != null) {
                setState(
                  () => _month = DateTime(selected.year, selected.month),
                );
              }
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () async {
            final limit = double.tryParse(
              _limitController.text.replaceAll(RegExp(r'[^0-9]'), ''),
            );
            if (limit == null || limit <= 0 || _categoryId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Pilih kategori dan batas lebih dari nol.'),
                ),
              );
              return;
            }
            Navigator.pop(
              context,
              Budget(
                id: widget.budget?.id ?? const Uuid().v4(),
                categoryId: _categoryId!,
                limit: limit,
                month: _month.month,
                year: _month.year,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  final _searchController = TextEditingController();
  TransactionType? _typeFilter;
  String? _categoryFilter;
  String? _walletFilter;
  DateTimeRange? _dateFilter;
  double? _minAmountFilter;
  double? _maxAmountFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showFilters(FinanceState state) async {
    var typeValue = _typeFilter?.name ?? 'all';
    var categoryValue = _categoryFilter ?? 'all';
    var walletValue = _walletFilter ?? 'all';
    var dateValue = _dateFilter;
    var minAmountValue = _minAmountFilter?.toString() ?? '';
    var maxAmountValue = _maxAmountFilter?.toString() ?? '';
    final filters = await showModalBottomSheet<_TransactionFilters>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Filter transaksi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: typeValue,
                  decoration: const InputDecoration(
                    labelText: 'Jenis',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Semua jenis')),
                    DropdownMenuItem(value: 'income', child: Text('Pemasukan')),
                    DropdownMenuItem(
                      value: 'expense',
                      child: Text('Pengeluaran'),
                    ),
                    DropdownMenuItem(
                      value: 'transfer',
                      child: Text('Transfer'),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => typeValue = value ?? 'all'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: categoryValue,
                  decoration: const InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Semua kategori'),
                    ),
                    ...state.categories.map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => categoryValue = value ?? 'all'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: walletValue,
                  decoration: const InputDecoration(
                    labelText: 'Dompet',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Semua dompet'),
                    ),
                    ...state.wallets.map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => walletValue = value ?? 'all'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: minAmountValue,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal minimum',
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => minAmountValue = value,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: maxAmountValue,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal maksimum',
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) => maxAmountValue = value,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () async {
                          final selected = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                            initialDateRange: dateValue,
                          );
                          if (selected != null) {
                            setSheetState(() => dateValue = selected);
                          }
                        },
                        icon: const Icon(Icons.date_range),
                        label: Text(
                          dateValue == null
                              ? 'Pilih rentang tanggal'
                              : '${DateFormat('d/M/yy').format(dateValue!.start)} – ${DateFormat('d/M/yy').format(dateValue!.end)}',
                        ),
                      ),
                    ),
                    if (dateValue != null)
                      IconButton(
                        tooltip: 'Hapus tanggal',
                        onPressed: () => setSheetState(() => dateValue = null),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            Navigator.pop(context, const _TransactionFilters()),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(
                          context,
                          _TransactionFilters(
                            type: typeValue == 'all'
                                ? null
                                : TransactionType.values.byName(typeValue),
                            categoryId: categoryValue == 'all'
                                ? null
                                : categoryValue,
                            walletId: walletValue == 'all' ? null : walletValue,
                            dates: dateValue,
                            minAmount: double.tryParse(minAmountValue),
                            maxAmount: double.tryParse(maxAmountValue),
                          ),
                        ),
                        child: const Text('Terapkan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (filters == null) return;
    setState(() {
      _typeFilter = filters.type;
      _categoryFilter = filters.categoryId;
      _walletFilter = filters.walletId;
      _dateFilter = filters.dates;
      _minAmountFilter = filters.minAmount;
      _maxAmountFilter = filters.maxAmount;
    });
  }

  Future<void> _showWallets() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const WalletManagerSheet(),
  );

  Future<void> _showCategories() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const CategoryManagerSheet(),
  );

  Future<void> _showRecurring() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const RecurringManagerSheet(),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    final query = _searchController.text.trim().toLowerCase();
    final transactions = state.transactions.where((item) {
      final category = state.categories.firstWhere(
        (e) => e.id == item.categoryId,
        orElse: () => state.categories.last,
      );
      final sourceWallets = state.wallets
          .where((wallet) => wallet.id == item.walletId)
          .toList();
      final destinationWallets = state.wallets
          .where((wallet) => wallet.id == item.destinationWalletId)
          .toList();
      final sourceWalletName = sourceWallets.isEmpty
          ? null
          : sourceWallets.first.name.toLowerCase();
      final destinationWalletName = destinationWallets.isEmpty
          ? null
          : destinationWallets.first.name.toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          item.note.toLowerCase().contains(query) ||
          category.name.toLowerCase().contains(query) ||
          (sourceWalletName?.contains(query) ?? false) ||
          (destinationWalletName?.contains(query) ?? false);
      final matchesType = _typeFilter == null || item.type == _typeFilter;
      final matchesCategory =
          _categoryFilter == null || item.categoryId == _categoryFilter;
      final matchesWallet =
          _walletFilter == null ||
          item.walletId == _walletFilter ||
          item.destinationWalletId == _walletFilter;
      final matchesDate =
          _dateFilter == null ||
          (!item.date.isBefore(DateUtils.dateOnly(_dateFilter!.start)) &&
              item.date.isBefore(
                DateUtils.dateOnly(
                  _dateFilter!.end,
                ).add(const Duration(days: 1)),
              ));
      final matchesMinAmount =
          _minAmountFilter == null || item.amount >= _minAmountFilter!;
      final matchesMaxAmount =
          _maxAmountFilter == null || item.amount <= _maxAmountFilter!;
      return matchesQuery &&
          matchesType &&
          matchesCategory &&
          matchesWallet &&
          matchesDate &&
          matchesMinAmount &&
          matchesMaxAmount;
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Text(
          'Transaksi',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari transaksi atau kategori',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const TransactionSheet(),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Tambah'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showFilters(state),
                icon: const Icon(Icons.filter_list),
                label: Text(
                  _typeFilter == null &&
                          _categoryFilter == null &&
                          _walletFilter == null &&
                          _dateFilter == null &&
                          _minAmountFilter == null &&
                          _maxAmountFilter == null
                      ? 'Filter'
                      : 'Filter aktif',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (_) => const TransactionSheet(transferMode: true),
          ),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Transfer antar-dompet'),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _showWallets,
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Dompet'),
            ),
            OutlinedButton.icon(
              onPressed: _showCategories,
              icon: const Icon(Icons.category_outlined),
              label: const Text('Kategori'),
            ),
            OutlinedButton.icon(
              onPressed: _showRecurring,
              icon: const Icon(Icons.event_repeat),
              label: const Text('Berulang'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (transactions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  state.transactions.isEmpty
                      ? 'Belum ada transaksi'
                      : 'Tidak ada transaksi yang cocok',
                ),
              ),
            ),
          )
        else
          ...transactions.map((item) {
            final isExpense = item.type == TransactionType.expense;
            final category = item.type == TransactionType.transfer
                ? null
                : state.categories.firstWhere(
                    (e) => e.id == item.categoryId,
                    orElse: () => state.categories.last,
                  );
            final sourceWallet = state.wallets.firstWhere(
              (wallet) => wallet.id == item.walletId,
              orElse: () => state.wallets.first,
            );
            final destinationWallet = item.destinationWalletId == null
                ? null
                : state.wallets.firstWhere(
                    (wallet) => wallet.id == item.destinationWalletId,
                    orElse: () => state.wallets.first,
                  );
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Color(
                    category?.color ?? 0xFF087F4B,
                  ).withValues(alpha: 0.14),
                  child: Icon(
                    category == null
                        ? Icons.swap_horiz
                        : _categoryIcon(category.icon),
                    color: Color(category?.color ?? 0xFF087F4B),
                  ),
                ),
                title: Text(
                  category?.name ??
                      'Transfer ${sourceWallet.name} → ${destinationWallet?.name ?? 'dompet'}',
                ),
                subtitle: Text(
                  '${item.note.isEmpty ? sourceWallet.name : item.note} • ${DateFormat('d MMM yyyy', 'id_ID').format(item.date)}',
                ),
                trailing: Text(
                  '${isExpense
                      ? '-'
                      : item.type == TransactionType.transfer
                      ? ''
                      : '+'}${rupiah(item.amount)}',
                  style: TextStyle(
                    color: isExpense
                        ? const Color(0xFFB78103)
                        : const Color(0xFF087F4B),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => TransactionSheet(
                    transaction: item,
                    transferMode: item.type == TransactionType.transfer,
                  ),
                ),
                onLongPress: () async {
                  final delete = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Hapus transaksi?'),
                      content: const Text(
                        'Transaksi ini akan dihapus permanen.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Batal'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                  );
                  if (delete == true) {
                    ref
                        .read(financeProvider.notifier)
                        .deleteTransaction(item.id);
                  }
                },
              ),
            );
          }),
      ],
    );
  }
}

class _TransactionFilters {
  final TransactionType? type;
  final String? categoryId;
  final String? walletId;
  final DateTimeRange? dates;
  final double? minAmount;
  final double? maxAmount;

  const _TransactionFilters({
    this.type,
    this.categoryId,
    this.walletId,
    this.dates,
    this.minAmount,
    this.maxAmount,
  });
}

class TransactionSheet extends ConsumerStatefulWidget {
  final Transaction? transaction;
  final bool transferMode;
  final bool proposalMode;

  const TransactionSheet({
    super.key,
    this.transaction,
    this.transferMode = false,
    this.proposalMode = false,
  });

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  TransactionType type = TransactionType.expense;
  String categoryId = 'food';
  String? walletId;
  String? destinationWalletId;
  DateTime date = DateTime.now();
  final amountController = TextEditingController();
  final noteController = TextEditingController();

  bool get isTransfer =>
      widget.transferMode ||
      widget.transaction?.type == TransactionType.transfer;

  @override
  void initState() {
    super.initState();
    final transaction = widget.transaction;
    type =
        transaction?.type ??
        (widget.transferMode
            ? TransactionType.transfer
            : TransactionType.expense);
    categoryId = transaction?.categoryId ?? 'food';
    walletId = transaction?.walletId;
    destinationWalletId = transaction?.destinationWalletId;
    date = transaction?.date ?? DateTime.now();
    amountController.text = transaction?.amount.toStringAsFixed(0) ?? '';
    noteController.text = transaction?.note ?? '';
  }

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    final categories = state.categories.where((e) => e.type == type).toList();
    if (categories.isNotEmpty && !categories.any((e) => e.id == categoryId)) {
      categoryId = categories.first.id;
    }
    final selectedWalletId =
        state.wallets.any((wallet) => wallet.id == walletId)
        ? walletId!
        : state.wallets.first.id;
    final transferWalletOptions = state.wallets
        .where((wallet) => wallet.id != selectedWalletId)
        .toList();
    if (transferWalletOptions.isNotEmpty &&
        !transferWalletOptions.any(
          (wallet) => wallet.id == destinationWalletId,
        )) {
      destinationWalletId = transferWalletOptions.first.id;
    }
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom:
            MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.transaction == null
                  ? (isTransfer ? 'Transfer Antar-dompet' : 'Tambah Transaksi')
                  : 'Ubah Transaksi',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (!isTransfer)
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Pengeluaran'),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Pemasukan'),
                  ),
                ],
                selected: {type},
                onSelectionChanged: (value) => setState(() {
                  type = value.first;
                  final matching = state.categories
                      .where((item) => item.type == type)
                      .toList();
                  if (matching.isNotEmpty) categoryId = matching.first.id;
                }),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (!isTransfer) ...[
              DropdownButtonFormField<String>(
                value: categories.any((item) => item.id == categoryId)
                    ? categoryId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  border: OutlineInputBorder(),
                ),
                items: categories
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => categoryId = value);
                },
              ),
              const SizedBox(height: 12),
            ],
            DropdownButtonFormField<String>(
              value: selectedWalletId,
              decoration: InputDecoration(
                labelText: isTransfer ? 'Dari dompet' : 'Dompet',
                border: const OutlineInputBorder(),
              ),
              items: state.wallets
                  .map(
                    (wallet) => DropdownMenuItem(
                      value: wallet.id,
                      child: Text(wallet.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() {
                walletId = value;
                final remaining = state.wallets
                    .where((wallet) => wallet.id != value)
                    .toList();
                if (remaining.isNotEmpty) {
                  destinationWalletId ??= remaining.first.id;
                  if (!remaining.any(
                    (wallet) => wallet.id == destinationWalletId,
                  )) {
                    destinationWalletId = remaining.first.id;
                  }
                }
              }),
            ),
            if (isTransfer) ...[
              const SizedBox(height: 12),
              if (transferWalletOptions.isEmpty)
                const Text('Tambahkan dompet lain untuk melakukan transfer.')
              else
                DropdownButtonFormField<String>(
                  value: destinationWalletId,
                  decoration: const InputDecoration(
                    labelText: 'Ke dompet',
                    border: OutlineInputBorder(),
                  ),
                  items: transferWalletOptions
                      .map(
                        (wallet) => DropdownMenuItem(
                          value: wallet.id,
                          child: Text(wallet.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => destinationWalletId = value),
                ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Tanggal'),
              subtitle: Text(DateFormat('d MMMM yyyy', 'id_ID').format(date)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (selected != null) setState(() => date = selected);
              },
            ),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  final amount = double.tryParse(
                    amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
                  );
                  if (amount == null || amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Masukkan nominal lebih dari nol.'),
                      ),
                    );
                    return;
                  }
                  if (state.wallets.isEmpty ||
                      (isTransfer &&
                          (transferWalletOptions.isEmpty ||
                              destinationWalletId == selectedWalletId))) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Pilih dompet sumber dan tujuan yang berbeda.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (!isTransfer && categories.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Buat kategori untuk jenis transaksi ini.',
                        ),
                      ),
                    );
                    return;
                  }
                  final notifier = ref.read(financeProvider.notifier);
                  final item = Transaction(
                    id: widget.transaction?.id ?? notifier.newId(),
                    type: isTransfer ? TransactionType.transfer : type,
                    amount: amount,
                    categoryId: isTransfer ? '' : categoryId,
                    walletId: selectedWalletId,
                    destinationWalletId: isTransfer
                        ? destinationWalletId
                        : null,
                    date: date,
                    note: noteController.text.trim(),
                    source: widget.transaction?.source ?? 'manual',
                  );
                  final messenger = ScaffoldMessenger.of(context);
                  if (widget.proposalMode) {
                    Navigator.pop(context, item);
                    return;
                  }
                  List<int> budgetThresholds = const [];
                  if (widget.transaction == null) {
                    budgetThresholds = notifier.addTransaction(item);
                  } else {
                    notifier.updateTransaction(item);
                  }
                  Navigator.pop(context);
                  if (budgetThresholds.isNotEmpty) {
                    final highestThreshold = budgetThresholds.reduce(
                      (first, second) => first > second ? first : second,
                    );
                    final category = state.categories.firstWhere(
                      (category) => category.id == item.categoryId,
                      orElse: () => state.categories.last,
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          highestThreshold == 100
                              ? 'Anggaran kategori ini sudah mencapai 100%.'
                              : 'Penggunaan anggaran kategori ini mencapai 80%.',
                        ),
                      ),
                    );
                    try {
                      await NotificationService.instance.showBudgetAlert(
                        category.name,
                        highestThreshold,
                      );
                    } on Exception catch (error) {
                      debugPrint('DompetKU budget notification failed: $error');
                    }
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    widget.transaction == null ? 'Simpan' : 'Simpan perubahan',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WalletManagerSheet extends ConsumerWidget {
  const WalletManagerSheet({super.key});

  Future<void> _editWallet(
    BuildContext context,
    WidgetRef ref, [
    Wallet? wallet,
  ]) async {
    final result = await showDialog<Wallet>(
      context: context,
      builder: (_) => _WalletEditorDialog(wallet: wallet),
    );
    if (result == null) return;
    final notifier = ref.read(financeProvider.notifier);
    if (wallet == null) {
      notifier.addWallet(result);
    } else {
      notifier.updateWallet(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            ListTile(
              title: const Text(
                'Dompet',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                tooltip: 'Tambah dompet',
                onPressed: () => _editWallet(context, ref),
                icon: const Icon(Icons.add),
              ),
            ),
            Expanded(
              child: ListView(
                children: state.wallets.map((wallet) {
                  final balance = ref
                      .read(financeProvider.notifier)
                      .walletBalance(wallet.id);
                  return ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    title: Text(wallet.name),
                    subtitle: Text('${wallet.type} • ${rupiah(balance)}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _editWallet(context, ref, wallet);
                        } else {
                          final deleted = ref
                              .read(financeProvider.notifier)
                              .deleteWallet(wallet.id);
                          if (!deleted && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Dompet terakhir atau dompet yang memiliki transaksi tidak dapat dihapus.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Ubah')),
                        PopupMenuItem(value: 'delete', child: Text('Hapus')),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletEditorDialog extends StatefulWidget {
  final Wallet? wallet;

  const _WalletEditorDialog({this.wallet});

  @override
  State<_WalletEditorDialog> createState() => _WalletEditorDialogState();
}

class _WalletEditorDialogState extends State<_WalletEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;
  late String _type;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.wallet?.name ?? '');
    _balanceController = TextEditingController(
      text: widget.wallet?.balance.toStringAsFixed(0) ?? '0',
    );
    _type = widget.wallet?.type ?? 'Tunai';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.wallet == null ? 'Tambah dompet' : 'Ubah dompet'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nama dompet'),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _type,
            decoration: const InputDecoration(labelText: 'Jenis dompet'),
            items: const [
              DropdownMenuItem(value: 'Tunai', child: Text('Tunai')),
              DropdownMenuItem(value: 'Bank', child: Text('Rekening bank')),
              DropdownMenuItem(value: 'E-wallet', child: Text('E-wallet')),
              DropdownMenuItem(value: 'Lainnya', child: Text('Lainnya')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _balanceController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Saldo awal',
              prefixText: 'Rp ',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final name = _nameController.text.trim();
          final balance = double.tryParse(
            _balanceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          );
          if (name.isEmpty || balance == null || balance < 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Periksa nama dan saldo awal.')),
            );
            return;
          }
          Navigator.pop(
            context,
            Wallet(
              id: widget.wallet?.id ?? const Uuid().v4(),
              name: name,
              type: _type,
              balance: balance,
            ),
          );
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class CategoryManagerSheet extends ConsumerWidget {
  const CategoryManagerSheet({super.key});

  Future<void> _editCategory(
    BuildContext context,
    WidgetRef ref, [
    Category? category,
  ]) async {
    final result = await showDialog<Category>(
      context: context,
      builder: (_) => _CategoryEditorDialog(category: category),
    );
    if (result == null) return;
    final notifier = ref.read(financeProvider.notifier);
    if (category == null) {
      notifier.addCategory(result);
    } else {
      notifier.updateCategory(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(financeProvider).categories;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          children: [
            ListTile(
              title: const Text(
                'Kategori',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                tooltip: 'Tambah kategori',
                onPressed: () => _editCategory(context, ref),
                icon: const Icon(Icons.add),
              ),
            ),
            Expanded(
              child: ListView(
                children: categories.map((category) {
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Color(
                        category.color,
                      ).withValues(alpha: 0.15),
                      child: Icon(
                        _categoryIcon(category.icon),
                        color: Color(category.color),
                      ),
                    ),
                    title: Text(category.name),
                    subtitle: Text(
                      category.type == TransactionType.income
                          ? 'Pemasukan'
                          : 'Pengeluaran',
                    ),
                    onTap: () => _editCategory(context, ref, category),
                    trailing: IconButton(
                      tooltip: 'Hapus kategori',
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Hapus kategori?'),
                            content: const Text(
                              'Kategori bawaan atau yang masih dipakai transaksi/anggaran tidak dapat dihapus.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Batal'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Hapus'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        final deleted = ref
                            .read(financeProvider.notifier)
                            .deleteCategory(category.id);
                        if (!deleted && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Kategori masih digunakan dan tidak dapat dihapus.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryEditorDialog extends StatefulWidget {
  final Category? category;

  const _CategoryEditorDialog({this.category});

  @override
  State<_CategoryEditorDialog> createState() => _CategoryEditorDialogState();
}

class _CategoryEditorDialogState extends State<_CategoryEditorDialog> {
  late final TextEditingController _nameController;
  late TransactionType _type;
  late String _icon;
  late int _color;

  static const _colors = [
    0xFF087F4B,
    0xFFFFB81C,
    0xFF55B96A,
    0xFFB78103,
    0xFF56926C,
    0xFF455A64,
  ];
  static const _icons = [
    'category',
    'restaurant',
    'directions_bus',
    'shopping_bag',
    'receipt',
    'payments',
    'savings',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
    _type = widget.category?.type ?? TransactionType.expense;
    _icon = widget.category?.icon ?? 'category';
    _color = widget.category?.color ?? _colors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Tambah kategori' : 'Ubah kategori'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Nama kategori'),
          ),
          const SizedBox(height: 12),
          if (widget.category == null ||
              !const {
                'food',
                'transport',
                'shopping',
                'bill',
                'salary',
                'other',
                'savings',
                'savings_withdrawal',
              }.contains(widget.category!.id))
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Pemasukan'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selected) =>
                  setState(() => _type = selected.first),
            ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _icon,
            decoration: const InputDecoration(labelText: 'Ikon'),
            items: _icons
                .map(
                  (icon) => DropdownMenuItem(
                    value: icon,
                    child: Row(
                      children: [
                        Icon(_categoryIcon(icon)),
                        const SizedBox(width: 8),
                        Text(icon),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _icon = value);
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: _colors.map((color) {
              return InkWell(
                onTap: () => setState(() => _color = color),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(color),
                  child: _color == color
                      ? const Icon(Icons.check, color: Colors.white, size: 18)
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final name = _nameController.text.trim();
          if (name.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Nama kategori wajib diisi.')),
            );
            return;
          }
          Navigator.pop(
            context,
            Category(
              id: widget.category?.id ?? const Uuid().v4(),
              name: name,
              type: _type,
              icon: _icon,
              color: _color,
            ),
          );
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class RecurringManagerSheet extends ConsumerWidget {
  const RecurringManagerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            ListTile(
              title: const Text(
                'Transaksi berulang',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              trailing: IconButton(
                tooltip: 'Tambah jadwal',
                onPressed: () async {
                  final item = await showDialog<RecurringTransaction>(
                    context: context,
                    builder: (_) => const _RecurringEditorDialog(),
                  );
                  if (item != null) {
                    ref
                        .read(financeProvider.notifier)
                        .addRecurringTransaction(item);
                  }
                },
                icon: const Icon(Icons.add),
              ),
            ),
            Expanded(
              child: state.recurringTransactions.isEmpty
                  ? const Center(child: Text('Belum ada transaksi berulang.'))
                  : ListView(
                      children: state.recurringTransactions.map((rule) {
                        final category = state.categories.firstWhere(
                          (item) => item.id == rule.categoryId,
                          orElse: () => state.categories.last,
                        );
                        return ListTile(
                          leading: Icon(
                            rule.type == TransactionType.income
                                ? Icons.arrow_downward
                                : Icons.event_repeat,
                          ),
                          title: Text(
                            rule.note.isEmpty ? category.name : rule.note,
                          ),
                          subtitle: Text(
                            '${rupiah(rule.amount)} • berikutnya ${DateFormat('d MMM yyyy', 'id_ID').format(rule.nextDate)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Hapus jadwal',
                            onPressed: () => ref
                                .read(financeProvider.notifier)
                                .deleteRecurringTransaction(rule.id),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringEditorDialog extends ConsumerStatefulWidget {
  const _RecurringEditorDialog();

  @override
  ConsumerState<_RecurringEditorDialog> createState() =>
      _RecurringEditorDialogState();
}

class _RecurringEditorDialogState
    extends ConsumerState<_RecurringEditorDialog> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  String? _walletId;
  DateTime _nextDate = DateTime.now();
  int _interval = 1;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    final categories = state.categories
        .where((category) => category.type == _type)
        .toList();
    _categoryId ??= categories.isEmpty ? null : categories.first.id;
    _walletId ??= state.wallets.isEmpty ? null : state.wallets.first.id;
    return AlertDialog(
      title: const Text('Jadwal transaksi berulang'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Pemasukan'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (value) => setState(() {
                _type = value.first;
                final matching = state.categories
                    .where((item) => item.type == _type)
                    .toList();
                _categoryId = matching.isEmpty ? null : matching.first.id;
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),
            if (categories.isNotEmpty)
              DropdownButtonFormField<String>(
                value: _categoryId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _walletId,
              decoration: const InputDecoration(labelText: 'Dompet'),
              items: state.wallets
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _walletId = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Catatan'),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mulai'),
              subtitle: Text(
                DateFormat('d MMM yyyy', 'id_ID').format(_nextDate),
              ),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _nextDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (date != null) setState(() => _nextDate = date);
              },
            ),
            DropdownButtonFormField<int>(
              value: _interval,
              decoration: const InputDecoration(labelText: 'Ulangi setiap'),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 bulan')),
                DropdownMenuItem(value: 3, child: Text('3 bulan')),
                DropdownMenuItem(value: 6, child: Text('6 bulan')),
                DropdownMenuItem(value: 12, child: Text('12 bulan')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _interval = value);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(
              _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
            );
            if (amount == null ||
                amount <= 0 ||
                _categoryId == null ||
                _walletId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lengkapi nominal, kategori, dan dompet.'),
                ),
              );
              return;
            }
            Navigator.pop(
              context,
              RecurringTransaction(
                id: const Uuid().v4(),
                type: _type,
                amount: amount,
                categoryId: _categoryId!,
                walletId: _walletId!,
                note: _noteController.text.trim(),
                nextDate: _nextDate,
                intervalMonths: _interval,
              ),
            );
          },
          child: const Text('Simpan jadwal'),
        ),
      ],
    );
  }
}

class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final controller = TextEditingController();
  bool sending = false;
  final messages = <Map<String, dynamic>>[
    {
      'role': 'welcome',
      'text':
          'Halo! Saya bisa membantu mencatat transaksi atau menjawab pertanyaan keuanganmu.',
    },
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (sending) return;
    final text = controller.text.trim();
    if (text.isEmpty) return;
    final conversationHistory = messages
        .where((message) => {'user', 'assistant'}.contains(message['role']))
        .map(
          (message) => {
            'role': message['role'] as String,
            'text': message['text'] as String,
          },
        )
        .toList();
    setState(() {
      sending = true;
      messages.add({'role': 'user', 'text': text});
    });
    controller.clear();
    final state = ref.read(financeProvider);
    if (!state.aiConsent) {
      setState(() {
        sending = false;
        messages.add({
          'role': 'assistant',
          'text':
              'Aktifkan persetujuan fitur AI di Pengaturan sebelum menggunakan asisten.',
        });
      });
      return;
    }
    try {
      final response = await ref
          .read(assistantServiceProvider)
          .sendMessage(text, state, conversationHistory: conversationHistory);
      if (!mounted) return;
      setState(() {
        messages.add({'role': 'assistant', 'text': response.text});
        for (final transaction in response.transactions) {
          messages.add({
            'role': 'confirmation',
            'source': AssistantTransactionAction.create(
              transaction: transaction,
            ),
          });
        }
        for (final action in response.actions) {
          messages.add({'role': 'confirmation', 'source': action});
        }
      });
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('DompetKU assistant request failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      } else {
        debugPrint('DompetKU assistant request failed: ${error.runtimeType}');
      }
      if (!mounted) return;
      setState(
        () => messages.add({
          'role': 'assistant',
          'text': assistantErrorMessage(error),
        }),
      );
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final notifier = ref.read(financeProvider.notifier);
    final totalBalance = state.wallets.fold<double>(
      0,
      (total, wallet) => total + notifier.walletBalance(wallet.id),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/dompetku_logo.png',
                  width: 42,
                  height: 42,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Asisten Keuangan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Hapus riwayat chat',
                onPressed: sending
                    ? null
                    : () => setState(
                        () => messages.removeRange(1, messages.length),
                      ),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saldo total',
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    rupiah(totalBalance),
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (state.wallets.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 24,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: state.wallets.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final wallet = state.wallets[index];
                      return Center(
                        child: Text(
                          '${wallet.name}: ${rupiah(notifier.walletBalance(wallet.id))}',
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer,
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              if (message['role'] == 'confirmation') {
                return _confirmationCard(message, state);
              }
              final isUser = message['role'] == 'user';
              return Align(
                alignment: isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 300),
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isUser
                        ? colorScheme.primary
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    message['text'],
                    style: TextStyle(
                      color: isUser
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onSubmitted: (_) => send(),
                  enabled: !sending,
                  decoration: InputDecoration(
                    hintText: sending
                        ? 'Asisten sedang menjawab...'
                        : 'Tulis pesan...',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  maxLength: 1000,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: sending ? null : send,
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _confirmationCard(Map<String, dynamic> message, FinanceState state) {
    final AssistantTransactionAction action = message['source'];
    final transaction = action.transaction ?? action.original!;
    final category = state.categories.where(
      (item) => item.id == transaction.categoryId,
    );
    final wallet = state.wallets.where(
      (item) => item.id == transaction.walletId,
    );
    final categoryName = category.isEmpty ? 'Transaksi' : category.first.name;
    final walletName = wallet.isEmpty ? 'Dompet' : wallet.first.name;
    final actionTitle = switch (action.type) {
      AssistantTransactionActionType.create => 'Konfirmasi transaksi baru',
      AssistantTransactionActionType.update => 'Konfirmasi perubahan transaksi',
      AssistantTransactionActionType.delete => 'Konfirmasi hapus transaksi',
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              actionTitle,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              '${transaction.type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran'} • $categoryName • $walletName',
            ),
            if (action.type == AssistantTransactionActionType.update) ...[
              const SizedBox(height: 8),
              Text(
                'Sebelumnya: ${rupiah(action.original!.amount)} • ${action.original!.note.isEmpty ? categoryName : action.original!.note}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            Text(
              rupiah(transaction.amount),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            if (transaction.note.isNotEmpty) Text(transaction.note),
            Text(DateFormat('d MMM yyyy', 'id_ID').format(transaction.date)),
            const SizedBox(height: 12),
            Row(
              children: [
                if (action.type != AssistantTransactionActionType.delete) ...[
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        final edited = await showModalBottomSheet<Transaction>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => TransactionSheet(
                            transaction: transaction,
                            proposalMode: true,
                          ),
                        );
                        if (edited != null) {
                          setState(
                            () => message['source'] = action.withTransaction(
                              edited,
                            ),
                          );
                        }
                      },
                      child: const Text('Ubah'),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(
                      () => messages.removeWhere((e) => identical(e, message)),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _confirmAssistantAction(message, action),
                    child: Text(
                      action.type == AssistantTransactionActionType.delete
                          ? 'Hapus'
                          : 'Konfirmasi',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmAssistantAction(
    Map<String, dynamic> message,
    AssistantTransactionAction action,
  ) {
    final notifier = ref.read(financeProvider.notifier);
    final currentState = ref.read(financeProvider);
    final operation = action.type;
    if (operation != AssistantTransactionActionType.create) {
      final matches = currentState.transactions.where(
        (item) => item.id == action.transactionId,
      );
      final current = matches.isEmpty ? null : matches.first;
      if (current == null ||
          current.type == TransactionType.transfer ||
          !_sameTransaction(current, action.original!)) {
        const statusText =
            'Transaksi sudah berubah atau tidak ditemukan. Minta asisten membuat pratinjau baru.';
        setState(() {
          messages.removeWhere((item) => identical(item, message));
          messages.add({'role': 'assistant', 'text': statusText});
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(statusText),
          ),
        );
        return;
      }
    }

    switch (operation) {
      case AssistantTransactionActionType.create:
        notifier.addTransaction(action.transaction!);
        break;
      case AssistantTransactionActionType.update:
        notifier.updateTransaction(action.transaction!);
        break;
      case AssistantTransactionActionType.delete:
        notifier.deleteTransaction(action.transactionId!);
        break;
    }
    final statusText = switch (operation) {
      AssistantTransactionActionType.create => 'Transaksi berhasil dicatat.',
      AssistantTransactionActionType.update => 'Transaksi berhasil diperbarui.',
      AssistantTransactionActionType.delete => 'Transaksi berhasil dihapus.',
    };
    setState(() {
      messages.removeWhere((item) => identical(item, message));
      messages.add({'role': 'assistant', 'text': statusText});
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(behavior: SnackBarBehavior.floating, content: Text(statusText)),
    );
  }

  bool _sameTransaction(Transaction first, Transaction second) =>
      first.id == second.id &&
      first.type == second.type &&
      first.amount == second.amount &&
      first.categoryId == second.categoryId &&
      first.walletId == second.walletId &&
      first.date == second.date &&
      first.note == second.note;
}

class PlanningPage extends ConsumerWidget {
  const PlanningPage({super.key});

  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref, [
    SavingGoal? goal,
  ]) async {
    final result = await showDialog<SavingGoal>(
      context: context,
      builder: (_) => _GoalEditorDialog(goal: goal),
    );
    if (result == null) return;
    final notifier = ref.read(financeProvider.notifier);
    if (goal == null) {
      notifier.addGoal(result);
    } else {
      notifier.updateGoal(result);
    }
  }

  Future<void> _contribute(
    BuildContext context,
    WidgetRef ref,
    SavingGoal goal,
    bool deposit,
  ) async {
    final contribution =
        await showDialog<({double amount, String walletId, bool deposit})>(
          context: context,
          builder: (_) => _GoalContributionDialog(goal: goal, deposit: deposit),
        );
    if (contribution == null) return;
    try {
      ref
          .read(financeProvider.notifier)
          .contributeToGoal(
            goalId: goal.id,
            amount: contribution.amount,
            walletId: contribution.walletId,
            deposit: contribution.deposit,
          );
    } on ArgumentError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message.toString())));
      }
    }
  }

  Future<void> _addCredit(BuildContext context, WidgetRef ref) async {
    final credit = await showDialog<Credit>(
      context: context,
      builder: (_) => const _CreditEditorDialog(),
    );
    if (credit != null) {
      ref.read(financeProvider.notifier).addCredit(credit);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final notifier = ref.read(financeProvider.notifier);
    final totalRemainingDebt = state.credits.fold<double>(
      0,
      (total, credit) => total + notifier.remainingCreditDebt(credit),
    );
    final monthlyPayments = state.credits.fold<double>(
      0,
      (total, credit) =>
          total +
          (credit.tenor - credit.paidCount).clamp(0, credit.tenor) *
              credit.monthlyPayment,
    );
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              'Tabungan & Kredit',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Tabungan'),
              Tab(text: 'Cicilan'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                  children: [
                    FilledButton.icon(
                      onPressed: () => _editGoal(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah target tabungan'),
                    ),
                    const SizedBox(height: 12),
                    if (state.goals.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('Belum ada target tabungan.'),
                        ),
                      ),
                    ...state.goals.map((goal) {
                      final progress = goal.target <= 0
                          ? 0.0
                          : (goal.saved / goal.target).clamp(0.0, 1.0);
                      final remainingMonths =
                          (goal.deadline.year - DateTime.now().year) * 12 +
                          goal.deadline.month -
                          DateTime.now().month;
                      final monthlyRequired = goal.target <= goal.saved
                          ? 0.0
                          : (goal.target - goal.saved) /
                                (remainingMonths < 1 ? 1 : remainingMonths);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      goal.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Text('${(progress * 100).round()}%'),
                                  PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        await _editGoal(context, ref, goal);
                                      } else {
                                        ref
                                            .read(financeProvider.notifier)
                                            .deleteGoal(goal.id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Ubah target'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Hapus target'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${rupiah(goal.saved)} dari ${rupiah(goal.target)}',
                              ),
                              Text(
                                'Tenggat ${DateFormat('d MMM yyyy', 'id_ID').format(goal.deadline)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                goal.saved >= goal.target
                                    ? 'Target tercapai.'
                                    : 'Perlu menabung sekitar ${rupiah(monthlyRequired)} per bulan.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _contribute(context, ref, goal, true),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Setor'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: goal.saved <= 0
                                          ? null
                                          : () => _contribute(
                                              context,
                                              ref,
                                              goal,
                                              false,
                                            ),
                                      icon: const Icon(Icons.remove),
                                      label: const Text('Tarik'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                  children: [
                    FilledButton.icon(
                      onPressed: () => _addCredit(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah kredit/cicilan'),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        title: const Text('Total sisa cicilan'),
                        subtitle: Text(
                          'Tagihan bulanan aktif ${rupiah(monthlyPayments)}',
                        ),
                        trailing: Text(
                          rupiah(totalRemainingDebt),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    if (state.credits.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('Belum ada cicilan.'),
                        ),
                      ),
                    ...state.credits.map((credit) {
                      final remaining = (credit.tenor - credit.paidCount).clamp(
                        0,
                        credit.tenor,
                      );
                      final nextDueDate = credit.nextDueDate;
                      final lastDueMonth = DateTime(
                        nextDueDate.year,
                        nextDueDate.month + (remaining > 0 ? remaining - 1 : 0),
                        1,
                      );
                      final lastDueDay = credit.dueDay.clamp(
                        1,
                        DateTime(
                          lastDueMonth.year,
                          lastDueMonth.month + 1,
                          0,
                        ).day,
                      );
                      final lastDueDate = DateTime(
                        lastDueMonth.year,
                        lastDueMonth.month,
                        lastDueDay,
                      );
                      final overdue =
                          remaining > 0 &&
                          DateUtils.dateOnly(
                            nextDueDate,
                          ).isBefore(DateUtils.dateOnly(DateTime.now()));
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                credit.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${credit.provider} • ${rupiah(credit.monthlyPayment)} / bulan',
                              ),
                              Text(
                                '$remaining dari ${credit.tenor} cicilan tersisa • sisa ${rupiah(notifier.remainingCreditDebt(credit))}',
                              ),
                              if (remaining > 0)
                                Text(
                                  '${overdue ? 'Terlambat' : 'Jatuh tempo'} ${DateFormat('d MMM yyyy', 'id_ID').format(nextDueDate)} • lunas sekitar ${DateFormat('MMM yyyy', 'id_ID').format(lastDueDate)}',
                                  style: TextStyle(
                                    color: overdue ? Colors.red : null,
                                  ),
                                )
                              else
                                const Text('Semua cicilan sudah lunas.'),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: remaining == 0
                                      ? null
                                      : () async {
                                          final confirmed = await showDialog<bool>(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: const Text(
                                                'Bayar cicilan?',
                                              ),
                                              content: Text(
                                                'Catat pembayaran ${rupiah(credit.monthlyPayment)} untuk ${credit.name}.',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        context,
                                                        false,
                                                      ),
                                                  child: const Text('Batal'),
                                                ),
                                                FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        context,
                                                        true,
                                                      ),
                                                  child: const Text('Bayar'),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed == true) {
                                            notifier.payCredit(credit.id);
                                          }
                                        },
                                  child: Text(
                                    remaining == 0 ? 'Lunas' : 'Bayar Cicilan',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalEditorDialog extends StatefulWidget {
  final SavingGoal? goal;

  const _GoalEditorDialog({this.goal});

  @override
  State<_GoalEditorDialog> createState() => _GoalEditorDialogState();
}

class _GoalEditorDialogState extends State<_GoalEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late DateTime _deadline;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.goal?.name ?? '');
    _targetController = TextEditingController(
      text: widget.goal?.target.toStringAsFixed(0) ?? '',
    );
    _deadline = widget.goal?.deadline ?? DateTime(DateTime.now().year + 1);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.goal == null ? 'Tambah target tabungan' : 'Ubah target tabungan',
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Nama target'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _targetController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Nominal target',
            prefixText: 'Rp ',
          ),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tenggat'),
          subtitle: Text(DateFormat('d MMM yyyy', 'id_ID').format(_deadline)),
          onTap: () async {
            final selected = await showDatePicker(
              context: context,
              initialDate: _deadline,
              firstDate: DateTime.now(),
              lastDate: DateTime(2100),
            );
            if (selected != null) setState(() => _deadline = selected);
          },
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final name = _nameController.text.trim();
          final target = double.tryParse(
            _targetController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          );
          if (name.isEmpty || target == null || target <= 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Masukkan nama dan target lebih dari nol.'),
              ),
            );
            return;
          }
          Navigator.pop(
            context,
            SavingGoal(
              id: widget.goal?.id ?? const Uuid().v4(),
              name: name,
              target: target,
              saved: widget.goal?.saved ?? 0,
              deadline: _deadline,
            ),
          );
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class _GoalContributionDialog extends ConsumerStatefulWidget {
  final SavingGoal goal;
  final bool deposit;

  const _GoalContributionDialog({required this.goal, required this.deposit});

  @override
  ConsumerState<_GoalContributionDialog> createState() =>
      _GoalContributionDialogState();
}

class _GoalContributionDialogState
    extends ConsumerState<_GoalContributionDialog> {
  final _amountController = TextEditingController();
  String? _walletId;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wallets = ref.watch(financeProvider).wallets;
    _walletId ??= wallets.isEmpty ? null : wallets.first.id;
    return AlertDialog(
      title: Text(widget.deposit ? 'Setor tabungan' : 'Tarik tabungan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Target: ${widget.goal.name}'),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Nominal',
              prefixText: 'Rp ',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _walletId,
            decoration: const InputDecoration(labelText: 'Dompet'),
            items: wallets
                .map(
                  (wallet) => DropdownMenuItem(
                    value: wallet.id,
                    child: Text(wallet.name),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _walletId = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(
              _amountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
            );
            if (amount == null ||
                amount <= 0 ||
                _walletId == null ||
                (!widget.deposit && amount > widget.goal.saved)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Periksa nominal dan saldo tabungan.'),
                ),
              );
              return;
            }
            Navigator.pop(context, (
              amount: amount,
              walletId: _walletId!,
              deposit: widget.deposit,
            ));
          },
          child: Text(widget.deposit ? 'Setor' : 'Tarik'),
        ),
      ],
    );
  }
}

class _CreditEditorDialog extends StatefulWidget {
  const _CreditEditorDialog();

  @override
  State<_CreditEditorDialog> createState() => _CreditEditorDialogState();
}

class _CreditEditorDialogState extends State<_CreditEditorDialog> {
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _downPaymentController = TextEditingController(text: '0');
  final _tenorController = TextEditingController(text: '12');
  final _monthlyController = TextEditingController();
  final _interestController = TextEditingController(text: '0');
  final _providerController = TextEditingController();
  DateTime _firstDueDate = DateTime.now().add(const Duration(days: 30));

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _downPaymentController.dispose();
    _tenorController.dispose();
    _monthlyController.dispose();
    _interestController.dispose();
    _providerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tambah kredit/cicilan'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama barang'),
            ),
            TextField(
              controller: _providerController,
              decoration: const InputDecoration(labelText: 'Penyedia kredit'),
            ),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga tunai',
                prefixText: 'Rp ',
              ),
            ),
            TextField(
              controller: _downPaymentController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Uang muka',
                prefixText: 'Rp ',
              ),
            ),
            TextField(
              controller: _tenorController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Tenor (bulan)'),
            ),
            TextField(
              controller: _monthlyController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cicilan per bulan',
                prefixText: 'Rp ',
              ),
            ),
            TextField(
              controller: _interestController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Total bunga/biaya',
                prefixText: 'Rp ',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Jatuh tempo pertama'),
              subtitle: Text(
                DateFormat('d MMM yyyy', 'id_ID').format(_firstDueDate),
              ),
              onTap: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: _firstDueDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2100),
                );
                if (selected != null) {
                  setState(() => _firstDueDate = selected);
                }
              },
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          double parseAmount(TextEditingController controller) =>
              double.tryParse(
                controller.text.replaceAll(RegExp(r'[^0-9]'), ''),
              ) ??
              -1;
          final price = parseAmount(_priceController);
          final downPayment = parseAmount(_downPaymentController);
          final monthly = parseAmount(_monthlyController);
          final interest = parseAmount(_interestController);
          final tenor = int.tryParse(_tenorController.text);
          final name = _nameController.text.trim();
          if (name.isEmpty ||
              _providerController.text.trim().isEmpty ||
              price <= 0 ||
              downPayment < 0 ||
              downPayment >= price ||
              monthly <= 0 ||
              interest < 0 ||
              tenor == null ||
              tenor < 1) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Periksa data kredit dan nominal cicilan.'),
              ),
            );
            return;
          }
          Navigator.pop(
            context,
            Credit(
              id: const Uuid().v4(),
              name: name,
              price: price,
              downPayment: downPayment,
              tenor: tenor,
              monthlyPayment: monthly,
              interest: interest,
              startDate: DateTime.now(),
              firstDueDate: _firstDueDate,
              dueDay: _firstDueDate.day,
              provider: _providerController.text.trim(),
            ),
          );
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _pickReminderTime(
    BuildContext context,
    WidgetRef ref, {
    required bool credits,
  }) async {
    final state = ref.read(financeProvider);
    final initialTime = credits
        ? TimeOfDay(
            hour: state.creditReminderHour,
            minute: state.creditReminderMinute,
          )
        : TimeOfDay(
            hour: state.dailyReminderHour,
            minute: state.dailyReminderMinute,
          );
    final selected = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (selected == null) return;
    final notifier = ref.read(financeProvider.notifier);
    if (credits) {
      notifier.setCreditReminderTime(selected.hour, selected.minute);
    } else {
      notifier.setDailyReminderTime(selected.hour, selected.minute);
    }
  }

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}.${minute.toString().padLeft(2, '0')}';

  Future<void> _setReminders(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
    required bool credits,
  }) async {
    if (enabled) {
      try {
        final granted = await NotificationService.instance.requestPermission();
        if (!granted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Izin notifikasi belum diberikan. Pengingat tidak diaktifkan.',
                ),
              ),
            );
          }
          return;
        }
      } on Exception catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Notifikasi gagal disiapkan: $error')),
          );
        }
        return;
      }
    }
    final notifier = ref.read(financeProvider.notifier);
    if (credits) {
      notifier.setCreditRemindersEnabled(enabled);
    } else {
      notifier.setDailyReminderEnabled(enabled);
    }
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ekspor backup?'),
        content: const Text(
          'File backup berisi data keuangan pribadi dalam format JSON. Simpan '
          'di tempat yang aman dan jangan bagikan kepada orang lain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ekspor'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final saved = await BackupService().saveBackup(
        ref.read(financeProvider.notifier).exportBackup(),
      );
      if (context.mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup berhasil disimpan.')),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pulihkan backup?'),
        content: const Text(
          'Pemulihan akan mengganti seluruh data DompetKU saat ini. Buat backup '
          'terlebih dahulu jika data sekarang masih diperlukan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pilih file'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final contents = await BackupService().pickBackup();
      if (contents == null) return;
      await ref.read(financeProvider.notifier).importBackup(contents);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data berhasil dipulihkan.')),
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup tidak dapat dipulihkan: $error')),
        );
      }
    }
  }

  Future<void> _configureAppLock(BuildContext context, WidgetRef ref) async {
    final service = ref.read(appSecurityServiceProvider);
    try {
      final pin = await service.readPin();
      final biometricEnabled = await service.readBiometricEnabled();
      final biometricsAvailable = await service.canAuthenticateBiometrically();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _SecuritySettingsDialog(
          service: service,
          hasPin: pin != null,
          biometricEnabled: biometricEnabled,
          biometricsAvailable: biometricsAvailable,
        ),
      );
    } on PlatformException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pengaturan keamanan gagal dibaca: ${error.message}'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Text(
          'Pengaturan',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Mode gelap'),
                secondary: const Icon(Icons.dark_mode_outlined),
                value: state.darkMode,
                onChanged: (value) =>
                    ref.read(financeProvider.notifier).setDarkMode(value),
              ),
              SwitchListTile(
                title: const Text('Izinkan Asisten AI'),
                subtitle: const Text(
                  'Pesan dan ringkasan keuangan diproses oleh fitur Chat AI. '
                  'Hindari mengirim data rahasia.',
                ),
                secondary: const Icon(Icons.auto_awesome_outlined),
                value: state.aiConsent,
                onChanged: (value) =>
                    ref.read(financeProvider.notifier).setAiConsent(value),
              ),
              SwitchListTile(
                title: const Text('Pengingat cicilan'),
                subtitle: const Text('Notifikasi H-3 dan H-1 jatuh tempo'),
                secondary: const Icon(Icons.notifications_active_outlined),
                value: state.creditRemindersEnabled,
                onChanged: (value) =>
                    _setReminders(context, ref, enabled: value, credits: true),
              ),
              ListTile(
                title: const Text('Jam pengingat cicilan'),
                subtitle: const Text('Atur waktu notifikasi cicilan'),
                trailing: Text(
                  _formatTime(
                    state.creditReminderHour,
                    state.creditReminderMinute,
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                leading: const Icon(Icons.schedule_outlined),
                onTap: () => _pickReminderTime(context, ref, credits: true),
              ),
              SwitchListTile(
                title: const Text('Pengingat harian'),
                subtitle: const Text('Ingatkan mencatat transaksi setiap hari'),
                secondary: const Icon(Icons.alarm_outlined),
                value: state.dailyReminderEnabled,
                onChanged: (value) =>
                    _setReminders(context, ref, enabled: value, credits: false),
              ),
              ListTile(
                title: const Text('Jam pengingat harian'),
                subtitle: const Text('Atur waktu pengingat harian'),
                trailing: Text(
                  _formatTime(
                    state.dailyReminderHour,
                    state.dailyReminderMinute,
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                leading: const Icon(Icons.schedule_outlined),
                onTap: () => _pickReminderTime(context, ref, credits: false),
              ),
              const ListTile(
                title: Text('Mata uang'),
                subtitle: Text('Rupiah (Rp)'),
                leading: Icon(Icons.attach_money),
              ),
              ListTile(
                title: const Text('Kunci aplikasi'),
                subtitle: const Text('Atur PIN dan biometrik'),
                leading: Icon(Icons.lock_outline),
                onTap: () => _configureAppLock(context, ref),
              ),
              ListTile(
                title: const Text('Backup data'),
                subtitle: const Text('Ekspor atau pulihkan data lokal'),
                leading: Icon(Icons.backup_outlined),
                onTap: () => _exportBackup(context, ref),
              ),
              ListTile(
                title: const Text('Pulihkan backup'),
                subtitle: const Text('Ganti data dengan file backup JSON'),
                leading: const Icon(Icons.restore),
                onTap: () => _restoreBackup(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Laporan dan ekspor'),
                subtitle: const Text('Grafik, PDF, dan CSV'),
                leading: const Icon(Icons.bar_chart),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const ReportsPage())),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SecuritySettingsDialog extends StatefulWidget {
  final AppSecurityService service;
  final bool hasPin;
  final bool biometricEnabled;
  final bool biometricsAvailable;

  const _SecuritySettingsDialog({
    required this.service,
    required this.hasPin,
    required this.biometricEnabled,
    required this.biometricsAvailable,
  });

  @override
  State<_SecuritySettingsDialog> createState() =>
      _SecuritySettingsDialogState();
}

class _SecuritySettingsDialogState extends State<_SecuritySettingsDialog> {
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  late bool _biometricEnabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _biometricEnabled = widget.biometricEnabled;
  }

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pin = _pinController.text;
    if (pin.isNotEmpty &&
        (pin.length < 4 || pin.length > 8 || pin != _confirmController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN harus 4–8 angka dan kedua kolom harus sama.'),
        ),
      );
      return;
    }
    if (!widget.hasPin && pin.isEmpty && _biometricEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Atur PIN sebelum mengaktifkan biometrik.'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      if (pin.isNotEmpty) await widget.service.setPin(pin);
      await widget.service.setBiometricEnabled(_biometricEnabled);
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengaturan keamanan gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _disableLock() async {
    await widget.service.clearPin();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.hasPin ? 'Ubah kunci aplikasi' : 'Atur kunci aplikasi'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.hasPin
                  ? 'PIN baru (kosongkan untuk tetap)'
                  : 'PIN',
            ),
          ),
          TextField(
            controller: _confirmController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 8,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Ulangi PIN'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gunakan biometrik'),
            subtitle: Text(
              widget.biometricsAvailable
                  ? 'Minta sidik jari atau biometrik saat membuka aplikasi.'
                  : 'Perangkat belum mendukung biometrik.',
            ),
            value: _biometricEnabled,
            onChanged: widget.biometricsAvailable
                ? (value) => setState(() => _biometricEnabled = value)
                : null,
          ),
        ],
      ),
    ),
    actions: [
      if (widget.hasPin)
        TextButton(
          onPressed: _saving ? null : _disableLock,
          child: const Text('Matikan kunci'),
        ),
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Simpan'),
      ),
    ],
  );
}

IconData _categoryIcon(String icon) {
  switch (icon) {
    case 'restaurant':
      return Icons.restaurant;
    case 'directions_bus':
      return Icons.directions_bus;
    case 'shopping_bag':
      return Icons.shopping_bag;
    case 'receipt':
      return Icons.receipt;
    case 'payments':
      return Icons.payments;
    case 'savings':
      return Icons.savings;
    default:
      return Icons.category;
  }
}
