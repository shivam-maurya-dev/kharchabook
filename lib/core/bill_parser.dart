/// Industry-style attach-bill parsing: UPI screenshot vs paper receipt.
///
/// Pure Dart (no Flutter), fully unit-tested. Design follows the
/// 2026-12-24 research: header-first (merchant/total/date), UPI-first
/// (status/payee/amount/UTR), candidate scoring instead of first-match
/// regex, per-field confidence, merchant->category learning and layered
/// duplicate detection. Everything runs on-device; no cloud.
enum BillKind { upi, receipt }

enum PaymentStatus { success, failed, pending, unknown }

/// One OCR line with optional geometry (ML Kit bounding box).
class OcrLine {
  final String text;
  final double height; // bbox height px, 0 if unknown
  final double top; // bbox top px, 0 if unknown
  const OcrLine(this.text, {this.height = 0, this.top = 0});
}

class ParsedBill {
  final BillKind kind;
  final String app; // Google Pay / PhonePe / Paytm / BHIM / '' for receipts
  final PaymentStatus status;
  final bool isIncome; // received money (UPI) vs paid
  final double? amount;
  final double amountConfidence; // 0..1
  final List<double> amountAlternatives;
  final String merchant; // payee (UPI) or shop name (receipt)
  final double merchantConfidence;
  final DateTime? date;
  final double dateConfidence;
  final String vpa; // UPI id, best learning key
  final String utr; // 12-digit UPI reference, best duplicate key
  final String gstin;
  final String invoiceNo;
  final String paymentMode; // UPI / Cash / Card / Bank / ''
  final double? taxAmount;
  final double? subtotal;
  final String imageHash; // sha256 of source image, '' if unknown
  final List<String> warnings;
  final String rawText;

  const ParsedBill({
    required this.kind,
    this.app = '',
    this.status = PaymentStatus.unknown,
    this.isIncome = false,
    this.amount,
    this.amountConfidence = 0,
    this.amountAlternatives = const [],
    this.merchant = '',
    this.merchantConfidence = 0,
    this.date,
    this.dateConfidence = 0,
    this.vpa = '',
    this.utr = '',
    this.gstin = '',
    this.invoiceNo = '',
    this.paymentMode = '',
    this.taxAmount,
    this.subtotal,
    this.imageHash = '',
    this.warnings = const [],
    this.rawText = '',
  });

  double get overallConfidence =>
      (amountConfidence * 0.4 +
              merchantConfidence * 0.25 +
              dateConfidence * 0.2 +
              (status != PaymentStatus.unknown || kind == BillKind.receipt
                  ? 0.15
                  : 0.05))
          .clamp(0, 1)
          .toDouble();

  ParsedBill copyWith({
    BillKind? kind,
    String? app,
    PaymentStatus? status,
    bool? isIncome,
    double? amount,
    double? amountConfidence,
    List<double>? amountAlternatives,
    String? merchant,
    double? merchantConfidence,
    DateTime? date,
    double? dateConfidence,
    String? vpa,
    String? utr,
    String? gstin,
    String? invoiceNo,
    String? paymentMode,
    double? taxAmount,
    double? subtotal,
    String? imageHash,
    List<String>? warnings,
    String? rawText,
  }) =>
      ParsedBill(
        kind: kind ?? this.kind,
        app: app ?? this.app,
        status: status ?? this.status,
        isIncome: isIncome ?? this.isIncome,
        amount: amount ?? this.amount,
        amountConfidence: amountConfidence ?? this.amountConfidence,
        amountAlternatives: amountAlternatives ?? this.amountAlternatives,
        merchant: merchant ?? this.merchant,
        merchantConfidence: merchantConfidence ?? this.merchantConfidence,
        date: date ?? this.date,
        dateConfidence: dateConfidence ?? this.dateConfidence,
        vpa: vpa ?? this.vpa,
        utr: utr ?? this.utr,
        gstin: gstin ?? this.gstin,
        invoiceNo: invoiceNo ?? this.invoiceNo,
        paymentMode: paymentMode ?? this.paymentMode,
        taxAmount: taxAmount ?? this.taxAmount,
        subtotal: subtotal ?? this.subtotal,
        imageHash: imageHash ?? this.imageHash,
        warnings: warnings ?? this.warnings,
        rawText: rawText ?? this.rawText,
      );

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'app': app,
        'status': status.name,
        'isIncome': isIncome,
        'amount': amount,
        'amountConfidence': amountConfidence,
        'amountAlternatives': amountAlternatives,
        'merchant': merchant,
        'merchantConfidence': merchantConfidence,
        'date': date?.toIso8601String(),
        'dateConfidence': dateConfidence,
        'vpa': vpa,
        'utr': utr,
        'gstin': gstin,
        'invoiceNo': invoiceNo,
        'paymentMode': paymentMode,
        'taxAmount': taxAmount,
        'subtotal': subtotal,
        'imageHash': imageHash,
        'warnings': warnings,
        'rawText': rawText,
      };

  factory ParsedBill.fromJson(Map<String, dynamic> j) => ParsedBill(
        kind: BillKind.values.byName((j['kind'] ?? 'receipt') as String),
        app: (j['app'] ?? '') as String,
        status:
            PaymentStatus.values.byName((j['status'] ?? 'unknown') as String),
        isIncome: j['isIncome'] == true,
        amount: (j['amount'] as num?)?.toDouble(),
        amountConfidence: (j['amountConfidence'] as num?)?.toDouble() ?? 0,
        amountAlternatives: [
          for (final e in (j['amountAlternatives'] as List? ?? []))
            (e as num).toDouble()
        ],
        merchant: (j['merchant'] ?? '') as String,
        merchantConfidence:
            (j['merchantConfidence'] as num?)?.toDouble() ?? 0,
        date: j['date'] == null ? null : DateTime.tryParse(j['date'] as String),
        dateConfidence: (j['dateConfidence'] as num?)?.toDouble() ?? 0,
        vpa: (j['vpa'] ?? '') as String,
        utr: (j['utr'] ?? '') as String,
        gstin: (j['gstin'] ?? '') as String,
        invoiceNo: (j['invoiceNo'] ?? '') as String,
        paymentMode: (j['paymentMode'] ?? '') as String,
        taxAmount: (j['taxAmount'] as num?)?.toDouble(),
        subtotal: (j['subtotal'] as num?)?.toDouble(),
        imageHash: (j['imageHash'] ?? '') as String,
        warnings: [
          for (final e in (j['warnings'] as List? ?? [])) e.toString()
        ],
        rawText: (j['rawText'] ?? '') as String,
      );
}

/// Learned merchant -> category rule. Key priority: VPA > GSTIN > name.
class MerchantRule {
  final int? id;
  final String keyType; // vpa | gstin | name
  final String key; // normalized
  final String displayName;
  final String category;
  final String paymentMode;
  final int hitCount;
  const MerchantRule({
    this.id,
    required this.keyType,
    required this.key,
    this.displayName = '',
    required this.category,
    this.paymentMode = '',
    this.hitCount = 1,
  });
  Map<String, Object?> toMap() => {
        'id': id,
        'keyType': keyType,
        'key': key,
        'displayName': displayName,
        'category': category,
        'paymentMode': paymentMode,
        'hitCount': hitCount,
      };
  factory MerchantRule.fromMap(Map<String, Object?> m) => MerchantRule(
        id: m['id'] as int?,
        keyType: (m['keyType'] ?? 'name') as String,
        key: (m['key'] ?? '') as String,
        displayName: (m['displayName'] ?? '') as String,
        category: (m['category'] ?? 'Other') as String,
        paymentMode: (m['paymentMode'] ?? '') as String,
        hitCount: (m['hitCount'] as num?)?.toInt() ?? 1,
      );
}

typedef ExistingEntry = ({
  double amount,
  DateTime date,
  String merchant,
  String utr,
  String imageHash,
});

class DuplicateHit {
  final bool hard; // exact UTR / exact image
  final String reason;
  const DuplicateHit(this.hard, this.reason);
}

class BillParser {
  // ---------- normalization ----------
  static String normalizeDigits(String s) {
    const dev = '०१२३४५६७८९';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = dev.indexOf(ch);
      b.write(i >= 0 ? '$i' : ch);
    }
    return b.toString();
  }

  /// Parse an Indian-format amount token: 1,00,000 / Rs.250/- / ₹1,499.00 /
  /// 1.250 (dot as thousands separator). Returns null if not plausible.
  static double? parseIndianAmount(String token) {
    var s = normalizeDigits(token)
        .replaceAll(RegExp(r'(₹|rs\.?|inr)', caseSensitive: false), '')
        .replaceAll('/-', '')
        .replaceAll(',', '')
        .replaceAll(' ', '')
        .trim();
    if (s.isEmpty) return null;
    // OCR confusions inside numeric tokens only
    s = s.replaceAll(RegExp(r'[oO]'), '0').replaceAll(RegExp(r'[lI|]'), '1');
    if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
      s = s.replaceAll('.', ''); // 1.250 -> 1250
    }
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) return null;
    final v = double.tryParse(s);
    if (v == null || v <= 0 || v > 10000000) return null;
    return (v * 100).round() / 100;
  }

  static String normalizeMerchant(String name) {
    var s = name.toLowerCase();
    s = s.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097F ]'), ' ');
    s = s.replaceAll(
        RegExp(
            r'\b(pvt|private|ltd|limited|llp|inc|co|company|the)\b'),
        ' ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // ---------- main entry ----------
  static ParsedBill parse(String text,
      {DateTime? now, List<OcrLine> lines = const [], BillKind? forceKind}) {
    final clock = now ?? DateTime.now();
    var effectiveLines = lines;
    var raw = normalizeDigits(text);
    if (effectiveLines.isNotEmpty) {
      // Drop status-bar clock/battery lines at the very top of screenshots:
      // the status clock is NOT the transaction time (classic trap).
      final kept = <OcrLine>[];
      for (var i = 0; i < effectiveLines.length; i++) {
        final t = effectiveLines[i].text.trim();
        if (i < 2 &&
            (RegExp(r'^\d{1,2}:\d{2}(\s*[ap]m)?$', caseSensitive: false)
                    .hasMatch(t) ||
                RegExp(r'^\d{1,3}%$').hasMatch(t))) {
          continue;
        }
        kept.add(OcrLine(normalizeDigits(effectiveLines[i].text),
            height: effectiveLines[i].height, top: effectiveLines[i].top));
      }
      effectiveLines = kept;
      raw = kept.map((l) => l.text).join('\n');
    }
    final lineTexts = effectiveLines.isNotEmpty
        ? effectiveLines.map((l) => l.text).toList()
        : raw.split('\n');
    final heights = effectiveLines.isNotEmpty
        ? effectiveLines.map((l) => l.height).toList()
        : List.filled(lineTexts.length, 0.0);
    final lower = raw.toLowerCase();

    final kind = forceKind ?? _classify(lower, raw);
    final app = _detectApp(lower, raw);
    final vpa = _extractVpa(raw);
    final utr = _extractUtr(raw, lineTexts);
    final gstin = _extractGstin(raw);
    final invoiceNo = _extractInvoice(raw);
    final dateResult = _extractDate(raw, lineTexts, clock);
    final warnings = <String>[];

    PaymentStatus status = PaymentStatus.unknown;
    var isIncome = false;
    String merchant = '';
    var merchantConf = 0.0;
    double? amount;
    var amountConf = 0.0;
    var alternatives = <double>[];
    double? tax, subtotal;
    var mode = '';

    if (kind == BillKind.upi) {
      status = _upiStatus(lower);
      isIncome = _isIncome(lower);
      final m = _upiPayee(lineTexts, isIncome);
      merchant = m.$1;
      merchantConf = m.$2;
      final a = _upiAmount(lineTexts, heights);
      amount = a.$1;
      amountConf = a.$2;
      alternatives = a.$3;
      mode = 'UPI';
      if (status == PaymentStatus.failed) {
        warnings.add(
            'This payment FAILED — it should not be logged as an expense.');
      } else if (status == PaymentStatus.pending) {
        warnings.add('This payment is PENDING — check before logging.');
      } else if (status == PaymentStatus.unknown) {
        warnings.add('Payment status not clearly read — please check.');
      }
      if (merchant.isEmpty) {
        warnings.add('Payee name not read (merchant QR?) — type it once, '
            'KharchaBook will remember this UPI id.');
      }
    } else {
      final m = _receiptMerchant(lineTexts, heights);
      merchant = m.$1;
      merchantConf = m.$2;
      final a = _receiptAmount(lineTexts, heights);
      amount = a.$1;
      amountConf = a.$2;
      alternatives = a.$3;
      tax = a.$4;
      subtotal = a.$5;
      mode = _paymentMode(lower);
      if (merchant.isEmpty) warnings.add('Shop name not read — please type it.');
    }
    if (amount == null) warnings.add('Amount not read — please type it.');
    if (dateResult.$1 == null) {
      warnings.add('Date not read — today is assumed, please check.');
    }

    return ParsedBill(
      kind: kind,
      app: kind == BillKind.upi ? app : '',
      status: status,
      isIncome: isIncome,
      amount: amount,
      amountConfidence: amountConf,
      amountAlternatives: alternatives,
      merchant: merchant,
      merchantConfidence: merchantConf,
      date: dateResult.$1,
      dateConfidence: dateResult.$2,
      vpa: vpa,
      utr: utr,
      gstin: gstin,
      invoiceNo: invoiceNo,
      paymentMode: mode,
      taxAmount: tax,
      subtotal: subtotal,
      warnings: warnings,
      rawText: raw,
    );
  }

  static BillKind _classify(String lower, String raw) {
    var upi = 0, receipt = 0;
    void sig(bool hit, int w, bool isUpi) {
      if (!hit) return;
      if (isUpi) {
        upi += w;
      } else {
        receipt += w;
      }
    }

    sig(lower.contains('upi'), 2, true);
    sig(RegExp(r'paid to|sent to|received from').hasMatch(lower), 3, true);
    sig(
        RegExp(r'payment successful|transaction successful|payment of')
            .hasMatch(lower),
        3,
        true);
    sig(RegExp(r'\butr\b|upi ref|upi transaction id|\brrn\b').hasMatch(lower),
        3, true);
    sig(_extractVpa(raw).isNotEmpty, 3, true);
    sig(lower.contains('powered by upi'), 3, true);
    sig(lower.contains('debited from') || lower.contains('credited to'), 2,
        true);
    sig(
        RegExp(r'google pay|gpay|phonepe|paytm|bhim').hasMatch(lower), 2, true);
    sig(_extractGstin(raw).isNotEmpty, 3, false);
    sig(lower.contains('tax invoice'), 3, false);
    sig(RegExp(r'bill no|invoice no|receipt no').hasMatch(lower), 2, false);
    sig(RegExp(r'cgst|sgst|igst').hasMatch(lower), 2, false);
    sig(lower.contains('subtotal') || lower.contains('sub total'), 2, false);
    sig(RegExp(r'\bqty\b|thank you|visit again').hasMatch(lower), 1, false);
    return (upi >= 4 && upi >= receipt) ? BillKind.upi : BillKind.receipt;
  }

  static String _detectApp(String lower, String raw) {
    if (lower.contains('phonepe')) return 'PhonePe';
    if (lower.contains('paytm')) return 'Paytm';
    if (lower.contains('google pay') || lower.contains('gpay')) {
      return 'Google Pay';
    }
    if (lower.contains('bhim')) return 'BHIM';
    final vpa = _extractVpa(raw).toLowerCase();
    if (RegExp(r'@(okaxis|okhdfcbank|oksbi|okicici)').hasMatch(vpa)) {
      return 'Google Pay';
    }
    if (RegExp(r'@(ybl|ibl|axl)').hasMatch(vpa)) return 'PhonePe';
    if (RegExp(r'@(paytm|ptys|pty)').hasMatch(vpa)) return 'Paytm';
    return 'UPI';
  }

  static PaymentStatus _upiStatus(String lower) {
    if (RegExp(r'failed|declined|unsuccessful|reversed|refund')
        .hasMatch(lower)) {
      return PaymentStatus.failed;
    }
    if (RegExp(r'pending|processing|in progress').hasMatch(lower)) {
      return PaymentStatus.pending;
    }
    if (RegExp(r'successful|success|completed|payment done|paid successfully')
        .hasMatch(lower)) {
      return PaymentStatus.success;
    }
    return PaymentStatus.unknown;
  }

  static bool _isIncome(String lower) {
    if (RegExp(r'received from|money received|payment received|credited to|'
            r'you received|amount credited')
        .hasMatch(lower)) {
      return true;
    }
    return false;
  }

  static String _extractVpa(String raw) {
    final matches = RegExp(r'([A-Za-z0-9._-]{2,}@[A-Za-z][A-Za-z0-9]{1,})')
        .allMatches(raw)
        .map((m) => m.group(1)!)
        .where((v) {
      final handle = v.split('@').last.toLowerCase();
      return !['gmail', 'yahoo', 'outlook', 'hotmail', 'icloud', 'com', 'in']
          .contains(handle);
    }).toList();
    if (matches.isEmpty) return '';
    // Prefer known UPI handles over random @words
    for (final v in matches) {
      if (RegExp(
              r'@(ok\w+|ybl|ibl|axl|paytm|ptys|pty|upi|sbi|hdfcbank|icici|axisbank|kotak|pnb|bob|barodampay|apl|waicici|wahdfcbank|wasbi|okbizaxis|okbizhdfcbank)$',
              caseSensitive: false)
          .hasMatch(v)) {
        return v;
      }
    }
    return matches.first;
  }

  static String _extractUtr(String raw, List<String> lines) {
    final labelled = RegExp(
            r'(?:utr|upi\s*(?:ref(?:erence)?\s*(?:no\.?|number)?|transaction\s*id)|rrn|ref\.?\s*no\.?|reference\s*(?:no\.?|number)?)\D{0,15}(\d{12})(?!\d)',
            caseSensitive: false)
        .firstMatch(raw);
    if (labelled != null) return labelled.group(1)!;
    for (final line in lines) {
      final l = line.toLowerCase();
      if (l.contains('phone') || l.contains('mobile') || l.contains('gstin')) {
        continue;
      }
      final m =
          RegExp(r'(^|[^0-9A-Za-z])(\d{12})(?!\d)').firstMatch(line);
      if (m != null) return m.group(2)!;
    }
    return '';
  }

  static String _extractGstin(String raw) {
    final compact = raw.toUpperCase().replaceAll(' ', '');
    for (final m
        in RegExp(r'\b(\d{2}[A-Z]{5}\d{4}[A-Z][A-Z0-9]Z[A-Z0-9])\b')
            .allMatches(compact)) {
      final state = int.parse(m.group(1)!.substring(0, 2));
      if (state >= 1 && state <= 38) return m.group(1)!;
    }
    return '';
  }

  static String _extractInvoice(String raw) {
    final m = RegExp(
            r'(?:bill|invoice|receipt|order)\s*(?:no\.?|number|#|id)?\s*[:#-]\s*([A-Za-z0-9/-]{3,20})',
            caseSensitive: false)
        .firstMatch(raw);
    return m?.group(1) ?? '';
  }

  static String _paymentMode(String lower) {
    if (RegExp(r'\bupi\b|gpay|phonepe|paytm|bhim').hasMatch(lower)) {
      return 'UPI';
    }
    if (RegExp(r'\bcard\b|visa|mastercard|rupay').hasMatch(lower)) {
      return 'Card';
    }
    if (RegExp(r'neft|imps|bank transfer').hasMatch(lower)) return 'Bank';
    if (lower.contains('cash')) return 'Cash';
    return '';
  }

  // ---------- UPI payee ----------
  static const _genericNames = {
    'paytm', 'phonepe', 'google pay', 'gpay', 'bhim', 'upi', 'merchant',
    'payment', 'successful', 'completed', 'bank', 'transfer details',
  };

  static String _cleanName(String s) {
    var v = s.trim();
    v = v.replaceAll(RegExp(r'\(.*?\)'), ' '); // (bank) / (vpa)
    v = v.replaceAll(
        RegExp(r'[A-Za-z0-9._-]{2,}@[A-Za-z][A-Za-z0-9]*'), ' ');
    v = v.replaceAll(RegExp(r'₹\s*[0-9,]+(\.[0-9]{1,2})?'), ' ');
    v = v.replaceAll(RegExp(r'[:|]+'), ' ');
    return v.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static (String, double) _upiPayee(List<String> lines, bool isIncome) {
    final labels = isIncome
        ? ['received from', 'from', 'sender', 'paid by']
        : ['paid to', 'sent to', 'to', 'payee', 'beneficiary', 'merchant'];
    for (final label in labels) {
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        final m = RegExp('^${RegExp.escape(label)}\\b\\s*:?\\s*(.*)\$',
                caseSensitive: false)
            .firstMatch(line);
        if (m == null) continue;
        var value = _cleanName(m.group(1)!);
        if (value.isEmpty && i + 1 < lines.length) {
          value = _cleanName(lines[i + 1]);
        }
        if (value.isEmpty) continue;
        if (_genericNames.contains(value.toLowerCase())) {
          return ('', 0.3); // merchant-QR generic name: ask once, learn VPA
        }
        if (RegExp(r'^\d+$').hasMatch(value)) continue;
        return (value, label == 'to' || label == 'from' ? 0.85 : 0.95);
      }
    }
    return ('', 0);
  }

  // ---------- receipt merchant ----------
  static (String, double) _receiptMerchant(
      List<String> lines, List<double> heights) {
    final boiler = RegExp(
        r'tax invoice|invoice|bill|receipt|welcome|gstin|phone|mobile|tel|'
        r'address|road|street|nagar|market|chowk|near|opp\.|pin\s*-?\s*\d|'
        r'www\.|http|@|date|time|cashier|token|order|table|thank',
        caseSensitive: false);
    final candidates = <(int, String)>[];
    for (var i = 0; i < lines.length && i < 8; i++) {
      final t = lines[i].trim();
      if (t.length < 3 || t.length > 60) continue;
      if (boiler.hasMatch(t)) continue;
      if (RegExp(r'^[\d\s.,:/-]+$').hasMatch(t)) continue; // numbers only
      if (RegExp(r'\d{6,}').hasMatch(t)) continue; // phone / pin heavy
      if (!RegExp(r'[A-Za-z\u0900-\u097F]{3,}').hasMatch(t)) continue;
      candidates.add((i, t));
    }
    if (candidates.isEmpty) return ('', 0);
    // Largest font among top candidates wins; else first line.
    var best = candidates.first;
    var bestH = best.$1 < heights.length ? heights[best.$1] : 0.0;
    for (final c in candidates) {
      final h = c.$1 < heights.length ? heights[c.$1] : 0.0;
      if (h > bestH * 1.15) {
        best = c;
        bestH = h;
      }
    }
    return (_cleanName(best.$2), best.$1 <= 1 ? 0.85 : 0.65);
  }

  // ---------- amounts ----------
  static final _moneyRe = RegExp(
      r'(?:₹|rs\.?|inr)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
      caseSensitive: false);
  static final _bareRe =
      RegExp(r'(^|[^0-9A-Za-z])([0-9][0-9,]*(?:\.[0-9]{1,2})?)(?![0-9])');

  static List<double> _moneyInLine(String line, {bool bare = false}) {
    final out = <double>[];
    for (final m in _moneyRe.allMatches(line)) {
      final v = parseIndianAmount(m.group(1)!);
      if (v != null) out.add(v);
    }
    if (out.isEmpty && bare) {
      for (final m in _bareRe.allMatches(line)) {
        final token = m.group(2)!;
        if (token.replaceAll(',', '').length >= 9) continue; // ids/phones
        final v = parseIndianAmount(token);
        if (v != null && v >= 1) out.add(v);
      }
    }
    return out;
  }

  static (double?, double, List<double>) _upiAmount(
      List<String> lines, List<double> heights) {
    final score = <double, double>{};
    final maxH = heights.fold(0.0, (a, b) => a > b ? a : b);
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i].toLowerCase();
      if (l.contains('balance') || l.contains('available')) continue;
      for (final v in _moneyInLine(lines[i])) {
        var s = (score[v] ?? 0) + 30; // repeated amount = strong signal
        if (maxH > 0 && i < heights.length) {
          s += 40 * (heights[i] / maxH); // largest font = the amount
        }
        if (i < 4) s += 10;
        score[v] = s;
      }
    }
    if (score.isEmpty) {
      // No ₹ sign read: fall back to labelled / largest bare number.
      for (final line in lines) {
        if (RegExp(r'amount|paid|debited|credited', caseSensitive: false)
            .hasMatch(line)) {
          final vals = _moneyInLine(line, bare: true)
              .where((v) => v < 1000000)
              .toList();
          if (vals.isNotEmpty) return (vals.last, 0.6, const []);
        }
      }
      return (null, 0, const []);
    }
    final sorted = score.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = sorted.first.key;
    final repeated = lines.where((l) => _moneyInLine(l).contains(best)).length;
    final conf = repeated >= 2 ? 0.97 : 0.88;
    final alts = sorted.skip(1).map((e) => e.key).take(3).toList();
    return (best, conf, alts);
  }

  static (double?, double, List<double>, double?, double?) _receiptAmount(
      List<String> lines, List<double> heights) {
    final scored = <double, double>{};
    double? tax, subtotal;
    void add(double v, double s) {
      if ((scored[v] ?? -999) < s) scored[v] = s;
    }

    final strongTotal = RegExp(
        r'grand\s*total|net\s*total|total\s*payable|amount\s*payable|'
        r'payable\s*amount|bill\s*amount|net\s*amount|total\s*amount|'
        r'amount\s*due|balance\s*due',
        caseSensitive: false);
    final plainTotal = RegExp(r'\btotal\b', caseSensitive: false);
    final negative = RegExp(
        r'sub\s*-?\s*total|taxable|total\s*(items?|qty|quantity)|'
        r'total\s*savings?|you\s*saved|savings?|discount|mrp\s*total|'
        r'cash|change|tendered|round\s*off|balance\s*returned',
        caseSensitive: false);
    final taxLabel = RegExp(r'\b(cgst|sgst|utgst|igst|gst|vat|tax|service\s*charge)\b',
        caseSensitive: false);
    final subLabel = RegExp(r'sub\s*-?\s*total|taxable\s*(value|amount)?',
        caseSensitive: false);
    final maxH = heights.fold(0.0, (a, b) => a > b ? a : b);

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      var vals = _moneyInLine(line, bare: true);
      var fromNext = false;
      if (vals.isEmpty && i + 1 < lines.length) {
        vals = _moneyInLine(lines[i + 1], bare: true);
        fromNext = vals.isNotEmpty;
      }
      if (vals.isEmpty) continue;
      final v = vals.last; // amount column is rightmost
      final isTax = taxLabel.hasMatch(line) && !line.toLowerCase().contains('tax invoice') &&
          !strongTotal.hasMatch(line) &&
          !plainTotal.hasMatch(line.replaceAll(taxLabel, ''));
      if (subLabel.hasMatch(line)) subtotal ??= v;
      if (isTax && !subLabel.hasMatch(line)) {
        tax = (tax ?? 0) + (v < 100000 ? v : 0);
        if (tax == 0) tax = null;
        continue;
      }
      double s;
      if (negative.hasMatch(line) && !strongTotal.hasMatch(line)) {
        s = -50;
      } else if (strongTotal.hasMatch(line)) {
        s = 100;
      } else if (plainTotal.hasMatch(line)) {
        s = 75;
      } else {
        s = 10 + (lines.length == 0 ? 0 : 15 * i / lines.length);
        if (maxH > 0 && i < heights.length) s += 10 * heights[i] / maxH;
        if (v >= 10) s += 5;
      }
      if (fromNext) s -= 5;
      if (v >= 1 && v <= 1000000) add(v, s);
    }
    if (scored.isEmpty) return (null, 0, const [], tax, subtotal);
    // Arithmetic check: subtotal + tax ~= total boosts that candidate.
    if (subtotal != null && tax != null) {
      final expected = subtotal + tax;
      for (final v in scored.keys.toList()) {
        if ((v - expected).abs() <= 1 || (v - expected).abs() <= expected * 0.01) {
          scored[v] = scored[v]! + 25;
        }
      }
    }
    final sorted = scored.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = sorted.first;
    final conf = best.value >= 95
        ? 0.95
        : best.value >= 70
            ? 0.88
            : best.value >= 25
                ? 0.65
                : 0.5;
    final alts = sorted
        .skip(1)
        .where((e) => e.value > -50)
        .map((e) => e.key)
        .take(3)
        .toList();
    return (best.key, conf, alts, tax, subtotal);
  }

  // ---------- dates ----------
  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'sept': 9, 'oct': 10, 'nov': 11,
    'dec': 12,
  };
  static int? _monthOf(String s) =>
      _months[s.toLowerCase().substring(0, s.length >= 3 ? 3 : s.length)];

  static DateTime? _valid(int y, int mo, int d, int h, int mi, DateTime now) {
    if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 2000 || y > now.year + 1) {
      return null;
    }
    final dt = DateTime(y, mo, d, h, mi);
    if (dt.month != mo || dt.day != d) return null; // overflow (31 Feb)
    if (dt.isAfter(now.add(const Duration(days: 1)))) return null;
    return dt;
  }

  static (int, int) _timeOf(String? h, String? mi, String? ampm) {
    var hour = int.tryParse(h ?? '') ?? 0;
    final min = int.tryParse(mi ?? '') ?? 0;
    final ap = (ampm ?? '').toLowerCase();
    if (ap == 'pm' && hour < 12) hour += 12;
    if (ap == 'am' && hour == 12) hour = 0;
    return (hour, min);
  }

  static (DateTime?, double) _extractDate(
      String raw, List<String> lines, DateTime now) {
    // Prefer a line labelled Date/Dt, else whole text.
    final labelled = lines
        .where((l) => RegExp(r'\b(date|dt|dated)\b', caseSensitive: false)
            .hasMatch(l))
        .join('\n');
    for (final source in [if (labelled.isNotEmpty) labelled, raw]) {
      final r = _dateIn(source, now);
      if (r.$1 != null) return r;
    }
    // Separate "Time: hh:mm AM" line combined with a date-only match above
    // is already handled inside _dateIn via the raw text search.
    return (null, 0);
  }

  static (DateTime?, double) _dateIn(String text, DateTime now) {
    // PhonePe: 10:25 am on 16 August 2026
    var m = RegExp(
            r'(\d{1,2}):(\d{2})\s*([ap]m)?\s+on\s+(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})',
            caseSensitive: false)
        .firstMatch(text);
    if (m != null) {
      final mo = _monthOf(m.group(5)!);
      final t = _timeOf(m.group(1), m.group(2), m.group(3));
      if (mo != null) {
        final d = _valid(int.parse(m.group(6)!), mo, int.parse(m.group(4)!),
            t.$1, t.$2, now);
        if (d != null) return (d, 0.95);
      }
    }
    // 25 Oct 2026, 9:19 pm / 16 August 2026
    m = RegExp(
            r'(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})(?:\s*,?\s*(?:at\s+)?(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
            caseSensitive: false)
        .firstMatch(text);
    if (m != null) {
      final mo = _monthOf(m.group(2)!);
      final t = _timeOf(m.group(4), m.group(5), m.group(6));
      if (mo != null) {
        final d = _valid(int.parse(m.group(3)!), mo, int.parse(m.group(1)!),
            t.$1, t.$2, now);
        if (d != null) return (d, 0.95);
      }
    }
    // December 1, 2026 01:07 AM IST
    m = RegExp(
            r'([A-Za-z]{3,9})\.?\s+(\d{1,2}),?\s+(\d{4})(?:\s+(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
            caseSensitive: false)
        .firstMatch(text);
    if (m != null && _monthOf(m.group(1)!) != null) {
      final t = _timeOf(m.group(4), m.group(5), m.group(6));
      final d = _valid(int.parse(m.group(3)!), _monthOf(m.group(1)!)!,
          int.parse(m.group(2)!), t.$1, t.$2, now);
      if (d != null) return (d, 0.95);
    }
    // yyyy-mm-dd
    m = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(text);
    if (m != null) {
      final d = _valid(int.parse(m.group(1)!), int.parse(m.group(2)!),
          int.parse(m.group(3)!), 0, 0, now);
      if (d != null) return (d, 0.9);
    }
    // dd/MM/yyyy, dd-MM-yy, 31-10-2026 05:28 PM (India-first)
    for (final dm in RegExp(
            r'(^|[^0-9])(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})(?![0-9])(?:\s+(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
            caseSensitive: false)
        .allMatches(text)) {
      var y = int.parse(dm.group(4)!);
      if (y < 100) y += 2000;
      final t = _timeOf(dm.group(5), dm.group(6), dm.group(7));
      final d = _valid(
          y, int.parse(dm.group(3)!), int.parse(dm.group(2)!), t.$1, t.$2, now);
      if (d != null) return (d, 0.85);
    }
    // Paytm: 19 Aug, 04:41 PM (year missing -> current, minus 1 if future)
    m = RegExp(r'(\d{1,2})\s+([A-Za-z]{3,9})\.?\s*,?\s+(\d{1,2}):(\d{2})\s*([ap]m)',
            caseSensitive: false)
        .firstMatch(text);
    if (m != null && _monthOf(m.group(2)!) != null) {
      final t = _timeOf(m.group(3), m.group(4), m.group(5));
      var d = _valid(now.year, _monthOf(m.group(2)!)!, int.parse(m.group(1)!),
          t.$1, t.$2, now);
      d ??= _valid(now.year - 1, _monthOf(m.group(2)!)!,
          int.parse(m.group(1)!), t.$1, t.$2, now);
      if (d != null) return (d, 0.7);
    }
    // Separate Time: line + any date found above failed -> no date.
    return (null, 0);
  }

  // ---------- merchant learning + seeds ----------
  static MerchantRule? matchRule(ParsedBill bill, List<MerchantRule> rules) {
    if (bill.vpa.isNotEmpty) {
      for (final r in rules) {
        if (r.keyType == 'vpa' && r.key == bill.vpa.toLowerCase()) return r;
      }
    }
    if (bill.gstin.isNotEmpty) {
      for (final r in rules) {
        if (r.keyType == 'gstin' && r.key == bill.gstin.toUpperCase()) {
          return r;
        }
      }
    }
    final name = normalizeMerchant(bill.merchant);
    if (name.isEmpty) return null;
    for (final r in rules) {
      if (r.keyType == 'name' && r.key == name) return r;
    }
    // Fuzzy: token overlap or small edit distance (OCR variants DMART/D-MART)
    MerchantRule? best;
    var bestScore = 0.0;
    for (final r in rules.where((r) => r.keyType == 'name')) {
      final score = _nameSimilarity(name, r.key);
      if (score > bestScore) {
        bestScore = score;
        best = r;
      }
    }
    return bestScore >= 0.75 ? best : null;
  }

  static double _nameSimilarity(String a, String b) {
    if (a == b) return 1;
    final ta = a.split(' ').toSet(), tb = b.split(' ').toSet();
    final overlap = ta.intersection(tb).length;
    final tokenScore =
        overlap == 0 ? 0.0 : overlap / (ta.length > tb.length ? ta.length : tb.length);
    final dist = _levenshtein(a.replaceAll(' ', ''), b.replaceAll(' ', ''));
    final maxLen = a.replaceAll(' ', '').length > b.replaceAll(' ', '').length
        ? a.replaceAll(' ', '').length
        : b.replaceAll(' ', '').length;
    final editScore = maxLen == 0 ? 0.0 : 1 - dist / maxLen;
    return tokenScore > editScore ? tokenScore : editScore;
  }

  static int _levenshtein(String a, String b) {
    var prev = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i];
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur.add([cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost]
            .reduce((x, y) => x < y ? x : y));
      }
      prev = cur;
    }
    return prev[b.length];
  }

  /// Built-in seed categories for common Indian merchants (editable by
  /// learning: a saved rule always wins over a seed).
  static String? seedCategory(ParsedBill bill) {
    final hay = '${bill.merchant} ${bill.vpa}'.toLowerCase();
    const seeds = <String, List<String>>{
      'Food': [
        'swiggy', 'zomato', 'dominos', 'pizza', 'restaurant', 'cafe',
        'hotel', 'dhaba', 'bakery', 'mcdonald', 'kfc', 'burger'
      ],
      'Travel': [
        'irctc', 'uber', 'ola', 'rapido', 'petrol', 'diesel', 'fuel',
        'hpcl', 'iocl', 'bpcl', 'indian oil', 'bharat petroleum', 'makemytrip',
        'redbus', 'metro'
      ],
      'Shopping': [
        'amazon', 'flipkart', 'myntra', 'meesho', 'dmart', 'd-mart',
        'bigbasket', 'blinkit', 'zepto', 'reliance', 'jiomart', 'kirana',
        'general store', 'supermarket'
      ],
      'Bills': [
        'electricity', 'airtel', 'jio', 'vodafone', 'vi ', 'recharge',
        'broadband', 'gas', 'water bill', 'dth', 'tata play'
      ],
      'Health': [
        'apollo', 'pharmacy', 'medical', 'hospital', 'clinic', 'pharmeasy',
        'netmeds', '1mg'
      ],
      'Entertainment': ['netflix', 'spotify', 'hotstar', 'prime video', 'bookmyshow', 'pvr', 'inox'],
      'Education': ['school', 'college', 'university', 'coaching', 'udemy', 'coursera'],
    };
    for (final e in seeds.entries) {
      if (e.value.any(hay.contains)) return e.key;
    }
    return null;
  }

  // ---------- duplicates ----------
  static DuplicateHit? duplicate(
      ParsedBill bill, Iterable<ExistingEntry> existing) {
    for (final e in existing) {
      if (bill.utr.isNotEmpty && e.utr == bill.utr) {
        return const DuplicateHit(
            true, 'Same UPI reference (UTR) is already logged.');
      }
      if (bill.imageHash.isNotEmpty && e.imageHash == bill.imageHash) {
        return const DuplicateHit(
            true, 'This exact photo is already attached to an entry.');
      }
    }
    if (bill.amount != null && bill.date != null) {
      for (final e in existing) {
        final sameDay = e.date.year == bill.date!.year &&
            e.date.month == bill.date!.month &&
            e.date.day == bill.date!.day;
        if (!sameDay || (e.amount - bill.amount!).abs() > 0.01) continue;
        final sim = _nameSimilarity(normalizeMerchant(bill.merchant),
            normalizeMerchant(e.merchant));
        if (bill.merchant.isNotEmpty && sim >= 0.6) {
          return DuplicateHit(false,
              'Same amount, same day, similar name (${e.merchant}) already exists.');
        }
      }
    }
    return null;
  }
}
