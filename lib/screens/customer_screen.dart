import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_settings.dart';
import '../services/database.dart';
import '../services/sms_service.dart';
import '../services/voice_parser.dart';
import '../utils/format.dart';
import '../widgets/customer_form.dart';
import '../widgets/voice_dialog.dart';
import 'entry_sheet.dart';

class CustomerScreen extends StatefulWidget {
  final int customerId;

  /// Set when the entry was started by voice from the home screen.
  final ParsedVoiceEntry? voicePrefill;

  const CustomerScreen({
    super.key,
    required this.customerId,
    this.voicePrefill,
  });

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  final _db = AppDatabase.instance;
  CustomerSummary? _summary;
  List<LedgerEntry> _entries = [];
  bool _loading = true;
  ParsedVoiceEntry? _pendingPrefill;

  @override
  void initState() {
    super.initState();
    _pendingPrefill = widget.voicePrefill;
    _load();
  }

  Future<void> _load() async {
    final summaries =
        await _db.customerSummaries(customerId: widget.customerId);
    final entries = await _db.entriesFor(widget.customerId);
    if (!mounted) return;

    setState(() {
      _summary = summaries.isEmpty ? null : summaries.first;
      _entries = entries;
      _loading = false;
    });

    final prefill = _pendingPrefill;
    if (prefill != null && _summary != null) {
      _pendingPrefill = null;
      await _openSheet(prefill: prefill);
    }
  }

  Future<void> _openSheet({
    LedgerEntry? existing,
    ParsedVoiceEntry? prefill,
    EntryType? type,
  }) async {
    final s = _summary;
    if (s == null) return;

    final saved = await showEntrySheet(
      context,
      customer: s.customer,
      currentBalance: s.balance,
      existing: existing,
      prefill: prefill,
      initialType: type,
    );
    if (saved == null) return;

    await _load();

    // Automatic confirmation SMS only for NEW payments, never for edits.
    if (existing == null && saved.type == EntryType.payment) {
      if (await AppSettings.autoSms()) {
        await _sendPaymentSms(saved.amount);
      }
    }
  }

  Future<void> _sendPaymentSms(double paid) async {
    final s = _summary;
    if (s == null) return;
    if (s.customer.phone.isEmpty) {
      _snack('لا يوجد رقم هاتف لهذا العميل، أضفه من تعديل البيانات');
      return;
    }

    final message = SmsService.paymentMessage(
      shopName: await AppSettings.shopName(),
      customerName: s.customer.name,
      paid: paid,
      totalDebt: s.totalDebt,
      remaining: s.balance,
    );
    final sent =
        await SmsService.send(phone: s.customer.phone, message: message);
    _snack(sent
        ? 'تم إرسال رسالة التأكيد للعميل'
        : 'تم فتح تطبيق الرسائل لإرسال التأكيد');
  }

  Future<void> _sendStatement() async {
    final s = _summary;
    if (s == null) return;
    if (s.customer.phone.isEmpty) {
      _snack('لا يوجد رقم هاتف لهذا العميل');
      return;
    }
    final message = SmsService.balanceMessage(
      shopName: await AppSettings.shopName(),
      customerName: s.customer.name,
      totalDebt: s.totalDebt,
      totalPaid: s.totalPaid,
      balance: s.balance,
    );
    final sent =
        await SmsService.send(phone: s.customer.phone, message: message);
    _snack(sent
        ? 'تم إرسال كشف الحساب'
        : 'تم فتح تطبيق الرسائل لإرسال كشف الحساب');
  }

  Future<void> _voiceAdd() async {
    final s = _summary;
    if (s == null) return;
    final text = await showVoiceDialog(context);
    if (text == null || !mounted) return;

    final parsed = VoiceParser.parse(text, customers: [s.customer]);
    if (parsed.matchedCustomer == null && parsed.customerName.isNotEmpty) {
      _snack('الاسم المنطوق "${parsed.customerName}" لا يطابق هذا العميل');
    }
    await _openSheet(prefill: parsed);
  }

  Future<void> _deleteEntry(LedgerEntry e) async {
    final ok = await _confirm(
      'حذف العملية',
      'هل تريد حذف هذه العملية نهائياً؟ سيتغير رصيد العميل تبعاً لذلك.',
      'حذف',
    );
    if (!ok || e.id == null) return;
    await _db.deleteEntry(e.id!);
    await _load();
  }

  Future<void> _editCustomer() async {
    final s = _summary;
    if (s == null) return;
    final id = await showCustomerForm(context, existing: s.customer);
    if (id != null) await _load();
  }

  Future<void> _deleteCustomer() async {
    final s = _summary;
    if (s == null) return;
    final settled = s.balance.abs() <= 0.005;
    final ok = await _confirm(
      'حذف حساب العميل',
      settled
          ? 'سيتم حذف العميل وكل عملياته نهائياً.'
          : 'الحساب غير مسدد، والمتبقي ${formatMoney(s.balance)}. '
              'سيتم حذف الحساب وكل عملياته نهائياً رغم ذلك. هل أنت متأكد؟',
      'حذف',
    );
    if (!ok) return;
    await _db.deleteCustomer(widget.customerId);
    if (mounted) Navigator.pop(context);
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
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
    final s = _summary;
    return Scaffold(
      appBar: AppBar(
        title: Text(s?.customer.name ?? 'العميل'),
        actions: [
          if (s != null)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') {
                  _editCustomer();
                } else if (v == 'sms') {
                  _sendStatement();
                } else {
                  _deleteCustomer();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('تعديل الاسم والرقم')),
                PopupMenuItem(value: 'sms', child: Text('إرسال كشف الحساب')),
                PopupMenuItem(value: 'delete', child: Text('حذف الحساب')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? const Center(child: Text('العميل غير موجود'))
              : _body(s),
      bottomNavigationBar: s == null ? null : _actions(),
    );
  }

  Widget _body(CustomerSummary s) {
    final theme = Theme.of(context);
    final owes = s.balance > 0.005;
    final credit = s.balance < -0.005;
    final balanceColor = credit
        ? Colors.blue.shade700
        : owes
            ? Colors.red.shade700
            : Colors.green.shade700;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    s.customer.phone.isEmpty
                        ? 'بدون رقم هاتف'
                        : s.customer.phone,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _stat('إجمالي الدين', formatMoney(s.totalDebt),
                          Colors.red.shade700),
                      _stat('إجمالي المدفوع', formatMoney(s.totalPaid),
                          Colors.green.shade700),
                    ],
                  ),
                  const Divider(height: 24),
                  Text(
                    owes
                        ? 'المتبقي على العميل'
                        : credit
                            ? 'رصيد دائن للعميل'
                            : 'الحساب مسدد',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    formatMoney(s.balance.abs()),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: balanceColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _entries.isEmpty
              ? const Center(child: Text('لا توجد عمليات بعد'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: _entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _entryTile(_entries[i]),
                ),
        ),
      ],
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      );

  Widget _entryTile(LedgerEntry e) {
    final isDebt = e.type == EntryType.debt;
    final color = isDebt ? Colors.red.shade700 : Colors.green.shade700;
    final title = isDebt && e.item.isNotEmpty ? e.item : e.type.label;
    final subtitle = [
      formatDateTime(e.date),
      if (e.note.isNotEmpty) e.note,
    ].join('  •  ');

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _openSheet(existing: e),
        leading: CircleAvatar(
          backgroundColor: color.withAlpha(30),
          child: Icon(
            isDebt ? Icons.arrow_upward : Icons.arrow_downward,
            color: color,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatMoney(e.amount),
                  style: TextStyle(fontWeight: FontWeight.bold, color: color),
                ),
                Text(e.type.label,
                    style: TextStyle(fontSize: 11, color: color)),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'حذف',
              onPressed: () => _deleteEntry(e),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actions() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              IconButton.filledTonal(
                onPressed: _voiceAdd,
                icon: const Icon(Icons.mic),
                tooltip: 'إدخال بالصوت',
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                  ),
                  onPressed: () => _openSheet(type: EntryType.debt),
                  icon: const Icon(Icons.add),
                  label: const Text('دين جديد'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                  ),
                  onPressed: () => _openSheet(type: EntryType.payment),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('تسديد'),
                ),
              ),
            ],
          ),
        ),
      );
}
