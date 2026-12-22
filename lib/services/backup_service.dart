import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/data_repository.dart';
import '../models/cloud_backup_payload.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../models/wallet.dart';
import '../models/wallet_transaction.dart';
import '../providers/currency_provider.dart';

/// Handles offline JSON export and Merge / Replace import.
class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  DataRepository get _repo => DataStore.instance.repo;

  /// Exports all categories, entries, investments, wallets, and currency to JSON and shares it.
  Future<String?> exportToJson({String? currencyCode}) async {
    try {
      final categories = await _repo.getCategories();
      final entries = await _repo.getEntries();
      final investments = await _repo.getInvestments();
      final wallets = await _repo.getWallets();
      final walletTransactions = await _repo.getWalletTransactions();
      final netWorthSnapshots = await _repo.getNetWorthSnapshots();
      final trashItems = await _repo.getTrashItems();

      var effectiveCurrency = currencyCode;
      if (effectiveCurrency == null || effectiveCurrency.isEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          effectiveCurrency = prefs.getString('currency_code') ?? 'BDT';
        } catch (_) {
          effectiveCurrency = 'BDT';
        }
      }

      final payload = CloudBackupPayload(
        schemaVersion: 7,
        updatedAt: DateTime.now(),
        currencyCode: effectiveCurrency,
        categories: categories,
        entries: entries,
        investments: investments,
        wallets: wallets,
        walletTransactions: walletTransactions,
        netWorthSnapshots: netWorthSnapshots,
        trashItems: trashItems,
        security: null,
      );

      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final file = File('${dir.path}/h_assetflow_export_$timestamp.json');
      await file.writeAsString(
        payload.toJsonString(pretty: true, includeSecurity: false),
      );

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'H-AssetFlow data backup',
        ),
      );

      return file.path;
    } catch (e) {
      debugPrint('Export failed: $e');
      rethrow;
    }
  }

  /// Opens the file picker and parses a MoneyTracker / H-AssetFlow JSON backup.
  /// Returns `null` if cancelled by the user.
  Future<CloudBackupPayload?> pickBackupFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.isEmpty) return null;

    final path = result.files.single.path;
    if (path == null) return null;

    final content = await File(path).readAsString();
    if (content.trim().isEmpty) return null;
    return CloudBackupPayload.fromJsonString(content);
  }

  /// Applies [payload] using either deduplicating Merge or full Replace.
  Future<({int categories, int entries, int investments, int wallets, int skipped})>
      applyBackup(
    CloudBackupPayload payload, {
    required bool merge,
    CurrencyProvider? currencyProvider,
  }) async {
    final repo = _repo;
    if (!merge) {
      await repo.clearAll();
      final customCats =
          payload.categories.where((c) => !c.isDefault).toList();
      await repo.saveAll(
        categories: customCats,
        entries: payload.entries,
        investments: payload.investments,
        wallets: payload.wallets,
        walletTransactions: payload.walletTransactions,
        netWorthSnapshots: payload.netWorthSnapshots,
        trashItems: payload.trashItems,
      );
      if (currencyProvider != null && payload.currencyCode.isNotEmpty) {
        await currencyProvider.applyRestoredCurrency(payload.currencyCode);
      }
      return (
        categories: customCats.length,
        entries: payload.entries.length,
        investments: payload.investments.length,
        wallets: payload.wallets.length,
        skipped: 0,
      );
    }

    final existingCats = await repo.getCategories();
    final existingEntries = await repo.getEntries();
    final existingInvestments = await repo.getInvestments();
    final existingWallets = await repo.getWallets();
    final existingTxs = await repo.getWalletTransactions();
    final existingSnapshots = await repo.getNetWorthSnapshots();
    final existingTrash = await repo.getTrashItems();

    final merged = mergeIncoming(
      existing: existingCats,
      existingEntries: existingEntries,
      existingInvestments: existingInvestments,
      existingWallets: existingWallets,
      incomingCategories: payload.categories,
      incomingEntries: payload.entries,
      incomingInvestments: payload.investments,
      incomingWallets: payload.wallets,
    );

    final mergedPayload = CloudBackupPayload(
      schemaVersion: 7,
      updatedAt: DateTime.now(),
      currencyCode: payload.currencyCode,
      categories: merged.categories,
      entries: merged.entries,
      investments: merged.investments,
      wallets: merged.wallets,
      walletTransactions: payload.walletTransactions,
      netWorthSnapshots: payload.netWorthSnapshots,
      trashItems: payload.trashItems,
    ).mergeWithLocal(
      CloudBackupPayload(
        schemaVersion: 7,
        updatedAt: DateTime.now(),
        currencyCode: currencyProvider?.code ?? 'BDT',
        categories: existingCats,
        entries: existingEntries,
        investments: existingInvestments,
        wallets: existingWallets,
        walletTransactions: existingTxs,
        netWorthSnapshots: existingSnapshots,
        trashItems: existingTrash,
      ),
    );

    await repo.saveAll(
      categories: merged.categories,
      entries: merged.entries,
      investments: merged.investments,
      wallets: merged.wallets,
      walletTransactions: mergedPayload.walletTransactions,
      netWorthSnapshots: mergedPayload.netWorthSnapshots,
      trashItems: mergedPayload.trashItems,
    );

    if (currencyProvider != null &&
        payload.currencyCode.isNotEmpty &&
        payload.currencyCode != 'BDT' &&
        currencyProvider.code == 'BDT') {
      await currencyProvider.applyRestoredCurrency(payload.currencyCode);
    }

      return (
        categories: merged.categories.length,
        entries: merged.entries.length,
        investments: merged.investments.length,
        wallets: merged.wallets.length,
        skipped: merged.skippedDuplicates,
      );
    }

  /// Builds an RFC-4180 spreadsheet CSV report containing Income Entries,
  /// Investments, Cash Accounts, and timestamped Wallet Activity.
  String buildCsvReport({
    required String currencyCode,
    required List<EntryModel> entries,
    required List<InvestmentModel> investments,
    required List<WalletModel> wallets,
    required List<WalletTransaction> walletTransactions,
  }) {
    final buf = StringBuffer('\uFEFF');
    final dateFmt = DateFormat('yyyy-MM-dd');
    final timeFmt = DateFormat('yyyy-MM-dd HH:mm');
    final walletNameById = {for (final w in wallets) w.id: w.title};
    final investmentNameById = {for (final i in investments) i.id: i.title};

    String esc(Object? raw) {
      final text = (raw ?? '').toString();
      if (text.contains(',') ||
          text.contains('"') ||
          text.contains('\n') ||
          text.contains('\r')) {
        return '"${text.replaceAll('"', '""')}"';
      }
      return text;
    }

    void writeRow(List<Object?> cells) {
      buf.writeln(cells.map(esc).join(','));
    }

    writeRow([
      'H-AssetFlow Financial Report',
      'Currency: $currencyCode',
      'Generated: ${timeFmt.format(DateTime.now())}',
    ]);
    buf.writeln();

    // 1. INCOME ENTRIES
    writeRow(['=== INCOME ENTRIES ===']);
    writeRow([
      'Title',
      'Category',
      'Amount ($currencyCode)',
      'Status',
      'Expected Date',
      'Received Date',
      'Recurring',
      'Tax %',
      'Linked Asset',
      'Notes',
    ]);
    for (final e in entries) {
      writeRow([
        e.title,
        e.type,
        e.amount.toStringAsFixed(2),
        e.isReceived ? 'Received' : 'Upcoming',
        dateFmt.format(e.expectedDate),
        e.receivedDate != null ? dateFmt.format(e.receivedDate!) : '',
        e.isRecurring ? (e.recurringType ?? 'recurring') : 'One-time',
        e.taxRatePercent != null ? e.taxRatePercent!.toStringAsFixed(1) : '',
        e.linkedInvestmentId != null
            ? (investmentNameById[e.linkedInvestmentId!] ?? e.linkedInvestmentId)
            : '',
        e.notes ?? '',
      ]);
    }
    buf.writeln();

    // 2. INVESTMENTS
    writeRow(['=== INVESTMENTS ===']);
    writeRow([
      'Title',
      'Type',
      'Principal ($currencyCode)',
      'Invested Date',
      'Expiry Date',
      'Notes',
    ]);
    for (final i in investments) {
      writeRow([
        i.title,
        i.type,
        i.amount.toStringAsFixed(2),
        dateFmt.format(i.investedDate),
        i.validityDate != null ? dateFmt.format(i.validityDate!) : '',
        i.notes ?? '',
      ]);
    }
    buf.writeln();

    // 3. CASH ACCOUNTS
    writeRow(['=== CASH ACCOUNTS ===']);
    writeRow(['Account', 'Type', 'Balance ($currencyCode)', 'Notes']);
    for (final w in wallets) {
      writeRow([
        w.title,
        w.type,
        w.balance.toStringAsFixed(2),
        w.notes ?? '',
      ]);
    }
    buf.writeln();

    // 4. WALLET ACTIVITY
    writeRow(['=== WALLET ACTIVITY ===']);
    writeRow([
      'Timestamp',
      'Type',
      'From Account',
      'To Account',
      'Amount ($currencyCode)',
      'Linked Entry ID',
      'Note',
    ]);
    for (final tx in walletTransactions) {
      writeRow([
        timeFmt.format(tx.timestamp),
        tx.type,
        tx.fromWalletId != null
            ? (walletNameById[tx.fromWalletId!] ?? tx.fromWalletId)
            : '',
        tx.toWalletId != null
            ? (walletNameById[tx.toWalletId!] ?? tx.toWalletId)
            : '',
        tx.amount.toStringAsFixed(2),
        tx.sourceEntryId ?? '',
        tx.note ?? '',
      ]);
    }

    return buf.toString();
  }

  /// Exports a human-readable CSV spreadsheet covering all financial records
  /// and opens the native share sheet.
  Future<String?> exportToCsv({String? currencyCode}) async {
    try {
      final entries = await _repo.getEntries();
      final investments = await _repo.getInvestments();
      final wallets = await _repo.getWallets();
      final txs = await _repo.getWalletTransactions();

      var effectiveCurrency = currencyCode;
      if (effectiveCurrency == null || effectiveCurrency.isEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          effectiveCurrency = prefs.getString('currency_code') ?? 'BDT';
        } catch (_) {
          effectiveCurrency = 'BDT';
        }
      }

      final csv = buildCsvReport(
        currencyCode: effectiveCurrency,
        entries: entries,
        investments: investments,
        wallets: wallets,
        walletTransactions: txs,
      );

      final dir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final file = File('${dir.path}/h_assetflow_report_$timestamp.csv');
      await file.writeAsBytes(utf8.encode(csv));

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'H-AssetFlow CSV Report',
        ),
      );
      return file.path;
    } catch (e) {
      debugPrint('CSV Export failed: $e');
      rethrow;
    }
  }
}
