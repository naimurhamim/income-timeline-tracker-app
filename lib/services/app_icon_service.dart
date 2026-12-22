import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../theme/glass_tokens.dart';

/// Synchronizes Android launcher icon `<activity-alias>` components with the
/// user's selected [AppThemeStyle] when the app moves to the background.
class AppIconService {
  AppIconService._();

  static final AppIconService instance = AppIconService._();

  static const MethodChannel _channel = MethodChannel(
    'com.naim.money_tracker/app_icon',
  );

  static const String aliasForest = 'LauncherForest';
  static const String aliasMonochrome = 'LauncherMonochrome';
  static const String aliasGold = 'LauncherGold';

  String? _pendingAlias;
  String? _appliedAlias;
  bool _applying = false;

  /// Returns the pending launcher alias awaiting background application, if any.
  @visibleForTesting
  String? get pendingAlias => _pendingAlias;

  /// Returns the last launcher alias confirmed applied during this session.
  @visibleForTesting
  String? get appliedAlias => _appliedAlias;

  /// Resets in-memory state between unit/widget tests.
  @visibleForTesting
  void resetForTesting() {
    _pendingAlias = null;
    _appliedAlias = null;
    _applying = false;
  }

  /// Maps an [AppThemeStyle] to its Android manifest `<activity-alias>` name.
  static String aliasForStyle(AppThemeStyle style) {
    switch (style) {
      case AppThemeStyle.forestGlass:
        return aliasForest;
      case AppThemeStyle.monochrome:
        return aliasMonochrome;
      case AppThemeStyle.goldSilver:
        return aliasGold;
    }
  }

  /// Queues the matching launcher alias for [style] to be applied on pause.
  void queueForTheme(AppThemeStyle style) {
    final target = aliasForStyle(style);
    if (_appliedAlias == target) {
      _pendingAlias = null;
      return;
    }
    _pendingAlias = target;
  }

  /// Applies any queued launcher icon change on Android without killing the app.
  Future<bool> applyPendingIfNeeded() async {
    final target = _pendingAlias;
    if (target == null || _applying) return false;
    if (_appliedAlias == target) {
      _pendingAlias = null;
      return false;
    }

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _appliedAlias = target;
      _pendingAlias = null;
      return false;
    }

    _applying = true;
    try {
      // Query active alias first so repeated launches do not rewrite PackageManager.
      if (_appliedAlias == null) {
        final active = await _channel.invokeMethod<String>(
          'getActiveLauncherAlias',
        );
        if (active == target) {
          _appliedAlias = target;
          if (_pendingAlias == target) {
            _pendingAlias = null;
          }
          return false;
        }
      }

      final ok = await _channel.invokeMethod<bool>(
        'setLauncherAlias',
        <String, dynamic>{'alias': target},
      );
      if (ok == true) {
        _appliedAlias = target;
        if (_pendingAlias == target) {
          _pendingAlias = null;
        }
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _applying = false;
    }
  }
}
