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
  });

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
      );

  Map<String, Object?> toJson() => toMap();
  factory Txn.fromJson(Map<String, dynamic> j) => Txn.fromMap(j);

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
