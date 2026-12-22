import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import 'category.dart';
import 'entry.dart';
import 'investment.dart';
import 'net_worth_snapshot.dart';
import 'security_settings.dart';
import 'trash_item.dart';
import 'wallet.dart';
import 'wallet_transaction.dart';

/// Complete, self-contained H-AssetFlow backup snapshot for Google Drive
/// (`appDataFolder`) and offline JSON Export/Import.
@immutable
class CloudBackupPayload {
  static const String backupAppId = 'money_tracker';

  const CloudBackupPayload({
    this.schemaVersion = 7,
    required this.updatedAt,
    this.currencyCode = 'BDT',
    required this.categories,
    required this.entries,
    required this.investments,
    this.wallets = const [],
    this.walletTransactions = const [],
    this.netWorthSnapshots = const [],
    this.trashItems = const [],
    this.security,
  });

  final int schemaVersion;
  final DateTime updatedAt;
  final String currencyCode;
  final List<CategoryModel> categories;
  final List<EntryModel> entries;
  final List<InvestmentModel> investments;
  final List<WalletModel> wallets;
  final List<WalletTransaction> walletTransactions;
  final List<NetWorthSnapshot> netWorthSnapshots;
  final List<TrashItem> trashItems;
  final SecuritySettings? security;

  bool get isMeaningfullyEmpty =>
      entries.isEmpty &&
      investments.isEmpty &&
      wallets.isEmpty &&
      walletTransactions.isEmpty &&
      trashItems.isEmpty &&
      categories.where((c) => !c.isDefault).isEmpty;

  Map<String, dynamic> toBackupJson({bool includeSecurity = true}) {
    final nowIso = updatedAt.toIso8601String();
    return {
      'app': backupAppId,
      'version': schemaVersion,
      'schemaVersion': schemaVersion,
      'createdAt': nowIso,
      'updatedAt': nowIso,
      'currency': currencyCode,
      'categories': categories.map((c) => c.toMap()).toList(),
      'entries': entries.map((e) => e.toMap()).toList(),
      'investments': investments.map((i) => i.toMap()).toList(),
      'wallets': wallets.map((w) => w.toMap()).toList(),
      'walletTransactions': walletTransactions.map((t) => t.toMap()).toList(),
      'netWorthSnapshots': netWorthSnapshots.map((s) => s.toMap()).toList(),
      'trashItems': trashItems.map((item) => item.toMap()).toList(),
      if (includeSecurity && security != null) 'security': security!.toMap(),
    };
  }

  String toJsonString({bool pretty = false, bool includeSecurity = true}) {
    final map = toBackupJson(includeSecurity: includeSecurity);
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(map);
    }
    return jsonEncode(map);
  }

  /// Parses v2 (legacy), v3, or v4 H-AssetFlow / MoneyTracker JSON backups cleanly.
  factory CloudBackupPayload.fromBackupJson(Map<String, dynamic> map) {
    final appTag = map['app']?.toString();
    if (appTag != null &&
        appTag.isNotEmpty &&
        appTag != backupAppId &&
        appTag != 'h_assetflow') {
      throw const FormatException(
        'This is not a valid H-AssetFlow backup file.',
      );
    }

    final hasSection = map['entries'] is List ||
        map['categories'] is List ||
        map['investments'] is List ||
        map['wallets'] is List ||
        map['trashItems'] is List;
    if (!hasSection) {
      throw const FormatException(
        'This is not a valid H-AssetFlow backup file.',
      );
    }

    final rawCategories = map['categories'] as List<dynamic>? ?? const [];
    final categories = <CategoryModel>[];
    for (final raw in rawCategories) {
      if (raw is Map) {
        try {
          categories.add(CategoryModel.fromMap(Map<String, dynamic>.from(raw)));
        } catch (e) {
          debugPrint('Skipping invalid category during parse: $e');
        }
      }
    }

    final rawEntries = map['entries'] as List<dynamic>? ?? const [];
    final entries = <EntryModel>[];
    for (final raw in rawEntries) {
      if (raw is Map) {
        try {
          entries.add(EntryModel.fromMap(Map<String, dynamic>.from(raw)));
        } catch (e) {
          debugPrint('Skipping invalid entry during parse: $e');
        }
      }
    }

    final rawInvestments = map['investments'] as List<dynamic>? ?? const [];
    final investments = <InvestmentModel>[];
    for (final raw in rawInvestments) {
      if (raw is Map) {
        try {
          investments
              .add(InvestmentModel.fromMap(Map<String, dynamic>.from(raw)));
        } catch (e) {
          debugPrint('Skipping invalid investment during parse: $e');
        }
      }
    }

    final rawWallets = map['wallets'] as List<dynamic>? ?? const [];
    final wallets = <WalletModel>[];
    for (final raw in rawWallets) {
      if (raw is Map) {
        try {
          wallets.add(WalletModel.fromMap(Map<String, dynamic>.from(raw)));
        } catch (e) {
          debugPrint('Skipping invalid wallet during parse: $e');
        }
      }
    }

    final rawTxs = map['walletTransactions'] as List<dynamic>? ?? const [];
    final walletTransactions = <WalletTransaction>[];
    for (final raw in rawTxs) {
      if (raw is Map) {
        try {
          walletTransactions.add(
            WalletTransaction.fromMap(Map<String, dynamic>.from(raw)),
          );
        } catch (e) {
          debugPrint('Skipping invalid wallet transaction during parse: $e');
        }
      }
    }

    final rawSnapshots = map['netWorthSnapshots'] as List<dynamic>? ?? const [];
    final netWorthSnapshots = <NetWorthSnapshot>[];
    for (final raw in rawSnapshots) {
      if (raw is Map) {
        try {
          netWorthSnapshots.add(
            NetWorthSnapshot.fromMap(Map<String, dynamic>.from(raw)),
          );
        } catch (e) {
          debugPrint('Skipping invalid net worth snapshot during parse: $e');
        }
      }
    }

    final rawTrash = map['trashItems'] as List<dynamic>? ?? const [];
    final trashItems = <TrashItem>[];
    for (final raw in rawTrash) {
      if (raw is Map) {
        try {
          trashItems.add(TrashItem.fromMap(Map<String, dynamic>.from(raw)));
        } catch (e) {
          debugPrint('Skipping invalid trash item during parse: $e');
        }
      }
    }

    final rawVersion = map['schemaVersion'] ?? map['version'];
    final schemaVersion = rawVersion is num ? rawVersion.toInt() : 2;
    final parsedUpdated =
        DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
            DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
            DateTime.now();
    final currency = (map['currency']?.toString() ?? '').trim();
    SecuritySettings? parsedSecurity;
    final rawSecurity = map['security'];
    if (rawSecurity is Map) {
      try {
        parsedSecurity = SecuritySettings.fromMap(
          Map<String, dynamic>.from(rawSecurity),
        );
      } catch (e) {
        debugPrint('Skipping invalid security settings during parse: $e');
      }
    }

    return CloudBackupPayload(
      schemaVersion: schemaVersion,
      updatedAt: parsedUpdated,
      currencyCode: currency.isNotEmpty ? currency : 'BDT',
      categories: categories,
      entries: entries,
      investments: investments,
      wallets: wallets,
      walletTransactions: walletTransactions,
      netWorthSnapshots: netWorthSnapshots,
      trashItems: trashItems,
      security: parsedSecurity,
    );
  }

  factory CloudBackupPayload.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException(
        'This is not a valid H-AssetFlow backup file.',
      );
    }
    return CloudBackupPayload.fromBackupJson(
      Map<String, dynamic>.from(decoded),
    );
  }

  /// Merges this incoming/cloud snapshot with [local] without creating duplicates.
  CloudBackupPayload mergeWithLocal(CloudBackupPayload local) {
    final merged = mergeIncoming(
      existing: local.categories,
      existingEntries: local.entries,
      existingInvestments: local.investments,
      existingWallets: local.wallets,
      incomingCategories: categories,
      incomingEntries: entries,
      incomingInvestments: investments,
      incomingWallets: wallets,
    );

    final categoryById = <String, CategoryModel>{
      for (final c in local.categories) c.id: c,
    };
    for (final c in merged.categories) {
      categoryById[c.id] = c;
    }

    final entryById = <String, EntryModel>{
      for (final e in local.entries) e.id: e,
    };
    for (final e in merged.entries) {
      final existing = entryById[e.id];
      if (existing == null || !existing.updatedAt.isAfter(e.updatedAt)) {
        entryById[e.id] = e;
      }
    }

    final investmentById = <String, InvestmentModel>{
      for (final inv in local.investments) inv.id: inv,
    };
    for (final inv in merged.investments) {
      final existing = investmentById[inv.id];
      if (existing == null || !existing.updatedAt.isAfter(inv.updatedAt)) {
        investmentById[inv.id] = inv;
      }
    }

    final walletById = <String, WalletModel>{
      for (final w in local.wallets) w.id: w,
    };
    for (final w in merged.wallets) {
      final existing = walletById[w.id];
      if (existing == null || !existing.updatedAt.isAfter(w.updatedAt)) {
        walletById[w.id] = w;
      }
    }

    final cloudIsNewer = updatedAt.isAfter(local.updatedAt);
    final String resolvedCurrency;
    if (currencyCode.isNotEmpty &&
        currencyCode != 'BDT' &&
        (cloudIsNewer || local.currencyCode == 'BDT')) {
      resolvedCurrency = currencyCode;
    } else if (cloudIsNewer &&
        !isMeaningfullyEmpty &&
        currencyCode.isNotEmpty) {
      resolvedCurrency = currencyCode;
    } else if (local.currencyCode.isNotEmpty) {
      resolvedCurrency = local.currencyCode;
    } else {
      resolvedCurrency = 'BDT';
    }

    final mergedEntries = entryById.values.toList()
      ..sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
    final mergedInvestments = investmentById.values.toList()
      ..sort((a, b) {
        final cmp = b.investedDate.compareTo(a.investedDate);
        return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
      });
    final mergedWallets = walletById.values.toList()
      ..sort((a, b) {
        final cmp = b.balance.compareTo(a.balance);
        return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
      });
    final mergedCategories = categoryById.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final resolvedSecurity = SecuritySettings.resolve(
      cloud: security,
      local: local.security,
    );

    final txById = <String, WalletTransaction>{
      for (final t in local.walletTransactions) t.id: t,
    };
    for (final t in walletTransactions) {
      txById.putIfAbsent(t.id, () => t);
    }
    final mergedTransactions = txById.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final snapByMonth = <String, NetWorthSnapshot>{
      for (final s in local.netWorthSnapshots) s.monthKey: s,
    };
    for (final s in netWorthSnapshots) {
      final existing = snapByMonth[s.monthKey];
      if (existing == null || s.updatedAt.isAfter(existing.updatedAt)) {
        snapByMonth[s.monthKey] = s;
      }
    }
    final mergedSnapshots = snapByMonth.values.toList()
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));

    final trashById = <String, TrashItem>{
      for (final t in local.trashItems) t.id: t,
    };
    for (final t in trashItems) {
      final existing = trashById[t.id];
      if (existing == null || t.deletedAt.isAfter(existing.deletedAt)) {
        trashById[t.id] = t;
      }
    }
    final mergedTrash = trashById.values.toList()
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));

    return CloudBackupPayload(
      schemaVersion: 7,
      updatedAt: DateTime.now(),
      currencyCode: resolvedCurrency,
      categories: mergedCategories,
      entries: mergedEntries,
      investments: mergedInvestments,
      wallets: mergedWallets,
      walletTransactions: mergedTransactions,
      netWorthSnapshots: mergedSnapshots,
      trashItems: mergedTrash,
      security: resolvedSecurity,
    );
  }

  /// Deterministic snapshot fingerprint (ignores [updatedAt] and input order).
  String computeContentFingerprint() {
    final sortedCategories = categories.map((c) => c.toMap()).toList()
      ..sort((a, b) =>
          (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? ''));
    final sortedEntries = entries.map((e) => e.toMap()).toList()
      ..sort((a, b) =>
          (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? ''));
    final sortedInvestments = investments.map((i) => i.toMap()).toList()
      ..sort((a, b) =>
          (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? ''));
    final sortedWallets = wallets.map((w) => w.toMap()).toList()
      ..sort((a, b) =>
          (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? ''));
    final sortedTransactions =
        walletTransactions.map((t) => t.toMap()).toList()
          ..sort((a, b) => (a['id']?.toString() ?? '')
              .compareTo(b['id']?.toString() ?? ''));
    final sortedSnapshots = netWorthSnapshots.map((s) => s.toMap()).toList()
      ..sort((a, b) => (a['month_key']?.toString() ?? '')
          .compareTo(b['month_key']?.toString() ?? ''));
    final sortedTrash = trashItems.map((t) => t.toMap()).toList()
      ..sort((a, b) =>
          (a['id']?.toString() ?? '').compareTo(b['id']?.toString() ?? ''));

    return jsonEncode({
      'currency': currencyCode,
      'categories': sortedCategories,
      'entries': sortedEntries,
      'investments': sortedInvestments,
      'wallets': sortedWallets,
      if (sortedTransactions.isNotEmpty)
        'walletTransactions': sortedTransactions,
      if (sortedSnapshots.isNotEmpty) 'netWorthSnapshots': sortedSnapshots,
      if (sortedTrash.isNotEmpty) 'trashItems': sortedTrash,
      if (security != null) 'security': security!.toFingerprintMap(),
    });
  }
}
