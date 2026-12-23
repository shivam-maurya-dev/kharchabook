class SavingsGoal {
  final int? id;
  final String name;
  final double target;
  final double saved;
  final DateTime? deadline;
  const SavingsGoal({this.id, required this.name, required this.target, this.saved = 0, this.deadline});
  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();
  double get remaining => (target - saved).clamp(0, double.infinity).toDouble();
  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'target': target, 'saved': saved,
        'deadline': deadline?.toIso8601String(),
      };
  factory SavingsGoal.fromMap(Map<String, Object?> m) => SavingsGoal(
        id: m['id'] as int?,
        name: m['name'] as String,
        target: (m['target'] as num).toDouble(),
        saved: ((m['saved'] ?? 0) as num).toDouble(),
        deadline: m['deadline'] == null ? null : DateTime.parse(m['deadline'] as String),
      );
  Map<String, Object?> toJson() => toMap();
  factory SavingsGoal.fromJson(Map<String, dynamic> j) => SavingsGoal.fromMap(j);
  SavingsGoal copyWith({double? saved}) =>
      SavingsGoal(id: id, name: name, target: target, saved: saved ?? this.saved, deadline: deadline);
}
