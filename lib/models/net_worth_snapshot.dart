/// Monthly snapshot of total net worth (`Invested + Cash`) captured silently
/// as balances change so users can track long-term growth without manual input.
class NetWorthSnapshot {
  final String monthKey; // YYYY-MM
  final double totalInvested;
  final double totalCash;
  final DateTime updatedAt;

  const NetWorthSnapshot({
    required this.monthKey,
    required this.totalInvested,
    required this.totalCash,
    required this.updatedAt,
  });

  double get totalAssets => totalInvested + totalCash;

  static String monthKeyFor(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$year-$month';
  }

  DateTime? get monthDate {
    final parts = monthKey.split('-');
    if (parts.length != 2) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (y == null || m == null || m < 1 || m > 12) return null;
    return DateTime(y, m, 1);
  }

  Map<String, dynamic> toMap() {
    return {
      'month_key': monthKey,
      'total_invested': totalInvested,
      'total_cash': totalCash,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory NetWorthSnapshot.fromMap(Map<String, dynamic> map) {
    final rawMonth =
        (map['month_key'] ?? map['monthKey'] ?? '').toString().trim();
    return NetWorthSnapshot(
      monthKey: rawMonth.isNotEmpty ? rawMonth : monthKeyFor(DateTime.now()),
      totalInvested:
          ((map['total_invested'] ?? map['totalInvested'] ?? 0) as num)
              .toDouble(),
      totalCash:
          ((map['total_cash'] ?? map['totalCash'] ?? 0) as num).toDouble(),
      updatedAt: DateTime.tryParse(
            (map['updated_at'] ?? map['updatedAt'])?.toString() ?? '',
          ) ??
          DateTime.now(),
    );
  }
}
