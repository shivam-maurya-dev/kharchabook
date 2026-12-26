/// Pure-Dart rule-based parser for voice / typed quick-add entries.
///
/// Understands Hindi (Devanagari + Hinglish), Gujarati (script +
/// romanised) and English: amounts in digits or words (dedh sau = 150,
/// dhai sau = 250, sadhe teen hazar = 3500), category keywords, entry
/// type (expense / income / transfer / udhaar diya / liya / wapas),
/// person names, dates (aaj / kal / parso) and wallets (cash / UPI /
/// card / bank / user wallet names). Multiple entries in one sentence:
/// "chai 40 aur auto 120" -> 2 drafts. No amount is ever guessed: a
/// draft with amount == null is returned for manual entry in preview.
enum VoiceEntryType { expense, income, transfer, udhaarDiya, udhaarLiya, udhaarWapas }

class VoiceDraft {
  double? amount;
  VoiceEntryType type;
  String category;
  String parsedCategory; // category the parser chose (learning diff)
  String wallet;
  String toWallet;
  DateTime date;
  String person;
  String note;
  String keyword; // word that decided the category (learning key)
  bool amountFromWords;
  bool categoryGuessed;
  bool dateInferred;
  String segment;
  VoiceDraft({
    this.amount,
    this.type = VoiceEntryType.expense,
    this.category = 'Other',
    this.parsedCategory = '',
    this.wallet = '',
    this.toWallet = '',
    required this.date,
    this.person = '',
    this.note = '',
    this.keyword = '',
    this.amountFromWords = false,
    this.categoryGuessed = false,
    this.dateInferred = false,
    this.segment = '',
  });
}

class _AmountSpan {
  final int start; // token index
  final int end; // exclusive
  final double value;
  final bool fromWords;
  const _AmountSpan(this.start, this.end, this.value, this.fromWords);
}

class VoiceParser {
  // ---------- number words ----------
  static const _hindiRoman =
      'ek do teen chaar paanch chhah saat aath nau das gyarah barah terah '
      'chaudah pandrah solah satrah atharah unnees bees ikkees baees teees '
      'chaubees pachchees chhabbees sattaees athaaees untees tees iktees '
      'battees taintees chauntees paintees chhattees saintees arrees untaalees '
      'chaalees iktaalees bayaalees taintaalees chavaalees paintaalees '
      'chhiyaalees saintaalees artaalees unchaas pachaas ikyaavan baavan '
      'tirpan chauvan pachpan chhappan sataavan athaavan unsath saath '
      'iksath baasath tirsath chaunsath painsath chhiyaasath sarsath '
      'arsath unhattar sattar ikhattar bahattar tihattar chauhattar '
      'pachhattar chhihattar sathattar athhattar unaasi assi ikyaasi '
      'bayaasi tiraasi chauraasi pachaasi chhiyaasi sataasi athaasi '
      'navaasi nabbe ikyaanve baanve tiraanve chauraanve pachaanve '
      'chhiyaanve sataanve athaanve ninyaanve';
  static const _english =
      'one two three four five six seven eight nine ten eleven twelve '
      'thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty';
  static const _englishTens =
      'twenty thirty forty fifty sixty seventy eighty ninety';

  static final Map<String, double> _small = _buildSmall();
  static Map<String, double> _buildSmall() {
    final m = <String, double>{};
    final hi = _hindiRoman.split(' ');
    for (var i = 0; i < hi.length; i++) {
      m[hi[i]] = (i + 1).toDouble();
    }
    // common spelling variants
    const variants = {
      'char': 4, 'panch': 5, 'chhe': 6, 'chhah': 6, 'sat': 7, 'ath': 8,
      'gyara': 11, 'bara': 12, 'tera': 13, 'chauda': 14, 'pandra': 15,
      'sola': 16, 'satra': 17, 'athara': 18, 'unnees': 19, 'bees': 20,
      'tees': 30, 'chalis': 40, 'chaalis': 40, 'pachas': 50, 'sath': 60,
      'sattar': 70, 'assi': 80, 'nabbe': 90, 'ninyanve': 99,
      // Gujarati romanised
      'be': 2, 'tran': 3, 'chha': 6, 'nav': 9, 'agiyar': 11, 'ter': 13,
      'chaud': 14, 'pandar': 15, 'sol': 16, 'sattar_g': 70, 'vees': 20,
      'trees': 30, 'chaalees_g': 40, 'saith': 60, 'siteer': 70,
      'ensi': 80, 'nevu': 90, 'baso': 200, 'transo': 300, 'charso': 400,
      'panso': 500, 'chhaso': 600, 'satso': 700, 'aathso': 800,
      'navso': 900, 'dodhso': 150, 'adhiso': 250,
      // fractions as standalone smalls
      'dedh': 1.5, 'dhai': 2.5, 'adhai': 2.5, 'dodh': 1.5, 'adhi': 2.5,
      'ડેઢ': 1.5, 'અઢી': 2.5, 'डेढ़': 1.5, 'ढाई': 2.5,
      'બસો': 200, 'ત્રણસો': 300, 'ચારસો': 400, 'પાંસો': 500,
      'છસો': 600, 'સાતસો': 700, 'આઠસો': 800, 'નવસો': 900,
      'દોઢસો': 150, 'અઢીસો': 250,
    };
    variants.forEach((k, v) => m[k.replaceAll('_g', '')] = v.toDouble());
    m['sattar'] = 70;
    m['chaalees'] = 40;
    final en = _english.split(' ');
    for (var i = 0; i < en.length; i++) {
      m[en[i]] = (i + 1).toDouble();
    }
    final tens = _englishTens.split(' ');
    for (var i = 0; i < tens.length; i++) {
      m[tens[i]] = (20 + i * 10).toDouble();
    }
    // Devanagari
    const dev = {
      'एक': 1, 'दो': 2, 'तीन': 3, 'चार': 4, 'पांच': 5, 'पाँच': 5,
      'छह': 6, 'सात': 7, 'आठ': 8, 'नौ': 9, 'दस': 10, 'ग्यारह': 11,
      'बारह': 12, 'तेरह': 13, 'चौदह': 14, 'पंद्रह': 15, 'सोलह': 16,
      'सत्रह': 17, 'अठारह': 18, 'उन्नीस': 19, 'बीस': 20, 'तीस': 30,
      'चालीस': 40, 'पचास': 50, 'साठ': 60, 'सत्तर': 70, 'अस्सी': 80,
      'नब्बे': 90,
    };
    dev.forEach((k, v) => m[k] = v.toDouble());
    // Gujarati script
    const guj = {
      'એક': 1, 'બે': 2, 'ત્રણ': 3, 'ચાર': 4, 'પાંચ': 5, 'છ': 6,
      'સાત': 7, 'આઠ': 8, 'નવ': 9, 'દસ': 10, 'અગિયાર': 11, 'બાર': 12,
      'તેર': 13, 'ચૌદ': 14, 'પંદર': 15, 'સોળ': 16, 'સત્તર': 17,
      'અઢાર': 18, 'ઓગણીસ': 19, 'વીસ': 20, 'ત્રીસ': 30, 'ચાલીસ': 40,
      'પચાસ': 50, 'સાઠ': 60, 'સિત્તેર': 70, 'એંસી': 80, 'નેવું': 90,
    };
    guj.forEach((k, v) => m[k] = v.toDouble());
    return m;
  }

  static const _scales = <String, double>{
    'sau': 100, 'so': 100, 'hundred': 100, 'सौ': 100, 'સો': 100,
    'hazar': 1000, 'hazaar': 1000, 'thousand': 1000, 'k': 1000,
    'हजार': 1000, 'હજાર': 1000,
    'lakh': 100000, 'lac': 100000, 'लाख': 100000, 'લાખ': 100000,
    'crore': 10000000, 'करोड़': 10000000, 'કરોડ': 10000000,
    'million': 1000000,
  };
  // sadhe X = X+0.5, sava X = X+0.25, paune X = X-0.25 (before a scale)
  static const _modifiers = <String, double>{
    'sadhe': 0.5, 'saadhe': 0.5, 'sada': 0.5, 'sadha': 0.5,
    'साढ़े': 0.5, 'સાડા': 0.5,
    'sava': 0.25, 'सवा': 0.25, 'સવા': 0.25,
    'paune': -0.25, 'पौने': -0.25, 'પોણા': -0.25, 'pona': -0.25,
  };
  static const _rupeeWords = {
    'rupaye', 'rupaya', 'rupees', 'rupee', 'rs', 'रुपये', 'रुपया',
    'રૂપિયા', 'રૂપિયો', 'rupiya', 'rupiyo',
  };

  // ---------- category dictionary ----------
  static const _categoryWords = <String, List<String>>{
    'Food': [
      'chai', 'chaay', 'tea', 'coffee', 'khana', 'khaana', 'lunch', 'dinner',
      'nashta', 'breakfast', 'sabzi', 'doodh', 'milk', 'kirana', 'grocery',
      'restaurant', 'hotel', 'zomato', 'swiggy', 'roti', 'dal', 'chawal',
      'paneer', 'pizza', 'burger', 'snacks', 'biscuit', 'fruit', 'phal',
      'mithaas', 'sweet', 'dhaba', 'canteen', 'tiffin', 'ચા', 'ખાવાનું',
      'દૂધ', 'શાક', 'चाय', 'खाना', 'दूध', 'सब्जी', 'नाश्ता', 'cha',
      'jamvanu', 'nasto', 'rotli',
    ],
    'Travel': [
      'auto', 'rickshaw', 'petrol', 'diesel', 'bus', 'metro', 'train',
      'uber', 'ola', 'rapido', 'parking', 'toll', 'taxi', 'cab', 'flight',
      'ticket', 'yatra', 'safar', 'bike', 'scooter', 'car service',
      'પેટ્રોલ', 'ઓટો', 'બસ', 'पेट्रोल', 'ऑटो', 'बस', 'ટિકિટ',
    ],
    'Rent': ['rent', 'kiraya', 'kirayu', 'bhadu', 'bhada', 'room rent',
      'કિરાયું', 'ભાડું', 'किराया'],
    'Bills': [
      'bijli', 'electricity', 'light bill', 'recharge', 'mobile recharge',
      'wifi', 'internet', 'broadband', 'gas bill', 'pani bill', 'water bill',
      'dth', 'bill', 'emi', 'loan emi', 'insurance premium', 'premium',
      'વી જળી', 'વીજળી', 'બિલ', 'बिजली', 'बिल', 'રિચાર્જ',
    ],
    'Shopping': [
      'kapde', 'kapda', 'shopping', 'amazon', 'flipkart', 'meesho', 'shoes',
      'joote', 'chappal', 'shirt', 'pant', 'saree', 'kurti', 'watch',
      'ghadi', 'mobile kharida', 'phone kharida', 'કપડાં', 'कपड़े', 'ખરીદી',
    ],
    'Health': [
      'dawai', 'dava', 'medicine', 'doctor', 'hospital', 'clinic', 'ilaaj',
      'test', 'lab test', 'medical', 'દવા', 'ડોક્ટર', 'दवाई', 'डॉक्टर',
      'અસ્પતાલ',
    ],
    'Education': [
      'fees', 'school fees', 'college fees', 'tuition', 'book', 'kitab',
      'course', 'class', 'exam fees', 'ફી', 'फीस', 'પુસ્તક',
    ],
    'Entertainment': [
      'movie', 'film', 'cinema', 'netflix', 'hotstar', 'prime video',
      'game', 'party', 'ghumne', 'picnic', 'ફિલ્મ', 'फिल्म',
    ],
    'Salary': ['salary', 'pagar', 'tankhwah', 'vetan', 'પગાર', 'સેલરી',
      'सैलरी', 'तनख्वाह', 'वेतन'],
    'Business': ['business', 'dukaan ki kamai', 'shop income', 'bikri',
      'sales', 'ધંધો', 'दुकान'],
    'Freelance': ['freelance', 'client payment', 'project payment', 'gig'],
  };

  static const _stop = {
    'aaj', 'kal', 'parso', 'today', 'yesterday', 'tomorrow', 'ka', 'ki',
    'ke', 'ko', 'se', 'me', 'mein', 'par', 'aur', 'ane', 'and', 'phir',
    'mera', 'meri', 'mujhe', 'maine', 'hai', 'hain', 'hua', 'hui', 'ho',
    'gaya', 'gayi', 'diya', 'diye', 'di', 'liya', 'liye', 'li', 'mila',
    'mili', 'mile', 'aaya', 'aayi', 'kharcha', 'kharch', 'expense',
    'spent', 'paid', 'pay', 'kiya', 'kiye', 'kar', 'karke', 'wala',
    'wali', 'per', 'the', 'a', 'an', 'of', 'for', 'to', 'in',
    'on', 'my', 'i', 'આજે', 'કાલે', 'आज', 'कल', 'પરમદિવસે', 'परसों',
    'udhaar', 'udhar', 'wapas', 'return', 'transfer', 'dala', 'daala',
    'nakhya', 'nakhaya', 'cash', 'upi', 'card', 'bank', 'gpay',
    'phonepe', 'paytm', 'bhim', 'nakad', 'rokda', 'rokad',
  };

  /// Normalise digits/scripts and spelling for parsing.
  static String normalize(String text) {
    var s = text.toLowerCase();
    const devDigits = '०१२३४५६७८९';
    const gujDigits = '૦૧૨૩૪૫૬૭૮૯';
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(devDigits[i], '$i').replaceAll(gujDigits[i], '$i');
    }
    s = s.replaceAll('₹', ' ');
    // 1,500 -> 1500 ; 500/- -> 500
    s = s.replaceAllMapped(
        RegExp(r'(\d),(\d)'), (m) => '${m[1]}${m[2]}');
    s = s.replaceAll('/-', ' ');
    // Protect decimal points (2.5k, 1.5 hazar) from punctuation removal.
    s = s.replaceAllMapped(
        RegExp(r'(\d)\.(\d)'), (m) => '${m[1]}\u0001${m[2]}');
    s = s.replaceAll(RegExp(r'[.!?;:"()\[\]]'), ' ');
    s = s.replaceAll('\u0001', '.');
    s = s.replaceAll(',', ' , ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<String> _tokens(String normalized) =>
      normalized.isEmpty ? [] : normalized.split(' ');

  /// Try to parse a word-number starting at token [i].
  /// Returns (value, endIndex, hasScale) or null.
  static (double, int, bool)? _wordNumber(List<String> t, int i) {
    var j = i;
    double? pendingMod;
    if (_modifiers.containsKey(t[j])) {
      pendingMod = _modifiers[t[j]];
      j++;
      if (j >= t.length) return null;
    }
    double total = 0;
    double? current;
    var hasScale = false;
    var consumed = false;
    while (j < t.length) {
      final tok = t[j];
      if (_small.containsKey(tok)) {
        var v = _small[tok]!;
        if (pendingMod != null) {
          v += pendingMod;
          pendingMod = null;
        }
        // "twenty five" style: tens then unit adds
        current = (current ?? 0) + v;
        consumed = true;
        j++;
      } else if (_scales.containsKey(tok)) {
        final scale = _scales[tok]!;
        // "sava sau" = 125, "paune sau" = 75 (modifier straight on scale)
        final base = current ?? (1 + (pendingMod ?? 0));
        pendingMod = null;
        total += base * scale;
        current = null;
        hasScale = true;
        consumed = true;
        j++;
        // continue for additive tail: do hazar paanch sau
      } else {
        break;
      }
    }
    if (!consumed || pendingMod != null) return null;
    final value = total + (current ?? 0);
    if (value <= 0) return null;
    return (value, j, hasScale);
  }

  static List<_AmountSpan> _amountSpans(List<String> t) {
    final spans = <_AmountSpan>[];
    final digitRe = RegExp(r'^(\d+(?:\.\d+)?)(k)?$');
    var i = 0;
    while (i < t.length) {
      final tok = t[i];
      // "3 din pehle" / "12 tarikh" are dates, not amounts
      final next = i + 1 < t.length ? t[i + 1] : '';
      if (digitRe.hasMatch(tok) &&
          next != 'din' && next != 'tarikh' && next != 'date') {
        final m = digitRe.firstMatch(tok)!;
        var v = double.parse(m.group(1)!);
        var end = i + 1;
        if (m.group(2) == 'k') {
          v *= 1000;
        } else if (end < t.length && _scales.containsKey(t[end])) {
          v *= _scales[t[end]]!;
          end++;
        }
        if (v > 0) spans.add(_AmountSpan(i, end, v, false));
        i = end;
        continue;
      }
      // "doston ke saath" = with friends, not 60; "so gaya" = slept
      if (tok == 'saath' && i > 0 && t[i - 1] == 'ke') {
        i++;
        continue;
      }
      if (tok == 'so' &&
          !(i + 1 < t.length && _rupeeWords.contains(t[i + 1]))) {
        i++;
        continue;
      }
      final wn = _wordNumber(t, i);
      if (wn != null) {
        final (value, end, hasScale) = wn;
        final after = end < t.length ? t[end] : '';
        final rupeeAfter = _rupeeWords.contains(after);
        // Bare small words (ek/do/teen...) are usually articles/counts,
        // accept only with scale, value >= 11, fraction, or rupee word.
        final isFraction = value % 1 != 0;
        if (hasScale || value >= 11 || isFraction || rupeeAfter) {
          spans.add(_AmountSpan(i, end, value, true));
          i = end;
          continue;
        }
      }
      i++;
    }
    return spans;
  }

  static bool _has(List<String> t, List<String> words) =>
      words.any((w) => w.contains(' ')
          ? ' ${t.join(' ')} '.contains(' $w ')
          : t.contains(w));

  static String _personBefore(List<String> t, List<String> markers) {
    for (var i = 1; i < t.length; i++) {
      if (markers.contains(t[i])) {
        final cand = t[i - 1];
        if (!_stop.contains(cand) &&
            !_small.containsKey(cand) &&
            double.tryParse(cand) == null &&
            cand.length > 1) {
          return cand[0].toUpperCase() + cand.substring(1);
        }
      }
    }
    return '';
  }

  static DateTime _date(List<String> t, DateTime now, void Function() mark) {
    final today = DateTime(now.year, now.month, now.day);
    final future = _has(t, ['dunga', 'karunga', 'hoga', 'tomorrow',
      'aavti', 'આવતી', 'कल दूंगा']);
    if (_has(t, ['gaikal', 'gai kal', 'yesterday', 'ગઈકાલે', 'કાલે થયો'])) {
      mark();
      return today.subtract(const Duration(days: 1));
    }
    if (_has(t, ['parso', 'परसों', 'પરમદિવસે', 'parmdivse'])) {
      mark();
      return today.add(Duration(days: future ? 2 : -2));
    }
    if (_has(t, ['kal', 'कल', 'કાલે', 'tomorrow'])) {
      mark();
      return today.add(Duration(days: future ? 1 : -1));
    }
    // "3 din pehle"
    for (var i = 0; i + 2 < t.length; i++) {
      if (t[i + 1] == 'din' && (t[i + 2] == 'pehle' || t[i + 2] == 'pehla')) {
        final n = double.tryParse(t[i]) ?? _small[t[i]];
        if (n != null) {
          mark();
          return today.subtract(Duration(days: n.toInt()));
        }
      }
    }
    // "12 tarikh"
    for (var i = 0; i + 1 < t.length; i++) {
      if (t[i + 1] == 'tarikh' || t[i + 1] == 'તારીખ') {
        final n = int.tryParse(t[i]);
        if (n != null && n >= 1 && n <= 31) {
          mark();
          var d = DateTime(now.year, now.month, n);
          if (d.isAfter(today)) d = DateTime(now.year, now.month - 1, n);
          return d;
        }
      }
    }
    return today;
  }

  static String _walletOf(List<String> t, List<String> wallets) {
    // user wallet name (longest first)
    final names = [...wallets]
      ..sort((a, b) => b.length.compareTo(a.length));
    final joined = ' ${t.join(' ')} ';
    for (final w in names) {
      if (w.isNotEmpty && joined.contains(' ${w.toLowerCase()} ')) return w;
    }
    String? type;
    if (_has(t, ['upi', 'gpay', 'google pay', 'phonepe', 'paytm', 'bhim'])) {
      type = 'UPI';
    } else if (_has(t, ['card', 'credit card', 'debit card'])) {
      type = 'Card';
    } else if (_has(t, ['bank', 'બેંક', 'बैंक'])) {
      type = 'Bank';
    } else if (_has(t, ['cash', 'nakad', 'rokda', 'rokad', 'રોકડા', 'नकद'])) {
      type = 'Cash';
    }
    if (type == null) return '';
    // prefer an actual wallet of that type/name
    for (final w in wallets) {
      if (w.toLowerCase() == type.toLowerCase()) return w;
    }
    return type;
  }

  static VoiceDraft _draftFor(
    List<String> seg,
    _AmountSpan? span,
    List<String> wallets,
    Map<String, String> learned,
    DateTime now,
  ) {
    final text = seg.join(' ');
    var inferred = false;
    final date = _date(seg, now, () => inferred = true);

    // ---- type ----
    final udhaarWord = _has(seg, ['udhaar', 'udhar', 'उधार', 'ઉધાર', 'loan']);
    final wapas = _has(seg, ['wapas', 'vaapas', 'return', 'વાપસ',
      'वापस', 'parat']);
    final gave = _has(seg, ['diya', 'diye', 'di', 'gave', 'lent', 'આપ્યા',
      'આપ્યું', 'दिए', 'दिया', 'aapya', 'aapyaa']);
    final took = _has(seg, ['liya', 'liye', 'li', 'took', 'borrowed', 'લીધા',
      'લીધું', 'लिए', 'लिया', 'lidha']);
    final got = _has(seg, ['mila', 'mili', 'mile', 'aaya', 'aayi', 'aaye',
      'received', 'મળ્યા', 'મળ્યું', 'मिला', 'मिली', 'malya']);
    VoiceEntryType type;
    var person = '';
    if (wapas && (gave || got || udhaarWord)) {
      type = VoiceEntryType.udhaarWapas;
      person = _personBefore(seg, ['ne', 'se', 'એ']);
    } else if (udhaarWord && took) {
      type = VoiceEntryType.udhaarLiya;
      person = _personBefore(seg, ['se', 'pasethi', 'पास से']);
    } else if (udhaarWord && (gave || _has(seg, ['ko']))) {
      type = VoiceEntryType.udhaarDiya;
      person = _personBefore(seg, ['ko', 'ને']);
    } else if (_has(seg, ['transfer', 'ट्रांसफर', 'ટ્રાન્સફર']) ||
        (_has(seg, ['dala', 'daala', 'nakhya', 'nakhaya', 'નાખ્યા']) &&
            _has(seg, ['bank', 'wallet', 'upi', 'cash']))) {
      type = VoiceEntryType.transfer;
    } else if (got ||
        _has(seg, ['salary', 'pagar', 'tankhwah', 'bonus', 'income',
          'kamai', 'પગાર', 'सैलरी', 'वेतन', 'jama hua', 'credit hua'])) {
      type = VoiceEntryType.income;
    } else {
      type = VoiceEntryType.expense;
    }

    // ---- category (learned first, then dictionary longest match) ----
    var category = '';
    var keyword = '';
    final joined = ' $text ';
    final learnedKeys = learned.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final k in learnedKeys) {
      if (k.isNotEmpty && joined.contains(' $k ')) {
        category = learned[k]!;
        keyword = k;
        break;
      }
    }
    if (category.isEmpty) {
      var bestLen = 0;
      _categoryWords.forEach((cat, words) {
        for (final w in words) {
          if (joined.contains(' $w ') && w.length > bestLen) {
            // income categories only for income, expense cats only expense-ish
            final incomeCat =
                cat == 'Salary' || cat == 'Business' || cat == 'Freelance';
            if (type == VoiceEntryType.income && !incomeCat) continue;
            if (type != VoiceEntryType.income && incomeCat) continue;
            category = cat;
            keyword = w;
            bestLen = w.length;
          }
        }
      });
    }
    var guessed = false;
    if (category.isEmpty) {
      guessed = true;
      category = type == VoiceEntryType.income ? 'Other Income' : 'Other';
    }

    // ---- wallet / transfer endpoints ----
    var wallet = _walletOf(seg, wallets);
    var toWallet = '';
    if (type == VoiceEntryType.transfer) {
      // "cash se bank me dala" / "bank se upi me transfer"
      final seIdx = seg.indexOf('se');
      if (seIdx > 0) {
        wallet = _walletOf(seg.sublist(0, seIdx + 1), wallets);
        toWallet = _walletOf(seg.sublist(seIdx + 1), wallets);
      }
      if (toWallet.isEmpty) toWallet = wallet;
      if (wallet.isEmpty) wallet = wallets.isNotEmpty ? wallets.first : 'Cash';
    }

    // ---- note: leftover descriptor words ----
    final noteWords = seg.where((w) =>
        !_stop.contains(w) &&
        !_rupeeWords.contains(w) &&
        w != ',' &&
        double.tryParse(w) == null).toList();
    var note = noteWords.join(' ').trim();
    if (note.length > 60) note = note.substring(0, 60);

    return VoiceDraft(
      amount: span?.value,
      type: type,
      category: category,
      parsedCategory: category,
      wallet: wallet,
      toWallet: toWallet,
      date: date,
      person: person,
      note: note,
      keyword: keyword.isNotEmpty
          ? keyword
          : (noteWords.isNotEmpty ? noteWords.first : ''),
      amountFromWords: span?.fromWords ?? false,
      categoryGuessed: guessed,
      dateInferred: inferred,
      segment: text,
    );
  }

  /// Parse [text] into drafts. [wallets] = user wallet names,
  /// [learned] = keyword -> category corrections from SQLite.
  static List<VoiceDraft> parse(
    String text, {
    List<String> wallets = const [],
    Map<String, String> learned = const {},
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final t = _tokens(normalize(text));
    if (t.isEmpty) return [];
    final spans = _amountSpans(t);
    if (spans.isEmpty) {
      // never guess an amount: one editable draft
      final seg = t.where((w) => w != ',').toList();
      return [_draftFor(seg, null, wallets, learned, at)];
    }
    // Build segments around amount spans. Words AFTER an amount belong
    // to that entry ("salary 10000 mili bank me", "rahul ko 500 udhaar
    // diye", "khana 300 gpay se"), so a segment extends past its amount
    // until the next entry begins: at a conjunction ("chai 40 aur auto
    // 120"), or at the first descriptor word of the next entry when
    // there is no conjunction ("chai 40 auto 120"). Trailing modifier
    // words (wallet / type / date markers) always stay with the
    // current entry.
    const conjunctions = {'aur', 'ane', 'and', 'phir', ','};
    const trailing = {
      'se', 'me', 'mein', 'ko', 'ne', 'ke', 'ka', 'ki', 'par',
      'udhaar', 'udhar', 'diye', 'diya', 'di', 'liye', 'liya', 'li',
      'wapas', 'mili', 'mila', 'mile', 'aaya', 'aayi', 'transfer',
      'dala', 'daala', 'kiya', 'kiye', 'hua', 'hai', 'kharcha',
      'cash', 'upi', 'card', 'bank', 'gpay', 'phonepe', 'paytm',
      'bhim', 'nakad', 'rokda', 'rokad', 'wallet', 'aaj', 'kal',
      'parso', 'rupaye', 'rupaya', 'rupees', 'rs',
    };
    final walletWords = {for (final w in wallets) w.toLowerCase()};
    bool isTrailing(String w) =>
        trailing.contains(w) || walletWords.contains(w) || _stop.contains(w);
    // Segment bounds [start, end) in token indices for each span.
    final starts = List<int>.filled(spans.length, 0);
    final ends = List<int>.filled(spans.length, t.length);
    for (var s = 0; s + 1 < spans.length; s++) {
      final gapStart = spans[s].end;
      final gapEnd = spans[s + 1].start;
      // Does the current entry already have a descriptor before its
      // amount? ("chai 40 ..." yes, "500 petrol ..." no)
      final hasDescriptor = [
        for (var i = starts[s]; i < spans[s].start; i++) t[i]
      ].any((w) => !isTrailing(w) && !conjunctions.contains(w));
      var split = gapEnd;
      var nextStart = gapEnd;
      var descriptorTaken = hasDescriptor;
      for (var i = gapStart; i < gapEnd; i++) {
        final w = t[i];
        if (conjunctions.contains(w)) {
          split = i;
          nextStart = i + 1;
          break;
        }
        if (isTrailing(w)) continue;
        if (!descriptorTaken) {
          // Amount-first entry: first descriptor after the amount is
          // this entry's ("500 petrol 200 khana").
          descriptorTaken = true;
          continue;
        }
        split = i;
        nextStart = i;
        break;
      }
      ends[s] = split;
      starts[s + 1] = nextStart;
    }
    final segments = <(List<String>, _AmountSpan)>[];
    for (var s = 0; s < spans.length; s++) {
      final span = spans[s];
      final segTokens = [
        for (var i = starts[s]; i < ends[s]; i++)
          if (i < span.start || i >= span.end) t[i],
      ];
      segments.add((
        segTokens.where((w) => !conjunctions.contains(w)).toList(),
        span,
      ));
    }
    final drafts = [
      for (final (seg, span) in segments)
        _draftFor(seg, span, wallets, learned, at),
    ];
    // Propagate explicit date/wallet from first segment to later ones
    // that have none ("kal chai 40 aur auto 120 UPI se" style sharing).
    if (drafts.length > 1) {
      final first = drafts.first;
      for (final d in drafts.skip(1)) {
        if (!d.dateInferred && first.dateInferred) {
          d.date = first.date;
          d.dateInferred = true;
        }
        if (d.wallet.isEmpty && first.wallet.isNotEmpty) {
          d.wallet = first.wallet;
        }
      }
    }
    return drafts.take(8).toList();
  }
}
