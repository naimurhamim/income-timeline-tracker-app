import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'database/database_helper.dart';
import 'data/data_repository.dart';
import 'theme/app_theme.dart';
import 'theme/glass_tokens.dart';
import 'providers/account_provider.dart';
import 'providers/entry_provider.dart';
import 'providers/category_provider.dart';
import 'providers/investment_provider.dart';
import 'providers/net_worth_provider.dart';
import 'providers/trash_provider.dart';
import 'providers/wallet_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/update_provider.dart';
import 'providers/currency_provider.dart';
import 'providers/notification_provider.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'services/app_icon_service.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'widgets/glass_surface.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Always use local SQLite as the active on-device repository; private Google
  // Drive syncs the complete snapshot automatically when signed in.
  DataStore.init(DatabaseHelper());

  runApp(const MoneyTrackerApp());
}

class MoneyTrackerApp extends StatelessWidget {
  const MoneyTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => EntryProvider()),
        ChangeNotifierProvider(create: (_) => InvestmentProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => NetWorthProvider()),
        ChangeNotifierProvider(create: (_) => TrashProvider()),
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => CurrencyProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => AccountProvider()),
        ChangeNotifierProvider(create: (_) => UpdateProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'H-AssetFlow',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.themeFor(
              style: themeProvider.themeStyle,
              isDark: false,
            ),
            darkTheme: AppTheme.themeFor(
              style: themeProvider.themeStyle,
              isDark: true,
            ),
            themeMode: themeProvider.themeMode,
            builder: (context, child) {
              final dark = Theme.of(context).brightness == Brightness.dark;
              SystemChrome.setSystemUIOverlayStyle(
                dark
                    ? SystemUiOverlayStyle.light.copyWith(
                        statusBarColor: Colors.transparent,
                        systemNavigationBarColor: Colors.transparent,
                        systemNavigationBarDividerColor: Colors.transparent,
                        systemNavigationBarIconBrightness: Brightness.light,
                        systemNavigationBarContrastEnforced: true,
                      )
                    : SystemUiOverlayStyle.dark.copyWith(
                        statusBarColor: Colors.transparent,
                        systemNavigationBarColor: Colors.transparent,
                        systemNavigationBarDividerColor: Colors.transparent,
                        systemNavigationBarIconBrightness: Brightness.dark,
                        systemNavigationBarContrastEnforced: true,
                      ),
              );
              return child ?? const SizedBox.shrink();
            },
            home: const AppInitializer(),
          );
        },
      ),
    );
  }
}

/// Initializes local storage, background Drive sync, update checks, and app lock.
class AppInitializer extends StatefulWidget {
  const AppInitializer({super.key});

  @override
  State<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _isInitialized = false;
  DateTime? _pausedAt;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeApp();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      unawaited(AppIconService.instance.applyPendingIfNeeded());
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (_isInitialized &&
          pausedAt != null &&
          DateTime.now().difference(pausedAt) >= const Duration(seconds: 3)) {
        final authService = AuthService();
        final accountBusy = mounted && context.read<AccountProvider>().isBusy;
        if (authService.authEnabled &&
            authService.isAuthenticated &&
            !authService.isBiometricInProgress &&
            !accountBusy) {
          authService.lock();
        }
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    unawaited(AppTheme.preloadFonts());
    try {
      final themeProvider =
          Provider.of<ThemeProvider>(context, listen: false);
      final categoryProvider =
          Provider.of<CategoryProvider>(context, listen: false);
      final entryProvider =
          Provider.of<EntryProvider>(context, listen: false);
      final investmentProvider =
          Provider.of<InvestmentProvider>(context, listen: false);
      final walletProvider =
          Provider.of<WalletProvider>(context, listen: false);
      final netWorthProvider =
          Provider.of<NetWorthProvider>(context, listen: false);
      final trashProvider = Provider.of<TrashProvider>(context, listen: false);
      final currencyProvider =
          Provider.of<CurrencyProvider>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      final notifProvider =
          Provider.of<NotificationProvider>(context, listen: false);
      final accountProvider =
          Provider.of<AccountProvider>(context, listen: false);
      final updateProvider =
          Provider.of<UpdateProvider>(context, listen: false);

      await themeProvider.init();
      await currencyProvider.init();
      await authService.init();

      accountProvider.bindProviders(
        categories: categoryProvider,
        entries: entryProvider,
        investments: investmentProvider,
        wallets: walletProvider,
        netWorth: netWorthProvider,
        trash: trashProvider,
        currency: currencyProvider,
        auth: authService,
        notifications: notifProvider,
      );

      void syncTrash() {
        unawaited(trashProvider.loadTrash(purgeExpired: false));
      }

      entryProvider.onTrashChanged = syncTrash;
      investmentProvider.onTrashChanged = syncTrash;
      walletProvider.onTrashChanged = syncTrash;

      await categoryProvider.loadCategories();
      await entryProvider.loadAll();
      await investmentProvider.loadInvestments();
      await walletProvider.loadWallets();
      await netWorthProvider.loadSnapshots();
      await trashProvider.loadTrash();

      void syncCurrentMonthSnapshot() {
        unawaited(
          netWorthProvider.captureSnapshot(
            totalInvested: investmentProvider.totalInvested,
            totalCash: walletProvider.totalCashBalance,
          ),
        );
      }

      investmentProvider.addListener(syncCurrentMonthSnapshot);
      walletProvider.addListener(syncCurrentMonthSnapshot);
      syncCurrentMonthSnapshot();

      // Silent Google Drive restore/reconcile & update check run in background.
      unawaited(accountProvider.init().catchError((Object e) {
        debugPrint('Account init failed: $e');
      }));
      unawaited(updateProvider.checkSilently().catchError((Object e) {
        debugPrint('Update check failed: $e');
      }));

      await notifProvider.init();
      notifProvider.generateFromEntries(
        entryProvider.allUpcoming,
        investments: investmentProvider.allInvestments,
      );
      entryProvider.onEntriesChanged = (upcoming) {
        notifProvider.generateFromEntries(
          upcoming,
          investments: investmentProvider.allInvestments,
        );
      };
      investmentProvider.onInvestmentsChanged = (investments) {
        notifProvider.generateFromEntries(
          entryProvider.allUpcoming,
          investments: investments,
        );
      };

      final notificationService = NotificationService();
      await notificationService.init();
      final hasPermission = await notificationService.isPermissionGranted();
      if (!hasPermission) {
        await notificationService.requestPermission();
      }
      await notificationService
          .scheduleAllEntryNotifications(entryProvider.allUpcoming);
      await notificationService.scheduleInvestmentValidityNotifications(
          investmentProvider.allInvestments);

      if (mounted) {
        setState(() => _isInitialized = true);
        _fadeController.forward();
      }
    } catch (e) {
      debugPrint('Error initializing app: $e');
      if (mounted) {
        setState(() => _isInitialized = true);
        _fadeController.forward();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return _buildSplashScreen();
    }

    final authService = context.watch<AuthService>();
    if (authService.authEnabled && !authService.isAuthenticated) {
      return LockScreen(
        onAuthenticated: () => authService.unlock(),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: const HomeShell(),
    );
  }

  Widget _buildSplashScreen() {
    final theme = Theme.of(context);
    final g = context.glass;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackdrop(
        child: Center(
          child: GlassContainer(
            borderRadius: 28,
            blur: 14,
            elevated: true,
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogoMark(size: 88),
                const SizedBox(height: 20),
                Text(
                  'H-AssetFlow',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Assets, income timeline & ready cash',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.8,
                    color: g.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
