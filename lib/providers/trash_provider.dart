import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../models/trash_item.dart';
import '../models/wallet.dart';
import '../models/wallet_transaction.dart';
import 'entry_provider.dart';
import 'investment_provider.dart';
import 'wallet_provider.dart';

/// Manages the 30-day soft-delete Trash bin for entries, investments, and wallets.
class TrashProvider extends ChangeNotifier {
  TrashProvider() {
    DataStore.instance.addListener(_onRepositoryChanged);
  }

  DataRepository get _repo => DataStore.instance.repo;

  List<TrashItem> _items = [];
  bool _isLoading = false;
  VoidCallback? _onDataChanged;

  List<TrashItem> get allItems => List<TrashItem>.unmodifiable(_items);
  int get count => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool get isLoading => _isLoading;

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  List<TrashItem> itemsForFilter(String? itemType) {
    if (itemType == null || itemType.isEmpty) return allItems;
    return _items.where((t) => t.itemType == itemType).toList();
  }

  void _onRepositoryChanged() {
    loadTrash(preferServer: true);
  }

  Future<void> loadTrash({
    bool preferServer = false,
    bool purgeExpired = true,
    DateTime? now,
  }) async {
    final repo = _repo;
    _isLoading = true;
    notifyListeners();

    try {
      final loaded = await repo.getTrashItems(preferServer: preferServer);
      if (!identical(repo, DataStore.instance.repo)) return;

      if (purgeExpired) {
        final kept = <TrashItem>[];
        var purgedAny = false;
        for (final item in loaded) {
          if (item.isExpired(now)) {
            await repo.deleteTrashItem(item.id);
            purgedAny = true;
          } else {
            kept.add(item);
          }
        }
        _items = kept;
        if (purgedAny) {
          _onDataChanged?.call();
        }
      } else {
        _items = loaded;
      }
    } catch (e) {
      debugPrint('Failed to load trash items: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Restores selected [items] back to their respective collections. For
  /// investments moved via `Encash`, reverses the linked wallet credit (and
  /// linked transfers) before restoring the principal investment.
  Future<({int restored, int reversedEncashes})> restoreItems(
    List<TrashItem> items, {
    required EntryProvider entryProvider,
    required InvestmentProvider investmentProvider,
    required WalletProvider walletProvider,
  }) async {
    var restoredEntries = 0;
    var restoredInvestments = 0;
    var restoredWallets = 0;
    var reversedEncashes = 0;

    for (final item in items) {
      try {
        final raw = jsonDecode(item.payloadJson);
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);

        switch (item.itemType) {
          case TrashItem.typeEntry:
            final entry = EntryModel.fromMap(map);
            await _repo.saveEntry(entry);
            await _repo.deleteTrashItem(item.id);
            restoredEntries++;
            break;

          case TrashItem.typeInvestment:
            if (item.reason == TrashItem.reasonEncashed &&
                item.encashSourceId != null &&
                item.encashSourceId!.isNotEmpty) {
              final undone = await walletProvider.undoTransactionsForEntry(
                item.encashSourceId!,
              );
              if (undone > 0) {
                reversedEncashes++;
              }
            }
            final inv = InvestmentModel.fromMap(map);
            await _repo.saveInvestment(inv);
            await _repo.deleteTrashItem(item.id);
            restoredInvestments++;
            break;

          case TrashItem.typeWallet:
            final walletMap = map['wallet'] is Map
                ? Map<String, dynamic>.from(map['wallet'] as Map)
                : map;
            final wallet = WalletModel.fromMap(walletMap);
            await _repo.saveWallet(wallet);

            final rawTxs = map['transactions'];
            if (rawTxs is List) {
              for (final rawTx in rawTxs) {
                if (rawTx is Map) {
                  await _repo.saveWalletTransaction(
                    WalletTransaction.fromMap(Map<String, dynamic>.from(rawTx)),
                  );
                }
              }
            }
            await _repo.deleteTrashItem(item.id);
            restoredWallets++;
            break;
        }
      } catch (e) {
        debugPrint('Failed to restore trash item ${item.id}: $e');
      }
    }

    if (restoredEntries > 0) {
      await entryProvider.loadAll();
    }
    if (restoredInvestments > 0) {
      await investmentProvider.loadInvestments();
    }
    if (restoredWallets > 0 || reversedEncashes > 0) {
      await walletProvider.loadWallets();
    }

    await loadTrash(purgeExpired: false);
    final total = restoredEntries + restoredInvestments + restoredWallets;
    if (total > 0) {
      _onDataChanged?.call();
    }
    return (restored: total, reversedEncashes: reversedEncashes);
  }

  Future<void> deleteForever(List<String> ids) async {
    if (ids.isEmpty) return;
    for (final id in ids) {
      await _repo.deleteTrashItem(id);
    }
    await loadTrash(purgeExpired: false);
    _onDataChanged?.call();
  }

  Future<void> emptyTrash() async {
    await _repo.clearTrashItems();
    await loadTrash(purgeExpired: false);
    _onDataChanged?.call();
  }

  @override
  void dispose() {
    DataStore.instance.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
