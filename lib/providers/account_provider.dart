import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/data_repository.dart';
import '../models/cloud_backup_payload.dart';
import '../models/google_account_profile.dart';
import '../services/auth_service.dart';
import '../services/cloud_backup_service.dart';
import '../services/google_drive_backup_client.dart';
import '../services/notification_service.dart';
import 'category_provider.dart';
import 'currency_provider.dart';
import 'entry_provider.dart';
import 'investment_provider.dart';
import 'net_worth_provider.dart';
import 'notification_provider.dart';
import 'trash_provider.dart';
import 'wallet_provider.dart';

enum SyncBannerKind { info, loaded, saved, synced, error }

enum SignOutResult { completed, syncFailedNeedsConfirmation, failed }

@immutable
class SyncStatusBanner {
  const SyncStatusBanner({
    required this.id,
    required this.kind,
    required this.message,
    this.canRetry = false,
    this.actionLabel,
  });

  final int id;
  final SyncBannerKind kind;
  final String message;
  final bool canRetry;
  final String? actionLabel;
}

/// Coordinates cached Google identity and private Google Drive (`appDataFolder`)
/// auto-backup without prompting signed-out users on launch.
class AccountProvider extends ChangeNotifier {
  AccountProvider({CloudBackupService? service})
      : _service = service ?? CloudBackupService();

  static const String _profileKey = 'google_account_profile_v1';
  static const String _signInReminderDismissedKey =
      'google_signin_reminder_dismissed_v1';

  final CloudBackupService _service;

  CategoryProvider? _categories;
  EntryProvider? _entries;
  InvestmentProvider? _investments;
  WalletProvider? _wallets;
  NetWorthProvider? _netWorth;
  TrashProvider? _trash;
  CurrencyProvider? _currency;
  AuthService? _auth;
  NotificationProvider? _notifications;

  DataRepository get _localRepo => DataStore.instance.repo;

  Timer? _debounceTimer;
  GoogleAccountProfile? _profile;
  bool _isBusy = false;
  bool _isSyncing = false;
  bool _suppressAutoSync = false;
  bool _uploadInFlight = false;
  bool _queuedUpload = false;
  bool _signInReminderDismissed = true;
  bool _disposed = false;
  String? _lastSyncedFingerprint;
  String? _errorMessage;
  SyncStatusBanner? _statusBanner;
  int _bannerSeq = 0;

  bool get isAvailable => _service.isAvailable;
  bool get isSignedIn => _profile != null;
  bool get hasLiveDriveSession => _service.isSignedInSessionActive;
  bool get isBusy => _isBusy;
  bool get isSyncing => _isSyncing;
  bool get showSignInReminder =>
      isAvailable && !isSignedIn && !_signInReminderDismissed;
  String get displayName =>
      (_profile?.displayName != null &&
              _profile!.displayName!.trim().isNotEmpty)
          ? _profile!.displayName!.trim()
          : 'H-AssetFlow';
  String get email => _profile?.email ?? '';
  String? get photoUrl => _profile?.photoUrl;
  DateTime? get lastSyncedAt => _profile?.lastSyncedAt;
  String? get errorMessage => _errorMessage;
  SyncStatusBanner? get statusBanner => _statusBanner;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Connects local data providers so mutations auto-backup to Drive and
  /// restores refresh every active screen immediately.
  void bindProviders({
    required CategoryProvider categories,
    required EntryProvider entries,
    required InvestmentProvider investments,
    required WalletProvider wallets,
    NetWorthProvider? netWorth,
    TrashProvider? trash,
    required CurrencyProvider currency,
    AuthService? auth,
    NotificationProvider? notifications,
  }) {
    _categories = categories;
    _entries = entries;
    _investments = investments;
    _wallets = wallets;
    _netWorth = netWorth;
    _trash = trash;
    _currency = currency;
    _auth = auth;
    _notifications = notifications;

    categories.setOnDataChanged(scheduleAutoBackup);
    entries.setOnDataChanged(scheduleAutoBackup);
    investments.setOnDataChanged(scheduleAutoBackup);
    wallets.setOnDataChanged(scheduleAutoBackup);
    netWorth?.setOnDataChanged(scheduleAutoBackup);
    trash?.setOnDataChanged(scheduleAutoBackup);
    currency.setOnDataChanged(scheduleAutoBackup);
    auth?.setOnSecurityChanged(scheduleAutoBackup);
  }

  void clearError() {
    _errorMessage = null;
    _safeNotify();
  }

  void dismissStatusBanner() {
    if (_statusBanner == null) return;
    _statusBanner = null;
    _safeNotify();
  }

  Future<void> dismissSignInReminder() async {
    if (_signInReminderDismissed) return;
    _signInReminderDismissed = true;
    _safeNotify();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_signInReminderDismissedKey, true);
    } catch (_) {}
  }

  void _emitBanner(
    SyncBannerKind kind,
    String message, {
    bool canRetry = false,
    String? actionLabel,
  }) {
    _statusBanner = SyncStatusBanner(
      id: ++_bannerSeq,
      kind: kind,
      message: message,
      canRetry: canRetry,
      actionLabel: actionLabel,
    );
  }

  String _friendlySyncError(Object error) {
    if (error is DriveAuthExpiredException) {
      return 'Google Drive paused · Tap to reconnect';
    }
    final text = error.toString().toLowerCase();
    if (text.contains('socket') ||
        text.contains('network') ||
        text.contains('host lookup') ||
        text.contains('timed out')) {
      return 'Drive sync offline · Check connection';
    }
    return 'Google Drive sync error · Tap to check';
  }

  /// Restores cached Google identity silently if already signed in, or shows
  /// a non-intrusive backup reminder for new / signed-out users.
  Future<void> init() async {
    _profile = await _loadCachedProfile();
    try {
      final prefs = await SharedPreferences.getInstance();
      _signInReminderDismissed =
          prefs.getBool(_signInReminderDismissedKey) ?? false;
    } catch (_) {
      _signInReminderDismissed = false;
    }
    _safeNotify();

    // Never auto-sign-in users who have not opted into Google Drive backup.
    if (_profile == null || !_service.isAvailable) return;

    final live = await _service.restoreSilentSession(cachedProfile: _profile);
    if (_disposed || _profile == null) return;

    if (live == null) {
      _errorMessage = 'Google session paused. Tap to reconnect.';
      _emitBanner(
        SyncBannerKind.error,
        'Google Drive paused · Tap to reconnect',
        canRetry: true,
        actionLabel: 'Reconnect',
      );
      _safeNotify();
      return;
    }

    _profile = _mergeAccountInfo(existing: _profile, fresh: live);
    await _saveCachedProfile(_profile);
    _safeNotify();

    await _reconcileWithDrive(promptIfNecessary: false, quiet: true);
  }

  Future<bool> signIn() async {
    if (_isBusy || !isAvailable) return false;
    _isBusy = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final signed = await _service.signInWithGoogle();
      if (signed == null) return false;

      _profile = _mergeAccountInfo(existing: _profile, fresh: signed);
      _signInReminderDismissed = true;
      await _saveCachedProfile(_profile);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_signInReminderDismissedKey, true);
      } catch (_) {}
      _safeNotify();

      await _reconcileWithDrive(
        promptIfNecessary: true,
        quiet: false,
        isFreshSignIn: true,
      );
      return true;
    } catch (e) {
      _errorMessage = 'Sign-in failed: $e';
      return false;
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  /// Syncs unsynced changes to Google Drive, signs out, and wipes all
  /// on-device financial records, security locks, and reminders.
  Future<SignOutResult> signOut({
    bool syncFirst = true,
    bool allowWipeIfSyncFails = false,
  }) async {
    if (_isBusy) return SignOutResult.failed;
    _debounceTimer?.cancel();
    _isBusy = true;
    _errorMessage = null;
    _statusBanner = null;
    _safeNotify();

    try {
      if (syncFirst && isAvailable && _profile != null) {
        final localPayload = await _buildLocalPayload(
          _localRepo,
          _currency?.code ?? 'BDT',
        );
        final localHash = localPayload.computeContentFingerprint();
        final hasUnsyncedChanges = _lastSyncedFingerprint == null ||
            localHash != _lastSyncedFingerprint;
        if (hasUnsyncedChanges) {
          var uploaded = false;
          try {
            if (!_service.isSignedInSessionActive) {
              await _service.restoreSilentSession(cachedProfile: _profile);
            }
            if (_service.isSignedInSessionActive) {
              final nextId = await _service.saveDriveBackup(
                localPayload,
                knownFileId: _profile?.driveFileId,
                promptIfNecessary: false,
              );
              _lastSyncedFingerprint = localHash;
              _profile = _profile?.copyWith(
                driveFileId: nextId,
                lastSyncedAt: DateTime.now(),
              );
              uploaded = true;
            }
          } catch (e) {
            debugPrint('Pre-sign-out sync failed: $e');
          }
          if (!uploaded && !allowWipeIfSyncFails) {
            _errorMessage =
                'Could not sync latest changes to Google Drive before signing out.';
            return SignOutResult.syncFailedNeedsConfirmation;
          }
        }
      }

      await _service.signOut();
      _profile = null;
      _lastSyncedFingerprint = null;
      await _saveCachedProfile(null);
      await _wipeLocalDeviceData();
      return SignOutResult.completed;
    } catch (e) {
      _errorMessage = 'Sign-out failed: $e';
      return SignOutResult.failed;
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  /// Re-authenticates the signed-in Google account before allowing a PIN reset.
  Future<({bool verified, bool cancelled, String? error})>
      verifySignedInAccountForPinReset() async {
    final current = _profile;
    if (!isAvailable || current == null || current.email.trim().isEmpty) {
      return (
        verified: false,
        cancelled: false,
        error: 'No signed-in Google account found on this device.',
      );
    }
    if (_isBusy) {
      return (
        verified: false,
        cancelled: false,
        error: 'Another account operation is already in progress.',
      );
    }

    _isBusy = true;
    _safeNotify();
    try {
      final picked = await _service.verifyAccountInteractive(
        expectedEmail: current.email,
      );
      if (picked == null) {
        return (verified: false, cancelled: true, error: null);
      }
      if (picked.email.trim().toLowerCase() !=
          current.email.trim().toLowerCase()) {
        return (
          verified: false,
          cancelled: false,
          error:
              'Please verify with ${current.email} (selected: ${picked.email}).',
        );
      }
      _profile = _mergeAccountInfo(existing: current, fresh: picked);
      await _saveCachedProfile(_profile);
      return (verified: true, cancelled: false, error: null);
    } catch (e) {
      return (
        verified: false,
        cancelled: false,
        error: 'Google verification failed: $e',
      );
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  /// Last-resort wipe when a user forgets both PIN and recovery options.
  /// Signs out locally without overwriting any remote Google Drive backup.
  Future<void> wipeAllLocalDataForPinReset() async {
    _debounceTimer?.cancel();
    _isBusy = true;
    _errorMessage = null;
    _statusBanner = null;
    _safeNotify();

    try {
      if (_profile != null) {
        await _service.signOut();
        _profile = null;
        _lastSyncedFingerprint = null;
        await _saveCachedProfile(null);
      }
      await _wipeLocalDeviceData();
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  Future<void> _wipeLocalDeviceData() async {
    _suppressAutoSync = true;
    try {
      await _localRepo.clearAll();
      await _currency?.applyRestoredCurrency('BDT');
      await _auth?.clearLocalSecurityForSignOut();
      await _notifications?.clearAll();
      await NotificationService().cancelAllUserNotifications();
      _entries?.clearFilters();
      _investments?.setTypeFilter(null);
      _investments?.setSearchQuery('');
      await _categories?.loadCategories();
      await _entries?.loadAll();
      await _investments?.loadInvestments();
      await _wallets?.loadWallets();
      await _netWorth?.loadSnapshots();
      await _trash?.loadTrash(purgeExpired: false);
    } finally {
      _suppressAutoSync = false;
    }
  }

  void scheduleAutoBackup() {
    if (!isAvailable || _profile == null || _suppressAutoSync) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      unawaited(_runSingleUpload(silent: true, promptIfNecessary: false));
    });
  }

  Future<bool> backupNow({bool silent = false}) {
    return _runSingleUpload(silent: silent, promptIfNecessary: !silent);
  }

  Future<bool> restoreFromDrive() async {
    if (!isAvailable || _profile == null || _isBusy) return false;

    _isBusy = true;
    _isSyncing = true;
    _errorMessage = null;
    _safeNotify();

    try {
      if (!_service.isSignedInSessionActive) {
        await _service.restoreSilentSession(cachedProfile: _profile);
        if (!_service.isSignedInSessionActive) {
          final signed = await _service.signInWithGoogle();
          if (signed == null) return false;
          _profile = _mergeAccountInfo(existing: _profile, fresh: signed);
        }
      }

      final res = await _service.fetchDriveBackup(promptIfNecessary: true);
      if (res.payload == null) {
        _errorMessage = 'No backup found in your Google Drive yet.';
        return false;
      }

      await _applyPayloadLocally(res.payload!);
      _lastSyncedFingerprint = res.payload!.computeContentFingerprint();
      _profile = _profile!.copyWith(
        driveFileId: res.fileId,
        lastSyncedAt: DateTime.now(),
      );
      await _saveCachedProfile(_profile);
      _emitBanner(
        SyncBannerKind.loaded,
        'Restored backup from Google Drive',
      );
      return true;
    } catch (e) {
      _errorMessage = 'Restore failed: $e';
      _emitBanner(
        SyncBannerKind.error,
        _friendlySyncError(e),
        canRetry: e is DriveAuthExpiredException,
        actionLabel: e is DriveAuthExpiredException ? 'Reconnect' : null,
      );
      return false;
    } finally {
      _isBusy = false;
      _isSyncing = false;
      _safeNotify();
    }
  }

  /// Triggers an immediate provider reload & debounced Drive backup after manual import.
  Future<void> reloadAfterImport({bool scheduleBackup = true}) async {
    _suppressAutoSync = true;
    try {
      await _categories?.loadCategories();
      await _entries?.loadAll();
      await _investments?.loadInvestments();
      await _wallets?.loadWallets();
      await _trash?.loadTrash();
      _entries?.syncNotificationsAndAlerts();
    } finally {
      _suppressAutoSync = false;
    }
    if (scheduleBackup) {
      scheduleAutoBackup();
    }
  }

  Future<void> _reconcileWithDrive({
    required bool promptIfNecessary,
    bool quiet = false,
    bool isFreshSignIn = false,
  }) async {
    if (_profile == null || !_service.isAvailable) return;
    _isSyncing = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final driveRes = await _service.fetchDriveBackup(
        promptIfNecessary: promptIfNecessary,
      );
      final local = await _buildLocalPayload(
        _localRepo,
        _currency?.code ?? 'BDT',
      );

      if (driveRes.payload != null) {
        var finalPayload = driveRes.payload!;

        if (local.isMeaningfullyEmpty && local.security == null) {
          if (finalPayload.security != null) {
            await _auth?.applyCloudSecurity(
              finalPayload.security,
              lockIfEnabled: isFreshSignIn,
            );
          }
          await _applyPayloadLocally(finalPayload, applySecurity: false);
        } else {
          final merged = driveRes.payload!.mergeWithLocal(local);
          if (merged.security != null) {
            await _auth?.applyCloudSecurity(
              merged.security,
              lockIfEnabled: isFreshSignIn,
            );
          }
          await _applyPayloadLocally(merged, applySecurity: false);
          finalPayload = merged;
        }

        var fileId = driveRes.fileId;
        if (finalPayload.computeContentFingerprint() !=
            driveRes.payload!.computeContentFingerprint()) {
          fileId = await _service.saveDriveBackup(
            finalPayload,
            knownFileId: fileId,
            promptIfNecessary: promptIfNecessary,
          );
        }

        _lastSyncedFingerprint = finalPayload.computeContentFingerprint();
        _profile = _profile!.copyWith(
          driveFileId: fileId,
          lastSyncedAt: DateTime.now(),
        );
      } else {
        final createdFileId = await _service.saveDriveBackup(
          local,
          promptIfNecessary: promptIfNecessary,
        );

        _lastSyncedFingerprint = local.computeContentFingerprint();
        _profile = _profile!.copyWith(
          driveFileId: createdFileId,
          lastSyncedAt: DateTime.now(),
        );
      }

      await _saveCachedProfile(_profile);
      if (!quiet) {
        _emitBanner(
          SyncBannerKind.synced,
          'Synced with private Google Drive',
        );
      }
    } catch (e) {
      _errorMessage = 'Google Drive sync failed: $e';
      if (!quiet || e is DriveAuthExpiredException) {
        _emitBanner(
          SyncBannerKind.error,
          _friendlySyncError(e),
          canRetry: e is DriveAuthExpiredException,
          actionLabel: e is DriveAuthExpiredException ? 'Reconnect' : null,
        );
      }
    } finally {
      _isSyncing = false;
      _safeNotify();
    }
  }

  Future<bool> _runSingleUpload({
    required bool silent,
    required bool promptIfNecessary,
  }) async {
    if (!isAvailable || _profile == null) return false;

    final initialPayload = await _buildLocalPayload(
      _localRepo,
      _currency?.code ?? 'BDT',
    );
    final initialHash = initialPayload.computeContentFingerprint();
    if (silent && initialHash == _lastSyncedFingerprint) {
      return true;
    }

    if (_uploadInFlight) {
      _queuedUpload = true;
      return true;
    }

    _uploadInFlight = true;
    if (!silent) {
      _isBusy = true;
    }
    _isSyncing = true;
    _errorMessage = null;
    _safeNotify();

    var succeeded = true;
    try {
      do {
        _queuedUpload = false;
        if (!_service.isSignedInSessionActive) {
          await _service.restoreSilentSession(cachedProfile: _profile);
          if (!_service.isSignedInSessionActive && promptIfNecessary) {
            final signed = await _service.signInWithGoogle();
            if (signed != null) {
              _profile = _mergeAccountInfo(existing: _profile, fresh: signed);
            }
          }
        }

        final payload = await _buildLocalPayload(
          _localRepo,
          _currency?.code ?? 'BDT',
        );
        final fingerprint = payload.computeContentFingerprint();
        if (silent && fingerprint == _lastSyncedFingerprint) {
          continue;
        }

        final nextId = await _service.saveDriveBackup(
          payload,
          knownFileId: _profile?.driveFileId,
          promptIfNecessary: promptIfNecessary,
        );
        _lastSyncedFingerprint = fingerprint;
        _profile = _profile!.copyWith(
          driveFileId: nextId,
          lastSyncedAt: DateTime.now(),
        );
        await _saveCachedProfile(_profile);
      } while (_queuedUpload);

      if (!silent) {
        _emitBanner(
          SyncBannerKind.saved,
          'Backup saved to Google Drive',
        );
      }
    } catch (e) {
      succeeded = false;
      _errorMessage = 'Drive backup failed: $e';
      if (!silent || e is DriveAuthExpiredException) {
        _emitBanner(
          SyncBannerKind.error,
          _friendlySyncError(e),
          canRetry: e is DriveAuthExpiredException,
          actionLabel: e is DriveAuthExpiredException ? 'Reconnect' : null,
        );
      }
    } finally {
      _uploadInFlight = false;
      if (!silent) {
        _isBusy = false;
      }
      _isSyncing = false;
      _safeNotify();
    }
    return succeeded;
  }

  Future<CloudBackupPayload> _buildLocalPayload(
    DataRepository repo,
    String currencyCode,
  ) async {
    final categories = await repo.getCategories();
    final entries = await repo.getEntries();
    final investments = await repo.getInvestments();
    final wallets = await repo.getWallets();
    final walletTransactions = await repo.getWalletTransactions();
    final netWorthSnapshots = await repo.getNetWorthSnapshots();
    final trashItems = await repo.getTrashItems();
    return CloudBackupPayload(
      schemaVersion: 7,
      updatedAt: DateTime.now(),
      currencyCode: currencyCode,
      categories: categories,
      entries: entries,
      investments: investments,
      wallets: wallets,
      walletTransactions: walletTransactions,
      netWorthSnapshots: netWorthSnapshots,
      trashItems: trashItems,
      security: _auth?.exportSecuritySettings(),
    );
  }

  Future<void> _applyPayloadLocally(
    CloudBackupPayload payload, {
    bool applySecurity = true,
    bool lockIfPinEnabled = false,
  }) async {
    _suppressAutoSync = true;
    try {
      if (applySecurity && payload.security != null) {
        await _auth?.applyCloudSecurity(
          payload.security,
          lockIfEnabled: lockIfPinEnabled,
        );
      }
      final repo = _localRepo;
      await repo.clearAll();
      await repo.saveAll(
        categories: payload.categories.where((c) => !c.isDefault).toList(),
        entries: payload.entries,
        investments: payload.investments,
        wallets: payload.wallets,
        walletTransactions: payload.walletTransactions,
        netWorthSnapshots: payload.netWorthSnapshots,
        trashItems: payload.trashItems,
      );
      if (_currency != null && payload.currencyCode.isNotEmpty) {
        await _currency!.applyRestoredCurrency(payload.currencyCode);
      }
      await _categories?.loadCategories();
      await _entries?.loadAll();
      await _investments?.loadInvestments();
      await _wallets?.loadWallets();
      await _netWorth?.loadSnapshots();
      await _trash?.loadTrash(purgeExpired: false);
      _entries?.syncNotificationsAndAlerts();
    } finally {
      _suppressAutoSync = false;
    }
  }

  GoogleAccountProfile _mergeAccountInfo({
    GoogleAccountProfile? existing,
    required GoogleAccountProfile fresh,
  }) {
    final sameUser = existing != null &&
        existing.email.toLowerCase() == fresh.email.toLowerCase();
    if (!sameUser) return fresh;
    return existing.copyWith(
      id: fresh.id,
      email: fresh.email,
      displayName: fresh.displayName ?? existing.displayName,
      photoUrl: fresh.photoUrl ?? existing.photoUrl,
    );
  }

  Future<GoogleAccountProfile?> _loadCachedProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_profileKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return GoogleAccountProfile.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCachedProfile(GoogleAccountProfile? profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (profile == null) {
        await prefs.remove(_profileKey);
      } else {
        await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _categories?.setOnDataChanged(null);
    _entries?.setOnDataChanged(null);
    _investments?.setOnDataChanged(null);
    _wallets?.setOnDataChanged(null);
    _netWorth?.setOnDataChanged(null);
    _trash?.setOnDataChanged(null);
    _currency?.setOnDataChanged(null);
    _auth?.setOnSecurityChanged(null);
    super.dispose();
  }
}
