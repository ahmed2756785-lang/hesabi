import 'package:flutter/material.dart';

import '../services/voice_parser.dart';

/// Shows every amount spoken in one sentence, one row each, so they can be
/// corrected before being saved as separate entries.
/// Returns the confirmed rows, or null if cancelled.
Future<List<VoiceLine>?> confirmVoiceLines(
  BuildContext context, {
  required String title,
  required List<VoiceLine> lines,
  required bool isDebt,
}) {
  return showDialog<List<VoiceLine>>(
    context: context,
    builder: (_) => _VoiceLinesDialog(
      title: title,
      lines: lines,
      isDebt: isDebt,
    ),
  );
}

String _plain(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

class _Row {
  final TextEditingController amount;
  final TextEditingController item;

  _Row(VoiceLine line)
      : amount = TextEditingController(text: _plain(line.amount)),
        item = TextEditingController(text: line.item);

  void dispose() {
    amount.dispose();
    item.dispose();
  }
}

class _VoiceLinesDialog extends StatefulWidget {
  final String title;
  final List<VoiceLine> lines;
  final bool isDebt;

  const _VoiceLinesDialog({
    required this.title,
    required this.lines,
    required this.isDebt,
  });

  @override
  State<_VoiceLinesDialog> createState() => _VoiceLinesDialogState();
}

class _VoiceLinesDialogState extends State<_VoiceLinesDialog> {
  late final List<_Row> _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rows = widget.lines.map((l) => _Row(l)).toList();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() => _rows.add(_Row(const VoiceLine(0, ''))));
  }

  void _removeRow(int index) {
    setState(() {
      _rows.removeAt(index).dispose();
    });
  }

  void _save() {
    final out = <VoiceLine>[];
    for (final r in _rows) {
      final amount = double.tryParse(
        VoiceParser.normalize(r.amount.text).replaceAll(',', '').trim(),
      );
      if (amount == null || amount <= 0) {
        setState(() => _error = 'أدخل مبلغاً صحيحاً أكبر من صفر في كل سطر');
        return;
      }
      out.add(VoiceLine(amount, r.item.text.trim()));
    }
    if (out.isEmpty) return;
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _rows.length; i++) _rowWidget(i),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة سطر'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _rows.isEmpty ? null : _save,
          child: Text('حفظ الكل (${_rows.length})'),
        ),
      ],
    );
  }

  Widget _rowWidget(int i) {
    final row = _rows[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              controller: row.amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'المبلغ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (widget.isDebt) ...[
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: TextField(
                controller: row.item,
                decoration: const InputDecoration(
                  labelText: 'الصنف',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'حذف السطر',
            onPressed: _rows.length > 1 ? () => _removeRow(i) : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
