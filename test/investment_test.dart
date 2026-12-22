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
import 'package:money_tracker/widgets/calculator_keyboard.dart';

class _FakeEntryRepository implements DataRepository {
  _FakeEntryRepository(this._entries);

  final List<EntryModel> _entries;

  @override
  bool get isCloud => false;

  @override
  Future<List<EntryModel>> getEntries({bool preferServer = false}) async =>
      List<EntryModel>.from(_entries);

  @override
  Future<void> saveEntry(EntryModel entry) async {}

  @override
  Future<void> deleteEntry(String id) async {}

  @override
  Future<List<CategoryModel>> getCategories({bool preferServer = false}) async =>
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
  }) async {}

  @override
  Future<void> clearAll({bool waitForServer = false}) async {}
}

void main() {
  group('CalculatorEvaluator', () {
    test('evaluates basic arithmetic operations', () {
      expect(CalculatorEvaluator.evaluate('50000+15000'), 65000.0);
      expect(CalculatorEvaluator.evaluate('50000-12000'), 38000.0);
      expect(CalculatorEvaluator.evaluate('2500×4'), 10000.0);
      expect(CalculatorEvaluator.evaluate('10000÷4'), 2500.0);
    });

    test('respects operator precedence', () {
      expect(CalculatorEvaluator.evaluate('50000+2×5000'), 60000.0);
      expect(CalculatorEvaluator.evaluate('100-20÷4'), 95.0);
    });

    test('handles decimals and floating-point rounding cleanly', () {
      expect(CalculatorEvaluator.evaluate('0.1+0.2'), 0.3);
      expect(CalculatorEvaluator.evaluate('1000.5+250.25'), 1250.75);
    });

    test('strips trailing operators for live preview', () {
      expect(CalculatorEvaluator.evaluate('50000+'), 50000.0);
      expect(CalculatorEvaluator.evaluate('50000×'), 50000.0);
      expect(CalculatorEvaluator.evaluate('50000+.'), 50000.0);
    });

    test('returns null on division by zero or invalid input', () {
      expect(CalculatorEvaluator.evaluate('100÷0'), isNull);
      expect(CalculatorEvaluator.evaluate(''), isNull);
      expect(CalculatorEvaluator.evaluate('+'), isNull);
    });

    test('returns negative value when subtraction goes below zero', () {
      expect(CalculatorEvaluator.evaluate('100-250'), -150.0);
    });

    test('formats numbers cleanly without trailing decimal zeros', () {
      expect(CalculatorEvaluator.formatNumber(50000.0), '50000');
      expect(CalculatorEvaluator.formatNumber(12500.5), '12500.5');
      expect(CalculatorEvaluator.formatNumber(12500.25), '12500.25');
    });
  });

  group('InvestmentModel', () {
    test('toMap and fromMap round-trip preserves all fields', () {
      final date = DateTime(2026, 6, 15);
      final created = DateTime(2026, 6, 15, 10, 30);
      final updated = DateTime(2026, 6, 16, 11, 0);

      final original = InvestmentModel(
        id: 'inv-1',
        title: 'Sonali Bank FD',
        amount: 250000.5,
        type: 'FD',
        icon: 'account_balance',
        color: '#1B3A4B',
        investedDate: date,
        notes: '3-year term',
        createdAt: created,
        updatedAt: updated,
      );

      final restored = InvestmentModel.fromMap(original.toMap());
      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.amount, original.amount);
      expect(restored.type, original.type);
      expect(restored.icon, original.icon);
      expect(restored.color, original.color);
      expect(restored.investedDate, original.investedDate);
      expect(restored.notes, original.notes);
      expect(restored.createdAt, original.createdAt);
      expect(restored.updatedAt, original.updatedAt);
    });

    test('copyWith clears nullable notes when null is passed', () {
      final original = InvestmentModel(
        id: 'inv-2',
        title: '2 Vori Gold',
        amount: 300000,
        type: 'Gold',
        notes: '22K',
      );

      final cleared = original.copyWith(notes: null);
      expect(cleared.notes, isNull);
      expect(cleared.title, '2 Vori Gold');
    });
  });

  group('mergeIncoming with investments', () {
    final date = DateTime(2026, 5, 10);

    test('skips duplicate investment with different ID and same content', () {
      final existing = InvestmentModel(
        id: 'cloud-1',
        title: 'Emergency Savings',
        amount: 100000,
        type: 'Savings',
        investedDate: date,
      );
      final duplicate = InvestmentModel(
        id: 'local-1',
        title: 'emergency savings ',
        amount: 100000,
        type: 'savings',
        investedDate: date,
      );

      final result = mergeIncoming(
        existing: CategoryModel.defaultCategories,
        incomingCategories: const [],
        incomingEntries: const [],
        existingInvestments: [existing],
        incomingInvestments: [duplicate],
      );

      expect(result.investments, isEmpty);
      expect(result.skippedDuplicates, 1);
    });

    test('keeps same-ID overwrite without incrementing skippedDuplicates', () {
      final existing = InvestmentModel(
        id: 'shared-1',
        title: 'NPS Pension',
        amount: 50000,
        type: 'Pension',
        investedDate: date,
      );
      final updated = existing.copyWith(amount: 60000);

      final result = mergeIncoming(
        existing: CategoryModel.defaultCategories,
        incomingCategories: const [],
        incomingEntries: const [],
        existingInvestments: [existing],
        incomingInvestments: [updated],
      );

      expect(result.investments.length, 1);
      expect(result.investments.first.amount, 60000);
      expect(result.skippedDuplicates, 0);
    });

    test('keeps distinct investment alongside entries and categories', () {
      final customCat = CategoryModel(
        id: 'cat-1',
        name: 'Freelance',
        icon: 'business',
        color: '#2D5F4F',
      );
      final entry = EntryModel(
        id: 'entry-1',
        title: 'Project Payout',
        amount: 25000,
        expectedDate: date,
        type: 'Freelance',
        categoryId: 'cat-1',
      );
      final investment = InvestmentModel(
        id: 'inv-10',
        title: 'Gold Bar',
        amount: 150000,
        type: 'Gold',
        investedDate: date,
      );

      final result = mergeIncoming(
        existing: CategoryModel.defaultCategories,
        incomingCategories: [customCat],
        incomingEntries: [entry],
        existingInvestments: const [],
        incomingInvestments: [investment, investment.copyWith(id: 'inv-11')],
      );

      expect(result.categories.length, 1);
      expect(result.entries.length, 1);
      expect(result.investments.length, 1);
      expect(result.investments.first.id, 'inv-10');
      expect(result.skippedDuplicates, 1);
    });
  });

  group('InvestmentModel validityDate', () {
    test('round-trips validityDate and allows clearing via copyWith', () {
      final invested = DateTime(2026, 1, 1);
      final maturity = DateTime(2027, 1, 1);
      final inv = InvestmentModel(
        id: 'inv-val-1',
        title: '1-Year FD',
        amount: 200000,
        type: 'FD',
        investedDate: invested,
        validityDate: maturity,
      );

      final decoded = InvestmentModel.fromMap(inv.toMap());
      expect(decoded.hasValidity, isTrue);
      expect(decoded.validityDate, maturity);

      final cleared = decoded.copyWith(validityDate: null);
      expect(cleared.hasValidity, isFalse);
      expect(cleared.validityDate, isNull);
    });

    test('computes validity status helpers and badges accurately', () {
      final refToday = DateTime(2026, 5, 10, 14, 30);

      final matured = InvestmentModel(
        title: 'Matured FD',
        amount: 10000,
        type: 'FD',
        validityDate: DateTime(2026, 5, 8),
      );
      expect(matured.daysUntilValidity(refToday), -2);
      expect(matured.isMatured(refToday), isTrue);
      expect(matured.isExpiringSoon(refToday), isFalse);
      expect(matured.validityBadgeText(refToday), 'Matured');

      final dueToday = InvestmentModel(
        title: 'Today Bond',
        amount: 10000,
        type: 'Bond',
        validityDate: DateTime(2026, 5, 10),
      );
      expect(dueToday.daysUntilValidity(refToday), 0);
      expect(dueToday.isMatured(refToday), isFalse);
      expect(dueToday.isExpiringSoon(refToday), isTrue);
      expect(dueToday.validityBadgeText(refToday), 'Matures today');

      final in7Days = InvestmentModel(
        title: '7d DPS',
        amount: 10000,
        type: 'DPS',
        validityDate: DateTime(2026, 5, 17),
      );
      expect(in7Days.daysUntilValidity(refToday), 7);
      expect(in7Days.isExpiringSoon(refToday), isTrue);
      expect(in7Days.validityBadgeText(refToday), 'Matures in 7d');

      final later = InvestmentModel(
        title: 'Long FD',
        amount: 10000,
        type: 'FD',
        validityDate: DateTime(2027, 2, 15),
      );
      expect(later.isExpiringSoon(refToday), isFalse);
      expect(later.validityBadgeText(refToday), 'Valid till 15 Feb 27');
    });
  });

  group('WalletModel & mergeIncoming wallets', () {
    test('toMap and fromMap round-trip cash wallet fields', () {
      final wallet = WalletModel(
        id: 'w-1',
        title: 'Personal bKash',
        balance: 8450,
        type: 'bKash',
        icon: 'phone_android',
        color: '#E2136E',
        notes: 'Pocket cash',
        createdAt: DateTime(2026, 5, 1),
        updatedAt: DateTime(2026, 5, 2),
      );

      final roundTripped = WalletModel.fromMap(wallet.toMap());
      expect(roundTripped.id, 'w-1');
      expect(roundTripped.title, 'Personal bKash');
      expect(roundTripped.balance, 8450);
      expect(roundTripped.type, 'bKash');
      expect(roundTripped.icon, 'phone_android');
      expect(roundTripped.color, '#E2136E');
      expect(roundTripped.notes, 'Pocket cash');
    });

    test('mergeIncoming deduplicates wallets by fingerprint and merges same-ID',
        () {
      final localBkash = WalletModel(
        id: 'w-local',
        title: 'Personal bKash',
        balance: 3000,
        type: 'bKash',
      );
      final duplicateBkash = WalletModel(
        id: 'w-cloud-dup',
        title: ' personal bkash ',
        balance: 3000,
        type: 'bkash',
      );
      final updatedSameId = localBkash.copyWith(balance: 4500);
      final distinctBank = WalletModel(
        id: 'w-bank',
        title: 'DBBL Savings',
        balance: 25000,
        type: 'Bank',
      );

      final result = mergeIncoming(
        existing: CategoryModel.defaultCategories,
        incomingCategories: const [],
        incomingEntries: const [],
        existingWallets: [localBkash],
        incomingWallets: [duplicateBkash, updatedSameId, distinctBank],
      );

      expect(result.wallets.length, 2);
      expect(
        result.wallets.firstWhere((w) => w.id == 'w-local').balance,
        4500,
      );
      expect(
        result.wallets.any((w) => w.id == 'w-bank' && w.balance == 25000),
        isTrue,
      );
      expect(result.skippedDuplicates, 1);
    });
  });

  group('EntryModel.getNextRecurringDate', () {
    test('clamps month-end dates across short months & leap years', () {
      final jan31 = EntryModel(
        title: 'Rent',
        amount: 20000,
        expectedDate: DateTime(2026, 1, 31),
        type: 'Rent',
        isRecurring: true,
        recurringType: 'monthly',
      );
      expect(jan31.getNextRecurringDate(), DateTime(2026, 2, 28));

      final jan31Leap = jan31.copyWith(expectedDate: DateTime(2028, 1, 31));
      expect(jan31Leap.getNextRecurringDate(), DateTime(2028, 2, 29));

      final oct31 = jan31.copyWith(expectedDate: DateTime(2026, 10, 31));
      expect(oct31.getNextRecurringDate(), DateTime(2026, 11, 30));

      final aug31Half = jan31.copyWith(
        expectedDate: DateTime(2026, 8, 31),
        recurringType: 'half_yearly',
      );
      expect(aug31Half.getNextRecurringDate(), DateTime(2027, 2, 28));
    });
  });

  group('EntryProvider global metrics & date consistency', () {
    test('keeps dashboard/summary totals isolated from search & uses receivedDate consistently',
        () async {
      final year = DateTime.now().year;
      final currentMonth = DateTime.now().month;
      final janExpected = DateTime(year, 1, 25);
      final febReceived = DateTime(year, 2, 3);
      final currentMonthStart = DateTime(year, currentMonth, 1);

      final entries = [
        EntryModel(
          id: 'e-rec-shifted',
          title: 'FD Interest',
          amount: 12000,
          expectedDate: janExpected,
          type: 'FD',
          isReceived: true,
          receivedDate: febReceived,
        ),
        EntryModel(
          id: 'e-up-1',
          title: 'Dividend Check',
          amount: 8000,
          expectedDate: currentMonthStart,
          type: 'Stock',
          isReceived: false,
        ),
        EntryModel(
          id: 'e-rec-curr',
          title: 'Savings Profit',
          amount: 5000,
          expectedDate: currentMonthStart,
          type: 'Savings',
          isReceived: true,
          receivedDate: currentMonthStart,
        ),
      ];

      final repo = _FakeEntryRepository(entries);
      DataStore.init(repo);
      DataStore.instance.use(repo);

      final provider = EntryProvider();
      addTearDown(provider.dispose);
      await provider.loadAll();

      // Apply restrictive search & type filters on Entries tab.
      provider.setSearchQuery('Dividend');
      provider.setFilterType('Stock');

      expect(provider.thisMonthRemaining, 8000);
      expect(provider.getYearlyReceived(year), 17000);
      expect(provider.getById('e-rec-shifted')?.title, 'FD Interest');

      final monthly = provider.getEstimatedMonthlySummary(year);
      final febRow = monthly.firstWhere((m) => m['month'] == 2);
      final expectedFebFromFilterFree = (currentMonth == 2) ? 17000.0 : 12000.0;
      expect(febRow['received'], expectedFebFromFilterFree);
      expect(provider.getEstimatedAmountByType(year)['FD'], 12000);
    });
  });
}
