import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/entry.dart';
import '../models/trash_item.dart';
import '../models/wallet.dart';
import '../models/wallet_transaction.dart';

/// Preview of wallet balance changes required when undoing a received entry.
class UndoWalletImpact {
  final String sourceEntryId;
  final Map<String, double> walletDeltas;
  final int affectedTransactionCount;
  final int transferCount;

  const UndoWalletImpact({
    required this.sourceEntryId,
    required this.walletDeltas,
    required this.affectedTransactionCount,
    required this.transferCount,
  });

  bool get isEmpty => walletDeltas.isEmpty;
}

/// Manages liquid cash & spending accounts, timestamped wallet ledger activity,
/// transfers, and multi-hop cascading undo on reversed receipts.
class WalletProvider extends ChangeNotifier {
  WalletProvider() {
    DataStore.instance.addListener(_onRepositoryChanged);
  }

  DataRepository get _repo => DataStore.instance.repo;

  List<WalletModel> _wallets = [];
  List<WalletTransaction> _transactions = [];
  bool _isLoading = false;
  String? _selectedTypeFilter;
  String _searchQuery = '';
  VoidCallback? _onDataChanged;
  VoidCallback? onTrashChanged;

  List<WalletModel> get allWallets => _wallets;
  List<WalletTransaction> get allTransactions =>
      List.unmodifiable(_transactions);
  bool get isLoading => _isLoading;
  String? get selectedTypeFilter => _selectedTypeFilter;
  String get searchQuery => _searchQuery;

  WalletModel? getById(String id) {
    for (final w in _wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  List<WalletTransaction> transactionsForWallet(String walletId) {
    return _transactions
        .where((tx) => tx.fromWalletId == walletId || tx.toWalletId == walletId)
        .toList();
  }

  List<WalletTransaction> transactionsForSourceEntry(String entryId) {
    return _transactions.where((tx) => tx.sourceEntryId == entryId).toList();
  }

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  List<WalletModel> get filteredWallets {
    final filter = _selectedTypeFilter?.trim().toLowerCase();
    final query = _searchQuery.trim().toLowerCase();

    return _wallets.where((wallet) {
      if (filter != null &&
          filter.isNotEmpty &&
          wallet.type.trim().toLowerCase() != filter) {
        return false;
      }
      if (query.isNotEmpty) {
        final inTitle = wallet.title.toLowerCase().contains(query);
        final inType = wallet.type.toLowerCase().contains(query);
        final inNotes = wallet.notes?.toLowerCase().contains(query) ?? false;
        if (!inTitle && !inType && !inNotes) return false;
      }
      return true;
    }).toList();
  }

  double get totalCashBalance =>
      _wallets.fold(0.0, (sum, w) => sum + w.balance);

  double get filteredTotal =>
      filteredWallets.fold(0.0, (sum, w) => sum + w.balance);

  /// Total cash grouped by account type, sorted from largest to smallest.
  Map<String, double> get totalsByType {
    final grouped = <String, double>{};
    final labels = <String, String>{};
    for (final wallet in _wallets) {
      final key = wallet.type.trim().toLowerCase();
      final canonical =
          WalletModel.presetForType(wallet.type)?.name ?? wallet.type.trim();
      labels.putIfAbsent(key, () => canonical);
      grouped[key] = (grouped[key] ?? 0.0) + wallet.balance;
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) => grouped[b]!.compareTo(grouped[a]!));

    return {
      for (final key in sortedKeys) labels[key]!: grouped[key]!,
    };
  }

  /// Built-in types followed by any custom types used in existing cash accounts.
  List<WalletTypePreset> get allAvailableTypePresets {
    final presets = <WalletTypePreset>[...WalletModel.defaultTypes];
    final seen = presets.map((p) => p.name.trim().toLowerCase()).toSet();

    for (final wallet in _wallets) {
      final normalized = wallet.type.trim().toLowerCase();
      if (normalized.isEmpty || seen.contains(normalized)) continue;
      seen.add(normalized);
      presets.add(WalletTypePreset(
        name: wallet.type.trim(),
        icon: wallet.icon,
        color: wallet.color,
      ));
    }
    return presets;
  }

  void _onRepositoryChanged() {
    _selectedTypeFilter = null;
    _searchQuery = '';
    loadWallets(preferServer: true);
  }

  Future<void> loadWallets({bool preferServer = false}) async {
    final repo = _repo;
    _isLoading = true;
    notifyListeners();

    try {
      final loaded = await repo.getWallets();
      final loadedTxs = await repo.getWalletTransactions();
      if (!identical(repo, DataStore.instance.repo)) return;
      _wallets = loaded;
      _transactions = loadedTxs;

      if (repo.isCloud && preferServer) {
        Future.wait([
          repo.getWallets(preferServer: true),
          repo.getWalletTransactions(preferServer: true),
        ]).then((results) {
          if (!identical(repo, DataStore.instance.repo)) return;
          _wallets = results[0] as List<WalletModel>;
          _transactions = results[1] as List<WalletTransaction>;
          notifyListeners();
        }).catchError((Object e) {
          debugPrint('Background wallet refresh failed: $e');
        });
      }
    } catch (e) {
      debugPrint('Failed to load wallets: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addWallet(WalletModel wallet) async {
    await _repo.saveWallet(wallet);
    await loadWallets();
    _onDataChanged?.call();
  }

  Future<void> updateWallet(WalletModel wallet) async {
    await _repo.saveWallet(wallet);
    await loadWallets();
    _onDataChanged?.call();
  }

  Future<void> deleteWallet(String id, {bool moveToTrash = true}) async {
    if (moveToTrash) {
      final existing = getById(id);
      if (existing != null) {
        final txs = transactionsForWallet(id);
        await _repo.saveTrashItem(
          TrashItem(
            itemType: TrashItem.typeWallet,
            originalId: existing.id,
            title: existing.title,
            subtitle: existing.type,
            amount: existing.balance,
            payloadJson: jsonEncode({
              'wallet': existing.toMap(),
              'transactions': txs.map((t) => t.toMap()).toList(),
            }),
          ),
        );
      }
    }
    await _repo.deleteWallet(id);
    await loadWallets();
    if (moveToTrash) {
      onTrashChanged?.call();
    }
    _onDataChanged?.call();
  }

  /// Credits [amount] from encashing a matured investment into [targetWalletId]
  /// (or auto `"Bank Account"` if null) and links it to [encashSourceId] so
  /// restoring the investment from Trash reverses the credit automatically.
  Future<WalletModel> recordEncashCredit({
    required String encashSourceId,
    required String title,
    required double amount,
    String? targetWalletId,
    DateTime? timestamp,
  }) async {
    WalletModel? target;
    if (targetWalletId != null) {
      final current = await _repo.getWallets();
      for (final w in current) {
        if (w.id == targetWalletId) {
          target = w;
          break;
        }
      }
    }
    target ??= await ensureDefaultBankAccount();

    final now = timestamp ?? DateTime.now();
    final updated = target.copyWith(
      balance: target.balance + amount,
      updatedAt: now,
    );
    final tx = WalletTransaction(
      type: WalletTransaction.typeIncomeCredit,
      toWalletId: target.id,
      amount: amount,
      sourceEntryId: encashSourceId,
      note: 'Matured: $title',
      timestamp: now,
    );

    await _repo.saveWallet(updated);
    await _repo.saveWalletTransaction(tx);
    await loadWallets();
    _onDataChanged?.call();
    return updated;
  }

  /// Ensures a default `"Bank Account"` wallet exists so received income always
  /// has an automatic landing account even when the user skips wallet choice.
  Future<WalletModel> ensureDefaultBankAccount() async {
    final current = await _repo.getWallets();
    for (final w in current) {
      if (w.id == WalletModel.defaultBankAccountId ||
          w.title.trim().toLowerCase() ==
              WalletModel.defaultBankAccountTitle.toLowerCase()) {
        return w;
      }
    }
    final bank = WalletModel.defaultBankAccount();
    await _repo.saveWallet(bank);
    return bank;
  }

  /// Credits [receivedEntry.amount] into [targetWalletId] (or auto `"Bank Account"`
  /// if null) and logs an [income_credit] ledger transaction linked to [receivedEntry.id].
  Future<WalletModel> recordIncomeCredit({
    required EntryModel receivedEntry,
    String? targetWalletId,
  }) async {
    WalletModel? target;
    if (targetWalletId != null) {
      final current = await _repo.getWallets();
      for (final w in current) {
        if (w.id == targetWalletId) {
          target = w;
          break;
        }
      }
    }
    target ??= await ensureDefaultBankAccount();

    final now = receivedEntry.receivedDate ?? DateTime.now();
    final updated = target.copyWith(
      balance: target.balance + receivedEntry.amount,
      updatedAt: now,
    );
    final tx = WalletTransaction(
      type: WalletTransaction.typeIncomeCredit,
      toWalletId: target.id,
      amount: receivedEntry.amount,
      sourceEntryId: receivedEntry.id,
      note: receivedEntry.title,
      timestamp: now,
    );

    await _repo.saveWallet(updated);
    await _repo.saveWalletTransaction(tx);
    await loadWallets();
    _onDataChanged?.call();
    return updated;
  }

  /// Remaining unallocated amount of [sourceEntryId] currently residing in [walletId].
  double remainingUnallocatedForSource(String walletId, String sourceEntryId) {
    double inflow = 0;
    double outflow = 0;
    for (final tx in _transactions) {
      if (tx.sourceEntryId != sourceEntryId) continue;
      if (tx.toWalletId == walletId) {
        inflow += tx.amount;
      }
      if (tx.fromWalletId == walletId) {
        outflow += tx.amount;
      }
    }
    return math.max(0.0, inflow - outflow);
  }

  /// Recent received-entry deposits that still have unallocated funds inside [walletId].
  List<({String sourceEntryId, String label, double remaining, DateTime timestamp})>
      activeDepositSourcesForWallet(String walletId) {
    final seen = <String>{};
    final result = <({
      String sourceEntryId,
      String label,
      double remaining,
      DateTime timestamp,
    })>[];

    for (final tx in _transactions) {
      final sourceId = tx.sourceEntryId;
      if (sourceId == null || tx.toWalletId != walletId) continue;
      if (!seen.add(sourceId)) continue;
      final remaining = remainingUnallocatedForSource(walletId, sourceId);
      if (remaining >= 0.01) {
        final label = (tx.note != null && tx.note!.trim().isNotEmpty)
            ? tx.note!.trim()
            : 'Income Deposit';
        result.add((
          sourceEntryId: sourceId,
          label: label,
          remaining: remaining,
          timestamp: tx.timestamp,
        ));
      }
    }
    return result;
  }

  /// Transfers [amount] from [fromWalletId] to [toWalletId], preserving multi-hop
  /// traceability to [linkedSourceEntryId] up to its remaining balance in [fromWalletId].
  Future<bool> transferBetweenWallets({
    required String fromWalletId,
    required String toWalletId,
    required double amount,
    String? linkedSourceEntryId,
    String? note,
  }) async {
    if (fromWalletId == toWalletId || amount <= 0) return false;
    final wallets = await _repo.getWallets();
    WalletModel? fromWallet;
    WalletModel? toWallet;
    for (final w in wallets) {
      if (w.id == fromWalletId) fromWallet = w;
      if (w.id == toWalletId) toWallet = w;
    }
    if (fromWallet == null || toWallet == null) return false;

    final now = DateTime.now();
    final updatedFrom = fromWallet.copyWith(
      balance: math.max(0.0, fromWallet.balance - amount),
      updatedAt: now,
    );
    final updatedTo = toWallet.copyWith(
      balance: toWallet.balance + amount,
      updatedAt: now,
    );

    final cleanNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : '${fromWallet.title} → ${toWallet.title}';

    await _repo.saveWallet(updatedFrom);
    await _repo.saveWallet(updatedTo);

    if (linkedSourceEntryId != null && linkedSourceEntryId.isNotEmpty) {
      final remaining = remainingUnallocatedForSource(
        fromWalletId,
        linkedSourceEntryId,
      );
      final linkedPortion = math.min(amount, remaining);
      final unlinkedPortion = math.max(0.0, amount - linkedPortion);

      if (linkedPortion > 0.001) {
        await _repo.saveWalletTransaction(
          WalletTransaction(
            type: WalletTransaction.typeTransfer,
            fromWalletId: fromWalletId,
            toWalletId: toWalletId,
            amount: linkedPortion,
            sourceEntryId: linkedSourceEntryId,
            note: cleanNote,
            timestamp: now,
          ),
        );
      }
      if (unlinkedPortion > 0.001) {
        await _repo.saveWalletTransaction(
          WalletTransaction(
            type: WalletTransaction.typeTransfer,
            fromWalletId: fromWalletId,
            toWalletId: toWalletId,
            amount: unlinkedPortion,
            sourceEntryId: null,
            note: cleanNote,
            timestamp: now,
          ),
        );
      }
    } else {
      await _repo.saveWalletTransaction(
        WalletTransaction(
          type: WalletTransaction.typeTransfer,
          fromWalletId: fromWalletId,
          toWalletId: toWalletId,
          amount: amount,
          sourceEntryId: null,
          note: cleanNote,
          timestamp: now,
        ),
      );
    }

    await loadWallets();
    _onDataChanged?.call();
    return true;
  }

  /// Adjusts [wallet.balance] directly and records a timestamped [manual_adjust] entry.
  Future<void> adjustWalletBalance({
    required WalletModel wallet,
    required double newBalance,
    String? note,
  }) async {
    final safeBalance = math.max(0.0, newBalance);
    final diff = safeBalance - wallet.balance;
    final now = DateTime.now();
    await _repo.saveWallet(
      wallet.copyWith(balance: safeBalance, updatedAt: now),
    );
    if (diff.abs() >= 0.01) {
      await _repo.saveWalletTransaction(
        WalletTransaction(
          type: WalletTransaction.typeManualAdjust,
          fromWalletId: diff < 0 ? wallet.id : null,
          toWalletId: diff > 0 ? wallet.id : null,
          amount: diff.abs(),
          note: (note != null && note.trim().isNotEmpty)
              ? note.trim()
              : 'Manual balance update',
          timestamp: now,
        ),
      );
    }
    await loadWallets();
    _onDataChanged?.call();
  }

  /// Computes exact net balance changes per wallet caused by [entryId] (including
  /// all downstream linked transfers).
  UndoWalletImpact previewUndoForEntry(String entryId) {
    final deltas = <String, double>{};
    var txCount = 0;
    var transfers = 0;

    for (final tx in _transactions) {
      if (tx.sourceEntryId != entryId) continue;
      txCount++;
      if (tx.type == WalletTransaction.typeTransfer) transfers++;
      if (tx.toWalletId != null) {
        deltas[tx.toWalletId!] = (deltas[tx.toWalletId!] ?? 0.0) + tx.amount;
      }
      if (tx.fromWalletId != null) {
        deltas[tx.fromWalletId!] =
            (deltas[tx.fromWalletId!] ?? 0.0) - tx.amount;
      }
    }

    deltas.removeWhere((_, v) => v.abs() < 0.005);
    return UndoWalletImpact(
      sourceEntryId: entryId,
      walletDeltas: deltas,
      affectedTransactionCount: txCount,
      transferCount: transfers,
    );
  }

  /// Reverses the original deposit and every linked downstream transfer for [entryId],
  /// removing those transactions from the ledger cleanly.
  Future<int> undoTransactionsForEntry(String entryId) async {
    final impact = previewUndoForEntry(entryId);
    if (impact.affectedTransactionCount == 0) return 0;

    final wallets = await _repo.getWallets();
    final now = DateTime.now();

    for (final entry in impact.walletDeltas.entries) {
      WalletModel? wallet;
      for (final w in wallets) {
        if (w.id == entry.key) {
          wallet = w;
          break;
        }
      }
      if (wallet == null) continue;
      final restored = math.max(0.0, wallet.balance - entry.value);
      await _repo.saveWallet(
        wallet.copyWith(balance: restored, updatedAt: now),
      );
    }

    await _repo.deleteWalletTransactionsBySourceEntry(entryId);
    await loadWallets();
    _onDataChanged?.call();
    return impact.affectedTransactionCount;
  }

  void setTypeFilter(String? type) {
    final normalized = type?.trim();
    if (_selectedTypeFilter?.toLowerCase() == normalized?.toLowerCase()) {
      _selectedTypeFilter = null;
    } else {
      _selectedTypeFilter = normalized;
    }
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  @override
  void dispose() {
    DataStore.instance.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
