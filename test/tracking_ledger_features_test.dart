import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/data_repository.dart';
import 'package:money_tracker/models/category.dart';
import 'package:money_tracker/models/cloud_backup_payload.dart';
import 'package:money_tracker/models/entry.dart';
import 'package:money_tracker/models/investment.dart';
import 'package:money_tracker/models/net_worth_snapshot.dart';
import 'package:money_tracker/models/trash_item.dart';
import 'package:money_tracker/models/wallet.dart';
import 'package:money_tracker/models/wallet_transaction.dart';
import 'package:money_tracker/providers/account_provider.dart';
import 'package:money_tracker/providers/category_provider.dart';
import 'package:money_tracker/providers/currency_provider.dart';
import 'package:money_tracker/providers/entry_provider.dart';
import 'package:money_tracker/providers/investment_provider.dart';
import 'package:money_tracker/providers/net_worth_provider.dart';
import 'package:money_tracker/providers/notification_provider.dart';
import 'package:money_tracker/providers/theme_provider.dart';
import 'package:money_tracker/providers/update_provider.dart';
import 'package:money_tracker/providers/wallet_provider.dart';
import 'package:money_tracker/screens/add_investment_screen.dart';
import 'package:money_tracker/screens/dashboard_screen.dart';
import 'package:money_tracker/screens/entries_screen.dart';
import 'package:money_tracker/screens/summary_screen.dart';
import 'package:money_tracker/services/backup_service.dart';
import 'package:money_tracker/services/cloud_backup_service.dart';
import 'package:money_tracker/theme/app_theme.dart';
import 'package:money_tracker/theme/glass_tokens.dart';
import 'package:money_tracker/widgets/account_card.dart';
import 'package:money_tracker/widgets/mark_received_dialog.dart';
import 'package:money_tracker/widgets/wallet_transfer_and_history.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryLedgerRepo implements DataRepository {
  _InMemoryLedgerRepo({
    List<EntryModel>? entries,
    List<InvestmentModel>? investments,
    List<WalletModel>? wallets,
    List<CategoryModel>? categories,
    List<WalletTransaction>? transactions,
    List<NetWorthSnapshot>? snapshots,
    List<TrashItem>? trashItems,
  })  : _entries = List<EntryModel>.from(entries ?? const []),
        _investments = List<InvestmentModel>.from(investments ?? const []),
        _wallets = List<WalletModel>.from(wallets ?? const []),
        _categories = List<CategoryModel>.from(
          categories ?? CategoryModel.defaultCategories,
        ),
        _transactions = List<WalletTransaction>.from(transactions ?? const []),
        _snapshots = List<NetWorthSnapshot>.from(snapshots ?? const []),
        _trashItems = List<TrashItem>.from(trashItems ?? const []);

  final List<EntryModel> _entries;
  final List<InvestmentModel> _investments;
  final List<WalletModel> _wallets;
  final List<CategoryModel> _categories;
  final List<WalletTransaction> _transactions;
  final List<NetWorthSnapshot> _snapshots;
  final List<TrashItem> _trashItems;

  @override
  bool get isCloud => false;

  @override
  Future<List<CategoryModel>> getCategories({bool preferServer = false}) async =>
      List<CategoryModel>.from(_categories);

  @override
  Future<void> saveCategory(CategoryModel category) async {
    _categories.removeWhere((c) => c.id == category.id);
    _categories.add(category);
  }

  @override
  Future<void> deleteCategory(String id) async {
    _categories.removeWhere((c) => c.id == id);
  }

  @override
  Future<List<EntryModel>> getEntries({bool preferServer = false}) async {
    final copy = List<EntryModel>.from(_entries)
      ..sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
    return copy;
  }

  @override
  Future<void> saveEntry(EntryModel entry) async {
    _entries.removeWhere((e) => e.id == entry.id);
    _entries.add(entry);
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.removeWhere((e) => e.id == id);
  }

  @override
  Future<List<InvestmentModel>> getInvestments({
    bool preferServer = false,
  }) async =>
      List<InvestmentModel>.from(_investments);

  @override
  Future<void> saveInvestment(InvestmentModel investment) async {
    _investments.removeWhere((i) => i.id == investment.id);
    _investments.add(investment);
  }

  @override
  Future<void> deleteInvestment(String id) async {
    _investments.removeWhere((i) => i.id == id);
  }

  @override
  Future<List<WalletModel>> getWallets({bool preferServer = false}) async =>
      List<WalletModel>.from(_wallets);

  @override
  Future<void> saveWallet(WalletModel wallet) async {
    _wallets.removeWhere((w) => w.id == wallet.id);
    _wallets.add(wallet);
  }

  @override
  Future<void> deleteWallet(String id) async {
    _wallets.removeWhere((w) => w.id == id);
  }

  @override
  Future<List<WalletTransaction>> getWalletTransactions({
    bool preferServer = false,
  }) async {
    final copy = List<WalletTransaction>.from(_transactions)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return copy;
  }

  @override
  Future<void> saveWalletTransaction(WalletTransaction transaction) async {
    _transactions.removeWhere((t) => t.id == transaction.id);
    _transactions.add(transaction);
  }

  @override
  Future<void> deleteWalletTransaction(String id) async {
    _transactions.removeWhere((t) => t.id == id);
  }

  @override
  Future<void> deleteWalletTransactionsBySourceEntry(
    String sourceEntryId,
  ) async {
    _transactions.removeWhere((t) => t.sourceEntryId == sourceEntryId);
  }

  @override
  Future<List<NetWorthSnapshot>> getNetWorthSnapshots({
    bool preferServer = false,
  }) async {
    final copy = List<NetWorthSnapshot>.from(_snapshots)
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
    return copy;
  }

  @override
  Future<void> saveNetWorthSnapshot(NetWorthSnapshot snapshot) async {
    _snapshots.removeWhere((s) => s.monthKey == snapshot.monthKey);
    _snapshots.add(snapshot);
  }

  @override
  Future<List<TrashItem>> getTrashItems({bool preferServer = false}) async {
    final copy = List<TrashItem>.from(_trashItems)
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return copy;
  }

  @override
  Future<void> saveTrashItem(TrashItem item) async {
    _trashItems.removeWhere((t) => t.id == item.id);
    _trashItems.add(item);
  }

  @override
  Future<void> deleteTrashItem(String id) async {
    _trashItems.removeWhere((t) => t.id == id);
  }

  @override
  Future<void> clearTrashItems() async {
    _trashItems.clear();
  }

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
    for (final c in categories) {
      await saveCategory(c);
    }
    for (final e in entries) {
      await saveEntry(e);
    }
    for (final i in investments) {
      await saveInvestment(i);
    }
    for (final w in wallets) {
      await saveWallet(w);
    }
    for (final tx in walletTransactions) {
      await saveWalletTransaction(tx);
    }
    for (final s in netWorthSnapshots) {
      await saveNetWorthSnapshot(s);
    }
    for (final t in trashItems) {
      await saveTrashItem(t);
    }
  }

  @override
  Future<void> clearAll({bool waitForServer = false}) async {
    _categories.clear();
    _entries.clear();
    _investments.clear();
    _wallets.clear();
    _transactions.clear();
    _snapshots.clear();
    _trashItems.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('computeScheduledNetPayout accurately deducts source tax across cycles',
      () {
    final baseDate = DateTime(2026, 1, 15);
    final validity = DateTime(2027, 1, 15);

    final monthlyNoTax = computeScheduledNetPayout(
      principal: 500000,
      annualRatePercent: 9.6,
      taxRatePercent: 0,
      frequency: 'monthly',
      investedDate: baseDate,
    );
    expect(monthlyNoTax.gross, closeTo(4000, 0.01));
    expect(monthlyNoTax.net, closeTo(4000, 0.01));
    expect(monthlyNoTax.defaultFirstPayoutDate, DateTime(2026, 2, 15));

    final monthlyTax10 = computeScheduledNetPayout(
      principal: 500000,
      annualRatePercent: 9.6,
      taxRatePercent: 10,
      frequency: 'monthly',
      investedDate: baseDate,
    );
    expect(monthlyTax10.gross, closeTo(4000, 0.01));
    expect(monthlyTax10.tax, closeTo(400, 0.01));
    expect(monthlyTax10.net, closeTo(3600, 0.01));

    final quarterlyTax15 = computeScheduledNetPayout(
      principal: 400000,
      annualRatePercent: 10,
      taxRatePercent: 15,
      frequency: 'quarterly',
      investedDate: baseDate,
    );
    expect(quarterlyTax15.gross, closeTo(10000, 0.01));
    expect(quarterlyTax15.net, closeTo(8500, 0.01));
    expect(quarterlyTax15.defaultFirstPayoutDate, DateTime(2026, 4, 15));

    final oneTime = computeScheduledNetPayout(
      principal: 100000,
      annualRatePercent: 10,
      taxRatePercent: 10,
      frequency: 'one_time',
      investedDate: baseDate,
      validityDate: validity,
    );
    expect(oneTime.gross, closeTo(10000, 0.01));
    expect(oneTime.net, closeTo(9000, 0.01));
    expect(oneTime.defaultFirstPayoutDate, validity);
  });

  test(
      'Default Bank Account credit, multi-hop transfers, and selective cascading Undo preserve unrelated balances',
      () async {
    SharedPreferences.setMockInitialValues({});
    final bkash = WalletModel(
      id: 'w_bkash',
      title: 'bKash',
      balance: 1000,
      type: 'bKash',
    );
    final cityBank = WalletModel(
      id: 'w_city',
      title: 'City Bank',
      balance: 2000,
      type: 'Bank',
    );
    final fdEntry = EntryModel(
      id: 'e_fd_1',
      title: 'Prime Bank FD Interest',
      amount: 10000,
      expectedDate: DateTime(2026, 12, 10),
      type: 'FD',
    );
    final repo = _InMemoryLedgerRepo(
      entries: [fdEntry],
      wallets: [bkash, cityBank],
    );
    DataStore.init(repo);
    DataStore.instance.use(repo);

    final entryProvider = EntryProvider();
    final walletProvider = WalletProvider();
    addTearDown(() {
      entryProvider.dispose();
      walletProvider.dispose();
    });

    await entryProvider.loadAll();
    await walletProvider.loadWallets();

    // 1. Mark received without choosing a wallet -> auto creates "Bank Account".
    final received = await entryProvider.markReceived(
      fdEntry.id,
      receivedDate: DateTime(2026, 12, 10),
    );
    expect(received, isNotNull);
    final bank = await walletProvider.recordIncomeCredit(
      receivedEntry: received!,
      targetWalletId: null,
    );
    expect(bank.id, WalletModel.defaultBankAccountId);
    expect(bank.title, 'Bank Account');
    expect(bank.balance, 10000);

    // 2. Transfer 4,000 -> bKash and 3,000 -> City Bank from that deposit.
    expect(
      await walletProvider.transferBetweenWallets(
        fromWalletId: bank.id,
        toWalletId: bkash.id,
        amount: 4000,
        linkedSourceEntryId: received.id,
      ),
      isTrue,
    );
    expect(
      await walletProvider.transferBetweenWallets(
        fromWalletId: bank.id,
        toWalletId: cityBank.id,
        amount: 3000,
        linkedSourceEntryId: received.id,
      ),
      isTrue,
    );
    // 3. Multi-hop: transfer 1,500 of the linked bKash deposit to City Bank.
    expect(
      await walletProvider.transferBetweenWallets(
        fromWalletId: bkash.id,
        toWalletId: cityBank.id,
        amount: 1500,
        linkedSourceEntryId: received.id,
      ),
      isTrue,
    );
    // 4. Unrelated transfer from bKash savings (sourceEntryId: null).
    expect(
      await walletProvider.transferBetweenWallets(
        fromWalletId: bkash.id,
        toWalletId: cityBank.id,
        amount: 500,
        linkedSourceEntryId: null,
      ),
      isTrue,
    );

    expect(walletProvider.getById(bank.id)?.balance, 3000);
    expect(walletProvider.getById(bkash.id)?.balance, 3000);
    expect(walletProvider.getById(cityBank.id)?.balance, 7000);

    // 5. Preview and execute cascading Undo of received entry.
    final preview = walletProvider.previewUndoForEntry(received.id);
    expect(preview.transferCount, 3);
    expect(preview.walletDeltas[bank.id], 3000);
    expect(preview.walletDeltas[bkash.id], 2500);
    expect(preview.walletDeltas[cityBank.id], 4500);

    final revertedTxCount = await walletProvider.undoTransactionsForEntry(
      received.id,
    );
    await entryProvider.markUnreceived(received.id);

    expect(revertedTxCount, 4);
    expect(walletProvider.getById(bank.id)?.balance, 0);
    // bKash started at 1,000, kept -500 unrelated transfer -> 500.
    expect(walletProvider.getById(bkash.id)?.balance, 500);
    // City Bank started at 2,000, kept +500 unrelated transfer -> 2,500.
    expect(walletProvider.getById(cityBank.id)?.balance, 2500);
    expect(walletProvider.transactionsForSourceEntry(received.id), isEmpty);
    expect(entryProvider.allUpcoming.single.id, fdEntry.id);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  testWidgets(
      'AddInvestmentScreen schedules net income after tax and links investment',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late CategoryProvider catProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider invProvider;
    late CurrencyProvider currencyProvider;

    await tester.runAsync(() async {
      final repo = _InMemoryLedgerRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      catProvider = CategoryProvider();
      entryProvider = EntryProvider();
      invProvider = InvestmentProvider();
      currencyProvider = CurrencyProvider();
      await catProvider.loadCategories();
      await entryProvider.loadAll();
      await invProvider.loadInvestments();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    addTearDown(() {
      catProvider.dispose();
      entryProvider.dispose();
      invProvider.dispose();
      currencyProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: catProvider),
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: invProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            style: AppThemeStyle.goldSilver,
            isDark: false,
          ),
          home: const AddInvestmentScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Enter principal amount via calculator keyboard: 100000.
    await tester.tap(find.byKey(const Key('investment_amount_tap')));
    await tester.pumpAndSettle();
    for (final digit in ['1', '0', '0', '0', '0', '0']) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'BRAC Bank FD');
    await tester.ensureVisible(
      find.byKey(const Key('investment_schedule_return_toggle')),
    );
    await tester.tap(
      find.byKey(const Key('investment_schedule_return_toggle')),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('tax_chip_10')));
    await tester.tap(find.byKey(const Key('tax_chip_10')));
    await tester.pumpAndSettle();

    // Default annual rate is 9%, principal 100,000 -> gross 750/mo, net after 10% tax = 675/mo.
    await tester.runAsync(() async {
      await tester.tap(find.text('Add Investment'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    expect(invProvider.allInvestments, hasLength(1));
    final savedInv = invProvider.allInvestments.single;
    expect(savedInv.title, 'BRAC Bank FD');
    expect(savedInv.amount, 100000);

    expect(entryProvider.allUpcoming, hasLength(1));
    final linkedEntry = entryProvider.allUpcoming.single;
    expect(linkedEntry.title, 'BRAC Bank FD Return');
    expect(linkedEntry.linkedInvestmentId, savedInv.id);
    expect(linkedEntry.taxRatePercent, 10.0);
    expect(linkedEntry.amount, closeTo(675.0, 0.01));
    expect(linkedEntry.isRecurring, isTrue);
    expect(linkedEntry.recurringType, 'monthly');
  });

  testWidgets(
      'MarkReceived credits default Bank Account and showUndoReceivedDialog confirms linked transfer rollback',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late EntryProvider entryProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;

    final entry = EntryModel(
      id: 'entry_bonus_1',
      title: 'Savings Dividend',
      amount: 5000,
      expectedDate: DateTime(2026, 12, 18),
      type: 'Savings',
    );
    final bKash = WalletModel(
      id: 'bkash_1',
      title: 'bKash',
      balance: 200,
      type: 'bKash',
    );

    await tester.runAsync(() async {
      final repo = _InMemoryLedgerRepo(
        entries: [entry],
        wallets: [bKash],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      entryProvider = EntryProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      await entryProvider.loadAll();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    addTearDown(() {
      entryProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: walletProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  ElevatedButton(
                    key: const Key('open_receive_btn'),
                    onPressed: () => showMarkReceivedDialog(
                      ctx,
                      provider: entryProvider,
                      entry: entryProvider.allEntries.first,
                    ),
                    child: const Text('Receive'),
                  ),
                  ElevatedButton(
                    key: const Key('open_transfer_btn'),
                    onPressed: () => showWalletTransferDialog(ctx),
                    child: const Text('Transfer'),
                  ),
                  ElevatedButton(
                    key: const Key('open_undo_btn'),
                    onPressed: () => showUndoReceivedDialog(
                      ctx,
                      entryProvider: entryProvider,
                      entry: entryProvider.allReceived.first,
                    ),
                    child: const Text('Undo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Receive using overdue "On due date" + default "Bank Account (Auto)"
    await tester.tap(find.byKey(const Key('open_receive_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('credit_wallet_default')), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm_mark_received_button')));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    final bank = walletProvider.getById(WalletModel.defaultBankAccountId);
    expect(bank, isNotNull);
    expect(bank!.balance, 5000);
    expect(entryProvider.allReceived, hasLength(1));

    // Transfer 2000 from Bank Account -> bKash (auto-linked).
    await tester.tap(find.byKey(const Key('open_transfer_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('wallet_transfer_amount_input')),
      '2000',
    );
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('wallet_transfer_submit_button')));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    expect(walletProvider.getById(bank.id)?.balance, 3000);
    expect(walletProvider.getById(bKash.id)?.balance, 2200);

    // Undo shows confirmation dialog listing both affected wallets and rolls back cleanly.
    await tester.tap(find.byKey(const Key('open_undo_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('undo_received_confirm_dialog')), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm_undo_received_button')));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();

    expect(walletProvider.getById(bank.id)?.balance, 0);
    expect(walletProvider.getById(bKash.id)?.balance, 200);
    expect(entryProvider.allReceived, isEmpty);
    expect(entryProvider.allUpcoming, hasLength(1));
  });

  testWidgets(
      'NetWorthProvider captures MoM growth and SummaryScreen renders NetWorthTrendChart cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late ThemeProvider themeProvider;
    late EntryProvider entryProvider;
    late CurrencyProvider currencyProvider;
    late NetWorthProvider netWorthProvider;

    await tester.runAsync(() async {
      final repo = _InMemoryLedgerRepo(
        snapshots: [
          NetWorthSnapshot(
            monthKey: '2026-11',
            totalInvested: 50000,
            totalCash: 10000,
            updatedAt: DateTime(2026, 11, 28),
          ),
        ],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      themeProvider = ThemeProvider();
      entryProvider = EntryProvider();
      currencyProvider = CurrencyProvider();
      netWorthProvider = NetWorthProvider();
      await entryProvider.loadAll();
      await currencyProvider.init();
      await netWorthProvider.loadSnapshots();
      await netWorthProvider.captureSnapshot(
        totalInvested: 60000,
        totalCash: 15000,
        now: DateTime(2026, 12, 22),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    addTearDown(() {
      themeProvider.dispose();
      entryProvider.dispose();
      currencyProvider.dispose();
      netWorthProvider.dispose();
    });

    expect(netWorthProvider.deltaFromPreviousMonth, 15000);
    expect(netWorthProvider.percentFromPreviousMonth, closeTo(25.0, 0.01));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
          ChangeNotifierProvider.value(value: netWorthProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            style: AppThemeStyle.goldSilver,
            isDark: true,
          ),
          home: const SummaryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('net_worth_trend_chart')), findsOneWidget);
    expect(find.textContaining('+25.0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Dashboard Privacy toggle masks amounts and EntriesScreen Mini Calendar filters payouts & maturities',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final targetDay = DateTime(now.year, now.month, 15);
    final otherDay = DateTime(now.year, now.month, 20);

    late ThemeProvider themeProvider;
    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;
    late NotificationProvider notifProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      final repo = _InMemoryLedgerRepo(
        entries: [
          EntryModel(
            id: 'e15',
            title: 'Mid Month Dividend',
            amount: 3200,
            expectedDate: targetDay,
            type: 'FD',
          ),
          EntryModel(
            id: 'e20',
            title: 'Late Month Rent',
            amount: 9000,
            expectedDate: otherDay,
            type: 'Savings',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'inv15',
            title: 'BondSeries-A',
            amount: 75000,
            type: 'Bond',
            investedDate: now.subtract(const Duration(days: 100)),
            validityDate: targetDay,
          ),
        ],
        wallets: [WalletModel.defaultBankAccount(balance: 25000)],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.4');

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    addTearDown(() {
      themeProvider.dispose();
      categoryProvider.dispose();
      entryProvider.dispose();
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
      notifProvider.dispose();
      accountProvider.dispose();
      updateProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget wrap(Widget child) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: themeProvider),
            ChangeNotifierProvider.value(value: categoryProvider),
            ChangeNotifierProvider.value(value: entryProvider),
            ChangeNotifierProvider.value(value: investmentProvider),
            ChangeNotifierProvider.value(value: walletProvider),
            ChangeNotifierProvider.value(value: currencyProvider),
            ChangeNotifierProvider.value(value: notifProvider),
            ChangeNotifierProvider.value(value: accountProvider),
            ChangeNotifierProvider.value(value: updateProvider),
          ],
          child: MaterialApp(theme: AppTheme.lightTheme, home: child),
        );

    await tester.pumpWidget(wrap(const DashboardScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('1,00,000'), findsWidgets);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('privacy_toggle_button')));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pumpAndSettle();

    expect(currencyProvider.hideBalances, isTrue);
    expect(find.text('৳•••••'), findsWidgets);
    expect(currencyProvider.format(1000), '৳1,000');

    await tester.pumpWidget(wrap(const EntriesScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entries_calendar_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('income_mini_calendar')), findsOneWidget);

    await tester.tap(
      find.byKey(Key('calendar_day_${targetDay.year}_${targetDay.month}_15')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mid Month Dividend'), findsOneWidget);
    expect(find.text('Late Month Rent'), findsNothing);
    expect(find.text('Maturity: BondSeries-A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'BackupService CSV export, CloudBackupPayload v6 merge, and narrow Export CSV tile pass cleanly',
      (tester) async {
    final csv = BackupService.instance.buildCsvReport(
      currencyCode: 'BDT',
      entries: [
        EntryModel(
          id: 'e1',
          title: 'FD, "Prime"',
          amount: 4500,
          expectedDate: DateTime(2026, 12, 5),
          type: 'FD',
          linkedInvestmentId: 'inv1',
          taxRatePercent: 10,
        ),
      ],
      investments: [
        InvestmentModel(
          id: 'inv1',
          title: 'Prime Bank FD',
          amount: 500000,
          type: 'FD',
          investedDate: DateTime(2026, 1, 5),
        ),
      ],
      wallets: [WalletModel.defaultBankAccount(balance: 4500)],
      walletTransactions: [
        WalletTransaction(
          id: 'tx1',
          type: WalletTransaction.typeIncomeCredit,
          toWalletId: WalletModel.defaultBankAccountId,
          amount: 4500,
          sourceEntryId: 'e1',
          note: 'FD, "Prime"',
          timestamp: DateTime(2026, 12, 5, 10, 30),
        ),
      ],
    );

    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(csv, contains('=== INCOME ENTRIES ==='));
    expect(csv, contains('=== INVESTMENTS ==='));
    expect(csv, contains('=== CASH ACCOUNTS ==='));
    expect(csv, contains('=== WALLET ACTIVITY ==='));
    expect(csv, contains('"FD, ""Prime"""'));

    // Payload v6 round-trip & merge + v5 backward compatibility check
    final payloadV6 = CloudBackupPayload(
      schemaVersion: 6,
      updatedAt: DateTime(2026, 12, 22),
      currencyCode: 'USD',
      categories: const [],
      entries: [
        EntryModel(
          id: 'e1',
          title: 'Net Payout',
          amount: 360,
          expectedDate: DateTime(2026, 12, 15),
          type: 'FD',
          linkedInvestmentId: 'inv1',
          taxRatePercent: 10,
        ),
      ],
      investments: [
        InvestmentModel(
          id: 'inv1',
          title: 'Treasury',
          amount: 40000,
          type: 'Bond',
          investedDate: DateTime(2026, 1, 1),
        ),
      ],
      wallets: [WalletModel.defaultBankAccount(balance: 360)],
      walletTransactions: [
        WalletTransaction(
          id: 'tx1',
          type: WalletTransaction.typeIncomeCredit,
          toWalletId: WalletModel.defaultBankAccountId,
          amount: 360,
          sourceEntryId: 'e1',
          timestamp: DateTime(2026, 12, 15),
        ),
      ],
      netWorthSnapshots: [
        NetWorthSnapshot(
          monthKey: '2026-12',
          totalInvested: 40000,
          totalCash: 360,
          updatedAt: DateTime(2026, 12, 22),
        ),
      ],
    );
    final decoded = CloudBackupPayload.fromJsonString(payloadV6.toJsonString());
    expect(decoded.schemaVersion, 6);
    expect(decoded.walletTransactions, hasLength(1));
    expect(decoded.netWorthSnapshots, hasLength(1));
    expect(decoded.entries.single.linkedInvestmentId, 'inv1');
    expect(decoded.entries.single.taxRatePercent, 10);

    final v5Legacy = CloudBackupPayload.fromBackupJson(
      jsonDecode('{"app":"money_tracker","version":5,"entries":[]}'),
    );
    expect(v5Legacy.walletTransactions, isEmpty);
    expect(v5Legacy.netWorthSnapshots, isEmpty);

    // Narrow 360px widget render for DataBackupTiles CSV Export row
    SharedPreferences.setMockInitialValues({});
    late AccountProvider accountProvider;
    late CurrencyProvider currencyProvider;
    await tester.runAsync(() async {
      final repo = _InMemoryLedgerRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      currencyProvider = CurrencyProvider();
      await currencyProvider.init();
    });
    addTearDown(() {
      accountProvider.dispose();
      currencyProvider.dispose();
    });

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: accountProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: DataBackupTiles(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('export_csv_tile')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
