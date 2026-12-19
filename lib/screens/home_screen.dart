import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database.dart';
import '../services/voice_parser.dart';
import '../utils/format.dart';
import '../widgets/app_logo.dart';
import '../widgets/customer_form.dart';
import '../widgets/voice_dialog.dart';
import 'customer_screen.dart';
import 'settings_screen.dart';

enum _Filter { all, debtors, settled, credit }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = AppDatabase.instance;
  final _search = TextEditingController();
  List<CustomerSummary> _items = [];
  bool _loading = true;
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _db.customerSummaries(query: _search.text.trim());
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  List<CustomerSummary> get _visible => _items.where((s) {
        switch (_filter) {
          case _Filter.all:
            return true;
          case _Filter.debtors:
            return s.balance > 0.005;
          case _Filter.settled:
            return s.balance.abs() <= 0.005;
          case _Filter.credit:
            return s.balance < -0.005;
        }
      }).toList();

  Future<void> _open(int customerId, {ParsedVoiceEntry? prefill}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CustomerScreen(customerId: customerId, voicePrefill: prefill),
      ),
    );
    await _load();
  }

  Future<void> _addCustomer() async {
    final id = await showCustomerForm(context);
    if (id == null || !mounted) return;
    await _load();
    if (!mounted) return;
    await _open(id);
  }

  /// Voice quick entry: "أحمد دين 5000 قماش" opens that customer's entry
  /// form pre-filled. Offers to create the customer if unknown.
  Future<void> _voiceEntry() async {
    final text = await showVoiceDialog(context);
    if (text == null || !mounted) return;

    final all = await _db.customerSummaries();
    if (!mounted) return;

    final parsed = VoiceParser.parse(
      text,
      customers: all.map((s) => s.customer).toList(),
    );
    if (parsed.customerName.isEmpty) {
      _snack('لم يتم التعرف على اسم العميل، حاول مرة أخرى');
      return;
    }

    int? customerId = parsed.matchedCustomer?.id;
    if (customerId == null) {
      final create = await _confirmCreate(parsed.customerName);
      if (!create || !mounted) return;
      customerId = await showCustomerForm(
        context,
        prefillName: parsed.customerName,
      );
      if (customerId == null || !mounted) return;
      await _load();
    }

    if (!mounted) return;
    await _open(customerId, prefill: parsed);
  }

  Future<bool> _confirmCreate(String name) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('العميل "$name" غير موجود. هل تريد إنشاءه الآن؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إنشاء'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final totalReceivable = _items.fold<double>(
      0,
      (sum, s) => s.balance > 0 ? sum + s.balance : sum,
    );
    final debtors = _items.where((s) => s.balance > 0.005).length;
    final visible = _visible;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 28),
            SizedBox(width: 8),
            Text('حسابي'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'الإعدادات',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              await _load();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _summaryCard(totalReceivable, debtors),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'بحث بالاسم أو رقم الهاتف',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Wrap(
              spacing: 8,
              children: [
                _chip(_Filter.all, 'الكل'),
                _chip(_Filter.debtors, 'مدينون'),
                _chip(_Filter.settled, 'مسددون'),
                _chip(_Filter.credit, 'رصيد دائن'),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: visible.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 120),
                              Center(
                                child: Text(
                                  _items.isEmpty
                                      ? 'لا يوجد عملاء. أضف عميلاً جديداً للبدء'
                                      : 'لا يوجد عملاء في هذا التصنيف',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding:
                                const EdgeInsets.fromLTRB(16, 4, 16, 100),
                            itemCount: visible.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) => _customerTile(visible[i]),
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'voice',
            tooltip: 'إدخال دين بالصوت',
            onPressed: _voiceEntry,
            child: const Icon(Icons.mic),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'add',
            onPressed: _addCustomer,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('عميل جديد'),
          ),
        ],
      ),
    );
  }

  Widget _chip(_Filter f, String label) => ChoiceChip(
        label: Text(label),
        selected: _filter == f,
        onSelected: (_) => setState(() => _filter = f),
      );

  Widget _summaryCard(double total, int debtors) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('إجمالي المستحقات', style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    formatMoney(total),
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                Text(
                  '$debtors',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text('عميل مدين', style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _customerTile(CustomerSummary s) {
    final c = s.customer;
    final owes = s.balance > 0.005;
    final credit = s.balance < -0.005;
    final color = owes
        ? Colors.red.shade700
        : credit
            ? Colors.blue.shade700
            : Colors.green.shade700;
    final label = owes
        ? 'دين'
        : credit
            ? 'رصيد دائن'
            : 'مسدد';

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _open(c.id!),
        leading: CircleAvatar(
          child: Text(c.name.isEmpty ? '?' : c.name.substring(0, 1)),
        ),
        title: Text(
          c.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(c.phone.isEmpty ? 'بدون رقم' : c.phone),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatMoney(s.balance.abs()),
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }
}
