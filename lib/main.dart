import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _background = Color(0xFF0D1923);
const _surface = Color(0xFF172335);
const _surfaceRaised = Color(0xFF1D2E42);
const _stroke = Color(0xFF273A50);
const _muted = Color(0xFF8694AA);
const _text = Color(0xFFE8EEF6);
const _teal = Color(0xFF00C99B);
const _pink = Color(0xFFFF4E70);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: _background,
      systemNavigationBarColor: _background,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const PersonalFinanceApp());
}

class PersonalFinanceApp extends StatelessWidget {
  const PersonalFinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Keuangan Pribadi',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _teal,
          brightness: Brightness.dark,
          surface: _background,
        ),
        fontFamily: 'sans',
        splashFactory: InkSparkle.splashFactory,
        inputDecorationTheme: const InputDecorationTheme(
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        ),
      ),
      home: const FinanceShell(),
    );
  }
}

enum TransactionType { income, expense }

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.name,
    required this.category,
    required this.amount,
    required this.date,
    this.note = '',
  });

  final String id;
  final TransactionType type;
  final String name;
  final String category;
  final int amount;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'name': name,
        'category': category,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    return FinanceTransaction(
      id: json['id'] as String,
      type: json['type'] == 'expense'
          ? TransactionType.expense
          : TransactionType.income,
      name: json['name'] as String,
      category: json['category'] as String,
      amount: (json['amount'] as num).toInt(),
      date: DateTime.parse(json['date'] as String),
      note: (json['note'] as String?) ?? '',
    );
  }
}

class FinanceShell extends StatefulWidget {
  const FinanceShell({super.key});

  @override
  State<FinanceShell> createState() => _FinanceShellState();
}

class _FinanceShellState extends State<FinanceShell> {
  static const _storageKey = 'finance_transactions';

  int _selectedIndex = 0;
  bool _isLoading = true;
  List<FinanceTransaction> _transactions = [];

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? <String>[];
    final loaded = <FinanceTransaction>[];
    for (final item in raw) {
      try {
        loaded.add(
          FinanceTransaction.fromJson(
            jsonDecode(item) as Map<String, dynamic>,
          ),
        );
      } catch (_) {
        // Ignore a single malformed record instead of blocking the app.
      }
    }
    if (!mounted) return;
    setState(() {
      _transactions = loaded
        ..sort((a, b) => b.date.compareTo(a.date));
      _isLoading = false;
    });
  }

  Future<void> _saveTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _storageKey,
      _transactions.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }

  Future<void> _addTransaction() async {
    final transaction = await Navigator.of(context).push<FinanceTransaction>(
      MaterialPageRoute(builder: (_) => const AddTransactionPage()),
    );
    if (transaction == null || !mounted) return;
    setState(() {
      _transactions = [transaction, ..._transactions]
        ..sort((a, b) => b.date.compareTo(a.date));
      _selectedIndex = 0;
    });
    await _saveTransactions();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${transaction.type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran'} berhasil disimpan',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _surfaceRaised,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: _teal)),
      );
    }

    final pages = [
      HomePage(
        transactions: _transactions,
        onAddTransaction: _addTransaction,
        onOpenTransactions: () => setState(() => _selectedIndex = 1),
      ),
      TransactionsPage(
        transactions: _transactions,
        onAddTransaction: _addTransaction,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: pages[_selectedIndex],
          ),
        ),
      ),
      bottomNavigationBar: _BottomNavigation(
        selectedIndex: _selectedIndex,
        onChanged: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.transactions,
    required this.onAddTransaction,
    required this.onOpenTransactions,
  });

  final List<FinanceTransaction> transactions;
  final VoidCallback onAddTransaction;
  final VoidCallback onOpenTransactions;

  int get income => transactions
      .where((item) => item.type == TransactionType.income)
      .fold(0, (sum, item) => sum + item.amount);

  int get expense => transactions
      .where((item) => item.type == TransactionType.expense)
      .fold(0, (sum, item) => sum + item.amount);

  int get balance => income - expense;

  @override
  Widget build(BuildContext context) {
    final recent = transactions.take(3).toList();
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 0),
          sliver: SliverToBoxAdapter(
            child: _HomeHeader(onProfileTap: () => _showComingSoon(context)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
          sliver: SliverToBoxAdapter(
            child: _BalanceCard(
              balance: balance,
              income: income,
              expense: expense,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 31, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Transaksi Terbaru',
                  style: TextStyle(
                    color: _text,
                    fontSize: 21,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                  ),
                ),
                if (transactions.isNotEmpty)
                  TextButton(
                    onPressed: onOpenTransactions,
                    style: TextButton.styleFrom(
                      foregroundColor: _teal,
                      padding: EdgeInsets.zero,
                    ),
                    child: const Text('Lihat semua'),
                  ),
              ],
            ),
          ),
        ),
        if (recent.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 55, 20, 22),
            sliver: SliverToBoxAdapter(
              child: _EmptyTransactions(
                title: 'Belum ada transaksi',
                subtitle: 'Mulai catat pemasukan atau pengeluaran kamu',
                actionLabel: 'Tambah Transaksi',
                onAction: onAddTransaction,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 25),
            sliver: SliverList.separated(
              itemCount: recent.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _TransactionTile(
                transaction: recent[index],
              ),
            ),
          ),
      ],
    );
  }

  void _showComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profil akan tersedia pada pembaruan berikutnya'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({
    super.key,
    required this.transactions,
    required this.onAddTransaction,
  });

  final List<FinanceTransaction> transactions;
  final VoidCallback onAddTransaction;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.transactions.where((item) {
      if (_filter == 1) return item.type == TransactionType.income;
      if (_filter == 2) return item.type == TransactionType.expense;
      return true;
    }).toList();

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 27, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Transaksi',
                  style: TextStyle(
                    color: _text,
                    fontSize: 36,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -1,
                  ),
                ),
                _SquareIconButton(
                  icon: Icons.add_rounded,
                  onPressed: widget.onAddTransaction,
                  background: _teal,
                  foreground: _background,
                  tooltip: 'Tambah transaksi',
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          sliver: SliverToBoxAdapter(
            child: _FilterRow(
              selected: _filter,
              onChanged: (value) => setState(() => _filter = value),
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 92, 20, 20),
            sliver: SliverToBoxAdapter(
              child: _EmptyTransactions(
                title: 'Tidak ada transaksi',
                subtitle: widget.transactions.isEmpty
                    ? 'Belum ada catatan transaksi'
                    : 'Belum ada transaksi pada filter ini',
                actionLabel: widget.transactions.isEmpty
                    ? 'Tambah Transaksi'
                    : null,
                onAction: widget.transactions.isEmpty
                    ? widget.onAddTransaction
                    : null,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 23, 20, 26),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, index) => _TransactionTile(
                transaction: filtered[index],
                showDate: true,
              ),
            ),
          ),
      ],
    );
  }
}

class AddTransactionPage extends StatefulWidget {
  const AddTransactionPage({super.key});

  @override
  State<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  TransactionType _type = TransactionType.income;
  DateTime _date = DateTime.now();
  String? _category;

  static const _categories = [
    'Gaji',
    'Bonus',
    'Makanan',
    'Transportasi',
    'Belanja',
    'Tagihan',
    'Hiburan',
    'Lainnya',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
          color: _text,
          tooltip: 'Kembali',
        ),
        title: const Text(
          'Tambah Transaksi',
          style: TextStyle(
            color: _text,
            fontSize: 23,
            fontWeight: FontWeight.w400,
          ),
        ),
        titleSpacing: 4,
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 28),
            children: [
              const _FieldLabel('JENIS TRANSAKSI'),
              _TypeSelector(
                selected: _type,
                onChanged: (type) => setState(() => _type = type),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('NAMA TRANSAKSI'),
              _FormFieldShell(
                child: TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: _text, fontSize: 19),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Gaji Bulan Ini',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Nama transaksi wajib diisi'
                      : null,
                ),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('KATEGORI'),
              _FormFieldShell(
                child: DropdownButtonFormField<String>(
                  value: _category,
                  dropdownColor: _surfaceRaised,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _muted,
                  ),
                  style: const TextStyle(color: _text, fontSize: 18),
                  decoration: const InputDecoration(
                    hintText: 'Pilih kategori',
                  ),
                  items: _categories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _category = value),
                  validator: (value) =>
                      value == null ? 'Pilih kategori terlebih dahulu' : null,
                ),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('NOMINAL (RP)'),
              _FormFieldShell(
                child: TextFormField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  style: const TextStyle(color: _text, fontSize: 19),
                  decoration: const InputDecoration(
                    hintText: 'Contoh: 500000',
                  ),
                  validator: (value) {
                    final amount = int.tryParse(
                      (value ?? '').replaceAll('.', '').trim(),
                    );
                    if (amount == null || amount <= 0) {
                      return 'Masukkan nominal yang valid';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('TANGGAL TRANSAKSI'),
              _DateField(date: _date, onTap: _selectDate),
              const SizedBox(height: 22),
              const _FieldLabel('KETERANGAN (OPSIONAL)'),
              _FormFieldShell(
                height: 116,
                child: TextFormField(
                  controller: _noteController,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: _text, fontSize: 18),
                  decoration: const InputDecoration(
                    hintText: 'Catatan tambahan...',
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                  ),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                height: 68,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded, size: 22),
                  label: const Text(
                    'Simpan Transaksi',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: _background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: _teal,
            onPrimary: _background,
            surface: _surfaceRaised,
            onSurface: _text,
          ),
        ),
        child: child!,
      ),
    );
    if (selected != null) setState(() => _date = selected);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = int.parse(_amountController.text.replaceAll('.', ''));
    Navigator.pop(
      context,
      FinanceTransaction(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: _type,
        name: _nameController.text.trim(),
        category: _category!,
        amount: amount,
        date: _date,
        note: _noteController.text.trim(),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onProfileTap});

  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat datang',
                style: TextStyle(color: _muted, fontSize: 16),
              ),
              SizedBox(height: 5),
              Text(
                'Keuangan Pribadi',
                style: TextStyle(
                  color: _text,
                  fontSize: 28,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        _SquareIconButton(
          icon: Icons.account_balance_wallet_outlined,
          onPressed: onProfileTap,
          background: _teal,
          foreground: _background,
          tooltip: 'Profil',
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.income,
    required this.expense,
  });

  final int balance;
  final int income;
  final int expense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(26, 27, 26, 23),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        gradient: const LinearGradient(
          colors: [Color(0xFF158C76), Color(0xFF00CFA2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3300C99B),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SALDO SAAT INI',
            style: TextStyle(
              color: Color(0xFFD9FFF4),
              fontSize: 16,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 11),
          Text(
            formatRupiah(balance),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 41,
              fontWeight: FontWeight.w400,
              letterSpacing: -1.5,
            ),
          ),
          const SizedBox(height: 22),
          Container(height: 1, color: const Color(0x55E0FFF6)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _BalanceMetric(
                  icon: Icons.south_west_rounded,
                  label: 'Pemasukan',
                  amount: income,
                ),
              ),
              Container(
                width: 1,
                height: 52,
                color: const Color(0x55E0FFF6),
              ),
              Expanded(
                child: _BalanceMetric(
                  icon: Icons.north_east_rounded,
                  label: 'Pengeluaran',
                  amount: expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalanceMetric extends StatelessWidget {
  const _BalanceMetric({
    required this.icon,
    required this.label,
    required this.amount,
  });

  final IconData icon;
  final String label;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 0),
        Container(
          width: 47,
          height: 47,
          decoration: BoxDecoration(
            color: const Color(0x3398FFE9),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 11),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFD9FFF4),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formatRupiah(amount),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _FilterChip(
          label: 'Semua',
          isSelected: selected == 0,
          onTap: () => onChanged(0),
        ),
        const SizedBox(width: 10),
        _FilterChip(
          label: 'Pemasukan',
          isSelected: selected == 1,
          onTap: () => onChanged(1),
        ),
        const SizedBox(width: 10),
        _FilterChip(
          label: 'Pengeluaran',
          isSelected: selected == 2,
          onTap: () => onChanged(2),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? _teal : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: isSelected ? _teal : _stroke),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? _background : _muted,
              fontSize: 16,
              fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.selected, required this.onChanged});

  final TransactionType selected;
  final ValueChanged<TransactionType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 65,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _surfaceRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _TypeOption(
            label: 'Pemasukan',
            icon: Icons.south_west_rounded,
            selected: selected == TransactionType.income,
            color: _teal,
            onTap: () => onChanged(TransactionType.income),
          ),
          _TypeOption(
            label: 'Pengeluaran',
            icon: Icons.north_east_rounded,
            selected: selected == TransactionType.expense,
            color: _pink,
            onTap: () => onChanged(TransactionType.expense),
          ),
        ],
      ),
    );
  }
}

class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: double.infinity,
          decoration: BoxDecoration(
            color: selected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: selected ? Colors.white : _muted),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : _muted,
                  fontSize: 17,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormFieldShell extends StatelessWidget {
  const _FormFieldShell({required this.child, this.height});

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: child,
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        label,
        style: const TextStyle(
          color: _muted,
          fontSize: 15,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _stroke),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined, color: _teal, size: 19),
              const SizedBox(width: 11),
              Text(
                formatDate(date),
                style: const TextStyle(color: _text, fontSize: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.transaction,
    this.showDate = false,
  });

  final FinanceTransaction transaction;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final accent = isIncome ? _teal : _pink;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: accent,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  showDate
                      ? '${transaction.category} • ${formatDate(transaction.date)}'
                      : transaction.category,
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isIncome ? '+' : '-'}${formatRupiah(transaction.amount)}',
            style: TextStyle(
              color: accent,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTransactions extends StatelessWidget {
  const _EmptyTransactions({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            color: _surfaceRaised,
            borderRadius: BorderRadius.circular(25),
          ),
          child: const Icon(
            Icons.receipt_long_outlined,
            color: _muted,
            size: 39,
          ),
        ),
        const SizedBox(height: 22),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _text,
            fontSize: 21,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 17),
        ),
        if (actionLabel != null) ...[
          const SizedBox(height: 32),
          SizedBox(
            height: 62,
            child: FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 21),
              label: Text(
                actionLabel!,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: _background,
                padding: const EdgeInsets.symmetric(horizontal: 25),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.onPressed,
    required this.background,
    required this.foreground,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final Color background;
  final Color foreground;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(17),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 55,
            height: 55,
            child: Icon(icon, color: foreground, size: 24),
          ),
        ),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({
    required this.selectedIndex,
    required this.onChanged,
  });

  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onChanged,
      backgroundColor: const Color(0xFF101D28),
      indicatorColor: Colors.transparent,
      height: 74,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Beranda',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'Transaksi',
        ),
      ],
    );
  }
}

String formatRupiah(int value) {
  final isNegative = value < 0;
  final digits = value.abs().toString();
  final chunks = <String>[];
  for (var end = digits.length; end > 0; end -= 3) {
    final start = (end - 3).clamp(0, end);
    chunks.insert(0, digits.substring(start, end));
  }
  return '${isNegative ? '-' : ''}Rp ${chunks.join('.')}';
}

String formatDate(DateTime date) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}