import 'package:flutter/foundation.dart';
import '../models/category.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../models/net_worth_snapshot.dart';
import '../models/trash_item.dart';
import '../models/wallet.dart';
import '../models/wallet_transaction.dart';

/// Common storage interface used by the providers.
///
/// Implemented by [DatabaseHelper] (on-device SQLite); private Google Drive
/// mirrors the complete snapshot automatically when signed in.
abstract class DataRepository {
  /// Whether this repository stores data in the cloud.
  bool get isCloud;

  // Entries
  Future<List<EntryModel>> getEntries({bool preferServer = false});
  Future<void> saveEntry(EntryModel entry);
  Future<void> deleteEntry(String id);

  // Categories
  Future<List<CategoryModel>> getCategories({bool preferServer = false});
  Future<void> saveCategory(CategoryModel category);
  Future<void> deleteCategory(String id);

  // Investments
  Future<List<InvestmentModel>> getInvestments({bool preferServer = false});
  Future<void> saveInvestment(InvestmentModel investment);
  Future<void> deleteInvestment(String id);

  // Wallets
  Future<List<WalletModel>> getWallets({bool preferServer = false});
  Future<void> saveWallet(WalletModel wallet);
  Future<void> deleteWallet(String id);

  // Wallet Transactions & Ledger
  Future<List<WalletTransaction>> getWalletTransactions({
    bool preferServer = false,
  });
  Future<void> saveWalletTransaction(WalletTransaction transaction);
  Future<void> deleteWalletTransaction(String id);
  Future<void> deleteWalletTransactionsBySourceEntry(String sourceEntryId);

  // Monthly Net Worth Snapshots
  Future<List<NetWorthSnapshot>> getNetWorthSnapshots({
    bool preferServer = false,
  });
  Future<void> saveNetWorthSnapshot(NetWorthSnapshot snapshot);

  // Soft-Deleted Trash Bin (30-day auto-purge)
  Future<List<TrashItem>> getTrashItems({bool preferServer = false});
  Future<void> saveTrashItem(TrashItem item);
  Future<void> deleteTrashItem(String id);
  Future<void> clearTrashItems();

  /// Inserts or replaces many records at once.
  ///
  /// When [waitForServer] is true (cloud only) the future completes only
  /// after the server confirmed the write, or throws on timeout.
  Future<void> saveAll({
    List<CategoryModel> categories = const [],
    List<EntryModel> entries = const [],
    List<InvestmentModel> investments = const [],
    List<WalletModel> wallets = const [],
    List<WalletTransaction> walletTransactions = const [],
    List<NetWorthSnapshot> netWorthSnapshots = const [],
    List<TrashItem> trashItems = const [],
    bool waitForServer = false,
    void Function(int done, int total)? onProgress,
  });

  /// Removes every entry, every investment, every wallet and every custom category.
  Future<void> clearAll({bool waitForServer = false});
}

/// Holds the currently active repository. Providers listen to this and
/// reload their data whenever the user signs in or out.
class DataStore extends ValueNotifier<DataRepository> {
  DataStore._(super.value);

  static DataStore? _instance;

  static DataStore get instance {
    final i = _instance;
    if (i == null) {
      throw StateError('DataStore.init() must be called first');
    }
    return i;
  }

  static void init(DataRepository initial) {
    _instance ??= DataStore._(initial);
  }

  DataRepository get repo => value;

  void use(DataRepository repository) => value = repository;
}

/// Result of [mergeIncoming]: only the records that should be written.
typedef MergeResult = ({
  List<CategoryModel> categories,
  List<EntryModel> entries,
  List<InvestmentModel> investments,
  List<WalletModel> wallets,
  int skippedDuplicates,
});

/// Content fingerprint used to detect the same entry saved with a
/// different ID (e.g. typed in by hand on two devices).
String entryFingerprint(EntryModel e) {
  final d = e.expectedDate;
  return [
    e.title.trim().toLowerCase(),
    e.amount.toStringAsFixed(2),
    '${d.year}-${d.month}-${d.day}',
    e.type.trim().toLowerCase(),
    e.isReceived ? 'r' : 'u',
  ].join('|');
}

/// Content fingerprint used to detect the same investment saved with a
/// different ID across devices or backup imports.
String investmentFingerprint(InvestmentModel i) {
  final d = i.investedDate;
  return [
    i.title.trim().toLowerCase(),
    i.amount.toStringAsFixed(2),
    i.type.trim().toLowerCase(),
    '${d.year}-${d.month}-${d.day}',
  ].join('|');
}

/// Content fingerprint used to detect the same wallet/cash account across devices.
String walletFingerprint(WalletModel w) {
  return [
    w.title.trim().toLowerCase(),
    w.type.trim().toLowerCase(),
  ].join('|');
}

/// Prepares incoming data (from another device or a JSON file) for merging
/// into existing data without creating duplicates.
///
/// - Built-in categories are skipped (they already exist everywhere).
/// - A custom category whose name matches an existing one (case-insensitive)
///   is not added again; entries pointing to it are remapped instead.
/// - An entry, investment, or wallet with the same ID as an existing one overwrites it.
/// - Records with a different ID but the same content fingerprint are skipped as duplicates.
MergeResult mergeIncoming({
  required List<CategoryModel> existing,
  required List<CategoryModel> incomingCategories,
  required List<EntryModel> incomingEntries,
  List<EntryModel> existingEntries = const [],
  List<InvestmentModel> incomingInvestments = const [],
  List<InvestmentModel> existingInvestments = const [],
  List<WalletModel> incomingWallets = const [],
  List<WalletModel> existingWallets = const [],
}) {
  String key(String name) => name.trim().toLowerCase();

  // ── Categories ──
  final existingIds = existing.map((c) => c.id).toSet();
  final idByName = {for (final c in existing) key(c.name): c.id};
  final idMap = <String, String>{};
  final toAdd = <CategoryModel>[];

  for (final c in incomingCategories) {
    final defaultId = CategoryModel.defaultIdForName(c.name);
    if (c.isDefault || defaultId != null) {
      if (defaultId != null && defaultId != c.id) idMap[c.id] = defaultId;
      continue;
    }
    if (existingIds.contains(c.id)) continue;
    final match = idByName[key(c.name)];
    if (match != null) {
      idMap[c.id] = match;
    } else {
      toAdd.add(c);
      idByName[key(c.name)] = c.id;
    }
  }

  // ── Entries ──
  final existingEntryIds = existingEntries.map((e) => e.id).toSet();
  final idByFingerprint = <String, String>{
    for (final e in existingEntries) entryFingerprint(e): e.id,
  };
  final entryIdMap = <String, String>{};
  final kept = <EntryModel>[];
  var skipped = 0;

  for (final e in incomingEntries) {
    if (!existingEntryIds.contains(e.id)) {
      final fp = entryFingerprint(e);
      final match = idByFingerprint[fp];
      if (match != null && match != e.id) {
        entryIdMap[e.id] = match;
        skipped++;
        continue;
      }
    }
    kept.add(e);
  }

  final entries = kept.map((e) {
    final newCat = e.categoryId == null ? null : idMap[e.categoryId];
    final newParent = e.parentId == null ? null : entryIdMap[e.parentId];
    if (newCat == null && newParent == null) return e;
    return e.copyWith(
      categoryId: newCat ?? e.categoryId,
      parentId: newParent ?? e.parentId,
      updatedAt: e.updatedAt,
    );
  }).toList();

  // ── Investments ──
  final existingInvestmentIds = existingInvestments.map((i) => i.id).toSet();
  final invIdByFingerprint = <String, String>{
    for (final i in existingInvestments) investmentFingerprint(i): i.id,
  };
  final keptInvestments = <InvestmentModel>[];

  for (final inv in incomingInvestments) {
    final fp = investmentFingerprint(inv);
    if (!existingInvestmentIds.contains(inv.id)) {
      final match = invIdByFingerprint[fp];
      if (match != null && match != inv.id) {
        skipped++;
        continue;
      }
    }
    invIdByFingerprint[fp] = inv.id;
    existingInvestmentIds.add(inv.id);
    keptInvestments.add(inv);
  }

  // ── Wallets ──
  final existingWalletIds = existingWallets.map((w) => w.id).toSet();
  final walletIdByFingerprint = <String, String>{
    for (final w in existingWallets) walletFingerprint(w): w.id,
  };
  final keptWallets = <WalletModel>[];

  for (final wallet in incomingWallets) {
    final fp = walletFingerprint(wallet);
    if (!existingWalletIds.contains(wallet.id)) {
      final match = walletIdByFingerprint[fp];
      if (match != null && match != wallet.id) {
        skipped++;
        continue;
      }
    }
    walletIdByFingerprint[fp] = wallet.id;
    existingWalletIds.add(wallet.id);
    keptWallets.add(wallet);
  }

  return (
    categories: toAdd,
    entries: entries,
    investments: keptInvestments,
    wallets: keptWallets,
    skippedDuplicates: skipped,
  );
}
