import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../theme/app_colors.dart';

/// Preset metadata for a built-in or custom cash/wallet account type.
class WalletTypePreset {
  final String name;
  final String icon;
  final String color;

  const WalletTypePreset({
    required this.name,
    required this.icon,
    required this.color,
  });

  Color get displayColor => WalletModel.parseColor(color);
}

/// Represents a liquid cash or spending account (e.g. Bank, bKash, Nagad, Cash).
class WalletModel {
  final String id;
  final String title;
  final double balance;
  final String type;
  final String icon;
  final String color;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const _uuid = Uuid();
  static const _unset = Object();

  WalletModel({
    String? id,
    required this.title,
    required this.balance,
    required this.type,
    this.icon = 'payments',
    this.color = '#14452F',
    this.notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : id = id ?? newId(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  static const String defaultBankAccountId = 'default_bank_account';
  static const String defaultBankAccountTitle = 'Bank Account';

  /// Generates a new unique wallet ID.
  static String newId() => _uuid.v4();

  /// Auto-created landing wallet when received income has no specific account chosen.
  factory WalletModel.defaultBankAccount({double balance = 0}) {
    return WalletModel(
      id: defaultBankAccountId,
      title: defaultBankAccountTitle,
      balance: balance,
      type: 'Bank',
      icon: 'account_balance',
      color: '#14452F',
    );
  }

  /// Built-in liquid cash & wallet account types.
  static const List<WalletTypePreset> defaultTypes = [
    WalletTypePreset(
      name: 'Bank',
      icon: 'account_balance',
      color: '#14452F',
    ),
    WalletTypePreset(
      name: 'bKash',
      icon: 'phone_android',
      color: '#E2136E',
    ),
    WalletTypePreset(
      name: 'Nagad',
      icon: 'smartphone',
      color: '#F26522',
    ),
    WalletTypePreset(
      name: 'Rocket',
      icon: 'bolt',
      color: '#8C3494',
    ),
    WalletTypePreset(
      name: 'Cash',
      icon: 'payments',
      color: '#2E7D32',
    ),
    WalletTypePreset(
      name: 'Card',
      icon: 'credit_card',
      color: '#1E88E5',
    ),
  ];

  /// Supported Material icons for built-in and custom cash accounts.
  static const Map<String, IconData> iconOptions = {
    'account_balance': Icons.account_balance_rounded,
    'phone_android': Icons.phone_android_rounded,
    'smartphone': Icons.smartphone_rounded,
    'bolt': Icons.bolt_rounded,
    'payments': Icons.payments_rounded,
    'credit_card': Icons.credit_card_rounded,
    'wallet': Icons.account_balance_wallet_rounded,
    'savings': Icons.savings_rounded,
    'store': Icons.storefront_rounded,
    'star': Icons.star_rounded,
    'category': Icons.category_rounded,
  };

  static IconData iconDataFor(String iconKey) {
    return iconOptions[iconKey] ?? Icons.payments_rounded;
  }

  static WalletTypePreset? presetForType(String type) {
    final normalized = type.trim().toLowerCase();
    for (final preset in defaultTypes) {
      if (preset.name.toLowerCase() == normalized) return preset;
    }
    return null;
  }

  static Color parseColor(String hex) {
    try {
      final cleaned = hex.trim().replaceFirst('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('FF$cleaned', radix: 16));
      }
      if (cleaned.length == 8) {
        return Color(int.parse(cleaned, radix: 16));
      }
    } catch (_) {}
    return AppColors.deepForest;
  }

  Color get displayColor => parseColor(color);

  /// Same map format is used for SQLite, Drive, and JSON backups.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'balance': balance,
      'type': type,
      'icon': icon,
      'color': color,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory WalletModel.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    return WalletModel(
      id: map['id'].toString(),
      title: map['title'] as String,
      balance: ((map['balance'] ?? map['amount'] ?? 0) as num).toDouble(),
      type: map['type'] as String? ?? 'Cash',
      icon: map['icon'] as String? ?? 'payments',
      color: map['color'] as String? ?? '#14452F',
      notes: map['notes'] as String?,
      createdAt: _asDate(map['created_at']) ?? now,
      updatedAt: _asDate(map['updated_at']) ?? now,
    );
  }

  static DateTime? _asDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  WalletModel copyWith({
    String? id,
    String? title,
    double? balance,
    String? type,
    String? icon,
    String? color,
    Object? notes = _unset,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return WalletModel(
      id: id ?? this.id,
      title: title ?? this.title,
      balance: balance ?? this.balance,
      type: type ?? this.type,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      notes: notes == _unset ? this.notes : notes as String?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
