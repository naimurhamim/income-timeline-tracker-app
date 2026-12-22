import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:money_tracker/data/data_repository.dart';
import 'package:money_tracker/models/category.dart';
import 'package:money_tracker/models/cloud_backup_payload.dart';
import 'package:money_tracker/models/entry.dart';
import 'package:money_tracker/models/google_account_profile.dart';
import 'package:money_tracker/models/investment.dart';
import 'package:money_tracker/models/net_worth_snapshot.dart';
import 'package:money_tracker/models/security_settings.dart';
import 'package:money_tracker/models/trash_item.dart';
import 'package:money_tracker/models/wallet.dart';
import 'package:money_tracker/models/wallet_transaction.dart';
import 'package:money_tracker/providers/account_provider.dart';
import 'package:money_tracker/providers/category_provider.dart';
import 'package:money_tracker/providers/currency_provider.dart';
import 'package:money_tracker/providers/entry_provider.dart';
import 'package:money_tracker/providers/investment_provider.dart';
import 'package:money_tracker/providers/notification_provider.dart';
import 'package:money_tracker/providers/wallet_provider.dart';
import 'package:money_tracker/screens/lock_screen.dart';
import 'package:money_tracker/screens/pin_setup_screen.dart';
import 'package:money_tracker/services/auth_service.dart';
import 'package:money_tracker/services/cloud_backup_service.dart';
import 'package:money_tracker/services/google_drive_backup_client.dart';
import 'package:money_tracker/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDataRepository implements DataRepository {
  final Map<String, CategoryModel> _categories = {};
  final Map<String, EntryModel> _entries = {};
  final Map<String, InvestmentModel> _investments = {};
  final Map<String, WalletModel> _wallets = {};
  final Map<String, WalletTransaction> _walletTransactions = {};
  final Map<String, NetWorthSnapshot> _netWorthSnapshots = {};
  final Map<String, TrashItem> _trashItems = {};

  @override
  bool get isCloud => false;

  @override
  Future<List<CategoryModel>> getCategories({bool preferServer = false}) async =>
      _categories.values.toList();

  @override
  Future<void> saveCategory(CategoryModel category) async {
    _categories[category.id] = category;
  }

  @override
  Future<void> deleteCategory(String id) async {
    _categories.remove(id);
  }

  @override
  Future<List<EntryModel>> getEntries({bool preferServer = false}) async =>
      _entries.values.toList();

  @override
  Future<void> saveEntry(EntryModel entry) async {
    _entries[entry.id] = entry;
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.remove(id);
  }

  @override
  Future<List<InvestmentModel>> getInvestments({
    bool preferServer = false,
  }) async =>
      _investments.values.toList();

  @override
  Future<void> saveInvestment(InvestmentModel investment) async {
    _investments[investment.id] = investment;
  }

  @override
  Future<void> deleteInvestment(String id) async {
    _investments.remove(id);
  }

  @override
  Future<List<WalletModel>> getWallets({bool preferServer = false}) async =>
      _wallets.values.toList();

  @override
  Future<void> saveWallet(WalletModel wallet) async {
    _wallets[wallet.id] = wallet;
  }

  @override
  Future<void> deleteWallet(String id) async {
    _wallets.remove(id);
  }

  @override
  Future<List<WalletTransaction>> getWalletTransactions({
    bool preferServer = false,
  }) async =>
      _walletTransactions.values.toList();

  @override
  Future<void> saveWalletTransaction(WalletTransaction transaction) async {
    _walletTransactions[transaction.id] = transaction;
  }

  @override
  Future<void> deleteWalletTransaction(String id) async {
    _walletTransactions.remove(id);
  }

  @override
  Future<void> deleteWalletTransactionsBySourceEntry(
    String sourceEntryId,
  ) async {
    _walletTransactions.removeWhere((_, tx) => tx.sourceEntryId == sourceEntryId);
  }

  @override
  Future<List<NetWorthSnapshot>> getNetWorthSnapshots({
    bool preferServer = false,
  }) async =>
      _netWorthSnapshots.values.toList();

  @override
  Future<void> saveNetWorthSnapshot(NetWorthSnapshot snapshot) async {
    _netWorthSnapshots[snapshot.monthKey] = snapshot;
  }

  @override
  Future<List<TrashItem>> getTrashItems({bool preferServer = false}) async =>
      _trashItems.values.toList();

  @override
  Future<void> saveTrashItem(TrashItem item) async {
    _trashItems[item.id] = item;
  }

  @override
  Future<void> deleteTrashItem(String id) async {
    _trashItems.remove(id);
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
      _categories[c.id] = c;
    }
    for (final e in entries) {
      _entries[e.id] = e;
    }
    for (final i in investments) {
      _investments[i.id] = i;
    }
    for (final w in wallets) {
      _wallets[w.id] = w;
    }
    for (final tx in walletTransactions) {
      _walletTransactions[tx.id] = tx;
    }
    for (final s in netWorthSnapshots) {
      _netWorthSnapshots[s.monthKey] = s;
    }
    for (final t in trashItems) {
      _trashItems[t.id] = t;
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

class _FakeCloudBackupService extends CloudBackupService {
  _FakeCloudBackupService({
    GoogleAccountProfile? profile,
    this.remotePayload,
  })  : _profile = profile ??
            const GoogleAccountProfile(
              id: 'user-1',
              email: 'owner@example.com',
              displayName: 'Owner',
            ),
        super(forceDisabled: true);

  final GoogleAccountProfile _profile;
  CloudBackupPayload? remotePayload;
  CloudBackupPayload? lastUploadedPayload;
  bool signedIn = false;
  bool failUploads = false;
  int uploadCount = 0;
  GoogleAccountProfile? verifyAccountResult;

  @override
  bool get isAvailable => true;

  @override
  bool get isSignedInSessionActive => signedIn;

  @override
  Future<GoogleAccountProfile?> signInWithGoogle() async {
    signedIn = true;
    return _profile;
  }

  @override
  Future<GoogleAccountProfile?> restoreSilentSession({
    GoogleAccountProfile? cachedProfile,
  }) async {
    return signedIn ? _profile : null;
  }

  @override
  Future<({CloudBackupPayload? payload, String? fileId})> fetchDriveBackup({
    bool promptIfNecessary = false,
  }) async {
    return (
      payload: remotePayload,
      fileId: remotePayload == null ? null : 'drive-file-1',
    );
  }

  @override
  Future<String> saveDriveBackup(
    CloudBackupPayload payload, {
    String? knownFileId,
    bool promptIfNecessary = false,
  }) async {
    if (failUploads) {
      throw const DriveBackupException('Network offline');
    }
    uploadCount++;
    lastUploadedPayload = payload;
    remotePayload = payload;
    return 'drive-file-1';
  }

  @override
  Future<void> signOut() async {
    signedIn = false;
  }

  @override
  Future<GoogleAccountProfile?> verifyAccountInteractive({
    required String expectedEmail,
  }) async {
    return verifyAccountResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthService hashing, legacy migration, recovery & lockout', () {
    late AuthService auth;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();
    });

    test('setPin stores salted SHA-256 hash instead of plain PIN and verifies accurately',
        () async {
      await auth.setPin('4829');
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.containsKey('app_pin'), isFalse);
      final storedHash = prefs.getString('pin_hash_v2');
      final storedSalt = prefs.getString('pin_salt_v2');
      expect(storedHash, isNotNull);
      expect(storedSalt, isNotNull);
      expect(storedHash, isNot('4829'));
      expect(auth.authEnabled, isTrue);
      expect(auth.isAuthenticated, isTrue);

      auth.lock();
      expect(auth.isAuthenticated, isFalse);

      expect(await auth.verifyPinForAction('4829'), isTrue);
      expect(auth.isAuthenticated, isFalse);

      expect(await auth.verifyPin('1111'), isFalse);
      expect(auth.isAuthenticated, isFalse);

      expect(await auth.verifyPin('4829'), isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    test('init transparently migrates legacy plain-text app_pin to salted hash',
        () async {
      SharedPreferences.setMockInitialValues({
        'auth_enabled': true,
        'app_pin': '2468',
      });
      await auth.init();

      final prefs = await SharedPreferences.getInstance();
      expect(auth.authEnabled, isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(prefs.containsKey('app_pin'), isFalse);
      expect(prefs.getString('pin_hash_v2'), isNotNull);
      expect(prefs.getString('pin_salt_v2'), isNotNull);
      expect(await auth.verifyPin('2468'), isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    test('recovery question hashes normalized answer and resets lockout on match',
        () async {
      await auth.setPin(
        '1357',
        recoveryQuestion: 'In which city were you born?',
        recoveryAnswer: '  Dhaka   City ',
      );
      expect(auth.hasRecoveryQuestion, isTrue);
      expect(auth.verifyRecoveryAnswer('dhaka city'), isTrue);
      expect(auth.verifyRecoveryAnswer('sylhet'), isFalse);

      for (var i = 0; i < AuthService.maxFailedAttempts; i++) {
        expect(await auth.verifyPin('0000'), isFalse);
      }
      expect(auth.isLockedOut, isTrue);
      expect(await auth.verifyPin('1357'), isFalse);

      // Lockout persists across restart.
      await auth.init();
      expect(auth.isLockedOut, isTrue);

      // Matching recovery answer clears lockout immediately.
      expect(auth.verifyRecoveryAnswer('DHAKA  CITY'), isTrue);
      expect(auth.isLockedOut, isFalse);
    });

    test('disableAuth records tombstone whereas clearLocalSecurityForSignOut wipes cleanly',
        () async {
      await auth.setPin('9999');
      expect(auth.exportSecuritySettings()?.hasConfiguredPin, isTrue);

      await auth.disableAuth();
      final tombstone = auth.exportSecuritySettings();
      expect(tombstone, isNotNull);
      expect(tombstone!.pinEnabled, isFalse);
      expect(tombstone.updatedAt, isNotNull);

      await auth.setPin('8888');
      await auth.clearLocalSecurityForSignOut();
      expect(auth.authEnabled, isFalse);
      expect(auth.exportSecuritySettings(), isNull);
    });
  });

  group('CloudBackupPayload v5 & SecuritySettings', () {
    final baseTime = DateTime(2026, 12, 5, 10, 0);

    test('v5 JSON round-trip preserves SecuritySettings and offline export strips it',
        () {
      final salt = AuthService.generateSalt();
      final hash = AuthService.hashSecret('4321', salt);
      final security = SecuritySettings(
        pinEnabled: true,
        pinHash: hash,
        pinSalt: salt,
        biometricEnabled: true,
        recoveryQuestion: 'First school?',
        recoveryAnswerHash: 'ans-hash',
        recoveryAnswerSalt: 'ans-salt',
        updatedAt: baseTime,
      );

      final payload = CloudBackupPayload(
        updatedAt: baseTime,
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: const [],
        security: security,
      );

      final decoded = CloudBackupPayload.fromJsonString(payload.toJsonString());
      expect(decoded.schemaVersion, 7);
      expect(decoded.security, isNotNull);
      expect(decoded.security!.hasConfiguredPin, isTrue);
      expect(decoded.security!.pinHash, hash);
      expect(decoded.security!.biometricEnabled, isTrue);
      expect(decoded.security!.recoveryQuestion, 'First school?');

      final offlineJson = payload.toJsonString(includeSecurity: false);
      final offlineDecoded = CloudBackupPayload.fromJsonString(offlineJson);
      expect(offlineDecoded.security, isNull);
    });

    test('mergeWithLocal resolves security by updatedAt and respects disable tombstone',
        () {
      final oldPin = SecuritySettings(
        pinEnabled: true,
        pinHash: 'h1',
        pinSalt: 's1',
        updatedAt: baseTime,
      );
      final newerDisable = SecuritySettings(
        pinEnabled: false,
        updatedAt: baseTime.add(const Duration(minutes: 10)),
      );

      final local = CloudBackupPayload(
        updatedAt: baseTime,
        categories: const [],
        entries: const [],
        investments: const [],
        security: oldPin,
      );
      final cloud = CloudBackupPayload(
        updatedAt: baseTime.add(const Duration(minutes: 10)),
        categories: const [],
        entries: const [],
        investments: const [],
        security: newerDisable,
      );

      final merged = cloud.mergeWithLocal(local);
      expect(merged.schemaVersion, 7);
      expect(merged.security?.pinEnabled, isFalse);

      final newerLocal = local.mergeWithLocal(
        CloudBackupPayload(
          updatedAt: baseTime.subtract(const Duration(minutes: 5)),
          categories: const [],
          entries: const [],
          investments: const [],
          security: SecuritySettings(
            pinEnabled: false,
            updatedAt: baseTime.subtract(const Duration(minutes: 5)),
          ),
        ),
      );
      expect(newerLocal.security?.pinEnabled, isTrue);
      expect(
        cloud.computeContentFingerprint(),
        isNot(equals(local.computeContentFingerprint())),
      );
    });
  });

  group('AccountProvider wipe on sign-out & Option A re-login lock', () {
    late _FakeDataRepository repo;
    late AuthService auth;
    late CategoryProvider categories;
    late EntryProvider entries;
    late InvestmentProvider investments;
    late WalletProvider wallets;
    late CurrencyProvider currency;
    late NotificationProvider notifications;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = _FakeDataRepository();
      DataStore.init(repo);
      DataStore.instance.use(repo);

      auth = AuthService();
      auth.setOnSecurityChanged(null);
      await auth.init();

      categories = CategoryProvider();
      entries = EntryProvider();
      investments = InvestmentProvider();
      wallets = WalletProvider();
      currency = CurrencyProvider();
      await currency.init();
      notifications = NotificationProvider();
      await notifications.init();
    });

    tearDown(() {
      auth.setOnSecurityChanged(null);
      categories.dispose();
      entries.dispose();
      investments.dispose();
      wallets.dispose();
      currency.dispose();
      notifications.dispose();
    });

    AccountProvider createAccount(_FakeCloudBackupService cloud) {
      final account = AccountProvider(service: cloud);
      account.bindProviders(
        categories: categories,
        entries: entries,
        investments: investments,
        wallets: wallets,
        currency: currency,
        auth: auth,
        notifications: notifications,
      );
      return account;
    }

    test('signOut syncs unsynced local data + PIN first, then wipes device completely',
        () async {
      const profile = GoogleAccountProfile(
        id: 'u-1',
        email: 'user@example.com',
        displayName: 'User',
      );
      SharedPreferences.setMockInitialValues({
        'google_account_profile_v1': jsonEncode(profile.toJson()),
      });
      await auth.init();

      final cloud = _FakeCloudBackupService(profile: profile)..signedIn = true;
      final account = createAccount(cloud);
      addTearDown(account.dispose);

      await account.init();

      await repo.saveAll(
        categories: [
          CategoryModel(id: 'cat-1', name: 'Rent', icon: 'home', color: '#111111'),
        ],
        entries: [
          EntryModel(
            id: 'e-1',
            title: 'Monthly Dividend',
            amount: 15000,
            expectedDate: DateTime(2026, 12, 6),
            type: 'FD',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'inv-1',
            title: 'Sonali FD',
            amount: 100000,
            type: 'FD',
          ),
        ],
        wallets: [
          WalletModel(
            id: 'w-1',
            title: 'bKash',
            balance: 3500,
            type: 'bKash',
          ),
        ],
      );
      await entries.loadAll();
      await investments.loadInvestments();
      await wallets.loadWallets();
      await categories.loadCategories();
      await currency.setCurrency('USD');
      await auth.setPin(
        '1357',
        recoveryQuestion: 'Pet name?',
        recoveryAnswer: 'Milo',
      );
      notifications.generateFromEntries(entries.allUpcoming);
      expect(notifications.items, isNotEmpty);

      final result = await account.signOut(syncFirst: true);
      expect(result, SignOutResult.completed);
      expect(cloud.lastUploadedPayload, isNotNull);
      expect(cloud.lastUploadedPayload!.entries, hasLength(1));
      expect(cloud.lastUploadedPayload!.security?.hasConfiguredPin, isTrue);

      expect(await repo.getEntries(), isEmpty);
      expect(await repo.getInvestments(), isEmpty);
      expect(await repo.getWallets(), isEmpty);
      expect(await repo.getCategories(), isEmpty);
      expect(entries.entries, isEmpty);
      expect(investments.allInvestments, isEmpty);
      expect(wallets.allWallets, isEmpty);
      expect(currency.code, 'BDT');
      expect(auth.authEnabled, isFalse);
      expect(await auth.hasPin(), isFalse);
      expect(auth.hasRecoveryQuestion, isFalse);
      expect(notifications.items, isEmpty);
      expect(account.isSignedIn, isFalse);
    });

    test('signOut warns and keeps data when Drive sync fails, then wipes if user forces',
        () async {
      const profile = GoogleAccountProfile(
        id: 'u-2',
        email: 'offline@example.com',
      );
      SharedPreferences.setMockInitialValues({
        'google_account_profile_v1': jsonEncode(profile.toJson()),
      });
      await auth.init();

      final cloud = _FakeCloudBackupService(profile: profile)
        ..signedIn = true
        ..failUploads = true;
      final account = createAccount(cloud);
      addTearDown(account.dispose);

      await account.init();
      await repo.saveEntry(
        EntryModel(
          id: 'e-local',
          title: 'Pending Income',
          amount: 5000,
          expectedDate: DateTime(2026, 12, 10),
          type: 'FD',
        ),
      );
      await entries.loadAll();
      await auth.setPin('4455');

      final blocked = await account.signOut(syncFirst: true);
      expect(blocked, SignOutResult.syncFailedNeedsConfirmation);
      expect(account.isSignedIn, isTrue);
      expect(await repo.getEntries(), hasLength(1));
      expect(auth.authEnabled, isTrue);

      final forced = await account.signOut(
        syncFirst: false,
        allowWipeIfSyncFails: true,
      );
      expect(forced, SignOutResult.completed);
      expect(account.isSignedIn, isFalse);
      expect(await repo.getEntries(), isEmpty);
      expect(auth.authEnabled, isFalse);
    });

    test('Option A: fresh signIn restores cloud PIN and locks app immediately before exposing data',
        () async {
      final salt = AuthService.generateSalt();
      final hash = AuthService.hashSecret('7788', salt);
      final ansSalt = AuthService.generateSalt();
      final ansHash = AuthService.hashSecret(
        AuthService.normalizeRecoveryAnswer('Biriyani'),
        ansSalt,
      );

      final cloudPayload = CloudBackupPayload(
        schemaVersion: 5,
        updatedAt: DateTime(2026, 12, 5, 11, 0),
        currencyCode: 'EUR',
        categories: const [],
        entries: [
          EntryModel(
            id: 'e-cloud',
            title: 'Bank Dividend',
            amount: 9000,
            expectedDate: DateTime(2026, 12, 20),
            type: 'FD',
          ),
        ],
        investments: const [],
        security: SecuritySettings(
          pinEnabled: true,
          pinHash: hash,
          pinSalt: salt,
          recoveryQuestion: 'Favorite food?',
          recoveryAnswerHash: ansHash,
          recoveryAnswerSalt: ansSalt,
          updatedAt: DateTime(2026, 12, 5, 11, 0),
        ),
      );

      final cloud = _FakeCloudBackupService(remotePayload: cloudPayload);
      final account = createAccount(cloud);
      addTearDown(account.dispose);

      expect(auth.authEnabled, isFalse);
      expect(auth.isAuthenticated, isTrue);

      final ok = await account.signIn();
      expect(ok, isTrue);
      expect(account.isSignedIn, isTrue);
      expect(auth.authEnabled, isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.hasRecoveryQuestion, isTrue);
      expect(auth.recoveryQuestion, 'Favorite food?');
      expect(currency.code, 'EUR');
      expect(entries.entries, hasLength(1));

      expect(await auth.verifyPin('0000'), isFalse);
      expect(await auth.verifyPin('7788'), isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    test('wipeAllLocalDataForPinReset clears local data & PIN without uploading empty data to Drive',
        () async {
      final salt = AuthService.generateSalt();
      final cloud = _FakeCloudBackupService(
        remotePayload: CloudBackupPayload(
          updatedAt: DateTime(2026, 12, 5),
          categories: const [],
          entries: [
            EntryModel(
              id: 'e-safe',
              title: 'Safe Cloud Entry',
              amount: 2000,
              expectedDate: DateTime(2026, 12, 22),
              type: 'FD',
            ),
          ],
          investments: const [],
          security: SecuritySettings(
            pinEnabled: true,
            pinHash: AuthService.hashSecret('7788', salt),
            pinSalt: salt,
            updatedAt: DateTime(2026, 12, 5),
          ),
        ),
      );
      final account = createAccount(cloud);
      addTearDown(account.dispose);

      await account.signIn();
      expect(auth.isAuthenticated, isFalse);

      await account.wipeAllLocalDataForPinReset();
      expect(cloud.uploadCount, 0);
      expect(cloud.remotePayload?.entries, hasLength(1));
      expect(await repo.getEntries(), isEmpty);
      expect(auth.authEnabled, isFalse);
      expect(auth.isAuthenticated, isTrue);
      expect(account.isSignedIn, isFalse);
    });
  });

  group('LockScreen Forgot PIN UI flow', () {
    testWidgets('resets forgotten PIN offline via Security Question without wiping data',
        (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        final repo = _FakeDataRepository();
        DataStore.init(repo);
        DataStore.instance.use(repo);

        final auth = AuthService();
        auth.setOnSecurityChanged(null);
        await auth.init();
        await auth.setPin(
          '1234',
          recoveryQuestion: 'In which city were you born?',
          recoveryAnswer: 'Dhaka',
        );
        auth.lock();
      });

      final auth = AuthService();
      final cloud = _FakeCloudBackupService();
      final account = AccountProvider(service: cloud);
      addTearDown(account.dispose);
      var authenticatedCalls = 0;

      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.0;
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
            home: LockScreen(
              onAuthenticated: () => authenticatedCalls++,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('forgot_pin_button')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('forgot_pin_button')));
      await tester.tap(find.byKey(const Key('forgot_pin_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('forgot_pin_question_option')), findsOneWidget);
      expect(find.byKey(const Key('forgot_pin_reset_wipe_option')), findsOneWidget);

      await tester.tap(find.byKey(const Key('forgot_pin_question_option')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('recovery_answer_field')),
        'dhaka',
      );
      await tester.tap(find.byKey(const Key('verify_recovery_answer_button')));
      await tester.pumpAndSettle();

      expect(find.byType(PinSetupScreen), findsOneWidget);
      expect(find.text('Reset PIN'), findsOneWidget);

      for (final d in ['5', '6', '7', '8']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      for (final d in ['5', '6', '7', '8']) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(authenticatedCalls, 1);
      expect(await auth.verifyPin('5678'), isTrue);
    });
  });
}
