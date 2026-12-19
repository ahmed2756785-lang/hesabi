import 'package:flutter/material.dart';

import '../services/app_settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _shop = TextEditingController();
  bool _autoSms = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _shop.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final name = await AppSettings.shopName();
    final auto = await AppSettings.autoSms();
    if (!mounted) return;
    setState(() {
      _shop.text = name;
      _autoSms = auto;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final name = _shop.text.trim();
    await AppSettings.save(
      shopName: name.isEmpty ? AppSettings.defaultShopName : name,
      autoSms: _autoSms,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _shop,
                  decoration: const InputDecoration(
                    labelText: 'اسم المحل (يظهر في الرسائل)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: _autoSms,
                  onChanged: (v) => setState(() => _autoSms = v),
                  title: const Text('إرسال رسالة تلقائياً عند التسديد'),
                  subtitle: const Text(
                    'على أندرويد يتم الإرسال مباشرة بعد الصلاحية. '
                    'على iOS يتم فتح تطبيق الرسائل بالنص جاهزاً.',
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _save,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('حفظ'),
                  ),
                ),
              ],
            ),
    );
  }
}
