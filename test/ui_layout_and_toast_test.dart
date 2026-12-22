import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:money_tracker/data/data_repository.dart';
import 'package:money_tracker/models/category.dart';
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
import 'package:money_tracker/providers/notification_provider.dart';
import 'package:money_tracker/providers/theme_provider.dart';
import 'package:money_tracker/providers/update_provider.dart';
import 'package:money_tracker/providers/wallet_provider.dart';
import 'package:money_tracker/screens/add_entry_screen.dart';
import 'package:money_tracker/screens/add_investment_screen.dart';
import 'package:money_tracker/screens/add_wallet_screen.dart';
import 'package:money_tracker/screens/dashboard_screen.dart';
import 'package:money_tracker/screens/entries_screen.dart';
import 'package:money_tracker/screens/entry_detail_screen.dart';
import 'package:money_tracker/screens/home_shell.dart';
import 'package:money_tracker/screens/lock_screen.dart';
import 'package:money_tracker/screens/settings_screen.dart';
import 'package:money_tracker/screens/summary_screen.dart';
import 'package:money_tracker/services/app_icon_service.dart';
import 'package:money_tracker/services/auth_service.dart';
import 'package:money_tracker/services/cloud_backup_service.dart';
import 'package:money_tracker/services/update_service.dart';
import 'package:money_tracker/theme/app_theme.dart';
import 'package:money_tracker/theme/glass_tokens.dart';
import 'package:money_tracker/widgets/app_animations.dart';
import 'package:money_tracker/widgets/app_toast.dart';
import 'package:money_tracker/widgets/calculator_keyboard.dart';
import 'package:money_tracker/widgets/global_quick_search.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryRepo implements DataRepository {
  _InMemoryRepo({
    List<EntryModel>? entries,
    List<InvestmentModel>? investments,
    List<WalletModel>? wallets,
    List<CategoryModel>? categories,
    List<WalletTransaction>? walletTransactions,
    List<NetWorthSnapshot>? netWorthSnapshots,
    List<TrashItem>? trashItems,
  })  : _entries = List<EntryModel>.from(entries ?? const []),
        _investments = List<InvestmentModel>.from(investments ?? const []),
        _wallets = List<WalletModel>.from(wallets ?? const []),
        _categories = List<CategoryModel>.from(categories ?? const []),
        _walletTransactions =
            List<WalletTransaction>.from(walletTransactions ?? const []),
        _netWorthSnapshots =
            List<NetWorthSnapshot>.from(netWorthSnapshots ?? const []),
        _trashItems = List<TrashItem>.from(trashItems ?? const []);

  final List<EntryModel> _entries;
  final List<InvestmentModel> _investments;
  final List<WalletModel> _wallets;
  final List<CategoryModel> _categories;
  final List<WalletTransaction> _walletTransactions;
  final List<NetWorthSnapshot> _netWorthSnapshots;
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
  Future<List<EntryModel>> getEntries({bool preferServer = false}) async =>
      List<EntryModel>.from(_entries);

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
    final sorted = List<WalletTransaction>.from(_walletTransactions)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted;
  }

  @override
  Future<void> saveWalletTransaction(WalletTransaction transaction) async {
    _walletTransactions.removeWhere((t) => t.id == transaction.id);
    _walletTransactions.add(transaction);
  }

  @override
  Future<void> deleteWalletTransaction(String id) async {
    _walletTransactions.removeWhere((t) => t.id == id);
  }

  @override
  Future<void> deleteWalletTransactionsBySourceEntry(
    String sourceEntryId,
  ) async {
    _walletTransactions.removeWhere((t) => t.sourceEntryId == sourceEntryId);
  }

  @override
  Future<List<NetWorthSnapshot>> getNetWorthSnapshots({
    bool preferServer = false,
  }) async {
    final sorted = List<NetWorthSnapshot>.from(_netWorthSnapshots)
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));
    return sorted;
  }

  @override
  Future<void> saveNetWorthSnapshot(NetWorthSnapshot snapshot) async {
    _netWorthSnapshots.removeWhere((s) => s.monthKey == snapshot.monthKey);
    _netWorthSnapshots.add(snapshot);
  }

  @override
  Future<List<TrashItem>> getTrashItems({bool preferServer = false}) async {
    final sorted = List<TrashItem>.from(_trashItems)
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return sorted;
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
    _walletTransactions.clear();
    _netWorthSnapshots.clear();
    _trashItems.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    AppToast.dismissCurrent();
  });

  testWidgets(
      'showAppToast displays at the top of the screen above center and dismisses cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 800),
            viewPadding: EdgeInsets.only(top: 24, bottom: 48),
          ),
          child: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showAppToast(
                    ctx,
                    'Entry updated!',
                    type: AppToastType.success,
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final toastFinder = find.byKey(const Key('app_top_toast'));
    expect(toastFinder, findsOneWidget);
    expect(find.text('Entry updated!'), findsOneWidget);

    final rect = tester.getRect(toastFinder);
    expect(rect.top, greaterThanOrEqualTo(35));
    expect(rect.top, lessThan(160));
    expect(rect.bottom, lessThan(300));
  });

  testWidgets(
      'HomeShell floating nav dock stays clear of Android 3-button navigation bar inset (48px)',
      (tester) async {
    late AuthService auth;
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
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.2');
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

    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(400, 800),
              viewPadding: EdgeInsets.only(top: 24, bottom: 48),
            ),
            child: HomeShell(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final navRect = tester.getRect(find.byTooltip('Dashboard'));
    const maxAllowedBottom = 800.0 - 48.0 - AppSpacing.md + 0.5;
    expect(navRect.bottom, lessThanOrEqualTo(maxAllowedBottom));

    // Dashboard swaps + button for Quick Search.
    expect(find.byTooltip('Add Income'), findsNothing);
    expect(find.byTooltip('Quick Search'), findsOneWidget);

    final indicatorFinder = find.byKey(const Key('nav_sliding_indicator'));
    expect(indicatorFinder, findsOneWidget);
    final initialIndicatorRect = tester.getRect(indicatorFinder);

    // Switching to Income slides the nav indicator right and reveals + button.
    await tester.tap(find.byTooltip('Income'));
    await tester.pumpAndSettle();

    final movedIndicatorRect = tester.getRect(indicatorFinder);
    expect(movedIndicatorRect.left, greaterThan(initialIndicatorRect.left));
    expect(find.byKey(const Key('entries_segment_indicator')), findsOneWidget);

    final addFinder = find.byTooltip('Add Income');
    expect(addFinder, findsOneWidget);
    expect(tester.getRect(addFinder).bottom, lessThanOrEqualTo(maxAllowedBottom));
  });

  test('ThemeProvider persists user AppThemeStyle choice and migrates legacy key',
      () async {
    SharedPreferences.setMockInitialValues({});
    final first = ThemeProvider();
    addTearDown(first.dispose);
    await first.init();
    expect(first.themeStyle, AppThemeStyle.forestGlass);

    await first.setThemeStyle(AppThemeStyle.monochrome);
    expect(first.themeStyle, AppThemeStyle.monochrome);

    final second = ThemeProvider();
    addTearDown(second.dispose);
    await second.init();
    expect(second.themeStyle, AppThemeStyle.monochrome);

    await second.setThemeStyle(AppThemeStyle.forestGlass);
    final third = ThemeProvider();
    addTearDown(third.dispose);
    await third.init();
    expect(third.themeStyle, AppThemeStyle.forestGlass);

    // Legacy saved preference 'nordicMinimal' migrates to monochrome.
    SharedPreferences.setMockInitialValues({'theme_style_v1': 'nordicMinimal'});
    final migrated = ThemeProvider();
    addTearDown(migrated.dispose);
    await migrated.init();
    expect(migrated.themeStyle, AppThemeStyle.monochrome);

    final monoDark = GlassTokens.forStyle(AppThemeStyle.monochrome, isDark: true);
    final monoLight = GlassTokens.forStyle(AppThemeStyle.monochrome, isDark: false);
    expect(monoDark.bg, const Color(0xFF000000));
    expect(monoDark.isMinimal, isTrue);
    expect(monoLight.bg, const Color(0xFFFFFFFF));
    expect(monoLight.isMinimal, isTrue);
  });

  testWidgets(
      'showEntryDetailDialog opens compact AlertDialog without Priority and shows actions',
      (tester) async {
    final sampleEntry = EntryModel(
      id: 'test-entry-1',
      title: 'FD Interest',
      amount: 15000,
      expectedDate: DateTime(2026, 12, 20),
      type: 'FD',
      priority: 3,
      notes: 'Quarterly payout',
    );

    late EntryProvider entryProvider;
    late CurrencyProvider currencyProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo(entries: [sampleEntry]);
      DataStore.init(repo);
      DataStore.instance.use(repo);

      entryProvider = EntryProvider();
      currencyProvider = CurrencyProvider();
      await entryProvider.loadAll();
      await currencyProvider.init();
    });

    addTearDown(() {
      entryProvider.dispose();
      currencyProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            style: AppThemeStyle.monochrome,
            isDark: false,
          ),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showEntryDetailDialog(
                    ctx,
                    entryId: sampleEntry.id,
                  ),
                  child: const Text('Open Detail'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Detail'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('entry_detail_dialog')), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('FD Interest'), findsOneWidget);
    expect(find.text('Mark as Received'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Priority'), findsNothing);
    expect(find.text('High'), findsNothing);
  });

  testWidgets(
      'Calculator keyboard bottom sheet clears Android 3-button navigation bar inset (48px)',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 800),
            viewPadding: EdgeInsets.only(top: 24, bottom: 48),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showCalculatorKeyboard(
                  ctx,
                  initialValue: 1000,
                  title: 'Test Amount',
                  currencySymbol: '৳',
                  formatAmount: (v) => '৳${v.toStringAsFixed(0)}',
                ),
                child: const Text('Open Calc'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Calc'));
    await tester.pumpAndSettle();

    final doneFinder = find.text('Done');
    expect(doneFinder, findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    final doneRect = tester.getRect(doneFinder);
    expect(doneRect.bottom, lessThanOrEqualTo(800.0 - 48.0));
  });

  testWidgets('LockScreen Forgot PIN opens centered AlertDialog', (tester) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      final auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();
      await auth.setPin('1234');
      auth.lock();
    });

    final auth = AuthService();
    final account = AccountProvider(service: CloudBackupService.disabled());
    addTearDown(account.dispose);

    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<AccountProvider>.value(value: account),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: LockScreen(onAuthenticated: () {}),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('forgot_pin_button')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.byKey(const Key('forgot_pin_reset_wipe_option')),
      findsOneWidget,
    );
  });

  testWidgets(
      'DashboardScreen Upcoming overview shows up to 20 entries and only shows View all above 20',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    Future<void> pumpDashboardWithCount(int count) async {
      final entries = List<EntryModel>.generate(
        count,
        (i) => EntryModel(
          id: 'up-$i',
          title: 'Upcoming Item ${i + 1}',
          amount: 1000 + i.toDouble(),
          expectedDate: DateTime(2026, 12, 20).add(Duration(days: i)),
          type: 'FD',
        ),
      );

      late EntryProvider entryProvider;
      late InvestmentProvider investmentProvider;
      late WalletProvider walletProvider;
      late CurrencyProvider currencyProvider;
      late NotificationProvider notifProvider;
      late AccountProvider accountProvider;
      late UpdateProvider updateProvider;

      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        final repo = _InMemoryRepo(entries: entries);
        DataStore.init(repo);
        DataStore.instance.use(repo);

        entryProvider = EntryProvider();
        investmentProvider = InvestmentProvider();
        walletProvider = WalletProvider();
        currencyProvider = CurrencyProvider();
        notifProvider = NotificationProvider();
        accountProvider = AccountProvider(service: CloudBackupService.disabled());
        updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

        await entryProvider.loadAll();
        await investmentProvider.loadInvestments();
        await walletProvider.loadWallets();
        await currencyProvider.init();
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });

      addTearDown(() {
        entryProvider.dispose();
        investmentProvider.dispose();
        walletProvider.dispose();
        currencyProvider.dispose();
        notifProvider.dispose();
        accountProvider.dispose();
        updateProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
            ChangeNotifierProvider<InvestmentProvider>.value(
              value: investmentProvider,
            ),
            ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
            ChangeNotifierProvider<CurrencyProvider>.value(
              value: currencyProvider,
            ),
            ChangeNotifierProvider<NotificationProvider>.value(
              value: notifProvider,
            ),
            ChangeNotifierProvider<AccountProvider>.value(
              value: accountProvider,
            ),
            ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.themeFor(
              style: AppThemeStyle.monochrome,
              isDark: true,
            ),
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Exactly 20 entries: renders 1..20 and hides "View all".
    await pumpDashboardWithCount(20);
    expect(find.text('Upcoming Item 1'), findsOneWidget);
    expect(find.text('Upcoming Item 20'), findsOneWidget);
    expect(find.textContaining('View all'), findsNothing);

    // 21 entries: caps display at 1..20 and shows "View all 21 upcoming".
    await pumpDashboardWithCount(21);
    expect(find.text('Upcoming Item 1'), findsOneWidget);
    expect(find.text('Upcoming Item 20'), findsOneWidget);
    expect(find.text('Upcoming Item 21'), findsNothing);
    expect(find.text('View all 21 upcoming'), findsOneWidget);
  });

  testWidgets(
      'DashboardScreen shows warning icon for overdue preview rows and reveals Overdue tooltip on tap',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = [
      EntryModel(
        id: 'ov-1',
        title: 'Overdue Oldest',
        amount: 5000,
        expectedDate: today.subtract(const Duration(days: 4)),
        type: 'Salary',
      ),
      EntryModel(
        id: 'ov-2',
        title: 'Overdue Second',
        amount: 2500,
        expectedDate: today.subtract(const Duration(days: 2)),
        type: 'Rent',
      ),
      EntryModel(
        id: 'fut-1',
        title: 'Upcoming Future',
        amount: 3000,
        expectedDate: today.add(const Duration(days: 5)),
        type: 'FD',
      ),
    ];

    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;
    late NotificationProvider notifProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo(entries: entries);
      DataStore.init(repo);
      DataStore.instance.use(repo);

      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });

    addTearDown(() {
      entryProvider.dispose();
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
      notifProvider.dispose();
      accountProvider.dispose();
      updateProvider.dispose();
    });

    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(
            value: accountProvider,
          ),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DashboardScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final warningFinder = find.byKey(const ValueKey('overdue_warning_ov-2'));
    expect(warningFinder, findsOneWidget);
    expect(find.byKey(const ValueKey('overdue_warning_fut-1')), findsNothing);

    await tester.tap(warningFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Overdue'), findsWidgets);
    expect(find.text('Overdue · 2d late'), findsOneWidget);
    expect(find.byKey(const Key('entry_detail_dialog')), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'UpdateService renders compact Check for Updates popups for up-to-date and update-available states',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    PackageInfo.setMockInitialValues(
      appName: 'H-AssetFlow',
      packageName: 'com.naim.money_tracker',
      version: '3.1.3',
      buildNumber: '13',
      buildSignature: '',
    );

    final upToDateClient = MockClient(
      (_) async => http.Response('{"message":"Not Found"}', 404),
    );

    const sampleInfo = AppUpdateInfo(
      currentVersion: '3.1.3',
      latestVersion: '3.2.0',
      downloadUrl: 'https://example.com/app.apk',
      releasePageUrl: 'https://github.com/naimurhamim/income-timeline-tracker-app/releases/latest',
      notes: '- Cleaner dialogs\n- Bug fixes',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () => UpdateService.checkForUpdate(
                    ctx,
                    client: upToDateClient,
                  ),
                  child: const Text('Check 404'),
                ),
                ElevatedButton(
                  onPressed: () => UpdateService.showUpdateAvailableDialog(
                    ctx,
                    sampleInfo,
                  ),
                  child: const Text('Show Update'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Check 404'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();

    final upToDateDialog = find.byKey(const Key('update_up_to_date_dialog'));
    expect(upToDateDialog, findsOneWidget);
    expect(find.text('Up to date'), findsOneWidget);
    final upToDateCard = find
        .descendant(of: upToDateDialog, matching: find.byType(Material))
        .first;
    expect(tester.getRect(upToDateCard).height, lessThan(180));

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Show Update'));
    await tester.pumpAndSettle();

    final availableDialog = find.byKey(const Key('update_available_dialog'));
    expect(availableDialog, findsOneWidget);
    expect(find.text('Update Available'), findsOneWidget);
    expect(find.text('v3.1.3'), findsOneWidget);
    expect(find.text('v3.2.0'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
  });

  testWidgets(
      'merged morph toast renders shrinking progress bar without close icon and auto-dismisses',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.themeFor(
          style: AppThemeStyle.monochrome,
          isDark: true,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showAppToast(
                  ctx,
                  'Morphing saved!',
                  type: AppToastType.success,
                  duration: const Duration(milliseconds: 600),
                ),
                child: const Text('Morph Toast'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Morph Toast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final toastFinder = find.byKey(const Key('app_top_toast'));
    final progressFinder = find.byKey(const Key('app_toast_progress'));
    expect(toastFinder, findsOneWidget);
    expect(progressFinder, findsOneWidget);
    expect(find.text('Morphing saved!'), findsOneWidget);
    expect(
      find.descendant(
        of: toastFinder,
        matching: find.byIcon(Icons.close_rounded),
      ),
      findsNothing,
    );

    final initialWidth = tester.getSize(progressFinder).width;
    await tester.pump(const Duration(milliseconds: 300));
    final laterWidth = tester.getSize(progressFinder).width;
    expect(laterWidth, lessThan(initialWidth));

    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(toastFinder, findsNothing);
  });

  testWidgets(
      'receipt-style AddEntryScreen, AddInvestmentScreen, and AddWalletScreen render cleanly across themes',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });

    addTearDown(() {
      categoryProvider.dispose();
      entryProvider.dispose();
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
    });

    Widget wrapForm(ThemeData theme, Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
        ],
        child: MaterialApp(theme: theme, home: child),
      );
    }

    // 1. AddEntryScreen in Forest Glass Light
    await tester.pumpWidget(
      wrapForm(
        AppTheme.themeFor(style: AppThemeStyle.forestGlass, isDark: false),
        const AddEntryScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Income'), findsOneWidget);
    expect(find.text('Expected Date'), findsOneWidget);
    expect(find.byKey(const Key('entry_repeat_row')), findsOneWidget);
    expect(find.byKey(const Key('entry_custom_category_chip')), findsOneWidget);

    await tester.tap(find.byKey(const Key('entry_repeat_row')));
    await tester.pumpAndSettle();
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.byKey(const Key('entry_expiry_row')), findsOneWidget);

    // 2. AddInvestmentScreen in Black & White Dark
    await tester.pumpWidget(
      wrapForm(
        AppTheme.themeFor(style: AppThemeStyle.monochrome, isDark: true),
        const AddInvestmentScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Investment'), findsOneWidget);
    expect(find.byKey(const Key('investment_amount_tap')), findsOneWidget);
    expect(find.text('Invested Date'), findsOneWidget);
    expect(find.byKey(const Key('investment_expiry_row')), findsOneWidget);

    // 3. AddWalletScreen in Black & White Light
    await tester.pumpWidget(
      wrapForm(
        AppTheme.themeFor(style: AppThemeStyle.monochrome, isDark: false),
        const AddWalletScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Cash Account'), findsOneWidget);
    expect(find.byKey(const Key('wallet_balance_tap')), findsOneWidget);
    expect(find.text('Add Account'), findsOneWidget);
  });

  testWidgets(
      'Home Quick Search and Income + launch with BubbleRevealPageRoute and minimize cleanly',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late AuthService auth;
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
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo(
        categories: List<CategoryModel>.from(CategoryModel.defaultCategories),
        entries: [
          EntryModel(
            id: 'inc-1',
            title: 'Sonar Bangla FD Interest',
            amount: 8500,
            expectedDate: DateTime(2026, 12, 22),
            type: 'FD',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'inv-1',
            title: '24K Gold Coin',
            amount: 120000,
            type: 'Gold',
            icon: 'savings',
            color: '#F59E0B',
            investedDate: DateTime(2026, 1, 10),
          ),
        ],
        wallets: [
          WalletModel(
            id: 'wal-1',
            title: 'Personal bKash',
            balance: 18500,
            type: 'bKash',
            icon: 'payments',
            color: '#EC4899',
          ),
        ],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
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

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HomeShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Open Quick Search via BubbleRevealPageRoute from dock button
    await tester.tap(find.byTooltip('Quick Search'));
    await tester.pumpAndSettle();

    expect(find.byType(GlobalQuickSearchScreen), findsOneWidget);
    expect(find.byKey(const Key('global_search_input')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('global_search_input')), 'bKash');
    await tester.pumpAndSettle();
    expect(find.text('Personal bKash'), findsOneWidget);
    expect(find.text('24K Gold Coin'), findsNothing);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.byType(GlobalQuickSearchScreen), findsNothing);

    // Switch to Income tab and launch New Income via bubble reveal
    await tester.tap(find.byTooltip('Income'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Income'));
    await tester.pumpAndSettle();

    expect(find.byType(AddEntryScreen), findsOneWidget);
    expect(find.text('New Income'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AddEntryScreen), findsNothing);
  });

  testWidgets(
      'AddEntryScreen creates inline custom category, Settings hides Categories, and Summary flips year',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late AuthService auth;
    late ThemeProvider themeProvider;
    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo(
        categories: List<CategoryModel>.from(CategoryModel.defaultCategories),
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });

    addTearDown(() {
      themeProvider.dispose();
      categoryProvider.dispose();
      entryProvider.dispose();
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
      accountProvider.dispose();
      updateProvider.dispose();
    });

    Widget wrapAll(Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: child),
      );
    }

    // 1. Add inline custom category from AddEntryScreen
    await tester.pumpWidget(wrapAll(const AddEntryScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('entry_custom_category_chip')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('custom_category_name_input')),
      'Freelance',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(
      categoryProvider.categories.any((c) => c.name == 'Freelance'),
      isTrue,
    );
    expect(find.text('Freelance'), findsOneWidget);
    expect(
      find.text('Tip: Long-press a custom category to delete'),
      findsOneWidget,
    );

    // 2. SettingsScreen no longer displays Categories section
    await tester.pumpWidget(wrapAll(const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Categories'), findsNothing);

    // 3. SummaryScreen flips selected year cleanly
    final currentYear = DateTime.now().year;
    await tester.pumpWidget(wrapAll(const SummaryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('$currentYear'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous year'));
    await tester.pumpAndSettle();
    expect(find.text('${currentYear - 1}'), findsOneWidget);

    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();
    expect(find.text('$currentYear'), findsOneWidget);
  });

  test('computeCircularRevealRadius expands from button radius to farthest corner',
      () {
    const screen = Size(400, 800);
    const origin = Rect.fromLTWH(330, 710, 50, 50);

    final startRadius = computeCircularRevealRadius(
      screenSize: screen,
      originRect: origin,
      progress: 0.0,
    );
    expect(startRadius, closeTo(25.0, 0.01));

    final maxRadius = computeCircularRevealRadius(
      screenSize: screen,
      originRect: origin,
      progress: 1.0,
    );
    expect(maxRadius, closeTo(math.sqrt(355 * 355 + 735 * 735), 0.01));

    final midRadius = computeCircularRevealRadius(
      screenSize: screen,
      originRect: origin,
      progress: 0.5,
    );
    expect(midRadius, greaterThan(startRadius));
    expect(midRadius, lessThan(maxRadius));
  });

  test('AppTheme applies Space Grotesk with Bengali fallback and tabular figures across styles',
      () {
    final w400 = AppTheme.font(fontWeight: FontWeight.w400);
    final w700 = AppTheme.font(fontWeight: FontWeight.w700);
    expect(w400.fontFamily, contains('SpaceGrotesk'));
    expect(w700.fontFamily, contains('SpaceGrotesk'));
    expect(w700.fontFamily, isNot(equals(w400.fontFamily)));

    final forestLight = AppTheme.themeFor(
      style: AppThemeStyle.forestGlass,
      isDark: false,
    );
    final monoDark = AppTheme.themeFor(
      style: AppThemeStyle.monochrome,
      isDark: true,
    );

    for (final theme in [forestLight, monoDark]) {
      for (final slot in [
        theme.textTheme.displayLarge,
        theme.textTheme.headlineSmall,
        theme.textTheme.bodyMedium,
        theme.dialogTheme.titleTextStyle,
        theme.dialogTheme.contentTextStyle,
        theme.listTileTheme.titleTextStyle,
        theme.popupMenuTheme.textStyle,
        theme.datePickerTheme.dayStyle,
        theme.timePickerTheme.hourMinuteTextStyle,
        theme.textButtonTheme.style?.textStyle?.resolve({}),
        theme.segmentedButtonTheme.style?.textStyle?.resolve({}),
      ]) {
        expect(slot, isNotNull);
        expect(slot!.fontFamily, contains('SpaceGrotesk'));
        expect(slot.fontFamilyFallback, contains('Noto Sans Bengali'));
        expect(slot.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
    }
  });

  testWidgets(
      'Settings Currency Picker renders aligned squircle badges with blur and updates currency',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late AuthService auth;
    late ThemeProvider themeProvider;
    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    addTearDown(() {
      themeProvider.dispose();
      categoryProvider.dispose();
      entryProvider.dispose();
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
      accountProvider.dispose();
      updateProvider.dispose();
    });

    Future<void> pumpSettingsWithTheme(ThemeData theme) {
      return tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
            ChangeNotifierProvider<CategoryProvider>.value(
              value: categoryProvider,
            ),
            ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
            ChangeNotifierProvider<InvestmentProvider>.value(
              value: investmentProvider,
            ),
            ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
            ChangeNotifierProvider<AuthService>.value(value: auth),
            ChangeNotifierProvider<CurrencyProvider>.value(
              value: currencyProvider,
            ),
            ChangeNotifierProvider<AccountProvider>.value(
              value: accountProvider,
            ),
            ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
          ],
          child: MaterialApp(theme: theme, home: const SettingsScreen()),
        ),
      );
    }

    // 1. Forest Glass Light
    await pumpSettingsWithTheme(AppTheme.lightTheme);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Currency'));
    await tester.pumpAndSettle();

    final dialogFinder = find.byKey(const Key('currency_picker_dialog'));
    expect(dialogFinder, findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);

    for (final c in CurrencyProvider.currencies) {
      expect(find.byKey(Key('currency_option_${c['code']}')), findsOneWidget);
    }
    expect(
      find.descendant(
        of: dialogFinder,
        matching: find.text('Bangladeshi Taka'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialogFinder,
        matching: find.text('Bangladeshi Taka (৳)'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: dialogFinder, matching: find.text('Saudi Riyal')),
      findsOneWidget,
    );

    // Every currency label aligns horizontally identically despite BDT '৳' vs SAR 'SAR'.
    final bdtLabelLeft = tester.getTopLeft(
      find.descendant(
        of: dialogFinder,
        matching: find.text('Bangladeshi Taka'),
      ),
    ).dx;
    final sarLabelLeft = tester.getTopLeft(
      find.descendant(of: dialogFinder, matching: find.text('Saudi Riyal')),
    ).dx;
    expect(sarLabelLeft, closeTo(bdtLabelLeft, 0.5));

    await tester.tap(find.byKey(const Key('currency_option_SAR')));
    await tester.pumpAndSettle();
    expect(currencyProvider.code, 'SAR');
    expect(dialogFinder, findsNothing);

    // 2. B&W Dark
    await pumpSettingsWithTheme(
      AppTheme.themeFor(style: AppThemeStyle.monochrome, isDark: true),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Currency'));
    await tester.pumpAndSettle();
    expect(dialogFinder, findsOneWidget);
    await tester.tap(find.byKey(const Key('currency_option_USD')));
    await tester.pumpAndSettle();
    expect(currencyProvider.code, 'USD');
  });

  testWidgets(
      'Notification bell and Entries filter popups use BackdropFilter and dismiss cleanly',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late AuthService auth;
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
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo(
        categories: List<CategoryModel>.from(CategoryModel.defaultCategories),
        entries: [
          EntryModel(
            id: 'e-fd',
            title: 'Bank FD Interest',
            amount: 5000,
            expectedDate: DateTime(2026, 12, 24),
            type: 'FD',
          ),
          EntryModel(
            id: 'e-sav',
            title: 'Savings Bonus',
            amount: 2000,
            expectedDate: DateTime(2026, 12, 26),
            type: 'Savings',
          ),
        ],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.3');

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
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

    Widget wrap(Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: child),
      );
    }

    // 1. Dashboard Notification Bell anchored blurred popup
    await tester.pumpWidget(wrap(const DashboardScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notification_popup_card')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.tapAt(const Offset(10, 780));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification_popup_card')), findsNothing);

    // 2. Entries Filter anchored blurred popup
    await tester.pumpWidget(wrap(const EntriesScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('entries_filter_button')));
    await tester.pumpAndSettle();

    final filterPopup = find.byKey(const Key('entries_filter_popup'));
    expect(filterPopup, findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.tap(
      find.descendant(of: filterPopup, matching: find.text('FD')),
    );
    await tester.pumpAndSettle();
    expect(filterPopup, findsNothing);
    expect(entryProvider.filterType, 'FD');
  });

  testWidgets(
      'Investment & Wallet forms pin + Custom, animate custom type dialogs safely, and hide colors in B&W',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late CurrencyProvider currencyProvider;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();

      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    addTearDown(() {
      investmentProvider.dispose();
      walletProvider.dispose();
      currencyProvider.dispose();
    });

    Widget wrapAssetForm(ThemeData theme, Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
        ],
        child: MaterialApp(theme: theme, home: child),
      );
    }

    // 1. AddInvestmentScreen in B&W Dark hides color section
    await tester.pumpWidget(
      wrapAssetForm(
        AppTheme.themeFor(style: AppThemeStyle.monochrome, isDark: true),
        const AddInvestmentScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('investment_custom_type_chip')));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.text('Color'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('custom_investment_type_name_input')),
      'Crypto',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Crypto'), findsOneWidget);

    // 2. AddWalletScreen in Forest Glass Light shows color section
    await tester.pumpWidget(
      wrapAssetForm(
        AppTheme.themeFor(style: AppThemeStyle.forestGlass, isDark: false),
        const AddWalletScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('wallet_custom_type_chip')));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.text('Color'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('custom_wallet_type_name_input')),
      'Upay',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Upay'), findsOneWidget);
  });

  testWidgets(
      'LockScreen wipe button maintains high-contrast primary/onPrimary colors in B&W Dark mode',
      (tester) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      final auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();
      await auth.setPin('1234');
      auth.lock();
    });

    final auth = AuthService();
    final account = AccountProvider(service: CloudBackupService.disabled());
    addTearDown(account.dispose);

    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<AccountProvider>.value(value: account),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(style: AppThemeStyle.monochrome, isDark: true),
          home: LockScreen(onAuthenticated: () {}),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('forgot_pin_button')));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.tap(find.byKey(const Key('forgot_pin_reset_wipe_option')));
    await tester.pumpAndSettle();

    final btnFinder = find.byKey(const Key('confirm_reset_button'));
    expect(btnFinder, findsOneWidget);
    final btn = tester.widget<FilledButton>(btnFinder);
    expect(
      btn.style?.backgroundColor?.resolve({}),
      GlassTokens.monoDark.primary,
    );
    expect(
      btn.style?.foregroundColor?.resolve({}),
      GlassTokens.monoDark.onPrimary,
    );
  });

  test('ThemeProvider persists AppThemeStyle.goldSilver preference', () async {
    SharedPreferences.setMockInitialValues({});
    AppIconService.instance.resetForTesting();
    addTearDown(AppIconService.instance.resetForTesting);

    final first = ThemeProvider();
    await first.init();
    expect(first.themeStyle, AppThemeStyle.forestGlass);

    await first.setThemeStyle(AppThemeStyle.goldSilver);
    expect(first.themeStyle, AppThemeStyle.goldSilver);

    final reloaded = ThemeProvider();
    await reloaded.init();
    expect(reloaded.themeStyle, AppThemeStyle.goldSilver);
  });

  test('AppIconService queues on theme change, applies on pause, and is idempotent',
      () async {
    expect(
      AppIconService.aliasForStyle(AppThemeStyle.forestGlass),
      AppIconService.aliasForest,
    );
    expect(
      AppIconService.aliasForStyle(AppThemeStyle.monochrome),
      AppIconService.aliasMonochrome,
    );
    expect(
      AppIconService.aliasForStyle(AppThemeStyle.goldSilver),
      AppIconService.aliasGold,
    );

    AppIconService.instance.resetForTesting();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const channel = MethodChannel('com.naim.money_tracker/app_icon');
    final recordedCalls = <MethodCall>[];
    String activeOsAlias = AppIconService.aliasForest;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      recordedCalls.add(call);
      if (call.method == 'getActiveLauncherAlias') {
        return activeOsAlias;
      }
      if (call.method == 'setLauncherAlias') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        activeOsAlias = args['alias'] as String;
        return true;
      }
      return null;
    });

    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
      AppIconService.instance.resetForTesting();
    });

    // Queueing a theme change does not touch the OS launcher until pause.
    AppIconService.instance.queueForTheme(AppThemeStyle.goldSilver);
    expect(AppIconService.instance.pendingAlias, AppIconService.aliasGold);
    expect(recordedCalls, isEmpty);

    // Pause applies the queued alias via MethodChannel.
    final applied = await AppIconService.instance.applyPendingIfNeeded();
    expect(applied, isTrue);
    expect(activeOsAlias, AppIconService.aliasGold);
    expect(AppIconService.instance.pendingAlias, isNull);
    expect(
      recordedCalls.map((c) => c.method).toList(),
      ['getActiveLauncherAlias', 'setLauncherAlias'],
    );

    // Repeating pause without theme changes makes zero extra native calls.
    recordedCalls.clear();
    expect(await AppIconService.instance.applyPendingIfNeeded(), isFalse);
    AppIconService.instance.queueForTheme(AppThemeStyle.goldSilver);
    expect(AppIconService.instance.pendingAlias, isNull);
    expect(await AppIconService.instance.applyPendingIfNeeded(), isFalse);
    expect(recordedCalls, isEmpty);

    // Fresh startup when OS alias already matches short-circuits without setLauncherAlias.
    AppIconService.instance.resetForTesting();
    AppIconService.instance.queueForTheme(AppThemeStyle.goldSilver);
    expect(await AppIconService.instance.applyPendingIfNeeded(), isFalse);
    expect(
      recordedCalls.map((c) => c.method).toList(),
      ['getActiveLauncherAlias'],
    );
  });

  test('GlassTokens gold palettes and Space Grotesk ThemeData validate cleanly',
      () {
    expect(GlassTokens.goldLight.style, AppThemeStyle.goldSilver);
    expect(GlassTokens.goldDark.style, AppThemeStyle.goldSilver);
    expect(GlassTokens.goldLight.isGoldSilver, isTrue);
    expect(GlassTokens.goldDark.isGoldSilver, isTrue);
    expect(GlassTokens.goldLight.isForestGlass, isFalse);
    expect(GlassTokens.goldLight.isMonochrome, isFalse);
    expect(
      GlassTokens.goldLight.appIconAsset,
      'assets/images/app_icon_gold.png',
    );
    expect(
      GlassTokens.goldDark.appIconAsset,
      'assets/images/app_icon_gold.png',
    );
    expect(GlassTokens.goldChartLight, hasLength(6));
    expect(GlassTokens.goldChartDark, hasLength(6));

    final lightTheme = AppTheme.themeFor(
      style: AppThemeStyle.goldSilver,
      isDark: false,
    );
    final darkTheme = AppTheme.themeFor(
      style: AppThemeStyle.goldSilver,
      isDark: true,
    );
    expect(lightTheme.textTheme.bodyMedium?.fontFamily, contains('SpaceGrotesk'));
    expect(darkTheme.textTheme.bodyMedium?.fontFamily, contains('SpaceGrotesk'));
  });

  testWidgets(
      'SettingsScreen fits all 3 theme tiles at 360px, selects Gold & Silver, and omits sync toggle',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    AppIconService.instance.resetForTesting();
    addTearDown(AppIconService.instance.resetForTesting);

    PackageInfo.setMockInitialValues(
      appName: 'H-AssetFlow',
      packageName: 'com.naim.money_tracker',
      version: '3.1.4',
      buildNumber: '14',
      buildSignature: '',
    );

    late ThemeProvider themeProvider;
    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late AuthService auth;
    late CurrencyProvider currencyProvider;
    late NotificationProvider notifProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      final repo = _InMemoryRepo();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.4');

      await themeProvider.init();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 60));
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

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, tp, _) => MaterialApp(
            theme: AppTheme.themeFor(style: tp.themeStyle, isDark: false),
            darkTheme: AppTheme.themeFor(style: tp.themeStyle, isDark: true),
            themeMode: tp.themeMode,
            home: const SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('theme_style_forest_glass')), findsOneWidget);
    expect(find.byKey(const Key('theme_style_monochrome')), findsOneWidget);
    expect(find.byKey(const Key('theme_style_gold_silver')), findsOneWidget);
    expect(find.text('Forest Glass'), findsOneWidget);
    expect(find.text('Black & White'), findsOneWidget);
    expect(find.text('Gold & Silver'), findsOneWidget);
    expect(find.textContaining('Sync App Icon'), findsNothing);
    expect(find.textContaining('App Icon'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('theme_style_gold_silver')));
    await tester.pumpAndSettle();

    expect(themeProvider.themeStyle, AppThemeStyle.goldSilver);
    expect(AppIconService.instance.pendingAlias, AppIconService.aliasGold);
    expect(find.textContaining('Gold & Silver ·'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'DashboardScreen, SummaryScreen, and LockScreen render cleanly under Gold & Silver Light and Dark modes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late ThemeProvider themeProvider;
    late CategoryProvider categoryProvider;
    late EntryProvider entryProvider;
    late InvestmentProvider investmentProvider;
    late WalletProvider walletProvider;
    late AuthService auth;
    late CurrencyProvider currencyProvider;
    late NotificationProvider notifProvider;
    late AccountProvider accountProvider;
    late UpdateProvider updateProvider;

    await tester.runAsync(() async {
      final now = DateTime.now();
      final repo = _InMemoryRepo(
        entries: [
          EntryModel(
            id: '1',
            title: 'Treasury Yield',
            amount: 5500,
            expectedDate: now.add(const Duration(days: 3)),
            type: 'Bond',
          ),
          EntryModel(
            id: '2',
            title: 'Overdue Dividend',
            amount: 1200,
            expectedDate: now.subtract(const Duration(days: 4)),
            type: 'FD',
          ),
          EntryModel(
            id: '3',
            title: 'Settled Bonus',
            amount: 3000,
            expectedDate: now.subtract(const Duration(days: 1)),
            isReceived: true,
            receivedDate: now.subtract(const Duration(days: 1)),
            type: 'Savings',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'inv-1',
            title: 'Sovereign Gold Bond',
            type: 'Bond',
            amount: 80000,
            investedDate: now.subtract(const Duration(days: 30)),
          ),
        ],
        wallets: [
          WalletModel(
            id: 'wal-1',
            title: 'Private Reserve',
            balance: 24000,
            type: 'Bank',
            color: '#9E7422',
          ),
        ],
      );
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();
      await auth.setPin('1234');
      auth.lock();

      themeProvider = ThemeProvider();
      categoryProvider = CategoryProvider();
      entryProvider = EntryProvider();
      investmentProvider = InvestmentProvider();
      walletProvider = WalletProvider();
      currencyProvider = CurrencyProvider();
      notifProvider = NotificationProvider();
      accountProvider = AccountProvider(service: CloudBackupService.disabled());
      updateProvider = UpdateProvider(currentVersionOverride: '3.1.4');

      await themeProvider.setThemeStyle(AppThemeStyle.goldSilver);
      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await currencyProvider.init();
      await Future<void>.delayed(const Duration(milliseconds: 250));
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

    Widget wrapWithMode(Widget child, {required bool isDark}) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
          ChangeNotifierProvider<CategoryProvider>.value(
            value: categoryProvider,
          ),
          ChangeNotifierProvider<EntryProvider>.value(value: entryProvider),
          ChangeNotifierProvider<InvestmentProvider>.value(
            value: investmentProvider,
          ),
          ChangeNotifierProvider<WalletProvider>.value(value: walletProvider),
          ChangeNotifierProvider<AuthService>.value(value: auth),
          ChangeNotifierProvider<CurrencyProvider>.value(
            value: currencyProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<AccountProvider>.value(value: accountProvider),
          ChangeNotifierProvider<UpdateProvider>.value(value: updateProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            style: AppThemeStyle.goldSilver,
            isDark: isDark,
          ),
          home: child,
        ),
      );
    }

    for (final isDark in [false, true]) {
      await tester.pumpWidget(
        wrapWithMode(const DashboardScreen(), isDark: isDark),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Total Assets'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        wrapWithMode(const SummaryScreen(), isDark: isDark),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Received'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        wrapWithMode(LockScreen(onAuthenticated: () {}), isDark: isDark),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }
  });
}
