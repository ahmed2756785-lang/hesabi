import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_lock.dart';
import '../services/app_settings.dart';
import '../services/backup_service.dart';
import '../services/badges.dart';
import '../widgets/app_logo.dart';
import '../widgets/pin_dialogs.dart';
import 'badge_unlock_screen.dart';
import 'terms_screen.dart';

const _appVersion = '1.4.0';
const _developerName = 'أحمد علي الأحرق';
const _developerPhone = '730591304';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _shop = TextEditingController();
  bool _autoSms = true;
  String _smsMode = 'direct';
  bool _pinEnabled = false;
  bool _biometric = false;
  bool _biometricAvailable = false;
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
    final mode = await AppSettings.smsMode();
    final pin = await AppLock.isEnabled();
    final bio = await AppLock.biometricEnabled();
    final bioAvailable = await AppLock.biometricAvailable();
    if (!mounted) return;
    setState(() {
      _shop.text = name;
      _autoSms = auto;
      _smsMode = mode;
      _pinEnabled = pin;
      _biometric = bio;
      _biometricAvailable = bioAvailable;
      _loading = false;
    });
  }

  Future<void> _saveShop() async {
    final name = _shop.text.trim();
    await AppSettings.save(
      shopName: name.isEmpty ? AppSettings.defaultShopName : name,
      autoSms: _autoSms,
      smsMode: _smsMode,
    );
    _snack('تم حفظ الإعدادات');
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _togglePin(bool on) async {
    if (on) {
      final pin = await showNewPinDialog(context);
      if (pin == null) return;
      await AppLock.setPin(pin);
      if (!mounted) return;
      setState(() => _pinEnabled = true);
      _snack('تم تفعيل قفل التطبيق');
    } else {
      final ok = await confirmCurrentPin(context);
      if (!ok) return;
      await AppLock.disable();
      if (!mounted) return;
      setState(() {
        _pinEnabled = false;
        _biometric = false;
      });
      _snack('تم إيقاف قفل التطبيق');
    }
  }

  Future<void> _changePin() async {
    final ok = await confirmCurrentPin(context);
    if (!ok || !mounted) return;
    final pin = await showNewPinDialog(context);
    if (pin == null) return;
    await AppLock.setPin(pin);
    _snack('تم تغيير الرمز');
  }

  Future<void> _toggleBiometric(bool on) async {
    if (on) {
      final ok = await AppLock.authenticateWithBiometrics();
      if (!ok) return;
    }
    await AppLock.setBiometricEnabled(on);
    if (!mounted) return;
    setState(() => _biometric = on);
  }

  Future<void> _backup() async {
    try {
      await BackupService.share();
      if (mounted) {
        await showEarnedBadges(context, BadgeTrigger.backupExported);
      }
    } catch (e) {
      _snack('تعذر إنشاء النسخة الاحتياطية: $e');
    }
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: const Text(
          'سيتم حذف كل البيانات الحالية في التطبيق واستبدالها بمحتوى الملف المختار. '
          'لا يمكن التراجع عن ذلك. هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final count = await BackupService.pickAndRestore();
      if (count == null) return;
      _snack('تمت استعادة $count عميل');
    } catch (e) {
      final text = e is FormatException ? e.message : '$e';
      _snack('تعذرت الاستعادة: $text');
    }
  }

  Future<void> _call() async {
    await launchUrl(Uri(scheme: 'tel', path: _developerPhone));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const AppLogo(size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('حسابي',
                                  style: theme.textTheme.titleLarge),
                              Text('الإصدار $_appVersion',
                                  style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _sectionTitle('المحل'),
                TextField(
                  controller: _shop,
                  decoration: const InputDecoration(
                    labelText: 'اسم المحل (يظهر في الرسائل)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _autoSms,
                  onChanged: (v) => setState(() => _autoSms = v),
                  title: const Text('إرسال رسالة تلقائياً عند التسديد'),
                  subtitle: const Text(
                    'على أندرويد يتم الإرسال مباشرة بعد منح الصلاحية. '
                    'على iOS يتم فتح تطبيق الرسائل بالنص جاهزاً.',
                  ),
                ),
                const SizedBox(height: 16),
                Text('طريقة إرسال الرسائل', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'direct',
                      label: Text('إرسال مباشر'),
                      icon: Icon(Icons.send_outlined),
                    ),
                    ButtonSegment(
                      value: 'composer',
                      label: Text('تطبيق الرسائل'),
                      icon: Icon(Icons.sms_outlined),
                    ),
                  ],
                  selected: {_smsMode},
                  onSelectionChanged: (s) => setState(() => _smsMode = s.first),
                ),
                const SizedBox(height: 8),
                Text(
                  _smsMode == 'direct'
                      ? 'يرسل التطبيق الرسالة بنفسه. وقد لا تظهر في مجلد "المرسلة" في تطبيق الرسائل، بحسب إصدار أندرويد وهاتفك.'
                      : 'يفتح التطبيق تطبيق الرسائل والنص جاهز، فتضغط إرسال، وتظهر الرسالة في تطبيق الرسائل بوضوح. يتابع التطبيق حالتها في سجل الرسائل.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saveShop,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('حفظ إعدادات المحل'),
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('الأمان والخصوصية'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _pinEnabled,
                  onChanged: _togglePin,
                  title: const Text('قفل التطبيق برمز PIN'),
                  subtitle: const Text(
                    'يُطلب الرمز عند فتح التطبيق وعند العودة إليه. '
                    'بعد 5 محاولات خاطئة يتوقف الإدخال مؤقتاً.',
                  ),
                ),
                if (_pinEnabled) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.password_outlined),
                    title: const Text('تغيير الرمز'),
                    onTap: _changePin,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _biometric,
                    onChanged:
                        _biometricAvailable ? _toggleBiometric : null,
                    title: const Text('فتح بالبصمة أو التعرف على الوجه'),
                    subtitle: Text(
                      _biometricAvailable
                          ? 'يمكنك فتح التطبيق بالبصمة بدل الرمز.'
                          : 'غير متوفر على هذا الجهاز أو لم تُضف بصمة بعد.',
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                _sectionTitle('النسخ الاحتياطي'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('إنشاء نسخة احتياطية ومشاركتها'),
                  subtitle: const Text(
                    'ملف واحد يحتوي كل العملاء، وكل حساب في قسم منفصل مع عملياته.',
                  ),
                  onTap: _backup,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.restore_outlined),
                  title: const Text('استعادة من نسخة احتياطية'),
                  subtitle: const Text(
                    'تستبدل كل البيانات الحالية بمحتوى الملف المختار.',
                  ),
                  onTap: _restore,
                ),
                const SizedBox(height: 24),
                _sectionTitle('شروط الاستخدام'),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.gavel_outlined),
                  title: const Text('اقرأ شروط الاستخدام'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TermsScreen()),
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('حقوق التطوير'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const AppLogo(size: 48),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'تطوير',
                                style: theme.textTheme.bodySmall,
                              ),
                              Text(
                                _developerName,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _developerPhone,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton.filled(
                          tooltip: 'اتصال',
                          onPressed: _call,
                          icon: const Icon(Icons.call),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
        ),
      );
}
