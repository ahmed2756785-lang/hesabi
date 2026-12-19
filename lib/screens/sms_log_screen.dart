import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database.dart';
import '../services/sms_service.dart';
import '../utils/format.dart';
import '../widgets/sms_preview_dialog.dart';

class SmsLogScreen extends StatefulWidget {
  final int customerId;
  final String customerName;

  const SmsLogScreen({
    super.key,
    required this.customerId,
    required this.customerName,
  });

  @override
  State<SmsLogScreen> createState() => _SmsLogScreenState();
}

class _SmsLogScreenState extends State<SmsLogScreen> {
  List<SmsLogEntry> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items =
        await AppDatabase.instance.smsLog(customerId: widget.customerId);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _resend(SmsLogEntry e) async {
    final ok = await confirmSmsPreview(
      context,
      phone: e.phone,
      message: e.message,
    );
    if (!ok || !mounted) return;

    final outcome = await SmsService.sendAndLog(
      customerId: widget.customerId,
      phone: e.phone,
      message: e.message,
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(outcome.status == SmsStatus.failed
          ? 'فشلت إعادة الإرسال: ${outcome.error}'
          : 'تمت إعادة الإرسال'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('رسائل ${widget.customerName}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('لا توجد رسائل مرسلة لهذا العميل'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _tile(_items[i]),
                ),
    );
  }

  Widget _tile(SmsLogEntry e) {
    final theme = Theme.of(context);
    final color = _statusColor(e.status);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  label: Text(
                    _statusLabel(e.status),
                    style: TextStyle(color: color, fontSize: 12),
                  ),
                  side: BorderSide(color: color.withAlpha(120)),
                  backgroundColor: color.withAlpha(25),
                  visualDensity: VisualDensity.compact,
                ),
                const Spacer(),
                Text(formatDateTime(e.createdAt),
                    style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            Text(e.message, maxLines: 4, overflow: TextOverflow.ellipsis),
            if (e.error.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                e.error,
                style: TextStyle(color: Colors.red.shade700, fontSize: 12),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Text(e.phone, style: theme.textTheme.bodySmall),
                const Spacer(),
                if (e.status == SmsStatus.failed)
                  TextButton.icon(
                    onPressed: () => _resend(e),
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة الإرسال'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(String status) {
  if (status == SmsStatus.sending) return 'قيد الإرسال';
  if (status == SmsStatus.sent) return 'أُرسلت إلى الشبكة';
  if (status == SmsStatus.delivered) return 'تم التسليم';
  if (status == SmsStatus.manual) return 'فُتحت للإرسال';
  return 'فشل الإرسال';
}

Color _statusColor(String status) {
  if (status == SmsStatus.sending) return Colors.orange.shade800;
  if (status == SmsStatus.sent) return Colors.blue.shade700;
  if (status == SmsStatus.delivered) return Colors.green.shade700;
  if (status == SmsStatus.manual) return Colors.grey.shade700;
  return Colors.red.shade700;
}
