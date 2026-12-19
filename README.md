# حسابي — تطبيق إدارة الديون اليومية

تطبيق Flutter (أندرويد و iOS) لتسجيل ديون العملاء وتسديداتهم.

## المزايا

- سجل حساب خاص لكل عميل: الديون والتسديدات اليومية، مع الإجماليات والمتبقي.
- إدخال الديون والتسديدات بالصوت باللغة العربية، مع إمكانية تعديل النص قبل الحفظ.
- إدخال سريع من الشاشة الرئيسية: "أحمد علي دين 5000 قماش" يفتح حساب العميل مع تعبئة البيانات، ويعرض إنشاء العميل إن لم يكن موجوداً.
- تعديل وحذف أي عملية، وتعديل بيانات العميل.
- عند كل تسديد جديد: رسالة نصية للعميل تتضمن المبلغ المدفوع، وإجمالي الدين، والمتبقي (أو الرصيد الدائن).
- إرسال كشف حساب كامل للعميل بضغطة واحدة.
- بحث بالاسم أو الهاتف، وإجمالي المستحقات على جميع العملاء.
- التخزين محلي على الجهاز (SQLite)، لا يحتاج إنترنت للعمل.

## التشغيل

> ملاحظة: لم يتم تجميع المشروع أو تشغيله في هذه البيئة، لأن Flutter SDK غير مثبت هنا ولا يمكن تحميل الحزم. اتبع الخطوات التالية وشغّل `flutter analyze` و `flutter test` للتحقق.

```bash
flutter create --org com.example --project-name hesabi hesabi_app
cd hesabi_app
# انسخ pubspec.yaml و lib/ و test/ من هذا المجلد واستبدل الموجود
flutter pub get
flutter analyze
flutter test
flutter run
```

### إعدادات أندرويد

في `android/app/src/main/AndroidManifest.xml` أضف داخل `<manifest>` قبل `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.RECORD_AUDIO" />
<uses-permission android:name="android.permission.SEND_SMS" />

<queries>
    <intent>
        <action android:name="android.speech.RecognitionService" />
    </intent>
    <intent>
        <action android:name="android.intent.action.SENDTO" />
        <data android:scheme="sms" />
    </intent>
</queries>
```

في `android/app/build.gradle` تأكد أن `minSdkVersion` لا يقل عن 21.

### إعدادات iOS

في `ios/Runner/Info.plist` أضف:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>لتسجيل الديون والتسديدات بالصوت</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>لتحويل كلامك إلى نص لتسجيل الديون</string>
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>sms</string>
</array>
```

## ملاحظات مهمة

- **الإرسال التلقائي للرسائل** يعمل مباشرة على أندرويد بعد منح صلاحية SMS. نظام iOS لا يسمح للتطبيقات بالإرسال الصامت، لذلك يتم فتح تطبيق الرسائل بالنص جاهزاً ويضغط المستخدم "إرسال".
- **التعرف على الصوت** يعتمد على خدمة التعرف في الجهاز؛ الأرقام تُفهم غالباً بشكل أفضل عند نطقها كأرقام (5000) من نطقها كحروف. حقل النص المسموع قابل للتعديل قبل التأكيد.
- **تحليل الجملة الصوتية** (`lib/services/voice_parser.dart`) يتعرف على: الاسم، المبلغ (مع كلمة "الف")، نوع العملية (دين/سداد)، والبيان. يمكن توسيع قوائم الكلمات بسهولة.
- **العملة** محددة كثابت `kCurrencyLabel` في `lib/utils/format.dart` (الافتراضي "ريال").
- **حزمة الرسائل** `telephony` قد تختلف واجهتها حسب الإصدار؛ إذا ظهر خطأ في `sendSms` راجع وثائق الإصدار المثبت.
- **أرقام الإصدارات** في `pubspec.yaml` تقريبية؛ استخدم الإصدارات التي يقترحها `flutter pub add` إن تعارضت.

## البنية

```
lib/
  main.dart                  نقطة الدخول والثيم والترجمة العربية
  models/models.dart         Customer, LedgerEntry, CustomerSummary
  services/
    database.dart            قاعدة SQLite وكل الاستعلامات والإجماليات
    voice_parser.dart        تحليل الجملة الصوتية ومطابقة العميل
    sms_service.dart         نصوص الرسائل والإرسال
    app_settings.dart        اسم المحل وتفعيل الرسائل التلقائية
  utils/format.dart          تنسيق المبالغ والتواريخ
  widgets/
    voice_dialog.dart        نافذة الاستماع للصوت
    customer_form.dart       إضافة/تعديل عميل
  screens/
    home_screen.dart         قائمة العملاء والإجماليات
    customer_screen.dart     حساب العميل وعملياته
    entry_sheet.dart         إضافة/تعديل دين أو سداد
    settings_screen.dart     الإعدادات
test/voice_parser_test.dart  اختبارات تحليل الصوت
```
