import '../models/models.dart';

/// One amount with the item spoken with it, e.g. "200 بيض".
class VoiceLine {
  final double amount;
  final String item;

  const VoiceLine(this.amount, this.item);
}

/// Result of turning a spoken/typed sentence into ledger entries.
class ParsedVoiceEntry {
  final String customerName;
  final Customer? matchedCustomer;

  /// The first amount found, or null if no amount was spoken.
  final double? amount;
  final EntryType type;

  /// Item (debts) or note (payments) of the first amount, or the leftover words.
  final String note;
  final String transcript;

  /// Every amount with its item, in the order they were spoken.
  final List<VoiceLine> lines;

  const ParsedVoiceEntry({
    required this.customerName,
    required this.matchedCustomer,
    required this.amount,
    required this.type,
    required this.note,
    required this.transcript,
    this.lines = const [],
  });
}

enum _Kind { num, hund, scale, conj, word, skip }

class _Word {
  final double value;
  final _Kind kind;

  const _Word(this.value, this.kind);
}

class _Tok {
  final String text;
  final String key;
  final _Kind kind;
  final double value;
  final bool digit;

  const _Tok(this.text, this.key, this.kind, this.value, {this.digit = false});
}

class _Phrase {
  final int start;
  final int end;
  final double value;

  const _Phrase(this.start, this.end, this.value);
}

/// Running value of a spoken number such as "خمسة وعشرين ألف".
class _Acc {
  double total = 0;
  double cur = 0;

  void apply(_Tok t) {
    if (t.kind == _Kind.scale) {
      total += (cur == 0 ? 1 : cur) * t.value;
      cur = 0;
    } else if (t.kind == _Kind.hund && t.value == 100 && cur >= 1 && cur <= 9) {
      // "خمس مية" = 500
      cur *= 100;
    } else {
      cur += t.value;
    }
  }

  double get value => total + cur;
}

/// Parses Arabic sentences such as:
///   "أحمد علي دين ٥٠٠٠ قماش"
///   "سداد من محمد 2000"
///   "دين على خالد 3 الف"
///   "أقله عشرة ألف حق رز"
///   "200بيض و200روتي"  (two lines: 200 بيض and 200 روتي)
class VoiceParser {
  VoiceParser._();

  /// Number words, keyed by their spelling (normalized below).
  static const _rawWords = <String, _Word>{
    'واحد': _Word(1, _Kind.num),
    'واحدة': _Word(1, _Kind.num),
    'احد': _Word(1, _Kind.num),
    'اثنان': _Word(2, _Kind.num),
    'اثنين': _Word(2, _Kind.num),
    'اثنتان': _Word(2, _Kind.num),
    'اثنتين': _Word(2, _Kind.num),
    'ثلاثة': _Word(3, _Kind.num),
    'ثلاث': _Word(3, _Kind.num),
    'أربعة': _Word(4, _Kind.num),
    'أربع': _Word(4, _Kind.num),
    'خمسة': _Word(5, _Kind.num),
    'خمس': _Word(5, _Kind.num),
    'ستة': _Word(6, _Kind.num),
    'ست': _Word(6, _Kind.num),
    'سبعة': _Word(7, _Kind.num),
    'سبع': _Word(7, _Kind.num),
    'ثمانية': _Word(8, _Kind.num),
    'ثماني': _Word(8, _Kind.num),
    'ثمان': _Word(8, _Kind.num),
    'تسعة': _Word(9, _Kind.num),
    'تسع': _Word(9, _Kind.num),
    'عشرة': _Word(10, _Kind.num),
    'عشر': _Word(10, _Kind.num),
    'عشرون': _Word(20, _Kind.num),
    'عشرين': _Word(20, _Kind.num),
    'ثلاثون': _Word(30, _Kind.num),
    'ثلاثين': _Word(30, _Kind.num),
    'أربعون': _Word(40, _Kind.num),
    'أربعين': _Word(40, _Kind.num),
    'خمسون': _Word(50, _Kind.num),
    'خمسين': _Word(50, _Kind.num),
    'ستون': _Word(60, _Kind.num),
    'ستين': _Word(60, _Kind.num),
    'سبعون': _Word(70, _Kind.num),
    'سبعين': _Word(70, _Kind.num),
    'ثمانون': _Word(80, _Kind.num),
    'ثمانين': _Word(80, _Kind.num),
    'تسعون': _Word(90, _Kind.num),
    'تسعين': _Word(90, _Kind.num),
    'مائة': _Word(100, _Kind.hund),
    'مئة': _Word(100, _Kind.hund),
    'مية': _Word(100, _Kind.hund),
    'مئتين': _Word(200, _Kind.hund),
    'مائتين': _Word(200, _Kind.hund),
    'ميتين': _Word(200, _Kind.hund),
    'مايتين': _Word(200, _Kind.hund),
    'ثلاثمائة': _Word(300, _Kind.hund),
    'ثلاثمية': _Word(300, _Kind.hund),
    'اربعمائة': _Word(400, _Kind.hund),
    'اربعمية': _Word(400, _Kind.hund),
    'خمسمائة': _Word(500, _Kind.hund),
    'خمسمية': _Word(500, _Kind.hund),
    'ستمائة': _Word(600, _Kind.hund),
    'ستمية': _Word(600, _Kind.hund),
    'سبعمائة': _Word(700, _Kind.hund),
    'سبعمية': _Word(700, _Kind.hund),
    'ثمانمائة': _Word(800, _Kind.hund),
    'ثمنمية': _Word(800, _Kind.hund),
    'تسعمائة': _Word(900, _Kind.hund),
    'تسعمية': _Word(900, _Kind.hund),
    'ألف': _Word(1000, _Kind.scale),
    'آلاف': _Word(1000, _Kind.scale),
    'ألفين': _Word(2000, _Kind.num),
    'ألفان': _Word(2000, _Kind.num),
    'مليون': _Word(1000000, _Kind.scale),
    'ملايين': _Word(1000000, _Kind.scale),
    'مليونين': _Word(2000000, _Kind.num),
  };

  static final Map<String, _Word> _words = {
    for (final e in _rawWords.entries) normalizeName(e.key): e.value,
  };

  static const _paymentRaw = <String>{
    'سداد', 'سدد', 'سددت', 'تسديد', 'دفع', 'دفعه', 'دفعة', 'دفعت',
    'استلمت', 'استلام', 'قبضت', 'قبض',
  };

  /// Words that carry no name or item: type words and fillers.
  /// Compared as typed (not normalized), so "على" and "علي" stay distinct.
  static const _skipRaw = <String>{
    'سداد', 'سدد', 'سددت', 'تسديد', 'دفع', 'دفعه', 'دفعة', 'دفعت',
    'استلمت', 'استلام', 'قبضت', 'قبض',
    'دين', 'ديون', 'سلف', 'سلفه', 'سلفة', 'اخذ', 'أخذ', 'اخد', 'شراء',
    'اشترى', 'عليه', 'عليها',
    'للعميل', 'العميل', 'عميل', 'من', 'على', 'عند', 'ب', 'بمبلغ', 'مبلغ',
    'الى', 'إلى', 'ل', 'ريال', 'ريالات', 'جنيه', 'دينار', 'ليره', 'ليرة',
    'يمني', 'يمنية', 'قيمة', 'بقيمة', 'فلوس', 'دولار', 'لي', 'له',
    'اقله', 'أقله', 'حق', 'حقه', 'حقت', 'حقها', 'حقي',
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
    final toks = _tokenize(transcript);
    final type = toks.any((t) => _paymentRaw.contains(t.text))
        ? EntryType.payment
        : EntryType.debt;

    // 1) A known customer mentioned anywhere in the sentence wins (longest name).
    final spacedText = normalize(transcript).replaceAllMapped(
      RegExp(r'\d+(?:\.\d+)?'),
      (m) => ' ${m[0]} ',
    );
    final haystack = ' ${normalizeName(spacedText)} ';
    Customer? matched;
    for (final c in customers) {
      final n = normalizeName(c.name);
      if (n.isEmpty || !haystack.contains(' $n ')) continue;
      if (matched == null || n.length > normalizeName(matched.name).length) {
        matched = c;
      }
    }

    // Token positions that belong to the customer's name, not to an item.
    final ignored = <int>{};
    final String nameSource;
    if (matched != null) {
      final nameWords = normalizeName(matched.name).split(' ').toSet();
      for (var i = 0; i < toks.length; i++) {
        if (toks[i].kind == _Kind.word &&
            nameWords.contains(normalizeName(toks[i].text))) {
          ignored.add(i);
        }
      }
      nameSource = matched.name;
    } else {
      // 2) Otherwise the name is the first run of up to 3 words, before any amount.
      final picked = <String>[];
      for (var i = 0; i < toks.length && picked.length < 3; i++) {
        final t = toks[i];
        if (t.kind == _Kind.word) {
          picked.add(t.text);
          ignored.add(i);
        } else if (t.kind == _Kind.skip || t.kind == _Kind.conj) {
          if (picked.isNotEmpty) break;
        } else {
          break;
        }
      }
      nameSource = picked.join(' ');
    }

    final phrases = _phrases(toks);
    final lines = <VoiceLine>[];
    for (var m = 0; m < phrases.length; m++) {
      final ph = phrases[m];
      final to = m + 1 < phrases.length ? phrases[m + 1].start : toks.length;
      var words = _wordsIn(toks, ph.end, to, ignored);
      if (words.isEmpty && m == 0) {
        words = _wordsIn(toks, 0, ph.start, ignored);
      }
      lines.add(VoiceLine(ph.value, words.join(' ')));
    }

    final note = lines.isEmpty
        ? _wordsIn(toks, 0, toks.length, ignored).join(' ')
        : lines.first.item;

    return ParsedVoiceEntry(
      customerName: nameSource,
      matchedCustomer: matched,
      amount: lines.isEmpty ? null : lines.first.amount,
      type: type,
      note: note,
      transcript: transcript,
      lines: lines,
    );
  }

  static List<_Tok> _tokenize(String transcript) {
    // Isolate digit runs so "5000ريال" and "200بيض" become separate tokens.
    final spaced = normalize(transcript).replaceAllMapped(
      RegExp(r'\d+(?:\.\d+)?'),
      (m) => ' ${m[0]} ',
    );
    final out = <_Tok>[];
    for (final raw in spaced.split(RegExp(r'\s+'))) {
      final cleaned = raw.replaceAll(RegExp(r'[^\p{L}\p{N}.]', unicode: true), '');
      if (cleaned.isEmpty) continue;

      if (_isNumber(cleaned)) {
        out.add(_Tok(cleaned, cleaned, _Kind.num, double.parse(cleaned),
            digit: true));
        continue;
      }

      final w = cleaned.replaceAll('.', '');
      if (w.isEmpty) continue;
      if (w == 'و') {
        out.add(const _Tok('و', 'و', _Kind.conj, 0));
        continue;
      }

      final key = normalizeName(w);
      final known = _words[key];
      if (known != null) {
        out.add(_Tok(w, key, known.kind, known.value));
        continue;
      }

      // "وعشرين" = و + عشرين
      if (w.length > 2 && w.startsWith('و')) {
        final tail = _words[normalizeName(w.substring(1))];
        if (tail != null) {
          out.add(const _Tok('و', 'و', _Kind.conj, 0));
          out.add(_Tok(w.substring(1), normalizeName(w.substring(1)),
              tail.kind, tail.value));
          continue;
        }
      }

      final kind = _skipRaw.contains(w) || _paymentRaw.contains(w)
          ? _Kind.skip
          : _Kind.word;
      out.add(_Tok(w, key, kind, 0));
    }
    return out;
  }

  static bool _isNum(_Kind k) =>
      k == _Kind.num || k == _Kind.hund || k == _Kind.scale;

  /// Whether a number token continues the phrase right before it.
  static bool _canJoin(_Tok prev, _Tok cur) {
    if (cur.kind == _Kind.scale) return true; // "عشرة ألف", "3 الف"
    if (cur.kind == _Kind.hund && prev.kind == _Kind.num && prev.value < 10) {
      return true; // "خمس مية"
    }
    return !prev.digit &&
        !cur.digit &&
        prev.kind == _Kind.num &&
        prev.value < 10 &&
        cur.kind == _Kind.num &&
        cur.value >= 10 &&
        cur.value < 100; // "خمسة عشر"
  }

  /// Whether "و" between two numbers keeps them in one phrase.
  static bool _conjJoins(_Tok prev, _Tok next) {
    final prevOk = prev.kind == _Kind.scale ||
        (!prev.digit && (prev.kind == _Kind.num || prev.kind == _Kind.hund));
    return prevOk && _isNum(next.kind);
  }

  static List<_Phrase> _phrases(List<_Tok> toks) {
    final out = <_Phrase>[];
    final n = toks.length;
    var i = 0;
    while (i < n) {
      if (!_isNum(toks[i].kind)) {
        i++;
        continue;
      }
      final acc = _Acc()..apply(toks[i]);
      var p = i;
      var k = i + 1;
      while (k < n) {
        if (k == p + 1 && _isNum(toks[k].kind) && _canJoin(toks[p], toks[k])) {
          acc.apply(toks[k]);
          p = k;
          k++;
        } else if (k == p + 1 &&
            toks[k].kind == _Kind.conj &&
            k + 1 < n &&
            _conjJoins(toks[p], toks[k + 1])) {
          k++; // skip the "و", the number is handled next
        } else if (k == p + 2 &&
            _isNum(toks[k].kind) &&
            toks[p + 1].kind == _Kind.conj &&
            _conjJoins(toks[p], toks[k])) {
          acc.apply(toks[k]);
          p = k;
          k++;
        } else {
          break;
        }
      }
      out.add(_Phrase(i, p + 1, acc.value));
      i = p + 1;
    }
    return out;
  }

  static List<String> _wordsIn(
    List<_Tok> toks,
    int from,
    int to,
    Set<int> ignored,
  ) {
    final words = <String>[];
    for (var i = from; i < to; i++) {
      if (toks[i].kind == _Kind.word && !ignored.contains(i)) {
        words.add(toks[i].text);
      }
    }
    return words;
  }

  static bool _isNumber(String t) => RegExp(r'^\d+(\.\d+)?$').hasMatch(t);
}
