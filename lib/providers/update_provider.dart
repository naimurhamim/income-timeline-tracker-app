import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';

/// Coordinates silent app-launch GitHub release checks, one-time update
/// notifications, and the launch popup prompt.
class UpdateProvider extends ChangeNotifier {
  UpdateProvider({
    NotificationService? notifications,
    http.Client? httpClient,
    String? currentVersionOverride,
  })  : _notifications = notifications ?? NotificationService(),
        _httpClient = httpClient,
        _currentVersionOverride = currentVersionOverride;

  static const String _lastNotifiedVersionKey =
      'last_notified_update_version_v1';

  final NotificationService _notifications;
  final http.Client? _httpClient;
  final String? _currentVersionOverride;

  AppUpdateInfo? _availableUpdate;
  bool _showTopBanner = false;
  bool _launchPopupShown = false;
  bool _checking = false;
  bool _hasChecked = false;
  bool _disposed = false;

  AppUpdateInfo? get availableUpdate => _availableUpdate;
  bool get hasUpdate => _availableUpdate != null;
  bool get showTopBanner => _showTopBanner && _availableUpdate != null;
  bool get shouldShowLaunchPopup =>
      _availableUpdate != null && !_launchPopupShown;
  bool get isChecking => _checking;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Checks GitHub Releases once in the background and alerts once per version.
  Future<void> checkSilently({bool force = false}) async {
    if (_checking || (_hasChecked && !force) || _disposed) return;
    _checking = true;
    _hasChecked = true;

    try {
      final info = await UpdateService.fetchLatestUpdate(
        client: _httpClient,
        currentVersionOverride: _currentVersionOverride,
      );
      if (_disposed) return;

      if (info == null) {
        final hadUpdate = _availableUpdate != null || _showTopBanner;
        _availableUpdate = null;
        _showTopBanner = false;
        await _notifications.cancelUpdateNotification();
        if (hadUpdate) _safeNotify();
        return;
      }

      final previousVersion = _availableUpdate?.latestVersion;
      _availableUpdate = info;
      _showTopBanner = true;
      if (previousVersion != info.latestVersion) {
        _launchPopupShown = false;
      }
      _safeNotify();

      try {
        final prefs = await SharedPreferences.getInstance();
        if (_disposed) return;
        final lastNotified = prefs.getString(_lastNotifiedVersionKey);
        if (lastNotified != info.latestVersion) {
          await prefs.setString(_lastNotifiedVersionKey, info.latestVersion);
          await _notifications.showUpdateNotification(
            latestVersion: info.latestVersion,
          );
        }
      } catch (_) {}
    } finally {
      _checking = false;
    }
  }

  void recordFoundUpdate(AppUpdateInfo info) {
    _availableUpdate = info;
    _showTopBanner = true;
    _launchPopupShown = true;
    _safeNotify();
  }

  void markLaunchPopupShown() {
    if (_launchPopupShown) return;
    _launchPopupShown = true;
    _safeNotify();
  }

  void dismissTopBanner() {
    if (!_showTopBanner) return;
    _showTopBanner = false;
    _safeNotify();
  }

  void markUpToDate() {
    if (_availableUpdate == null && !_showTopBanner) return;
    _availableUpdate = null;
    _showTopBanner = false;
    unawaited(_notifications.cancelUpdateNotification());
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
