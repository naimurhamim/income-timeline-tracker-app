import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/data_repository.dart';
import 'package:money_tracker/models/category.dart';
import 'package:money_tracker/models/entry.dart';
import 'package:money_tracker/models/investment.dart';
import 'package:money_tracker/models/net_worth_snapshot.dart';
import 'package:money_tracker/models/trash_item.dart';
import 'package:money_tracker/models/wallet.dart';
import 'package:money_tracker/models/wallet_transaction.dart';
import 'package:money_tracker/providers/entry_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeEntryRepository implements DataRepository {
  final Map<String, EntryModel> _entries = {};

  @override
  bool get isCloud => false;

  @override
  Future<List<EntryModel>> getEntries({bool preferServer = false}) async {
    final list = _entries.values.toList()
      ..sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
    return list;
  }

  @override
  Future<void> saveEntry(EntryModel entry) async {
    _entries[entry.id] = entry;
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.remove(id);
  }

  @override
  Future<List<CategoryModel>> getCategories({
    bool preferServer = false,
  }) async =>
      const [];

  @override
  Future<void> saveCategory(CategoryModel category) async {}

  @override
  Future<void> deleteCategory(String id) async {}

  @override
  Future<List<InvestmentModel>> getInvestments({
    bool preferServer = false,
  }) async =>
      const [];

  @override
  Future<void> saveInvestment(InvestmentModel investment) async {}

  @override
  Future<void> deleteInvestment(String id) async {}

  @override
  Future<List<WalletModel>> getWallets({bool preferServer = false}) async =>
      const [];

  @override
  Future<void> saveWallet(WalletModel wallet) async {}

  @override
  Future<void> deleteWallet(String id) async {}

  @override
  Future<List<WalletTransaction>> getWalletTransactions({
    bool preferServer = false,
  }) async =>
      const [];

  @override
  Future<void> saveWalletTransaction(WalletTransaction transaction) async {}

  @override
  Future<void> deleteWalletTransaction(String id) async {}

  @override
  Future<void> deleteWalletTransactionsBySourceEntry(
    String sourceEntryId,
  ) async {}

  @override
  Future<List<NetWorthSnapshot>> getNetWorthSnapshots({
    bool preferServer = false,
  }) async =>
      const [];

  @override
  Future<void> saveNetWorthSnapshot(NetWorthSnapshot snapshot) async {}

  @override
  Future<List<TrashItem>> getTrashItems({bool preferServer = false}) async =>
      const [];

  @override
  Future<void> saveTrashItem(TrashItem item) async {}

  @override
  Future<void> deleteTrashItem(String id) async {}

  @override
  Future<void> clearTrashItems() async {}

  @override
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
  }) async {
    for (final e in entries) {
      _entries[e.id] = e;
    }
  }

  @override
  Future<void> clearAll({bool waitForServer = false}) async {
    _entries.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeEntryRepository repo;
  late EntryProvider provider;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _FakeEntryRepository();
    DataStore.init(repo);
    DataStore.instance.use(repo);
    provider = EntryProvider();
  });

  tearDown(() {
    provider.dispose();
  });

  test(
    'thisMonthRemainingFor excludes past-month overdue, includes same-month overdue & upcoming, and handles Dec->Jan rollover',
    () async {
      await repo.saveAll(entries: [
        EntryModel(
          id: 'past-nov',
          title: 'Nov Overdue',
          amount: 10000,
          expectedDate: DateTime(2026, 11, 20),
          type: 'FD',
        ),
        EntryModel(
          id: 'same-month-overdue',
          title: 'Dec 1 Overdue',
          amount: 2500,
          expectedDate: DateTime(2026, 12, 1),
          type: 'Savings',
        ),
        EntryModel(
          id: 'same-month-upcoming',
          title: 'Dec 20 Upcoming',
          amount: 5000,
          expectedDate: DateTime(2026, 12, 20),
          type: 'FD',
        ),
        EntryModel(
          id: 'next-month-jan',
          title: 'Jan Upcoming',
          amount: 8000,
          expectedDate: DateTime(2027, 1, 5),
          type: 'FD',
        ),
      ]);
      await provider.loadAll();

      final decNow = DateTime(2026, 12, 4);
      expect(provider.thisMonthRemainingFor(decNow), 7500);

      final janNow = DateTime(2027, 1, 2);
      expect(provider.thisMonthRemainingFor(janNow), 8000);
    },
  );

  test(
    'pastMonthsOverdueEntriesFor & TotalFor count only unreceived entries before 1st of current month',
    () async {
      await repo.saveAll(entries: [
        EntryModel(
          id: 'nov-overdue',
          title: 'Nov Overdue',
          amount: 10000,
          expectedDate: DateTime(2026, 11, 15),
          type: 'FD',
        ),
        EntryModel(
          id: 'nov-received',
          title: 'Nov Received',
          amount: 6000,
          expectedDate: DateTime(2026, 11, 10),
          type: 'FD',
          isReceived: true,
          receivedDate: DateTime(2026, 11, 10),
        ),
        EntryModel(
          id: 'dec-early',
          title: 'Dec 2 Overdue Same Month',
          amount: 3000,
          expectedDate: DateTime(2026, 12, 2),
          type: 'Savings',
        ),
      ]);
      await provider.loadAll();

      final decNow = DateTime(2026, 12, 4);
      final overdue = provider.pastMonthsOverdueEntriesFor(decNow);
      expect(overdue.map((e) => e.id).toList(), ['nov-overdue']);
      expect(provider.pastMonthsOverdueTotalFor(decNow), 10000);
    },
  );

  test(
    'recurring monthly entry from Nov projects Dec once, respects recurringEndDate, and clears past overdue cleanly when marked on due date',
    () async {
      final novRecurring = EntryModel(
        id: 'rec-nov',
        title: 'Monthly Rent',
        amount: 12000,
        expectedDate: DateTime(2026, 11, 15),
        type: 'Savings',
        isRecurring: true,
        recurringType: 'monthly',
      );
      final cappedRecurring = EntryModel(
        id: 'rec-capped',
        title: 'Ended Nov Plan',
        amount: 4000,
        expectedDate: DateTime(2026, 11, 10),
        type: 'FD',
        isRecurring: true,
        recurringType: 'monthly',
        recurringEndDate: DateTime(2026, 11, 30),
      );
      await repo.saveAll(entries: [novRecurring, cappedRecurring]);
      await provider.loadAll();

      final decNow = DateTime(2026, 12, 4);
      expect(provider.pastMonthsOverdueTotalFor(decNow), 16000);
      expect(provider.thisMonthRemainingFor(decNow), 12000);

      await provider.markReceived(
        'rec-nov',
        receivedDate: novRecurring.expectedDate,
      );
      expect(provider.pastMonthsOverdueTotalFor(decNow), 4000);
      expect(provider.thisMonthReceivedFor(decNow), 0);
      expect(provider.thisMonthRemainingFor(decNow), 12000);
    },
  );

  test(
    'markReceived supports custom past receivedDate without polluting thisMonthReceivedFor, while default uses now',
    () async {
      final novEntry = EntryModel(
        id: 'nov-1',
        title: 'Nov Bond',
        amount: 5000,
        expectedDate: DateTime(2026, 11, 18),
        type: 'Bond',
      );
      final currentEntry = EntryModel(
        id: 'cur-1',
        title: 'Current Payout',
        amount: 2000,
        expectedDate: DateTime.now(),
        type: 'FD',
      );
      await repo.saveAll(entries: [novEntry, currentEntry]);
      await provider.loadAll();

      await provider.markReceived('nov-1', receivedDate: novEntry.expectedDate);
      expect(provider.thisMonthReceivedFor(DateTime(2026, 12, 4)), 0);
      expect(provider.thisMonthReceivedFor(DateTime(2026, 11, 20)), 5000);

      final beforeMark = DateTime.now();
      await provider.markReceived('cur-1');
      final afterMark = DateTime.now();
      final saved = provider.getById('cur-1');
      expect(saved?.isReceived, isTrue);
      expect(saved?.receivedDate, isNotNull);
      expect(
        !saved!.receivedDate!.isBefore(beforeMark) &&
            !saved.receivedDate!.isAfter(afterMark),
        isTrue,
      );
    },
  );

  test(
    'markUnreceived restores received snapshot when recurring parent was deleted on final cycle',
    () async {
      final finalCycle = EntryModel(
        id: 'final-rec',
        title: 'Final Cycle DPS',
        amount: 7000,
        expectedDate: DateTime(2026, 12, 1),
        type: 'DPS',
        isRecurring: true,
        recurringType: 'monthly',
        recurringEndDate: DateTime(2026, 12, 15),
      );
      await repo.saveEntry(finalCycle);
      await provider.loadAll();

      await provider.markReceived('final-rec', receivedDate: DateTime(2026, 12, 1));
      expect(provider.getById('final-rec'), isNull);
      expect(provider.receivedEntries.length, 1);
      final snapshotId = provider.receivedEntries.first.id;

      await provider.markUnreceived(snapshotId);
      final restored = provider.getById(snapshotId);
      expect(restored, isNotNull);
      expect(restored!.isReceived, isFalse);
      expect(restored.receivedDate, isNull);
      expect(restored.parentId, isNull);
      expect(restored.amount, 7000);
    },
  );

  test(
    'estimatedNext3MonthsTotalFor excludes past overdue, clamps Nov 30 + 3 months to Feb 28, and includes exact boundary',
    () async {
      await repo.saveAll(entries: [
        EntryModel(
          id: 'past-non-rec',
          title: 'Old Non-Recurring',
          amount: 9000,
          expectedDate: DateTime(2026, 11, 15),
          type: 'FD',
        ),
        EntryModel(
          id: 'today-entry',
          title: 'Due Today',
          amount: 1000,
          expectedDate: DateTime(2026, 11, 30),
          type: 'FD',
        ),
        EntryModel(
          id: 'boundary-entry',
          title: 'Feb 28 Boundary',
          amount: 2000,
          expectedDate: DateTime(2027, 2, 28, 18, 0),
          type: 'FD',
        ),
        EntryModel(
          id: 'after-boundary',
          title: 'Mar 1 Excluded',
          amount: 3000,
          expectedDate: DateTime(2027, 3, 1),
          type: 'FD',
        ),
        EntryModel(
          id: 'rec-monthly',
          title: 'Monthly Income',
          amount: 500,
          expectedDate: DateTime(2026, 11, 10),
          type: 'Savings',
          isRecurring: true,
          recurringType: 'monthly',
        ),
      ]);
      await provider.loadAll();

      // Window: 2026-11-30 .. 2027-02-28 inclusive
      // Included:
      // - today-entry: 1000 (2026-11-30)
      // - boundary-entry: 2000 (2027-02-28)
      // - rec-monthly: Dec 10 (500) + Jan 10 (500) + Feb 10 (500) = 1500
      final total = provider.estimatedNext3MonthsTotalFor(DateTime(2026, 11, 30));
      expect(total, 4500);
    },
  );
}
