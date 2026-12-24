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

/// Every amount read from the bill, with the words next to it. Bills vary
/// per shop/customer, so the review screen shows all of these as tappable
/// chips instead of trusting only the parser's best guess.
class AmountCandidate {
  final double value;
  final String label; // e.g. "Amount Payable by Due Date", "Arrears"
  final String context; // full OCR line the amount came from
  final double score; // parser ranking; higher = more likely the total
  const AmountCandidate({
    required this.value,
    this.label = '',
    this.context = '',
    this.score = 0,
  });
  AmountCandidate copyWith({double? score}) => AmountCandidate(
      value: value, label: label, context: context, score: score ?? this.score);
  Map<String, Object?> toJson() =>
      {'value': value, 'label': label, 'context': context, 'score': score};
  factory AmountCandidate.fromJson(Map<String, dynamic> j) => AmountCandidate(
        value: (j['value'] as num?)?.toDouble() ?? 0,
        label: (j['label'] ?? '') as String,
        context: (j['context'] ?? '') as String,
        score: (j['score'] as num?)?.toDouble() ?? 0,
      );
}

/// Every date read from the bill (bill date, due date, ...), labelled.
class DateCandidate {
  final DateTime date;
  final String label; // e.g. "Bill Date", "Due Date"
  final String context;
  final double score;
  const DateCandidate({
    required this.date,
    this.label = '',
    this.context = '',
    this.score = 0,
  });
  Map<String, Object?> toJson() => {
        'date': date.toIso8601String(),
        'label': label,
        'context': context,
        'score': score,
      };
  factory DateCandidate.fromJson(Map<String, dynamic> j) => DateCandidate(
        date: DateTime.tryParse((j['date'] ?? '') as String) ?? DateTime(2000),
        label: (j['label'] ?? '') as String,
        context: (j['context'] ?? '') as String,
        score: (j['score'] as num?)?.toDouble() ?? 0,
      );
}

class ParsedBill {
  final BillKind kind;
  final String app; // Google Pay / PhonePe / Paytm / BHIM / '' for receipts
  final PaymentStatus status;
  final bool isIncome; // received money (UPI) vs paid
  final double? amount;
  final double amountConfidence; // 0..1
  final List<double> amountAlternatives;
  final List<AmountCandidate> amountCandidates; // ALL amounts read, ranked
  final List<DateCandidate> dateCandidates; // ALL dates read, ranked
  final String appliedAmountLabel; // learned label that chose [amount], '' if none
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
    this.amountCandidates = const [],
    this.dateCandidates = const [],
    this.appliedAmountLabel = '',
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
    List<AmountCandidate>? amountCandidates,
    List<DateCandidate>? dateCandidates,
    String? appliedAmountLabel,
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
        amountCandidates: amountCandidates ?? this.amountCandidates,
        dateCandidates: dateCandidates ?? this.dateCandidates,
        appliedAmountLabel: appliedAmountLabel ?? this.appliedAmountLabel,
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
        'amountCandidates': [for (final c in amountCandidates) c.toJson()],
        'dateCandidates': [for (final c in dateCandidates) c.toJson()],
        'appliedAmountLabel': appliedAmountLabel,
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

  factory ParsedBill.fromJson(Map<String, dynamic> j) {
    final amount = (j['amount'] as num?)?.toDouble();
    final alternatives = [
      for (final e in (j['amountAlternatives'] as List? ?? []))
        (e as num).toDouble()
    ];
    final date =
        j['date'] == null ? null : DateTime.tryParse(j['date'] as String);
    var amountCandidates = [
      for (final e in (j['amountCandidates'] as List? ?? []))
        AmountCandidate.fromJson(Map<String, dynamic>.from(e as Map))
    ];
    // Drafts saved before candidates existed: synthesize chips from the
    // amount + alternatives so the review screen still offers a choice.
    if (amountCandidates.isEmpty && amount != null) {
      amountCandidates = [
        AmountCandidate(value: amount, label: 'Amount read', score: 100),
        for (final a in alternatives)
          AmountCandidate(value: a, label: 'Other amount read', score: 50),
      ];
    }
    var dateCandidates = [
      for (final e in (j['dateCandidates'] as List? ?? []))
        DateCandidate.fromJson(Map<String, dynamic>.from(e as Map))
    ];
    if (dateCandidates.isEmpty && date != null) {
      dateCandidates = [DateCandidate(date: date, label: 'Date', score: 50)];
    }
    return ParsedBill(
      kind: BillKind.values.byName((j['kind'] ?? 'receipt') as String),
      app: (j['app'] ?? '') as String,
      status:
          PaymentStatus.values.byName((j['status'] ?? 'unknown') as String),
      isIncome: j['isIncome'] == true,
      amount: amount,
      amountConfidence: (j['amountConfidence'] as num?)?.toDouble() ?? 0,
      amountAlternatives: alternatives,
      amountCandidates: amountCandidates,
      dateCandidates: dateCandidates,
      appliedAmountLabel: (j['appliedAmountLabel'] ?? '') as String,
      merchant: (j['merchant'] ?? '') as String,
      merchantConfidence: (j['merchantConfidence'] as num?)?.toDouble() ?? 0,
      date: date,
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
}

/// Learned merchant -> category rule. Key priority: VPA > GSTIN > name.
/// Also remembers which amount label the user picked for this merchant
/// (e.g. "net payable" on a light bill) so the next bill from the same
/// merchant pre-selects the amount next to that label.
class MerchantRule {
  final int? id;
  final String keyType; // vpa | gstin | name
  final String key; // normalized
  final String displayName;
  final String category;
  final String paymentMode;
  final String preferredAmountLabel; // normalized, '' if not learned yet
  final int hitCount;
  const MerchantRule({
    this.id,
    required this.keyType,
    required this.key,
    this.displayName = '',
    required this.category,
    this.paymentMode = '',
    this.preferredAmountLabel = '',
    this.hitCount = 1,
  });
  Map<String, Object?> toMap() => {
        'id': id,
        'keyType': keyType,
        'key': key,
        'displayName': displayName,
        'category': category,
        'paymentMode': paymentMode,
        'preferredAmountLabel': preferredAmountLabel,
        'hitCount': hitCount,
      };
  factory MerchantRule.fromMap(Map<String, Object?> m) => MerchantRule(
        id: m['id'] as int?,
        keyType: (m['keyType'] ?? 'name') as String,
        key: (m['key'] ?? '') as String,
        displayName: (m['displayName'] ?? '') as String,
        category: (m['category'] ?? 'Other') as String,
        paymentMode: (m['paymentMode'] ?? '') as String,
        preferredAmountLabel: (m['preferredAmountLabel'] ?? '') as String,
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
    const guj = '૦૧૨૩૪૫૬૭૮૯';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = dev.indexOf(ch);
      final g = guj.indexOf(ch);
      b.write(i >= 0 ? '$i' : g >= 0 ? '$g' : ch);
    }
    return b.toString();
  }

  /// Normalize an amount label for learning/matching: "Net Payable :"
  /// and "net  payable" must compare equal across bills.
  static String normalizeAmountLabel(String label) {
    var s = normalizeDigits(label).toLowerCase();
    s = s.replaceAll(RegExp(r'[^a-z\u0900-\u097F\u0A80-\u0AFF ]'), ' ');
    s = s.replaceAll(RegExp(r'\b(rs|inr)\b'), ' ');
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static const _genericLabels = {
    '', 'amount', 'amount read', 'other amount read', 'completed',
    'successful', 'successfully', 'paid successfully', 'payment',
    'paid', 'date', 'transaction successful', 'payment successful',
  };

  /// The label worth remembering for a picked candidate, or '' if the
  /// label is too generic to mean anything on the next bill.
  static String learnableAmountLabel(AmountCandidate c) {
    final label = normalizeAmountLabel(c.label);
    if (_genericLabels.contains(label) || label.length < 3) return '';
    return label;
  }

  /// How well a candidate label matches a learned preferred label (0..100).
  static double amountLabelMatch(String candidateLabel, String preferred) {
    final a = normalizeAmountLabel(candidateLabel);
    final b = normalizeAmountLabel(preferred);
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 100;
    if (a.contains(b) || b.contains(a)) return 90;
    final ta = a.split(' ').toSet(), tb = b.split(' ').toSet();
    final overlap = ta.intersection(tb).length;
    final tokenScore = overlap == 0
        ? 0.0
        : 100 * overlap / (ta.length > tb.length ? ta.length : tb.length);
    // OCR variants: "payabie" vs "payable"
    final joined = _nameSimilarity(a, b) * 100;
    return tokenScore > joined ? tokenScore : joined;
  }

  /// Re-pick the amount using a learned preferred label for this merchant.
  /// No match (label absent on this bill) -> bill unchanged, chips still
  /// let the user tap the right amount.
  static ParsedBill applyPreferredAmountLabel(
      ParsedBill bill, String preferredLabel) {
    final preferred = normalizeAmountLabel(preferredLabel);
    if (preferred.isEmpty || bill.amountCandidates.isEmpty) return bill;
    AmountCandidate? best;
    var bestMatch = 0.0;
    for (final c in bill.amountCandidates) {
      final m = amountLabelMatch(c.label, preferred);
      if (m > bestMatch) {
        bestMatch = m;
        best = c;
      }
    }
    if (best == null || bestMatch < 70) return bill;
    return bill.copyWith(
      amount: best.value,
      amountConfidence: 0.97,
      amountAlternatives: _alternatives(bill.amountCandidates, best.value),
      appliedAmountLabel: preferred,
    );
  }

  static List<double> _alternatives(
      List<AmountCandidate> candidates, double? bestValue) {
    final seen = <double>{if (bestValue != null) bestValue};
    final out = <double>[];
    for (final c in candidates) {
      if (c.score <= -50 || seen.contains(c.value)) continue;
      seen.add(c.value);
      out.add(c.value);
      if (out.length == 3) break;
    }
    return out;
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
      {DateTime? now,
      List<OcrLine> lines = const [],
      BillKind? forceKind,
      String preferredAmountLabel = ''}) {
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
    final dateCandidates = _extractDateCandidates(lineTexts, clock);
    final dateResult = _pickDate(dateCandidates, clock);
    final warnings = <String>[];

    PaymentStatus status = PaymentStatus.unknown;
    var isIncome = false;
    String merchant = '';
    var merchantConf = 0.0;
    double? amount;
    var amountConf = 0.0;
    var alternatives = <double>[];
    var amountCandidates = <AmountCandidate>[];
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
      amountCandidates = a.$4;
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
      amountCandidates = a.$6;
      mode = _paymentMode(lower);
      if (merchant.isEmpty) warnings.add('Shop name not read — please type it.');
    }
    if (amount == null) warnings.add('Amount not read — please type it.');
    if (dateResult.$1 == null) {
      warnings.add('Date not read — today is assumed, please check.');
    }

    final parsed = ParsedBill(
      kind: kind,
      app: kind == BillKind.upi ? app : '',
      status: status,
      isIncome: isIncome,
      amount: amount,
      amountConfidence: amountConf,
      amountAlternatives: alternatives,
      amountCandidates: amountCandidates,
      dateCandidates: dateCandidates,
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
    return preferredAmountLabel.isEmpty
        ? parsed
        : applyPreferredAmountLabel(parsed, preferredAmountLabel);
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
    // Paytm receipt format: "Paid Successfully / ₹75 / To: DMART /
    // UPI Ref No: ..." (no app name on the receipt itself)
    if (lower.contains('paid successfully') &&
        RegExp(r'upi\s*ref').hasMatch(lower)) {
      return 'Paytm';
    }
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
    // Amazon/Flipkart/Blinkit: seller is the merchant, not marketplace.
    for (final line in lines) {
      final m = RegExp(r'sold\s*by\s*:?\s*(.+)', caseSensitive: false)
          .firstMatch(line);
      if (m != null && m.group(1)!.trim().length >= 3) {
        return (_cleanName(m.group(1)!.trim()), 0.9);
      }
    }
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
      if (RegExp(r'\d+\.\d{2}\b').hasMatch(t)) continue; // amount line
      if (!RegExp(r'[A-Za-z\u0900-\u097F\u0A80-\u0AFF]{3,}').hasMatch(t)) continue;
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
  // Every amount on the bill becomes a candidate with its label/context.
  // Scoring only decides the pre-selected chip; the user can tap any
  // other amount, and that label is learned for this merchant.
  // Match must start AT the currency sign or first digit (no leading
  // \s*), otherwise the char before the match is the label's last letter
  // and every amount looks glued to a word. \b stops "Arrears 340"
  // matching "rs 340" as a currency amount.
  static final _tokenRe = RegExp(
      r'(₹\s*|\brs\.?\s*|\binr\s*)?(\d{1,3}(?:,\d{2,3})+(?:\.\d{1,2})?|\d{1,3}(?:\.\d{3})+|\d+\.\d{1,2}|\d[0-9OoIl|]{2,}|\d+)(\s*/-)?',
      caseSensitive: false);

  static String _stripDatesTimes(String s) => s
      .replaceAll(RegExp(r'\d{1,2}[/.\-]\d{1,2}[/.\-]\d{2,4}'), ' ')
      .replaceAll(
          RegExp(
              r'\d{1,2}\s+(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.?\s*,?\s*\d{0,4}',
              caseSensitive: false),
          ' ')
      .replaceAll(
          RegExp(
              r'(jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*\.?\s+\d{1,2},?\s+\d{4}',
              caseSensitive: false),
          ' ')
      .replaceAll(RegExp(r'\d{4}-\d{1,2}-\d{1,2}'), ' ')
      .replaceAll(
          RegExp(r'\b\d{1,2}:\d{2}(:\d{2})?\s*([ap]m)?\b',
              caseSensitive: false),
          ' ')
      // GSTIN / UTR / phone-length digit runs are never amounts
      .replaceAll(RegExp(r'\b\d{2}[A-Za-z]{5}\d{4}[A-Za-z][A-Za-z0-9]Z[A-Za-z0-9]\b'),
          ' ')
      .replaceAll(RegExp(r'\d{9,}'), ' ');

  /// Numbers that are not money even though they sit on a labelled line.
  static final _nonAmountLabel = RegExp(
      r'\b(qty|quantity|total\s*items?|items?\s*count|units?(\s*consumed)?|'
      r'consumer\s*(no|number|id)|meter\s*(no|number|reading)|'
      r'(previous|current|opening|closing)\s*reading|sanctioned\s*load|'
      r'contract\s*demand|phone|mobile|pin\s*code|pincode|'
      r'(bill|invoice|receipt|order|token|table)\s*(no|number|id|#)|'
      r'gstin|utr|rrn|ref\.?\s*no|account\s*(no|number)|'
      r'customer\s*(id|no|number)|age|discount\s*%|rate\s*%|'
      r'(shop|house|plot|flat|ward)\s*(no|number))\b|'
      r'ગ્રાહક|વપરાશ|grahak|vaprash',
      caseSensitive: false);

  static String _cleanLabel(String s) {
    var v = s
        .replaceAll(
            RegExp(r'(₹|\brs\.?\b|\binr\b)', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\d+(\.\d+)?\s*%'), ' ')
        .replaceAll(RegExp(r'[:|=#\-–—/\\()\[\]]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (v.length > 48) v = v.substring(0, 48).trim();
    return v;
  }

  /// Amount tokens in one line: (value, labelBeforeIt, hasCurrency).
  static List<(double, String, bool)> _tokensInLine(String line) {
    final cleaned = _stripDatesTimes(line);
    final out = <(double, String, bool)>[];
    var prevEnd = 0;
    for (final m in _tokenRe.allMatches(cleaned)) {
      final rawNum = m.group(2)!;
      final hasCurrency = m.group(1) != null;
      final before = m.start > 0 ? cleaned[m.start - 1] : ' ';
      final after = m.end < cleaned.length ? cleaned[m.end] : ' ';
      // Part of an alphanumeric id (INV-2026, 5kg, T260816...) or a
      // percentage / time fragment: not an amount.
      if (RegExp(r'[A-Za-z0-9]').hasMatch(before)) continue;
      if (RegExp(r'[A-Za-z0-9%:]').hasMatch(after)) continue;
      // Hyphen-joined id fragments: INV-2026-118, 2026-118
      if (before == '-' &&
          m.start >= 2 &&
          RegExp(r'[A-Za-z0-9]').hasMatch(cleaned[m.start - 2])) {
        continue;
      }
      if (after == '-' &&
          m.end + 1 < cleaned.length &&
          RegExp(r'[A-Za-z0-9]').hasMatch(cleaned[m.end + 1])) {
        continue;
      }
      final digits = rawNum.replaceAll(RegExp(r'[,.]'), '');
      if (digits.length >= 9) continue; // phone / UTR / id
      final v = parseIndianAmount(rawNum);
      if (v == null) continue;
      final segment = cleaned.substring(prevEnd, m.start);
      prevEnd = m.end;
      // Masked account tail (****1234) and split phone numbers
      // ("Phone: 98765 43210") are not amounts.
      if (!hasCurrency &&
          (segment.contains('**') ||
              RegExp(r'\b(phone|mobile|whatsapp)\b', caseSensitive: false)
                  .hasMatch(cleaned))) {
        continue;
      }
      final label = _cleanLabel(segment);
      final isBareInt = !hasCurrency &&
          !rawNum.contains('.') &&
          !rawNum.contains(',');
      if (_nonAmountLabel.hasMatch(label) && !hasCurrency) continue;
      // Bare 6+ digit integer with no money label: pincode / id, not money.
      if (!hasCurrency &&
          !rawNum.contains('.') &&
          !rawNum.contains(',') &&
          digits.length >= 6 &&
          !RegExp(r'total|payable|amount|bill|due|charge|cash|balance',
                  caseSensitive: false)
              .hasMatch(label)) {
        continue;
      }
      if (isBareInt && v >= 2015 && v <= 2035) {
        // A bare year, unless the label clearly says it is money.
        if (!RegExp(r'total|payable|amount|bill|due|charge',
                caseSensitive: false)
            .hasMatch(label)) {
          continue;
        }
      }
      out.add((v, label, hasCurrency));
    }
    return out;
  }

  static bool _labelLike(String line) {
    final t = line.trim();
    return t.length >= 3 &&
        t.length <= 60 &&
        RegExp(r'[A-Za-z\u0900-\u097F\u0A80-\u0AFF]{3,}').hasMatch(t) &&
        _tokensInLine(t).isEmpty;
  }

  /// Candidates for one line, borrowing the previous line as the label
  /// when the amount stands alone under its heading ("Grand Total" /
  /// "970.20"). [receipt] allows item-name headings; UPI screenshots only
  /// borrow money-ish headings so "Completed / ₹119" stays generic.
  static List<(double, String, String, bool)> _lineCandidates(
      List<String> lines, int i, {required bool receipt}) {
    final line = lines[i];
    var tokens = _tokensInLine(line);
    final out = <(double, String, String, bool)>[];
    // Amazon-style TOTAL row carries tax first, payable last:
    // "TOTAL: 152.39 999.00" — the last number owns the label.
    if (tokens.length > 1 &&
        RegExp(r'\btotal\b', caseSensitive: false)
            .hasMatch(tokens.first.$2) &&
        tokens.skip(1).every((t) => t.$2.isEmpty)) {
      tokens = [
        (tokens.first.$1, 'Tax', tokens.first.$3),
        for (final t in tokens.skip(1).take(tokens.length - 2)) t,
        (tokens.last.$1, tokens.first.$2, tokens.last.$3),
      ];
    }
    for (var ti = 0; ti < tokens.length; ti++) {
      final t = tokens[ti];
      // Qty / serial number: small bare integer before a bigger amount
      // on the same line ("Rice 2 250 500", "1. Dal 300").
      if (!t.$3 &&
          t.$1 <= 20 &&
          t.$1 == t.$1.roundToDouble() &&
          ti < tokens.length - 1 &&
          tokens.skip(ti + 1).any((o) => o.$1 > t.$1)) {
        continue;
      }
      var label = t.$2;
      var context = line.trim();
      final lettersLeft =
          _cleanLabel(_stripDatesTimes(line)).replaceAll(RegExp(r'\d'), '');
      final standsAlone = lettersLeft.trim().length < 3;
      if ((label.isEmpty || _genericLabels.contains(label.toLowerCase())) &&
          standsAlone &&
          i > 0 &&
          _labelLike(lines[i - 1])) {
        final prev = _cleanLabel(lines[i - 1]);
        final moneyHeading = RegExp(
                r'total|payable|amount|bill|due|charge|balance|paid|debited|credited',
                caseSensitive: false)
            .hasMatch(prev) &&
            !_genericLabels.contains(prev.toLowerCase());
        if (receipt || moneyHeading) {
          label = prev;
          context = '${lines[i - 1].trim()} — ${line.trim()}';
        }
      }
      if (label.isEmpty) label = 'Amount';
      // A tiny bare integer with no label is a qty/count, not money.
      if (!t.$3 &&
          t.$1 < 10 &&
          t.$1 == t.$1.roundToDouble() &&
          label == 'Amount') {
        continue;
      }
      out.add((t.$1, label, context, t.$3));
    }
    return out;
  }

  static List<AmountCandidate> _dedupeCandidates(
      List<AmountCandidate> list) {
    final byKey = <String, AmountCandidate>{};
    for (final c in list) {
      final key = '${c.value}|${normalizeAmountLabel(c.label)}';
      final old = byKey[key];
      if (old == null || c.score > old.score) byKey[key] = c;
    }
    final out = byKey.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return out;
  }

  static (double?, double, List<double>, List<AmountCandidate>) _upiAmount(
      List<String> lines, List<double> heights) {
    final maxH = heights.fold(0.0, (a, b) => a > b ? a : b);
    final raw = <AmountCandidate>[];
    final counts = <double, int>{};
    for (var i = 0; i < lines.length; i++) {
      for (final c in _lineCandidates(lines, i, receipt: false)) {
        if (!c.$4) continue; // UPI amounts carry ₹; bare handled below
        counts[c.$1] = (counts[c.$1] ?? 0) + 1;
        var s = 30.0;
        if (maxH > 0 && i < heights.length) {
          s += 40 * (heights[i] / maxH); // largest font = the amount
        }
        if (i < 4) s += 10;
        if (RegExp(r'balance|available|limit', caseSensitive: false)
            .hasMatch('${c.$2} ${c.$3}')) {
          s = -60; // shown as a chip, never pre-selected
        }
        raw.add(AmountCandidate(
            value: c.$1, label: c.$2, context: c.$3, score: s));
      }
    }
    if (raw.isEmpty) {
      // No ₹ sign read: labelled bare numbers only.
      for (var i = 0; i < lines.length; i++) {
        for (final c in _lineCandidates(lines, i, receipt: false)) {
          if (RegExp(r'amount|paid|debited|credited|sent|received',
                  caseSensitive: false)
              .hasMatch('${c.$2} ${c.$3}')) {
            raw.add(AmountCandidate(
                value: c.$1, label: c.$2, context: c.$3, score: 60));
          }
        }
      }
      if (raw.isEmpty) return (null, 0, const [], const []);
      final candidates = _dedupeCandidates(raw);
      final best = candidates.first;
      return (
        best.value,
        0.6,
        _alternatives(candidates, best.value),
        candidates
      );
    }
    // Repeated amount = strong signal (amount + debited-from amount).
    final boosted = [
      for (final c in raw)
        c.score > -50 && (counts[c.value] ?? 0) >= 2
            ? c.copyWith(score: c.score + 30)
            : c
    ];
    final candidates = _dedupeCandidates(boosted);
    final best = candidates.first;
    final conf = (counts[best.value] ?? 0) >= 2 ? 0.97 : 0.88;
    return (best.value, conf, _alternatives(candidates, best.value), candidates);
  }

  static (double?, double, List<double>, double?, double?,
      List<AmountCandidate>) _receiptAmount(
      List<String> lines, List<double> heights) {
    // Label ladder from the Indian bill-format corpus (~90 issuer
    // variants: electricity/gas/telecom/DMart/UPI/credit-card/insurance/
    // IRCTC/...). Rank labels, never max/first/last number.
    // Tier 1: the exact line the issuer wants paid / was paid.
    final tier1 = RegExp(
        r'total\s*amount\s*payable|amount\s*payable|total\s*payable|'
        r'net\s*payable|amount\s*to\s*pay|\bto\s*pay\b|grand\s*total|'
        r'gr\w{2}nd\s*t[o0]ta[l1i]|total\s*amount\s*due|amount\s*due|'
        r'amount\s*paid|total\s*paid|paid\s*amount|total\s*fare|'
        r'net\s*toll\s*fee\s*paid|total\s*toll\s*paid|total\s*received|'
        r'amount\s*received|invoice\s*value|total\s*price|sale\s*amount|'
        r'final\s*price|payable\s*(on|by|before)\b|amount\s*to\s*be\s*paid|'
        r'ચૂકવવાપાત્ર|ચૂકવવાની\s*રકમ|ભરવાપાત્ર|નેટ\s*ચૂકવ|'
        r'chukav\w*patra|chukavani\s*rakam|bharva\w*patra|'
        r'कुल\s*(राशि|रकम|योग|देय|भुगतान)|देय\s*राशि|भुगतान\s*योग्य|'
        r'kul\s*(rakam|rashi|yog|bhugtan)|bhugtan\s*yogya|dene\s*yogya|'
        r'prapt\s*rashi|jama\s*rashi',
        caseSensitive: false);
    // Tier 2: bill-level totals that lose to a Tier-1 payable line.
    final tier2 = RegExp(
        r'bill\s*amount|invoice\s*amount|current\s*payable|net\s*total|'
        r'net\s*current\s*bill|total\s*bill\s*amount|bill\s*total|'
        r'total\s*amount|balance\s*due|rounded\s*bill|pay\s*rs|'
        r'current\s*(bill\s*)?amount|due\s*date|'
        r'net\s*amount|કુલ.*રકમ|kul\s*bill|kiraya|shesh\s*rashi',
        caseSensitive: false);
    // Tier 3: components — pre-select only when no Tier-1/2 exists.
    final tier3 = RegExp(
        r'sub\s*-?\s*total|taxable|current\s*charges|monthly\s*(charges|rental)|'
        r'base\s*fare|basic\s*fare|ticket\s*fare|gross\s*amount|'
        r'install?ment\s*premium|total\s*premium|total\s*current\s*(bill|charges)',
        caseSensitive: false);
    // Fuzzy total for handwriting OCR: Tota1, Totai, T0tal
    final plainTotal =
        RegExp(r'\bt[o0]ta[l1i]\b', caseSensitive: false);
    // Decoys: checked FIRST, because several contain Tier-1 words
    // ("Minimum Amount Due", "Payable AFTER due date", "Total Savings",
    // "Advance Paid", "Payment Received"). Still shown as chips.
    final hardNegative = RegExp(
        r'minimum\s*(amount\s*)?due|sum\s*assured|security\s*deposit|'
        r'credit\s*limit|available\s*(credit|balance)|sanctioned|'
        r'outstanding|savings?|you\s*saved|\bmrp\b|after\s*(the\s*)?due|'
        r'payable\s*after|if\s*paid\s*after|arrears|previous\s*(dues|balance|payment)|'
        r'opening\s*balance|advance\s*(paid|received)|payment\s*received|'
        r'discount|concession|subsidy|sahay|late\s*(payment|fee|charge)|'
        r'surcharge|next\s*due|round\s*off|fixed\s*charge|energy\s*charge|'
        r'electricity\s*duty|meter\s*(rent|reading|no)|units?\s*consumed|'
        r'consumer\s*(no|number)|(previous|current)\s*reading|'
        r'sanctioned\s*load|contract\s*demand|બાકી|बकाया|સહાય|સબસિડી|'
        r'ચાર્જ|urja\s*charge|sthir\s*charge|baki\s*rakam|bakaya|chhoot|'
        r'valtar|asd\s*to\s*be\s*paid|credit\s*:\s*$',
        caseSensitive: false);
    final negative = RegExp(
        r'total\s*(items?|qty|quantity)|\bcash\b|\bchange\b|tendered|'
        r'balance\s*returned|^(rate|volume|density)$',
        caseSensitive: false);
    final taxLabel = RegExp(
        r'\b(cgst|sgst|utgst|igst|gst|vat|tax|service\s*charge)\b',
        caseSensitive: false);
    final subLabel = RegExp(r'sub\s*-?\s*total|taxable\s*(value|amount)?',
        caseSensitive: false);
    final maxH = heights.fold(0.0, (a, b) => a > b ? a : b);

    final raw = <AmountCandidate>[];
    double? tax, subtotal;
    var inHistory = false;
    for (var i = 0; i < lines.length; i++) {
      if (RegExp(r'history|previous\s*(bill|payment)\s*summary',
              caseSensitive: false)
          .hasMatch(lines[i])) {
        inHistory = true;
      }
      for (final c in _lineCandidates(lines, i, receipt: true)) {
        final label = c.$2;
        final isTax = taxLabel.hasMatch(label) &&
            !tier1.hasMatch(label) &&
            !tier2.hasMatch(label) &&
            !plainTotal.hasMatch(label.replaceAll(taxLabel, ''));
        if (subLabel.hasMatch(label)) subtotal ??= c.$1;
        if (isTax && !subLabel.hasMatch(label) && c.$1 < 100000) {
          tax = (tax ?? 0) + c.$1;
        }
        double s;
        if (hardNegative.hasMatch(label)) {
          s = -60;
        } else if (isTax && !subLabel.hasMatch(label)) {
          s = -55;
        } else if (negative.hasMatch(label) &&
            !tier1.hasMatch(label) &&
            !tier2.hasMatch(label)) {
          s = -50;
        } else if (tier1.hasMatch(label)) {
          s = 120;
        } else if (tier2.hasMatch(label)) {
          s = 95;
        } else if (plainTotal.hasMatch(label)) {
          s = 75;
        } else if (tier3.hasMatch(label)) {
          s = 45;
        } else {
          // Line item / unlabelled: later + bigger font = likelier total.
          s = 10 + (lines.isEmpty ? 0 : 15 * i / lines.length);
          if (maxH > 0 && i < heights.length) s += 10 * heights[i] / maxH;
          if (c.$1 >= 10) s += 5;
          if (c.$4) s += 5; // ₹ sign present
        }
        // Amount on the line right below a Total/Payable heading
        // (handwritten cash memo: printed "Total", handwritten amount
        // underneath) gets a proximity boost.
        if (i > 0 &&
            s >= 0 &&
            RegExp(r't[o0]ta[l1i]|payable|ચૂકવ|कुल',
                    caseSensitive: false)
                .hasMatch(lines[i - 1]) &&
            _tokensInLine(lines[i - 1]).isEmpty) {
          s += 40;
        }
        // Billing/payment history table amounts are past bills.
        if (inHistory && s < 95) s -= 40;
        if (c.$1 > 1000000 && s > 0) s = 20; // implausible bill total
        raw.add(AmountCandidate(
            value: c.$1, label: label, context: c.$3, score: s));
      }
    }
    if (raw.isEmpty) return (null, 0, const [], tax, subtotal, const []);
    var candidates = _dedupeCandidates(raw);
    // Arithmetic check: subtotal + tax ~= total boosts that candidate.
    if (subtotal != null && tax != null && tax > 0) {
      final expected = subtotal + tax;
      candidates = _dedupeCandidates([
        for (final c in candidates)
          c.score > -50 &&
                  ((c.value - expected).abs() <= 1 ||
                      (c.value - expected).abs() <= expected * 0.01)
              ? c.copyWith(score: c.score + 25)
              : c
      ]);
    }
    // Utility arithmetic: payable = total - subsidy/adjustment
    // (e.g. 5510.50 - 4569.52 = 940.98). An exact difference of the
    // two larger amounts is a strong payable signal, especially when
    // Gujarati labels could not be read by OCR at all.
    if (candidates.length >= 3) {
      final byValue = [...candidates]
        ..sort((a, b) => b.value.compareTo(a.value));
      final biggest = byValue.first;
      for (final b in byValue.skip(1)) {
        final diff = biggest.value - b.value;
        if (diff <= 0) continue;
        for (final c in candidates) {
          if (c.value == biggest.value || c.value == b.value) continue;
          if ((c.value - diff).abs() <= 1 &&
              c.score > -50 &&
              (c.score <= 60 || c.score >= 110)) {
            candidates = _dedupeCandidates([
              for (final x in candidates)
                x.value == c.value &&
                        normalizeAmountLabel(x.label) ==
                            normalizeAmountLabel(c.label)
                    ? x.copyWith(score: x.score + 50)
                    : x
            ]);
          }
        }
      }
    }
    final best = candidates.first;
    final conf = best.score >= 95
        ? 0.95
        : best.score >= 70
            ? 0.88
            : best.score >= 25
                ? 0.65
                : 0.5;
    return (
      best.value,
      conf,
      _alternatives(candidates, best.value),
      tax,
      subtotal,
      candidates
    );
  }

  // ---------- dates ----------
  // All dates become labelled candidates (bill date vs due date vs
  // period...). Scoring pre-selects the transaction/bill date; a future
  // due date is shown as a chip but never pre-selected.
  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'sept': 9, 'oct': 10, 'nov': 11,
    'dec': 12,
  };
  static int? _monthOf(String s) =>
      _months[s.toLowerCase().substring(0, s.length >= 3 ? 3 : s.length)];

  static DateTime? _validDate(int y, int mo, int d, int h, int mi) {
    if (mo < 1 || mo > 12 || d < 1 || d > 31 || y < 2000 || y > 2100) {
      return null;
    }
    final dt = DateTime(y, mo, d, h, mi);
    if (dt.month != mo || dt.day != d) return null; // overflow (31 Feb)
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

  static double _dateScore(String label, String context, DateTime date,
      DateTime now, double base) {
    final hay = (label == 'Date' ? context : label).toLowerCase();
    var s = base;
    if (RegExp(r'due\s*date|payment\s*due|last\s*date|pay\s*by|valid\s*(till|upto|up\s*to)|છેલ્લી|chhelli')
        .hasMatch(hay)) {
      s -= 50;
    } else if (RegExp(
            r'bill\s*date|invoice\s*date|transaction|payment\s*date|paid\s*on|dated|\bdate\b|\bdt\b|તારીખ|tarikh')
        .hasMatch(hay)) {
      s += 30;
    }
    if (RegExp(r'period|reading\s*date|from|validity|expiry|expires')
        .hasMatch(hay)) {
      s -= 20;
    }
    if (date.isAfter(now.add(const Duration(days: 1)))) s -= 35; // future
    return s;
  }

  static List<DateCandidate> _extractDateCandidates(
      List<String> lines, DateTime now) {
    final out = <DateCandidate>[];
    void add(DateTime? date, double base, String line, int start,
        {String prevLine = ''}) {
      if (date == null) return;
      var label = _cleanLabel(line.substring(0, start))
          .replaceAll(RegExp(r'\b\d+(\.\d+)?\b'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      // Date standing alone under its heading ("Due Date" / "15-01-2027")
      if (label.isEmpty &&
          RegExp(r'date|due|bill|period', caseSensitive: false)
              .hasMatch(prevLine)) {
        label = _cleanLabel(prevLine);
      }
      if (label.isEmpty) label = 'Date';
      out.add(DateCandidate(
        date: date,
        label: label,
        context: line.trim(),
        score: _dateScore(label, line, date, now, base),
      ));
    }

    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      final prevLine = li > 0 ? lines[li - 1] : '';
      final occupied = <(int, int)>[];
      bool free(int a, int b) =>
          occupied.every((o) => b <= o.$1 || a >= o.$2);
      void claim(RegExpMatch m) => occupied.add((m.start, m.end));

      // PhonePe: 10:25 am on 16 August 2026
      for (final m in RegExp(
              r'(\d{1,2}):(\d{2})\s*([ap]m)?\s+on\s+(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(5)!);
        if (mo == null || !free(m.start, m.end)) continue;
        final t = _timeOf(m.group(1), m.group(2), m.group(3));
        claim(m);
        add(
            _validDate(int.parse(m.group(6)!), mo, int.parse(m.group(4)!),
                t.$1, t.$2),
            55,
            line,
            m.start,
            prevLine: prevLine);
      }
      // Paytm receipt: 04:56 PM, 22 Dec 2026 (time first)
      for (final m in RegExp(
              r'(\d{1,2}):(\d{2})\s*([ap]m)\s*,?\s+(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(5)!);
        if (mo == null || !free(m.start, m.end)) continue;
        final t = _timeOf(m.group(1), m.group(2), m.group(3));
        claim(m);
        add(
            _validDate(int.parse(m.group(6)!), mo, int.parse(m.group(4)!),
                t.$1, t.$2),
            55,
            line,
            m.start,
            prevLine: prevLine);
      }
      // 07-FEB-25 (MSEDCL) / 19-May-25
      for (final m in RegExp(
              r'\b(\d{1,2})-([A-Za-z]{3})-(\d{2})\b',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(2)!);
        if (mo == null || !free(m.start, m.end)) continue;
        claim(m);
        add(
            _validDate(2000 + int.parse(m.group(3)!), mo,
                int.parse(m.group(1)!), 0, 0),
            50,
            line,
            m.start,
            prevLine: prevLine);
      }
      // 25 Oct 2026, 9:19 pm / 16 August 2026
      for (final m in RegExp(
              r'(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})(?:\s*,?\s*(?:at\s+)?(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(2)!);
        if (mo == null || !free(m.start, m.end)) continue;
        final t = _timeOf(m.group(4), m.group(5), m.group(6));
        claim(m);
        add(
            _validDate(int.parse(m.group(3)!), mo, int.parse(m.group(1)!),
                t.$1, t.$2),
            50,
            line,
            m.start,
            prevLine: prevLine);
      }
      // December 1, 2026 01:07 AM IST
      for (final m in RegExp(
              r'([A-Za-z]{3,9})\.?\s+(\d{1,2}),?\s+(\d{4})(?:\s+(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(1)!);
        if (mo == null || !free(m.start, m.end)) continue;
        final t = _timeOf(m.group(4), m.group(5), m.group(6));
        claim(m);
        add(
            _validDate(int.parse(m.group(3)!), mo, int.parse(m.group(2)!),
                t.$1, t.$2),
            50,
            line,
            m.start,
            prevLine: prevLine);
      }
      // yyyy-mm-dd
      for (final m in RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})').allMatches(line)) {
        if (!free(m.start, m.end)) continue;
        claim(m);
        add(
            _validDate(int.parse(m.group(1)!), int.parse(m.group(2)!),
                int.parse(m.group(3)!), 0, 0),
            45,
            line,
            m.start,
            prevLine: prevLine);
      }
      // dd/MM/yyyy, dd-MM-yy, 31-10-2026 05:28 PM (India-first)
      for (final m in RegExp(
              r'(^|[^0-9])(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})(?![0-9])(?:\s+(\d{1,2}):(\d{2})(?::\d{2})?\s*([ap]m)?)?',
              caseSensitive: false)
          .allMatches(line)) {
        if (!free(m.start, m.end)) continue;
        var y = int.parse(m.group(4)!);
        if (y < 100) y += 2000;
        final t = _timeOf(m.group(5), m.group(6), m.group(7));
        claim(m);
        add(
            _validDate(
                y, int.parse(m.group(3)!), int.parse(m.group(2)!), t.$1, t.$2),
            45,
            line,
            m.start + (m.group(1)?.length ?? 0),
            prevLine: prevLine);
      }
      // Paytm: 19 Aug, 04:41 PM (year missing -> current, minus 1 if future)
      for (final m in RegExp(
              r'(\d{1,2})\s+([A-Za-z]{3,9})\.?\s*,?\s+(\d{1,2}):(\d{2})\s*([ap]m)',
              caseSensitive: false)
          .allMatches(line)) {
        final mo = _monthOf(m.group(2)!);
        if (mo == null || !free(m.start, m.end)) continue;
        final t = _timeOf(m.group(3), m.group(4), m.group(5));
        var d = _validDate(
            now.year, mo, int.parse(m.group(1)!), t.$1, t.$2);
        if (d != null && d.isAfter(now.add(const Duration(days: 1)))) {
          d = _validDate(
              now.year - 1, mo, int.parse(m.group(1)!), t.$1, t.$2);
        }
        claim(m);
        add(d, 35, line, m.start);
      }
    }
    // Dedupe same date + same label; keep the best score.
    final byKey = <String, DateCandidate>{};
    for (final c in out) {
      final key = '${c.date.toIso8601String()}|${normalizeAmountLabel(c.label)}';
      final old = byKey[key];
      if (old == null || c.score > old.score) byKey[key] = c;
    }
    return byKey.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
  }

  static (DateTime?, double) _pickDate(
      List<DateCandidate> candidates, DateTime now) {
    for (final c in candidates) {
      if (c.date.isAfter(now.add(const Duration(days: 1)))) continue;
      final conf = c.score >= 75
          ? 0.95
          : c.score >= 55
              ? 0.9
              : c.score >= 40
                  ? 0.85
                  : c.score >= 20
                      ? 0.7
                      : 0.55;
      return (c.date, conf);
    }
    return (null, 0); // only future dates (due date): user taps a chip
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
        'broadband', 'gas', 'water bill', 'dth', 'tata play',
        'torrent power', 'dgvcl', 'ugvcl', 'pgvcl', 'mgvcl',
        'dakshin gujarat vij', 'વીજ', 'बिजली'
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
