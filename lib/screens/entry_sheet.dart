import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database.dart';
import '../services/voice_parser.dart';
import '../utils/format.dart';
import '../widgets/voice_dialog.dart';

/// Add/edit a debt or payment. Returns the saved entry, or null if cancelled.
Future<LedgerEntry?> showEntrySheet(
  BuildContext context, {
  required Customer customer,
  LedgerEntry? existing,
  ParsedVoiceEntry? prefill,
  EntryType? initialType,
}) {
  return showModalBottomSheet<LedgerEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EntrySheet(
      customer: customer,
      existing: existing,
      prefill: prefill,
      initialType: initialType,
    ),
  );
}

class _EntrySheet extends StatefulWidget {
  final Customer customer;
  final LedgerEntry? existing;
  final ParsedVoiceEntry? prefill;
  final EntryType? initialType;

  const _EntrySheet({
    required this.customer,
    this.existing,
    this.prefill,
    this.initialType,
  });

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late EntryType _type;
  late DateTime _date;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final p = widget.prefill;
    _type = e?.type ?? p?.type ?? widget.initialType ?? EntryType.debt;
    _date = e?.date ?? DateTime.now();

    if (e != null) {
      _amount.text = _plain(e.amount);
      _note.text = e.note;
    } else if (p != null) {
      final pa = p.amount;
      if (pa != null) _amount.text = _plain(pa);
      _note.text = p.note;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Future<void> _voice() async {
    final text = await showVoiceDialog(context);
    if (text == null || !mounted) return;

    final parsed = VoiceParser.parse(text, customers: [widget.customer]);
    setState(() {
      _type = parsed.type;
      final pa = parsed.amount;
      if (pa != null) _amount.text = _plain(pa);
      if (parsed.note.isNotEmpty) _note.text = parsed.note;
      _error = pa == null ? 'لم يتم العثور على مبلغ في الكلام' : null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  Future<void> _save() async {
    final amount = double.tryParse(
      VoiceParser.normalize(_amount.text).replaceAll(',', '').trim(),
    );
    if (amount == null || amount <= 0) {
      setState(() => _error = 'أدخل مبلغاً صحيحاً أكبر من صفر');
      return;
    }

    setState(() => _saving = true);
    final entry = LedgerEntry(
      id: widget.existing?.id,
      customerId: widget.customer.id!,
      type: _type,
      amount: double.parse(amount.toStringAsFixed(2)),
      note: _note.text.trim(),
      date: _date,
    );
    await AppDatabase.instance.saveEntry(entry);
    if (mounted) Navigator.pop(context, entry);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isEdit ? 'تعديل العملية' : 'عملية جديدة - ${widget.customer.name}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (!isEdit) ...[
              OutlinedButton.icon(
                onPressed: _voice,
                icon: const Icon(Icons.mic),
                label: const Text('إدخال بالصوت'),
              ),
              const SizedBox(height: 12),
            ],
            SegmentedButton<EntryType>(
              segments: const [
                ButtonSegment(
                  value: EntryType.debt,
                  label: Text('دين'),
                  icon: Icon(Icons.trending_up),
                ),
                ButtonSegment(
                  value: EntryType.payment,
                  label: Text('سداد'),
                  icon: Icon(Icons.payments_outlined),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              autofocus: !isEdit,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'المبلغ',
                suffixText: kCurrencyLabel,
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'البيان (مثال: قماش، مواد غذائية)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(formatDate(_date)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(isEdit ? 'حفظ التعديل' : 'حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
