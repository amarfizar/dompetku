import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'providers.dart';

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
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light).copyWith(secondary: gold),
        scaffoldBackgroundColor: const Color(0xFFF5FAF6),
        fontFamily: 'Roboto',
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark).copyWith(secondary: gold),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      home: const MainShell(),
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
  Widget build(BuildContext context) {
    final pages = const [DashboardPage(), TransactionsPage(), AssistantPage(), PlanningPage(), SettingsPage()];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: pages)),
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
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.swap_horiz_outlined), selectedIcon: Icon(Icons.swap_horiz), label: 'Transaksi'),
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'Asisten AI'),
          NavigationDestination(icon: Icon(Icons.savings_outlined), selectedIcon: Icon(Icons.savings), label: 'Rencana'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Pengaturan'),
        ],
      ),
    );
  }
}

String rupiah(double value) => NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(value);

String monthName(DateTime date) => DateFormat('MMMM yyyy', 'id_ID').format(date);

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    final now = DateTime.now();
    final monthTransactions = state.transactions.where((e) => e.date.year == now.year && e.date.month == now.month);
    final income = monthTransactions.where((e) => e.type == TransactionType.income).fold<double>(0, (sum, e) => sum + e.amount);
    final expense = monthTransactions.where((e) => e.type == TransactionType.expense).fold<double>(0, (sum, e) => sum + e.amount);
    final savings = state.goals.fold<double>(0, (sum, e) => sum + e.saved);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Selamat datang', style: Theme.of(context).textTheme.bodyMedium),
                  Text('DompetKU', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/images/dompetku_logo.png', width: 48, height: 48, fit: BoxFit.cover),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF05633D), Color(0xFF00A86B)]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Saldo Total', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              Text(rupiah(income - expense + 1250000), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _balanceChip(Icons.arrow_downward, 'Pemasukan', income, Colors.white)),
                  const SizedBox(width: 10),
                  Expanded(child: _balanceChip(Icons.arrow_upward, 'Pengeluaran', expense, Colors.white)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(monthName(now), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
                              valueColor: const AlwaysStoppedAnimation(Color(0xFFFFB81C)),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('Pengeluaran', style: TextStyle(fontSize: 10)),
                                Text(rupiah(expense), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
            Expanded(child: _miniCard(context, Icons.savings, 'Tabungan', rupiah(savings))),
            const SizedBox(width: 12),
            Expanded(child: _miniCard(context, Icons.credit_card, 'Cicilan', state.credits.isEmpty ? 'Rp 0' : rupiah(state.credits.fold(0, (s, e) => s + e.monthlyPayment)))),
          ],
        ),
      ],
    );
  }

  Widget _balanceChip(IconData icon, String label, double value, Color color) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                  Text(rupiah(value), overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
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
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );

  Widget _miniCard(BuildContext context, IconData icon, String title, String value) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
}

class TransactionsPage extends ConsumerWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Text('Transaksi', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: FilledButton.icon(onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const TransactionSheet()), icon: const Icon(Icons.add), label: const Text('Tambah'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.filter_list), label: const Text('Filter'))),
          ],
        ),
        const SizedBox(height: 16),
        if (state.transactions.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Belum ada transaksi'))))
        else
          ...state.transactions.map((item) {
            final category = state.categories.firstWhere((e) => e.id == item.categoryId, orElse: () => state.categories.last);
            final isExpense = item.type == TransactionType.expense;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: Color(category.color).withValues(alpha: 0.14), child: Icon(_categoryIcon(category.icon), color: Color(category.color))),
                title: Text(category.name),
                subtitle: Text('${item.note.isEmpty ? 'Tanpa catatan' : item.note} • ${DateFormat('d MMM yyyy', 'id_ID').format(item.date)}'),
                trailing: Text('${isExpense ? '-' : '+'}${rupiah(item.amount)}', style: TextStyle(color: isExpense ? const Color(0xFFB78103) : const Color(0xFF087F4B), fontWeight: FontWeight.bold)),
                onLongPress: () => ref.read(financeProvider.notifier).deleteTransaction(item.id),
              ),
            );
          }),
      ],
    );
  }
}

class TransactionSheet extends ConsumerStatefulWidget {
  const TransactionSheet({super.key});

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  TransactionType type = TransactionType.expense;
  String categoryId = 'food';
  final amountController = TextEditingController();
  final noteController = TextEditingController();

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
    if (categories.isNotEmpty && !categories.any((e) => e.id == categoryId)) categoryId = categories.first.id;
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tambah Transaksi', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(value: TransactionType.expense, label: Text('Pengeluaran')),
                ButtonSegment(value: TransactionType.income, label: Text('Pemasukan')),
              ],
              selected: {type},
              onSelectionChanged: (value) => setState(() => type = value.first),
            ),
            const SizedBox(height: 12),
            TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal', prefixText: 'Rp ', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: categoryId,
              decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
              items: categories.map((e) => DropdownMenuItem(value: e.id, child: Text(e.name))).toList(),
              onChanged: (value) => setState(() => categoryId = value!),
            ),
            const SizedBox(height: 12),
            TextField(controller: noteController, decoration: const InputDecoration(labelText: 'Catatan', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final amount = double.tryParse(amountController.text.replaceAll(RegExp(r'[^0-9]'), ''));
                  if (amount == null || amount <= 0) return;
                  ref.read(financeProvider.notifier).addTransaction(Transaction(
                    id: ref.read(financeProvider.notifier).newId(),
                    type: type,
                    amount: amount,
                    categoryId: categoryId,
                    walletId: state.wallets.first.id,
                    date: DateTime.now(),
                    note: noteController.text,
                    source: 'manual',
                  ));
                  Navigator.pop(context);
                },
                child: const Padding(padding: EdgeInsets.all(14), child: Text('Simpan')),
              ),
            ),
          ],
        ),
      ),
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
  final messages = <Map<String, dynamic>>[
    {'role': 'assistant', 'text': 'Halo! Saya bisa membantu mencatat transaksi atau menjawab pertanyaan keuanganmu.'}
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void send() {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    setState(() => messages.add({'role': 'user', 'text': text}));
    controller.clear();
    final state = ref.read(financeProvider);
    if (!state.aiConsent) {
      setState(() => messages.add({'role': 'assistant', 'text': 'Aktifkan persetujuan fitur AI di Pengaturan sebelum menggunakan asisten.'}));
      return;
    }
    final parsed = parseNaturalTransaction(text);
    if (parsed != null) {
      setState(() => messages.add({'role': 'confirmation', 'text': parsed.note, 'amount': parsed.amount, 'categoryId': parsed.categoryId, 'source': parsed}));
    } else {
      final now = DateTime.now();
      if (text.toLowerCase().contains('pengeluaran')) {
        final total = state.transactions.where((e) => e.type == TransactionType.expense && e.date.year == now.year && e.date.month == now.month).fold<double>(0, (sum, e) => sum + e.amount);
        setState(() => messages.add({'role': 'assistant', 'text': 'Total pengeluaranmu bulan ini adalah ${rupiah(total)}.'}));
      } else {
        setState(() => messages.add({'role': 'assistant', 'text': 'Saya bisa membantu mencatat transaksi. Contoh: “beli kopi 20 ribu pakai tunai”.\n\nSaran informatif: tetap sisihkan tabungan sebelum membelanjakan sisa penghasilan.'}));
      }
    }
  }

  Transaction? parseNaturalTransaction(String text) {
    final lower = text.toLowerCase();
    if (!lower.contains(RegExp(r'beli|makan|beli|bayar|gaji|gajian|isi'))) return null;
    final match = RegExp(r'(\d+(?:[.,]\d+)?)\s*(ribu|k|juta)?').firstMatch(lower);
    if (match == null) return null;
    double amount = double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0;
    final unit = match.group(2);
    if (unit == 'ribu' || unit == 'k') amount *= 1000;
    if (unit == 'juta') amount *= 1000000;
    if (amount <= 0) return null;
    final income = lower.contains('gaji') || lower.contains('gajian');
    String categoryId = income ? 'salary' : 'other';
    if (lower.contains('makan') || lower.contains('kopi') || lower.contains('bakso')) categoryId = 'food';
    if (lower.contains('transport') || lower.contains('gojek') || lower.contains('ojek')) categoryId = 'transport';
    if (lower.contains('hp') || lower.contains('baju') || lower.contains('belanja')) categoryId = 'shopping';
    if (lower.contains('tagihan') || lower.contains('listrik') || lower.contains('internet')) categoryId = 'bill';
    final state = ref.read(financeProvider);
    return Transaction(
      id: ref.read(financeProvider.notifier).newId(),
      type: income ? TransactionType.income : TransactionType.expense,
      amount: amount,
      categoryId: categoryId,
      walletId: state.wallets.first.id,
      date: DateTime.now(),
      note: text,
      source: 'bot',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/images/dompetku_logo.png', width: 42, height: 42, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              const Expanded(child: Text('Asisten Keuangan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              IconButton(onPressed: () => setState(() => messages.removeRange(1, messages.length)), icon: const Icon(Icons.delete_outline)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              if (message['role'] == 'confirmation') return _confirmationCard(message, state);
              final isUser = message['role'] == 'user';
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 300),
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isUser ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(message['text'], style: TextStyle(color: isUser ? Colors.white : null)),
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
                  decoration: InputDecoration(hintText: 'Tulis pesan...', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: send, icon: const Icon(Icons.send)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _confirmationCard(Map<String, dynamic> message, FinanceState state) {
    final Transaction transaction = message['source'];
    final category = state.categories.firstWhere((e) => e.id == transaction.categoryId);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Konfirmasi transaksi', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(category.name),
            Text(rupiah(transaction.amount), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () => setState(() => messages.removeWhere((e) => identical(e, message))), child: const Text('Batal'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(onPressed: () {
                  ref.read(financeProvider.notifier).addTransaction(transaction);
                  setState(() {
                    messages.removeWhere((e) => identical(e, message));
                    messages.add({'role': 'assistant', 'text': 'Transaksi berhasil disimpan.'});
                  });
                }, child: const Text('Simpan'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class PlanningPage extends ConsumerWidget {
  const PlanningPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 8), child: Text('Tabungan & Kredit', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold))),
          const TabBar(tabs: [Tab(text: 'Tabungan'), Tab(text: 'Cicilan')]),
          Expanded(
            child: TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: state.goals.map((goal) {
                    final progress = (goal.saved / goal.target).clamp(0.0, 1.0);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [Expanded(child: Text(goal.name, style: const TextStyle(fontWeight: FontWeight.bold))), Text('${(progress * 100).round()}%')]),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                            const SizedBox(height: 8),
                            Text('${rupiah(goal.saved)} dari ${rupiah(goal.target)}'),
                            Text('Tenggat ${DateFormat('d MMM yyyy', 'id_ID').format(goal.deadline)}', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: state.credits.map((credit) {
                    final remaining = credit.tenor - credit.paidCount;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(credit.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 6),
                            Text('${rupiah(credit.monthlyPayment)} / bulan'),
                            Text('$remaining dari ${credit.tenor} cicilan tersisa'),
                            const SizedBox(height: 12),
                            SizedBox(width: double.infinity, child: FilledButton(onPressed: remaining == 0 ? null : () => ref.read(financeProvider.notifier).payCredit(credit), child: Text(remaining == 0 ? 'Lunas' : 'Bayar Cicilan'))),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(financeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        Text('Pengaturan', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              SwitchListTile(title: const Text('Mode gelap'), secondary: const Icon(Icons.dark_mode_outlined), value: state.darkMode, onChanged: (value) => ref.read(financeProvider.notifier).setDarkMode(value)),
              SwitchListTile(title: const Text('Izinkan Asisten AI'), subtitle: const Text('Data relevan dapat dikirim ke Gemini'), secondary: const Icon(Icons.auto_awesome_outlined), value: state.aiConsent, onChanged: (value) => ref.read(financeProvider.notifier).setAiConsent(value)),
              const ListTile(title: Text('Mata uang'), subtitle: Text('Rupiah (Rp)'), leading: Icon(Icons.attach_money)),
              const ListTile(title: Text('Kunci aplikasi'), subtitle: Text('Belum diatur'), leading: Icon(Icons.lock_outline)),
              const ListTile(title: Text('Backup & restore'), subtitle: Text('Ekspor data lokal'), leading: Icon(Icons.backup_outlined)),
            ],
          ),
        ),
      ],
    );
  }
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
    default:
      return Icons.category;
  }
}
