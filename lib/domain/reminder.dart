class BillReminder {
  final int? id;
  final String title;
  final double amount;
  final DateTime dueDate;
  final bool isPaid;
  final String recurrence; // none, monthly, yearly
  const BillReminder({
    this.id,
    required this.title,
    required this.amount,
    required this.dueDate,
    this.isPaid = false,
    this.recurrence = 'monthly',
  });
  bool get isOverdue => !isPaid && dueDate.isBefore(DateTime.now());
  int get daysLeft => dueDate.difference(DateTime.now()).inDays;
  Map<String, Object?> toMap() => {
        'id': id, 'title': title, 'amount': amount,
        'dueDate': dueDate.toIso8601String(), 'isPaid': isPaid ? 1 : 0,
        'recurrence': recurrence,
      };
  factory BillReminder.fromMap(Map<String, Object?> m) => BillReminder(
        id: m['id'] as int?,
        title: m['title'] as String,
        amount: (m['amount'] as num).toDouble(),
        dueDate: DateTime.parse(m['dueDate'] as String),
        isPaid: (m['isPaid'] ?? 0) == 1 || m['isPaid'] == true,
        recurrence: (m['recurrence'] ?? 'monthly') as String,
      );
  Map<String, Object?> toJson() => toMap();
  factory BillReminder.fromJson(Map<String, dynamic> j) => BillReminder.fromMap(j);
  BillReminder copyWith({bool? isPaid, DateTime? dueDate}) => BillReminder(
        id: id, title: title, amount: amount,
        dueDate: dueDate ?? this.dueDate, isPaid: isPaid ?? this.isPaid,
        recurrence: recurrence,
      );
}
