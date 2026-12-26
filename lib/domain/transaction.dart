enum TxnType { expense, income, transfer }

class Txn {
  final int? id;
  final double amount;
  final String category;
  final TxnType type;
  final DateTime date;
  final String note;
  final String paymentMode;
  final String wallet; // wallet name, e.g. Cash / Bank / UPI
  final String toWallet; // for transfers
  final bool isRecurring;
  final String recurrence; // none, daily, weekly, monthly, yearly
  final String attachmentPath; // bill/receipt photo path, '' if none
  final int? recurringParentId;
  final String payee;
  final String tags; // comma separated
  final String utr; // UPI reference from screenshot OCR (duplicate key)
  final String vpa; // UPI id from screenshot OCR (learning key)
  final String gstin; // shop GSTIN from bill OCR (learning key)
  final String source; // manual | upi_screenshot | receipt | paste
  final String imageHash; // sha256 of attached bill photo
  // v2.13 mega fields (schema v8). All optional with safe defaults so
  // old backups / old DB rows load unchanged.
  final String book; // ledger/book name, e.g. Personal / Home / Shop
  final String subcategory;
  final bool cleared; // reconciled against bank statement
  final String deletedAt; // ISO timestamp when trashed, '' = not trashed
  final String splitGroup; // group id shared by split-entry parts
  final int? refundOf; // id of the original txn this refunds
  final double gstRate; // GST % on this txn (0 = none / unknown)

  const Txn({
    this.id,
    required this.amount,
    required this.category,
    required this.type,
    required this.date,
    this.note = '',
    this.paymentMode = 'Cash',
    this.wallet = 'Cash',
    this.toWallet = '',
    this.isRecurring = false,
    this.recurrence = 'none',
    this.attachmentPath = '',
    this.recurringParentId,
    this.payee = '',
    this.tags = '',
    this.utr = '',
    this.vpa = '',
    this.gstin = '',
    this.source = 'manual',
    this.imageHash = '',
    this.book = 'Personal',
    this.subcategory = '',
    this.cleared = false,
    this.deletedAt = '',
    this.splitGroup = '',
    this.refundOf,
    this.gstRate = 0.0,
  });

  bool get isTrashed => deletedAt.isNotEmpty;

  Map<String, Object?> toMap() => {
        'id': id,
        'amount': amount,
        'category': category,
        'type': type.name,
        'date': date.toIso8601String(),
        'note': note,
        'paymentMode': paymentMode,
        'wallet': wallet,
        'toWallet': toWallet,
        'isRecurring': isRecurring ? 1 : 0,
        'recurrence': recurrence,
        'attachmentPath': attachmentPath,
        'recurringParentId': recurringParentId,
        'payee': payee,
        'tags': tags,
        'utr': utr,
        'vpa': vpa,
        'gstin': gstin,
        'source': source,
        'imageHash': imageHash,
        'book': book,
        'subcategory': subcategory,
        'cleared': cleared ? 1 : 0,
        'deletedAt': deletedAt,
        'splitGroup': splitGroup,
        'refundOf': refundOf,
        'gstRate': gstRate,
      };

  factory Txn.fromMap(Map<String, Object?> m) => Txn(
        id: m['id'] as int?,
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        type: TxnType.values.byName(m['type'] as String),
        date: DateTime.parse(m['date'] as String),
        note: (m['note'] ?? '') as String,
        paymentMode: (m['paymentMode'] ?? 'Cash') as String,
        wallet: (m['wallet'] ?? 'Cash') as String,
        toWallet: (m['toWallet'] ?? '') as String,
        isRecurring: (m['isRecurring'] ?? 0) == 1 || m['isRecurring'] == true,
        recurrence: (m['recurrence'] ?? 'none') as String,
        attachmentPath: (m['attachmentPath'] ?? '') as String,
        recurringParentId: m['recurringParentId'] as int?,
        payee: (m['payee'] ?? '') as String,
        tags: (m['tags'] ?? '') as String,
        utr: (m['utr'] ?? '') as String,
        vpa: (m['vpa'] ?? '') as String,
        gstin: (m['gstin'] ?? '') as String,
        source: (m['source'] ?? 'manual') as String,
        imageHash: (m['imageHash'] ?? '') as String,
        // Safe defaults for pre-v8 rows/backups; tolerate num/String
        // encodings a hand-edited or older backup might contain.
        book: _str(m['book']).isEmpty ? 'Personal' : _str(m['book']),
        subcategory: _str(m['subcategory']),
        cleared: m['cleared'] == 1 || m['cleared'] == true || m['cleared'] == '1',
        deletedAt: _str(m['deletedAt']),
        splitGroup: _str(m['splitGroup']),
        refundOf: _intOrNull(m['refundOf']),
        gstRate: _double(m['gstRate']),
      );

  static String _str(Object? v) => v == null ? '' : v.toString();
  static int? _intOrNull(Object? v) =>
      v is num ? v.toInt() : int.tryParse(_str(v));
  static double _double(Object? v) =>
      v is num ? v.toDouble() : (double.tryParse(_str(v)) ?? 0.0);

  Map<String, Object?> toJson() => toMap();
  factory Txn.fromJson(Map<String, dynamic> j) => Txn.fromMap(j);

  static const _unset = Object();

  Txn copyWith({
    int? id,
    double? amount,
    String? category,
    TxnType? type,
    DateTime? date,
    String? note,
    String? paymentMode,
    String? wallet,
    String? toWallet,
    bool? isRecurring,
    String? recurrence,
    String? attachmentPath,
    int? recurringParentId,
    String? payee,
    String? tags,
    String? utr,
    String? vpa,
    String? gstin,
    String? source,
    String? imageHash,
    String? book,
    String? subcategory,
    bool? cleared,
    String? deletedAt,
    String? splitGroup,
    Object? refundOf = _unset,
    double? gstRate,
  }) =>
      Txn(
        id: id ?? this.id,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        type: type ?? this.type,
        date: date ?? this.date,
        note: note ?? this.note,
        paymentMode: paymentMode ?? this.paymentMode,
        wallet: wallet ?? this.wallet,
        toWallet: toWallet ?? this.toWallet,
        isRecurring: isRecurring ?? this.isRecurring,
        recurrence: recurrence ?? this.recurrence,
        attachmentPath: attachmentPath ?? this.attachmentPath,
        recurringParentId: recurringParentId ?? this.recurringParentId,
        payee: payee ?? this.payee,
        tags: tags ?? this.tags,
        utr: utr ?? this.utr,
        vpa: vpa ?? this.vpa,
        gstin: gstin ?? this.gstin,
        source: source ?? this.source,
        imageHash: imageHash ?? this.imageHash,
        book: book ?? this.book,
        subcategory: subcategory ?? this.subcategory,
        cleared: cleared ?? this.cleared,
        deletedAt: deletedAt ?? this.deletedAt,
        splitGroup: splitGroup ?? this.splitGroup,
        refundOf:
            identical(refundOf, _unset) ? this.refundOf : refundOf as int?,
        gstRate: gstRate ?? this.gstRate,
      );

  /// Next occurrence strictly after [from] for this recurrence rule.
  DateTime? nextDueFrom(DateTime from) {
    if (!isRecurring) return null;
    switch (recurrence) {
      case 'daily':
        return from.add(const Duration(days: 1));
      case 'weekly':
        return from.add(const Duration(days: 7));
      case 'monthly':
        return _addMonths(from, 1);
      case 'yearly':
        return _addMonths(from, 12);
      default:
        return null;
    }
  }

  static DateTime _addMonths(DateTime d, int months) {
    final target = DateTime(d.year, d.month + months, 1);
    final lastDay = DateTime(target.year, target.month + 1, 0).day;
    final day = d.day > lastDay ? lastDay : d.day;
    return DateTime(target.year, target.month, day, d.hour, d.minute);
  }

  /// Next due date for a recurring transaction, or null.
  DateTime? nextDue() => nextDueFrom(date);
}
