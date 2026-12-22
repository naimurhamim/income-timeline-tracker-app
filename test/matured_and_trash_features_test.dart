import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/data_repository.dart';
import 'package:money_tracker/models/category.dart';
import 'package:money_tracker/models/cloud_backup_payload.dart';
import 'package:money_tracker/models/entry.dart';
import 'package:money_tracker/models/google_account_profile.dart';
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
import 'package:money_tracker/providers/theme_provider.dart';
import 'package:money_tracker/providers/trash_provider.dart';
import 'package:money_tracker/providers/update_provider.dart';
import 'package:money_tracker/providers/wallet_provider.dart';
import 'package:money_tracker/screens/settings_screen.dart';
import 'package:money_tracker/screens/trash_screen.dart';
import 'package:money_tracker/services/auth_service.dart';
import 'package:money_tracker/services/cloud_backup_service.dart';
import 'package:money_tracker/theme/app_theme.dart';
import 'package:money_tracker/widgets/account_card.dart';
import 'package:money_tracker/widgets/matured_investment_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestLedgerRepo implements DataRepository {
  _TestLedgerRepo({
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

class _FakeCloudBackupService extends CloudBackupService {
  _FakeCloudBackupService({required this.profile}) : super(forceDisabled: false);

  final GoogleAccountProfile profile;
  bool signedIn = true;
  CloudBackupPayload? lastUploaded;

  @override
  bool get isAvailable => true;

  @override
  bool get isSignedInSessionActive => signedIn;

  @override
  GoogleAccountProfile? get currentProfile => signedIn ? profile : null;

  @override
  Future<GoogleAccountProfile?> restoreSilentSession({
    GoogleAccountProfile? cachedProfile,
  }) async {
    return signedIn ? profile : null;
  }

  @override
  Future<({CloudBackupPayload? payload, String? fileId})> fetchDriveBackup({
    bool promptIfNecessary = false,
  }) async {
    return (payload: lastUploaded, fileId: 'file-1');
  }

  @override
  Future<String> saveDriveBackup(
    CloudBackupPayload payload, {
    String? knownFileId,
    bool promptIfNecessary = false,
  }) async {
    lastUploaded = payload;
    return knownFileId ?? 'file-1';
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TrashItem auto-purges items older than 30 days on loadTrash', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 22, 12, 0);
    final oldItem = TrashItem(
      id: 't_old',
      itemType: TrashItem.typeEntry,
      originalId: 'e_old',
      title: 'Expired Trash',
      amount: 1000,
      payloadJson: '{}',
      deletedAt: now.subtract(const Duration(days: 30)),
    );
    final freshItem = TrashItem(
      id: 't_fresh',
      itemType: TrashItem.typeEntry,
      originalId: 'e_fresh',
      title: 'Recent Trash',
      amount: 2000,
      payloadJson: '{}',
      deletedAt: now.subtract(const Duration(days: 5)),
    );

    expect(oldItem.isExpired(now), isTrue);
    expect(oldItem.daysRemaining(now), 0);
    expect(freshItem.isExpired(now), isFalse);
    expect(freshItem.daysRemaining(now), 25);

    final repo = _TestLedgerRepo(trashItems: [oldItem, freshItem]);
    DataStore.init(repo);
    DataStore.instance.use(repo);

    final trashProvider = TrashProvider();
    addTearDown(trashProvider.dispose);

    await trashProvider.loadTrash(purgeExpired: true, now: now);
    expect(trashProvider.allItems.map((e) => e.id).toList(), ['t_fresh']);
    expect((await repo.getTrashItems()).map((e) => e.id).toList(), ['t_fresh']);
  });

  testWidgets(
      'Deleting records moves them to Trash and TrashScreen multi-select Restore & Delete Forever work',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late EntryProvider entryProvider;
    late InvestmentProvider invProvider;
    late WalletProvider walletProvider;
    late TrashProvider trashProvider;
    late CurrencyProvider currencyProvider;

    final entry = EntryModel(
      id: 'e_del_1',
      title: 'Deleted Bonus',
      amount: 4000,
      expectedDate: DateTime(2026, 12, 25),
      type: 'FD',
    );
    final inv = InvestmentModel(
      id: 'inv_del_1',
      title: 'Deleted Bond',
      amount: 50000,
      type: 'Bond',
    );
    final wallet = WalletModel(
      id: 'w_del_1',
      title: 'Deleted Nagad',
      balance: 2500,
      type: 'Nagad',
    );
    final walletTx = WalletTransaction(
      id: 'tx_w_1',
      type: WalletTransaction.typeIncomeCredit,
      toWalletId: wallet.id,
      amount: 2500,
      timestamp: DateTime(2026, 12, 20),
    );

    await tester.runAsync(() async {
      final repo = _TestLedgerRepo(
        entries: [entry],
        investments: [inv],
        wallets: [wallet],
        transactions: [walletTx],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      entryProvider = EntryProvider();
      invProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      trashProvider = TrashProvider();
      currencyProvider = CurrencyProvider();

      await entryProvider.loadAll();
      await invProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();

      await entryProvider.deleteEntry(entry.id);
      await invProvider.deleteInvestment(inv.id);
      await walletProvider.deleteWallet(wallet.id);
      await trashProvider.loadTrash(purgeExpired: false);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });

    addTearDown(() {
      entryProvider.dispose();
      invProvider.dispose();
      walletProvider.dispose();
      trashProvider.dispose();
      currencyProvider.dispose();
    });

    expect(entryProvider.entries, isEmpty);
    expect(invProvider.allInvestments, isEmpty);
    expect(walletProvider.allWallets, isEmpty);
    expect(trashProvider.count, 3);

    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: invProvider),
          ChangeNotifierProvider.value(value: walletProvider),
          ChangeNotifierProvider.value(value: trashProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TrashScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Deleted Bonus'), findsOneWidget);
    expect(find.text('Deleted Bond'), findsOneWidget);
    expect(find.text('Deleted Nagad'), findsOneWidget);

    // Filter to Investments and delete permanently via selection.
    await tester.tap(find.byKey(const Key('trash_filter_investment')));
    await tester.pumpAndSettle();
    expect(find.text('Deleted Bond'), findsOneWidget);
    expect(find.text('Deleted Bonus'), findsNothing);

    final bondTrashId = trashProvider.itemsForFilter(TrashItem.typeInvestment).single.id;
    await tester.tap(find.byKey(Key('trash_item_$bondTrashId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('trash_delete_forever_btn')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm_delete_forever_button')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(trashProvider.count, 2);

    // Switch back to All, Select All, and Restore both Entry and Wallet (+ tx).
    await tester.tap(find.byKey(const Key('trash_filter_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('trash_select_all_btn')));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('trash_restore_selected_btn')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();

    expect(trashProvider.isEmpty, isTrue);
    expect(entryProvider.allUpcoming.map((e) => e.id).toList(), ['e_del_1']);
    expect(walletProvider.allWallets.map((w) => w.id).toList(), ['w_del_1']);
    expect(
      walletProvider.transactionsForWallet('w_del_1').map((t) => t.id).toList(),
      ['tx_w_1'],
    );
  });

  testWidgets(
      'MaturedInvestmentDialog Renew updates expiry/amount & extends linked schedule; Encash credits Bank Account & restores cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late EntryProvider entryProvider;
    late InvestmentProvider invProvider;
    late WalletProvider walletProvider;
    late TrashProvider trashProvider;
    late CurrencyProvider currencyProvider;

    final expiredDate = DateTime.now().subtract(const Duration(days: 5));
    final invRenew = InvestmentModel(
      id: 'inv_m_1',
      title: 'City FD',
      amount: 100000,
      type: 'FD',
      investedDate: DateTime(2025, 12, 1),
      validityDate: expiredDate,
    );
    final invEncash = InvestmentModel(
      id: 'inv_m_2',
      title: 'Dhaka DPS',
      amount: 50000,
      type: 'DPS',
      investedDate: DateTime(2025, 12, 1),
      validityDate: expiredDate,
    );
    final linkedRecurring = EntryModel(
      id: 'e_link_1',
      title: 'City FD Return',
      amount: 900,
      expectedDate: DateTime(2027, 1, 5),
      type: 'FD',
      isRecurring: true,
      recurringType: 'monthly',
      recurringEndDate: expiredDate,
      linkedInvestmentId: invRenew.id,
    );
    final linkedUpcomingEncash = EntryModel(
      id: 'e_link_2',
      title: 'Dhaka DPS Return',
      amount: 450,
      expectedDate: DateTime(2027, 1, 10),
      type: 'DPS',
      linkedInvestmentId: invEncash.id,
    );
    final bKash = WalletModel(
      id: 'bkash_m',
      title: 'bKash',
      balance: 1000,
      type: 'bKash',
    );

    await tester.runAsync(() async {
      final repo = _TestLedgerRepo(
        investments: [invRenew, invEncash],
        entries: [linkedRecurring, linkedUpcomingEncash],
        wallets: [bKash],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      entryProvider = EntryProvider();
      invProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      trashProvider = TrashProvider();
      currencyProvider = CurrencyProvider();

      await entryProvider.loadAll();
      await invProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });

    addTearDown(() {
      entryProvider.dispose();
      invProvider.dispose();
      walletProvider.dispose();
      trashProvider.dispose();
      currencyProvider.dispose();
    });

    tester.view.physicalSize = const Size(420, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: invProvider),
          ChangeNotifierProvider.value(value: walletProvider),
          ChangeNotifierProvider.value(value: trashProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  ElevatedButton(
                    key: const Key('open_renew'),
                    onPressed: () => showMaturedInvestmentDialog(
                      ctx,
                      investment: invRenew,
                    ),
                    child: const Text('Renew 1'),
                  ),
                  ElevatedButton(
                    key: const Key('open_encash'),
                    onPressed: () => showMaturedInvestmentDialog(
                      ctx,
                      investment: invEncash,
                    ),
                    child: const Text('Encash 2'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Renew inv_m_1 for +2y with updated principal 110000 -> extends linked schedule too.
    await tester.tap(find.byKey(const Key('open_renew')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('matured_renew_amount_input')),
      '110000',
    );
    await tester.tap(find.byKey(const Key('renew_tenure_24')));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm_renew_investment_button')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();

    final renewedInv =
        invProvider.allInvestments.firstWhere((i) => i.id == invRenew.id);
    expect(renewedInv.amount, 110000);
    expect(renewedInv.isMatured(), isFalse);
    final updatedEntry = entryProvider.getById(linkedRecurring.id)!;
    expect(updatedEntry.recurringEndDate!.isAfter(DateTime.now()), isTrue);

    // 2. Encash inv_m_2 into default "Bank Account" and verify Trash + cascading undo on Restore.
    await tester.tap(find.byKey(const Key('open_encash')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('matured_mode_encash')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('encash_wallet_default')), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('confirm_encash_investment_button')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pumpAndSettle();

    final defaultBank =
        walletProvider.getById(WalletModel.defaultBankAccountId);
    expect(defaultBank, isNotNull);
    expect(defaultBank!.balance, 50000);
    expect(invProvider.allInvestments.any((i) => i.id == invEncash.id), isFalse);
    expect(entryProvider.getById(linkedUpcomingEncash.id), isNull);

    await tester.runAsync(() async {
      await trashProvider.loadTrash(purgeExpired: false);
    });
    final encashTrash = trashProvider.allItems.firstWhere(
      (t) =>
          t.itemType == TrashItem.typeInvestment &&
          t.originalId == invEncash.id,
    );
    expect(encashTrash.reason, TrashItem.reasonEncashed);
    expect(encashTrash.encashSourceId, isNotNull);

    // Simulate user transferring 20,000 of the encashed deposit -> bKash before realizing mistake!
    await tester.runAsync(() async {
      await walletProvider.transferBetweenWallets(
        fromWalletId: defaultBank.id,
        toWalletId: bKash.id,
        amount: 20000,
        linkedSourceEntryId: encashTrash.encashSourceId,
      );
    });
    expect(walletProvider.getById(defaultBank.id)!.balance, 30000);
    expect(walletProvider.getById(bKash.id)!.balance, 21000);

    // Restoring encashed investment from Trash must reverse BOTH bank credit and downstream bKash transfer!
    await tester.runAsync(() async {
      final res = await trashProvider.restoreItems(
        [encashTrash],
        entryProvider: entryProvider,
        investmentProvider: invProvider,
        walletProvider: walletProvider,
      );
      expect(res.reversedEncashes, 1);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    expect(walletProvider.getById(defaultBank.id)!.balance, 0);
    expect(walletProvider.getById(bKash.id)!.balance, 1000);
    expect(invProvider.allInvestments.any((i) => i.id == invEncash.id), isTrue);
  });

  test('CloudBackupPayload v7 preserves trashItems and signOut clears local Trash',
      () async {
    final trash = TrashItem(
      id: 't-sync-1',
      itemType: TrashItem.typeEntry,
      originalId: 'e-9',
      title: 'Trashed Payout',
      amount: 1200,
      payloadJson: '{}',
      deletedAt: DateTime(2026, 12, 20),
    );
    final payload = CloudBackupPayload(
      updatedAt: DateTime(2026, 12, 22),
      categories: const [],
      entries: const [],
      investments: const [],
      trashItems: [trash],
    );
    final roundTrip = CloudBackupPayload.fromJsonString(payload.toJsonString());
    expect(roundTrip.schemaVersion, 7);
    expect(roundTrip.trashItems.single.id, 't-sync-1');

    final v6Legacy = CloudBackupPayload.fromBackupJson(
      jsonDecode('{"app":"money_tracker","version":6,"entries":[]}'),
    );
    expect(v6Legacy.trashItems, isEmpty);

    // Verify signOut clears local Trash completely.
    final profile = const GoogleAccountProfile(
      id: 'u-trash',
      email: 'naim@example.com',
      displayName: 'Naim',
    );
    SharedPreferences.setMockInitialValues({
      'google_account_profile_v1': jsonEncode(profile.toJson()),
    });
    final repo = _TestLedgerRepo(trashItems: [trash]);
    DataStore.init(repo);
    DataStore.instance.use(repo);

    final cats = CategoryProvider();
    final entries = EntryProvider();
    final invs = InvestmentProvider();
    final wallets = WalletProvider();
    final trashProv = TrashProvider();
    final currency = CurrencyProvider();
    final auth = AuthService();
    final account = AccountProvider(
      service: _FakeCloudBackupService(profile: profile),
    );
    account.bindProviders(
      categories: cats,
      entries: entries,
      investments: invs,
      wallets: wallets,
      trash: trashProv,
      currency: currency,
      auth: auth,
    );
    addTearDown(() {
      cats.dispose();
      entries.dispose();
      invs.dispose();
      wallets.dispose();
      trashProv.dispose();
      currency.dispose();
      account.dispose();
    });

    await trashProv.loadTrash(purgeExpired: false);
    await account.init();
    expect(trashProv.count, 1);

    final res = await account.signOut(syncFirst: true);
    expect(res, SignOutResult.completed);
    expect(await repo.getTrashItems(), isEmpty);
    expect(trashProv.isEmpty, isTrue);
  });

  testWidgets(
      'Settings AccountCard starts collapsed with Name, Gmail, Last Sync & arrow and expands/collapses on tap',
      (tester) async {
    final syncTime = DateTime(2026, 12, 22, 14, 30);
    final profile = GoogleAccountProfile(
      id: 'u-card',
      email: 'naim@example.com',
      displayName: 'Naim Rashid',
      lastSyncedAt: syncTime,
    );
    SharedPreferences.setMockInitialValues({
      'google_account_profile_v1': jsonEncode(profile.toJson()),
    });

    late ThemeProvider themeProvider;
    late CategoryProvider catProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider invProvider;
    late WalletProvider walletProvider;
    late TrashProvider trashProvider;
    late CurrencyProvider currencyProvider;
    late AuthService authService;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      final repo = _TestLedgerRepo(
        trashItems: [
          TrashItem(
            id: 't_ui_1',
            itemType: TrashItem.typeEntry,
            originalId: 'e_ui_1',
            title: 'Old Dividend',
            amount: 500,
            payloadJson: '{}',
          ),
        ],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      themeProvider = ThemeProvider();
      catProvider = CategoryProvider();
      entryProvider = EntryProvider();
      invProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      trashProvider = TrashProvider();
      currencyProvider = CurrencyProvider();
      authService = AuthService();
      accountProvider = AccountProvider(
        service: _FakeCloudBackupService(profile: profile),
      );
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.4');

      await themeProvider.init();
      await currencyProvider.init();
      await authService.init();
      await trashProvider.loadTrash(purgeExpired: false);
      await accountProvider.init();
    });

    addTearDown(() {
      themeProvider.dispose();
      catProvider.dispose();
      entryProvider.dispose();
      invProvider.dispose();
      walletProvider.dispose();
      trashProvider.dispose();
      currencyProvider.dispose();
      accountProvider.dispose();
      updateProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: catProvider),
          ChangeNotifierProvider.value(value: entryProvider),
          ChangeNotifierProvider.value(value: invProvider),
          ChangeNotifierProvider.value(value: walletProvider),
          ChangeNotifierProvider.value(value: trashProvider),
          ChangeNotifierProvider.value(value: currencyProvider),
          ChangeNotifierProvider.value(value: authService),
          ChangeNotifierProvider.value(value: accountProvider),
          ChangeNotifierProvider.value(value: updateProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Collapsed by default: Name, Gmail, Last Sync, downward arrow, Trash row visible; Backup/Export hidden.
    expect(find.byType(AccountCard), findsOneWidget);
    expect(find.text('Naim Rashid'), findsOneWidget);
    expect(find.text('naim@example.com'), findsOneWidget);
    expect(find.textContaining('Last synced · 22 Dec 2026'), findsOneWidget);
    expect(find.byKey(const Key('account_card_arrow')), findsOneWidget);
    expect(find.byKey(const Key('export_csv_tile')), findsNothing);
    expect(find.byKey(const Key('sign_out_button')), findsNothing);
    expect(find.byKey(const Key('settings_trash_row')), findsOneWidget);

    // Tap header -> expands to show Backup, Restore, Sign Out, Export JSON, Export CSV.
    await tester.tap(find.byKey(const Key('account_card_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
    expect(find.byKey(const Key('sign_out_button')), findsOneWidget);
    expect(find.byKey(const Key('export_data_tile')), findsOneWidget);
    expect(find.byKey(const Key('export_csv_tile')), findsOneWidget);

    // Tap again -> collapses back cleanly.
    await tester.tap(find.byKey(const Key('account_card_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export_csv_tile')), findsNothing);
    expect(find.byKey(const Key('sign_out_button')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
