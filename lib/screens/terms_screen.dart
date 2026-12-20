import 'package:flutter/material.dart';

import '../services/app_settings.dart';

/// Terms of use. On first launch the owner must accept them before the app
/// opens. From settings the screen only shows the text.
class TermsScreen extends StatefulWidget {
  /// Set on first launch. When null the screen is read-only.
  final VoidCallback? onAccepted;

  const TermsScreen({super.key, this.onAccepted});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  bool _agreed = false;
  bool _saving = false;

  Future<void> _accept() async {
    setState(() => _saving = true);
    await AppSettings.acceptTerms();
    if (!mounted) return;
    widget.onAccepted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final needsAccept = widget.onAccepted != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('شروط الاستخدام'),
        automaticallyImplyLeading: !needsAccept,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'قبل استخدام التطبيق، اقرأ الشروط التالية بعناية.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < _clauses.length; i++)
                    _clause(theme, i + 1, _clauses[i]),
                  const SizedBox(height: 8),
                  Text(_contact, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (needsAccept)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _agreed,
                      onChanged: (v) => setState(() => _agreed = v ?? false),
                      title: const Text(
                        'قرأت الشروط وأوافق عليها، وأتحمل مسؤولية استخدام التطبيق بنفسي.',
                      ),
                    ),
                    const SizedBox(height: 4),
                    FilledButton(
                      onPressed: _agreed && !_saving ? _accept : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('متابعة'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _clause(ThemeData theme, int n, _Clause c) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$n. ${c.title}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(c.body, style: theme.textTheme.bodyMedium),
          ],
        ),
      );
}

class _Clause {
  final String title;
  final String body;

  const _Clause(this.title, this.body);
}

const _clauses = <_Clause>[
  _Clause(
    'طبيعة التطبيق',
    'حسابي أداة مساعدة لتنظيم ديون العملاء ومدفوعاتهم وكشوف حساباتهم. '
        'وهو لا يُعد دليلاً محاسبياً أو قانونياً، ولا يغني عن الدفاتر أو السجلات أو المستندات الرسمية.',
  ),
  _Clause(
    'الاستخدام على مسؤوليتك',
    'تستخدم التطبيق على مسؤوليتك الخاصة وحدك. أنت المسؤول عن دقة كل ما تدخله من أسماء وأرقام هواتف ومبالغ وأصناف وتواريخ.',
  ),
  _Clause(
    'إخلاء المسؤولية',
    'لا يتحمل المطوّر أي مسؤولية عن خسارة مالية أو ضرر أو نزاع مع عملائك ينتج عن استخدام التطبيق، أو عن أخطاء في البيانات، أو عن تعذّر الاستخدام.',
  ),
  _Clause(
    'حفظ البيانات والنسخ الاحتياطي',
    'تُحفظ البيانات على جهازك فقط ولا تُرفع إلى أي خادم. فقدان الجهاز أو حذف التطبيق أو تلف الذاكرة قد يؤدي إلى فقدان البيانات نهائياً. '
        'أنت مسؤول عن أخذ نسخ احتياطية دورية من الإعدادات وحفظها في مكان آمن. المطوّر لا يستطيع استعادة البيانات.',
  ),
  _Clause(
    'الرسائل النصية',
    'إرسال الرسائل يعتمد على شبكة الاتصال وشركة الاتصالات وصلاحيات الجهاز. لا يضمن التطبيق وصول الرسالة إلى العميل أو قراءته لها. '
        'أنت مسؤول عن محتوى الرسائل التي تُرسل باسم محلك.',
  ),
  _Clause(
    'الإدخال بالصوت',
    'التعرف على الكلام قد يخطئ في الأسماء أو الأرقام. راجع دائماً المبلغ والاسم والصنف قبل الحفظ.',
  ),
  _Clause(
    'الأمان',
    'أنت مسؤول عن حماية جهازك ورمز القفل. ولا يتحمل المطوّر مسؤولية الوصول غير المصرح به إلى بياناتك بسبب إهمال منك، أو اختراق جهازك.',
  ),
  _Clause(
    'بيانات العملاء',
    'أنت مسؤول عن الحصول على موافقة عملائك على تسجيل بياناتهم والتواصل معهم، وعن الالتزام بالقوانين المعمول بها في بلدك.',
  ),
  _Clause(
    'التحديثات',
    'يحق للمطوّر تعديل التطبيق أو إيقافه أو تعديل هذه الشروط في أي وقت، وتسري التعديلات بعد عرضها في التطبيق.',
  ),
  _Clause(
    'التطبيق كما هو',
    'يُقدَّم التطبيق "كما هو" دون أي ضمانات صريحة أو ضمنية.',
  ),
  _Clause(
    'الموافقة',
    'باستخدامك التطبيق أو الموافقة عليه، فإنك تقر بأنك قرأت هذه الشروط وفهمتها، وتقبل استخدام التطبيق على مسؤوليتك الخاصة.',
  ),
];

const _contact = 'للتواصل مع المطوّر: أحمد علي الأحرق - 730591304';
