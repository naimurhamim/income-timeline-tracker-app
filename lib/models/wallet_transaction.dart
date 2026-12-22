import 'package:uuid/uuid.dart';

/// Represents a money movement or adjustment on liquid cash/bank wallets.
///
/// Transactions triggered by marking an income entry received carry
/// [sourceEntryId], and subsequent splits/transfers from that deposit stay
/// linked to the same [sourceEntryId] so an Undo can reverse the full chain.
class WalletTransaction {
  static const String typeIncomeCredit = 'income_credit';
  static const String typeTransfer = 'transfer';
  static const String typeManualAdjust = 'manual_adjust';

  static const _uuid = Uuid();
  static const _unset = Object();

  final String id;
  final String type;
  final String? fromWalletId;
  final String? toWalletId;
  final double amount;
  final String? sourceEntryId;
  final String? note;
  final DateTime timestamp;

  WalletTransaction({
    String? id,
    required this.type,
    this.fromWalletId,
    this.toWalletId,
    required double amount,
    this.sourceEntryId,
    this.note,
    DateTime? timestamp,
  })  : id = id ?? newId(),
        amount = amount < 0 ? 0.0 : amount,
        timestamp = timestamp ?? DateTime.now();

  /// Generates a new unique transaction ID.
  static String newId() => _uuid.v4();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'from_wallet_id': fromWalletId,
      'to_wallet_id': toWalletId,
      'amount': amount,
      'source_entry_id': sourceEntryId,
      'note': note,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory WalletTransaction.fromMap(Map<String, dynamic> map) {
    final rawFrom = map['from_wallet_id'] ?? map['fromWalletId'];
    final rawTo = map['to_wallet_id'] ?? map['toWalletId'];
    final rawSource = map['source_entry_id'] ?? map['sourceEntryId'];
    return WalletTransaction(
      id: map['id']?.toString(),
      type: map['type']?.toString() ?? typeTransfer,
      fromWalletId: rawFrom?.toString(),
      toWalletId: rawTo?.toString(),
      amount: ((map['amount'] ?? 0) as num).toDouble(),
      sourceEntryId: rawSource?.toString(),
      note: map['note']?.toString(),
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  WalletTransaction copyWith({
    String? id,
    String? type,
    Object? fromWalletId = _unset,
    Object? toWalletId = _unset,
    double? amount,
    Object? sourceEntryId = _unset,
    Object? note = _unset,
    DateTime? timestamp,
  }) {
    return WalletTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      fromWalletId: fromWalletId == _unset
          ? this.fromWalletId
          : fromWalletId as String?,
      toWalletId:
          toWalletId == _unset ? this.toWalletId : toWalletId as String?,
      amount: amount ?? this.amount,
      sourceEntryId: sourceEntryId == _unset
          ? this.sourceEntryId
          : sourceEntryId as String?,
      note: note == _unset ? this.note : note as String?,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
