import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database.dart';
import '../services/voice_parser.dart';
import '../utils/format.dart';
import '../widgets/voice_dialog.dart';
import '../widgets/voice_lines_dialog.dart';

/// Add/edit a debt or payment. Returns the saved entry, or null if cancelled.
Future<LedgerEntry?> showEntrySheet(
  BuildContext context, {
  required Customer customer,
  required double currentBalance,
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
      currentBalance: currentBalance,
      existing: existing,
      prefill: prefill,
      initialType: initialType,
    ),
  );
}

class _EntrySheet extends StatefulWidget {
  final Customer customer;
  final double currentBalance;
  final LedgerEntry? existing;
  final ParsedVoiceEntry? prefill;
  final EntryType? initialType;

  const _EntrySheet({
    required this.customer,
    required this.currentBalance,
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
  final _item = TextEditingController();
  final _note = TextEditingController();
  List<String> _recentItems = [];
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final p = widget.prefill;
    _type = e?.type ?? p?.type ?? widget.initialType ?? EntryType.debt;
    _date = e?.date ?? DateTime.now();

    if (e != null) {
      _amount.text = _plain(e.amount);
      _item.text = e.item;
      _note.text = e.note;
    } else if (p != null) {
      final pa = p.amount;
      if (pa != null) _amount.text = _plain(pa);
      // Words left over from a voice sentence go to the item for debts,
      // and to the note for payments.
      if (_type == EntryType.debt) {
        _item.text = p.note;
      } else {
        _note.text = p.note;
      }
    }

    AppDatabase.instance.recentItems().then((list) {
      if (mounted) setState(() => _recentItems = list);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _item.dispose();
    _note.dispose();
    super.dispose();
  }

  String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double? _parsedAmount() => double.tryParse(
        VoiceParser.normalize(_amount.text).replaceAll(',', '').trim(),
      );

  Future<void> _voice() async {
    final text = await showVoiceDialog(context);
    if (text == null || !mounted) return;

    final parsed = VoiceParser.parse(text, customers: [widget.customer]);
    if (parsed.lines.length > 1) {
      await _saveVoiceLines(parsed);
      return;
    }
    setState(() {
      _type = parsed.type;
      final pa = parsed.amount;
      if (pa != null) _amount.text = _plain(pa);
      if (parsed.note.isNotEmpty) {
        if (_type == EntryType.debt) {
          _item.text = parsed.note;
        } else {
          _note.text = parsed.note;
        }
      }
      _error = pa == null ? 'لم يتم العثور على مبلغ في الكلام' : null;
    });
  }

  /// Several amounts in one sentence: review them, then save each one as its
  /// own entry. Closes the sheet with the total, so the caller can send the
  /// payment confirmation for the whole amount.
  Future<void> _saveVoiceLines(ParsedVoiceEntry parsed) async {
    final isDebt = parsed.type == EntryType.debt;
    final rows = await confirmVoiceLines(
      context,
      title: isDebt ? 'عمليات دين متعددة' : 'دفعات متعددة',
      lines: parsed.lines,
      isDebt: isDebt,
    );
    if (rows == null || rows.isEmpty || !mounted) return;

    var total = 0.0;
    for (final r in rows) {
      total += r.amount;
      await AppDatabase.instance.saveEntry(LedgerEntry(
        customerId: widget.customer.id!,
        type: parsed.type,
        amount: double.parse(r.amount.toStringAsFixed(2)),
        item: isDebt ? r.item : '',
        date: _date,
      ));
    }
    if (!mounted) return;
    Navigator.pop(
      context,
      LedgerEntry(
        customerId: widget.customer.id!,
        type: parsed.type,
        amount: double.parse(total.toStringAsFixed(2)),
        date: _date,
      ),
    );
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
    final amount = _parsedAmount();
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
      item: _type == EntryType.debt ? _item.text.trim() : '',
      note: _note.text.trim(),
      date: _date,
    );
    await AppDatabase.instance.saveEntry(entry);
    if (mounted) Navigator.pop(context, entry);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amount = _parsedAmount();
    final overpaying = !_isEdit &&
        _type == EntryType.payment &&
        amount != null &&
        widget.currentBalance > 0.005 &&
        amount > widget.currentBalance + 0.005;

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
              _isEdit
                  ? 'تعديل العملية'
                  : 'عملية جديدة - ${widget.customer.name}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (!_isEdit) ...[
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
              autofocus: !_isEdit,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'المبلغ',
                suffixText: kCurrencyLabel,
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
            ),
            if (overpaying) ...[
              const SizedBox(height: 8),
              Text(
                'المبلغ أكبر من المتبقي (${formatMoney(widget.currentBalance)})، '
                'وسيُسجَّل الفرق رصيداً دائناً للعميل.',
                style: TextStyle(color: Colors.blue.shade700, fontSize: 12),
              ),
            ],
            if (_type == EntryType.debt) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _item,
                decoration: const InputDecoration(
                  labelText: 'اسم الصنف (مثال: زيت، سكر، قماش)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_recentItems.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _recentItems
                      .take(10)
                      .map((i) => ActionChip(
                            label: Text(i),
                            onPressed: () => setState(() => _item.text = i),
                          ))
                      .toList(),
                ),
              ],
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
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
                child: Text(_isEdit ? 'حفظ التعديل' : 'حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
