import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_lock.dart';

const _pinLength = 4;

/// Asks for a new 4-digit PIN, entered twice. Returns it, or null if cancelled.
Future<String?> showNewPinDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _NewPinDialog(),
  );
}

/// Asks for the current PIN. Returns true only if it is correct.
Future<bool> confirmCurrentPin(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => const _VerifyPinDialog(),
  );
  return ok ?? false;
}

class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog();

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final a = _first.text;
    final b = _second.text;
    if (a.length != _pinLength) {
      setState(() => _error = 'أدخل $_pinLength أرقام');
      return;
    }
    if (a != b) {
      setState(() => _error = 'الرمزان غير متطابقين');
      return;
    }
    Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('رمز الدخول الجديد'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _first,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: _pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'الرمز (4 أرقام)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _second,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: _pinLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'تأكيد الرمز',
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('حفظ')),
      ],
    );
  }
}

class _VerifyPinDialog extends StatefulWidget {
  const _VerifyPinDialog();

  @override
  State<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends State<_VerifyPinDialog> {
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await AppLock.verifyPin(_pin.text);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _error = 'الرمز الحالي غير صحيح';
        _pin.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('أدخل الرمز الحالي'),
      content: TextField(
        controller: _pin,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: _pinLength,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'الرمز',
          counterText: '',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('تأكيد')),
      ],
    );
  }
}
