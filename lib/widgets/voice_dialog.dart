import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Listens in Arabic and returns the final text (editable by the user),
/// or null if cancelled.
Future<String?> showVoiceDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _VoiceDialog(),
  );
}

class _VoiceDialog extends StatefulWidget {
  const _VoiceDialog();

  @override
  State<_VoiceDialog> createState() => _VoiceDialogState();
}

class _VoiceDialogState extends State<_VoiceDialog> {
  final _speech = SpeechToText();
  final _controller = TextEditingController();
  bool _available = false;
  bool _listening = false;
  String? _localeId;
  String _status = 'جاري تجهيز الميكروفون...';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _speech.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _available = await _speech.initialize(
        onError: (_) => _setStatus(
          'تعذر التعرف على الصوت، حاول مرة أخرى',
          listening: false,
        ),
        onStatus: (s) {
          if (s == 'done' || s == 'notListening') {
            _setStatus(
              'انتهى الاستماع. عدّل النص إن لزم ثم اضغط تأكيد',
              listening: false,
            );
          }
        },
      );

      if (!_available) {
        _setStatus('التعرف على الصوت غير متاح على هذا الجهاز');
        return;
      }

      final locales = await _speech.locales();
      final arabic = locales.where((l) => l.localeId.startsWith('ar'));
      _localeId = arabic.isEmpty ? null : arabic.first.localeId;
      await _start();
    } catch (_) {
      _setStatus('تعذر تشغيل الميكروفون، تحقق من الصلاحيات');
    }
  }

  void _setStatus(String text, {bool? listening}) {
    if (!mounted) return;
    setState(() {
      _status = text;
      if (listening != null) _listening = listening;
    });
  }

  Future<void> _start() async {
    if (!_available) return;
    _setStatus('تحدث الآن...', listening: true);
    await _speech.listen(
      localeId: _localeId,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (result) {
        if (!mounted) return;
        _controller.text = result.recognizedWords;
        _controller.selection =
            TextSelection.collapsed(offset: _controller.text.length);
      },
    );
  }

  Future<void> _stop() async {
    await _speech.stop();
    _setStatus('تم إيقاف الاستماع', listening: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('إدخال بالصوت'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor:
                _listening ? Colors.red : theme.colorScheme.primary,
            child: Icon(
              _listening ? Icons.mic : Icons.mic_none,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _status,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'النص المسموع (يمكنك تعديله)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'مثال: "أحمد علي دين 5000 قماش" أو "سداد محمد 2000"',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        if (_listening)
          TextButton(onPressed: _stop, child: const Text('إيقاف'))
        else
          TextButton(
            onPressed: _available ? _start : null,
            child: const Text('إعادة'),
          ),
        FilledButton(
          onPressed: () {
            final text = _controller.text.trim();
            Navigator.pop(context, text.isEmpty ? null : text);
          },
          child: const Text('تأكيد'),
        ),
      ],
    );
  }
}
