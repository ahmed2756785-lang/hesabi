import '../models/models.dart';

/// Result of turning a spoken/typed sentence into a ledger entry.
class ParsedVoiceEntry {
  final String customerName;
  final Customer? matchedCustomer;
  final double? amount;
  final EntryType type;
  final String note;
  final String transcript;

  const ParsedVoiceEntry({
    required this.customerName,
    required this.matchedCustomer,
    required this.amount,
    required this.type,
    required this.note,
    required this.transcript,
  });
}

/// Parses Arabic sentences such as:
///   "أحمد علي دين ٥٠٠٠ قماش"
///   "سداد من محمد 2000"
///   "دين على خالد الحربي 3 الف"
class VoiceParser {
  VoiceParser._();

  static const _paymentWords = {
    'سداد', 'سدد', 'سددت', 'تسديد', 'دفع', 'دفعه', 'دفعة', 'دفعت',
    'استلمت', 'استلام', 'قبضت', 'قبض',
  };
  static const _debtWords = {
    'دين', 'ديون', 'سلف', 'سلفه', 'سلفة', 'اخذ', 'أخذ', 'اخد', 'شراء',
    'اشترى', 'عليه', 'عليها',
  };
  static const _thousandWords = {'الف', 'ألف', 'آلاف', 'الاف', 'ألاف'};
  static const _fillerWords = {
    'للعميل', 'العميل', 'عميل', 'من', 'على', 'عند', 'ب', 'بمبلغ', 'مبلغ',
    'الى', 'إلى', 'ل', 'و', 'ريال', 'ريالات', 'جنيه', 'دينار', 'ليره',
    'ليرة', 'يمني', 'يمنية', 'قيمة', 'بقيمة', 'فلوس', 'دولار', 'لي', 'له',
  };

  static final Set<String> _noise = {
    ..._paymentWords,
    ..._debtWords,
    ..._thousandWords,
    ..._fillerWords,
  };

  /// Converts Arabic/Persian digits to ASCII and removes thousands separators.
  static String normalize(String input) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
    var s = input;
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(arabicDigits[i], '$i').replaceAll(easternDigits[i], '$i');
    }
    s = s
        .replaceAll('٫', '.')
        .replaceAll('٬', ',')
        .replaceAll('،', ' ');
    s = s.replaceAllMapped(
        RegExp(r'(\d),(?=\d{3}(?!\d))'), (m) => m[1]!);
    return s;
  }

  /// Normalizes an Arabic name for comparison (hamza, taa marbuta, diacritics, case).
  static String normalizeName(String input) => normalize(input)
      .replaceAll(RegExp('[\u064B-\u065F]'), '')
      .replaceAll(RegExp('[إأآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[.,:;!?؟"()«»\-]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();

  static ParsedVoiceEntry parse(
    String transcript, {
    List<Customer> customers = const [],
  }) {
    // Isolate digit runs so "5000ريال" becomes separate tokens.
    final spaced = normalize(transcript).replaceAllMapped(
      RegExp(r'\d+(?:\.\d+)?'),
      (m) => ' ${m[0]} ',
    );
    final tokens = spaced
        .split(RegExp(r'\s+'))
        .map((t) => t.replaceAll(RegExp(r'[^\p{L}\p{N}.]', unicode: true), ''))
        .where((t) => t.isNotEmpty)
        .toList();

    final type = _detectType(tokens);
    final amount = _detectAmount(tokens);

    // 1) A known customer mentioned anywhere in the sentence wins (longest name).
    final haystack = ' ${normalizeName(spaced)} ';
    Customer? matched;
    for (final c in customers) {
      final n = normalizeName(c.name);
      if (n.isEmpty || !haystack.contains(' $n ')) continue;
      if (matched == null || n.length > normalizeName(matched.name).length) {
        matched = c;
      }
    }

    // 2) Otherwise take the first run of name-like words (up to 3).
    final nameTokens = <String>[];
    if (matched == null) {
      for (final t in tokens) {
        if (_isNoise(t)) {
          if (nameTokens.isNotEmpty) break;
          continue;
        }
        nameTokens.add(t);
        if (nameTokens.length == 3) break;
      }
    }

    final nameSource = matched?.name ?? nameTokens.join(' ');
    final nameWords = normalizeName(nameSource)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toSet();

    final note = tokens
        .where((t) => !_isNoise(t) && !nameWords.contains(normalizeName(t)))
        .join(' ');

    return ParsedVoiceEntry(
      customerName: nameSource,
      matchedCustomer: matched,
      amount: amount,
      type: type,
      note: note,
      transcript: transcript,
    );
  }

  static EntryType _detectType(List<String> tokens) =>
      tokens.any(_paymentWords.contains)
          ? EntryType.payment
          : EntryType.debt;

  static double? _detectAmount(List<String> tokens) {
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (!_isNumber(t)) continue;
      var value = double.parse(t);
      if (i + 1 < tokens.length && _thousandWords.contains(tokens[i + 1])) {
        value *= 1000;
      }
      return value;
    }
    return null;
  }

  static bool _isNumber(String t) => RegExp(r'^\d+(\.\d+)?$').hasMatch(t);

  static bool _hasLetters(String t) =>
      RegExp(r'\p{L}', unicode: true).hasMatch(t);

  static bool _isNoise(String t) =>
      _isNumber(t) ||
      RegExp(r'\d').hasMatch(t) ||
      !_hasLetters(t) ||
      _noise.contains(t);
}
