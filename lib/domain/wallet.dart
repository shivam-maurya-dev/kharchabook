class Wallet {
  final int? id;
  final String name;
  final String type; // Cash, Bank, UPI, Card
  final double openingBalance;
  const Wallet({this.id, required this.name, this.type = 'Cash', this.openingBalance = 0});
  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'type': type, 'openingBalance': openingBalance};
  factory Wallet.fromMap(Map<String, Object?> m) => Wallet(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: (m['type'] ?? 'Cash') as String,
        openingBalance: ((m['openingBalance'] ?? 0) as num).toDouble(),
      );
  Map<String, Object?> toJson() => toMap();
  factory Wallet.fromJson(Map<String, dynamic> j) => Wallet.fromMap(j);
  Wallet copyWith({String? name, String? type, double? openingBalance}) => Wallet(
        id: id,
        name: name ?? this.name,
        type: type ?? this.type,
        openingBalance: openingBalance ?? this.openingBalance,
      );
}
