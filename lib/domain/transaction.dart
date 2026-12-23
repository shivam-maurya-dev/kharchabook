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
      );

  /// Next due date for a recurring transaction, or null.
  DateTime? nextDue() {
    if (!isRecurring) return null;
    switch (recurrence) {
      case 'daily':
        return date.add(const Duration(days: 1));
      case 'weekly':
        return date.add(const Duration(days: 7));
      case 'monthly':
        return DateTime(date.year, date.month + 1, date.day);
      case 'yearly':
        return DateTime(date.year + 1, date.month, date.day);
      default:
        return null;
    }
  }
}
