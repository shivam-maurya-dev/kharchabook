class Budget {
  final int? id;
  final String category; // 'Overall' or a category name
  final double limit;
  final int month; // 1-12
  final int year;
  const Budget({this.id, required this.category, required this.limit, required this.month, required this.year});
  Map<String, Object?> toMap() =>
      {'id': id, 'category': category, 'limitAmount': limit, 'month': month, 'year': year};
  factory Budget.fromMap(Map<String, Object?> m) => Budget(
        id: m['id'] as int?,
        category: m['category'] as String,
        limit: (m['limitAmount'] as num).toDouble(),
        month: m['month'] as int,
        year: m['year'] as int,
      );
  Map<String, Object?> toJson() => toMap();
  factory Budget.fromJson(Map<String, dynamic> j) => Budget.fromMap(j);
}
