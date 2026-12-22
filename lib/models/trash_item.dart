import 'dart:math' as math;
import 'package:uuid/uuid.dart';

/// Soft-deleted record (Income entry, Investment, or Cash wallet) held in Trash
/// for [retentionDays] days before automatic permanent purge.
class TrashItem {
  static const String typeEntry = 'entry';
  static const String typeInvestment = 'investment';
  static const String typeWallet = 'wallet';

  static const String reasonDeleted = 'deleted';
  static const String reasonEncashed = 'encashed';

  static const int retentionDays = 30;
  static const _uuid = Uuid();

  final String id;
  final String itemType;
  final String originalId;
  final String title;
  final String? subtitle;
  final double amount;
  final String payloadJson;
  final String reason;
  final String? encashSourceId;
  final DateTime deletedAt;

  TrashItem({
    String? id,
    required this.itemType,
    required this.originalId,
    required this.title,
    this.subtitle,
    required this.amount,
    required this.payloadJson,
    this.reason = reasonDeleted,
    this.encashSourceId,
    DateTime? deletedAt,
  })  : id = id ?? newId(),
        deletedAt = deletedAt ?? DateTime.now();

  static String newId() => _uuid.v4();

  /// Number of whole calendar days left before auto-purge.
  int daysRemaining([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final deletedDay = DateTime(deletedAt.year, deletedAt.month, deletedAt.day);
    final elapsed = today.difference(deletedDay).inDays;
    return math.max(0, retentionDays - math.max(0, elapsed));
  }

  /// Whether this item has aged past [retentionDays] and should be purged.
  bool isExpired([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final deletedDay = DateTime(deletedAt.year, deletedAt.month, deletedAt.day);
    return today.difference(deletedDay).inDays >= retentionDays;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'item_type': itemType,
      'original_id': originalId,
      'title': title,
      'subtitle': subtitle,
      'amount': amount,
      'payload_json': payloadJson,
      'reason': reason,
      'encash_source_id': encashSourceId,
      'deleted_at': deletedAt.toIso8601String(),
    };
  }

  factory TrashItem.fromMap(Map<String, dynamic> map) {
    final parsedDeleted =
        DateTime.tryParse(map['deleted_at']?.toString() ?? '') ??
            DateTime.now();
    final rawReason = (map['reason']?.toString() ?? '').trim();
    final rawEncash = (map['encash_source_id']?.toString() ?? '').trim();
    return TrashItem(
      id: map['id']?.toString(),
      itemType: (map['item_type']?.toString() ?? typeEntry).trim(),
      originalId: map['original_id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Deleted Item',
      subtitle: map['subtitle']?.toString(),
      amount: (map['amount'] is num)
          ? (map['amount'] as num).toDouble()
          : (double.tryParse(map['amount']?.toString() ?? '') ?? 0.0),
      payloadJson: map['payload_json']?.toString() ?? '{}',
      reason: rawReason.isEmpty ? reasonDeleted : rawReason,
      encashSourceId: rawEncash.isEmpty ? null : rawEncash,
      deletedAt: parsedDeleted,
    );
  }
}
