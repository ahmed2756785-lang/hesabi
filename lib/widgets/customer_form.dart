import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database.dart';
import '../services/voice_parser.dart';

/// Add/edit customer dialog. Returns the saved customer id, or null if cancelled.
Future<int?> showCustomerForm(
  BuildContext context, {
  Customer? existing,
  String? prefillName,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) =>
        _CustomerForm(existing: existing, prefillName: prefillName),
  );
}

class _CustomerForm extends StatefulWidget {
  final Customer? existing;
  final String? prefillName;

  const _CustomerForm({this.existing, this.prefillName});

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: widget.existing?.name ?? widget.prefillName ?? '',
    );
    _phone = TextEditingController(text: widget.existing?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    final customer = Customer(
      id: widget.existing?.id,
      name: _name.text.trim(),
      phone: VoiceParser.normalize(_phone.text).replaceAll(RegExp(r'[^\d+]'), ''),
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );
    final id = await AppDatabase.instance.saveCustomer(customer);
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'تعديل بيانات العميل' : 'عميل جديد'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم العميل'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'الاسم مطلوب' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف (لإرسال الرسائل)',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final digits = VoiceParser.normalize(v).replaceAll(RegExp(r'\D'), '');
                return digits.length < 7 ? 'رقم غير صحيح' : null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
