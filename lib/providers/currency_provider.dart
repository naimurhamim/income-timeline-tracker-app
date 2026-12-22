import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CurrencyProvider extends ChangeNotifier {
  static const _key = 'currency_code';
  static const _privacyKey = 'privacy_hide_balances_v1';

  static const List<Map<String, String>> currencies = [
    {
      'code': 'BDT',
      'symbol': '৳',
      'locale': 'en_IN',
      'label': 'Bangladeshi Taka',
      'name': 'Bangladeshi Taka (৳)',
    },
    {
      'code': 'USD',
      'symbol': '\$',
      'locale': 'en_US',
      'label': 'US Dollar',
      'name': 'US Dollar (\$)',
    },
    {
      'code': 'EUR',
      'symbol': '€',
      'locale': 'en_EU',
      'label': 'Euro',
      'name': 'Euro (€)',
    },
    {
      'code': 'GBP',
      'symbol': '£',
      'locale': 'en_GB',
      'label': 'British Pound',
      'name': 'British Pound (£)',
    },
    {
      'code': 'INR',
      'symbol': '₹',
      'locale': 'en_IN',
      'label': 'Indian Rupee',
      'name': 'Indian Rupee (₹)',
    },
    {
      'code': 'SAR',
      'symbol': 'SAR',
      'locale': 'en_US',
      'label': 'Saudi Riyal',
      'name': 'Saudi Riyal (SAR)',
    },
    {
      'code': 'AED',
      'symbol': 'AED',
      'locale': 'en_US',
      'label': 'UAE Dirham',
      'name': 'UAE Dirham (AED)',
    },
  ];

  String _code = 'BDT';
  bool _hideBalances = false;
  VoidCallback? _onDataChanged;

  CurrencyProvider() {
    init();
  }

  String get code => _code;
  bool get hideBalances => _hideBalances;

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  Map<String, String> get _current =>
      currencies.firstWhere((c) => c['code'] == _code,
          orElse: () => currencies.first);

  String get symbol => _current['symbol']!;
  String get locale => _current['locale']!;
  String get name => _current['name']!;

  String format(double amount, {int decimalDigits = 0}) {
    return NumberFormat.currency(
      locale: locale,
      symbol: symbol,
      decimalDigits: decimalDigits,
    ).format(amount);
  }

  String compact(double amount) {
    if (amount >= 100000) {
      return '$symbol${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '$symbol${(amount / 1000).toStringAsFixed(1)}K';
    }
    return '$symbol${amount.toStringAsFixed(0)}';
  }

  /// Formats [amount] for user-facing readouts, masking digits when
  /// Privacy Mode is active while keeping calculators/exports exact.
  String displayAmount(double amount, {int decimalDigits = 0}) {
    if (_hideBalances) return '$symbol•••••';
    return format(amount, decimalDigits: decimalDigits);
  }

  /// Compact display string that hides exact value when Privacy Mode is on.
  String displayCompact(double amount) {
    if (_hideBalances) return '$symbol•••';
    return compact(amount);
  }

  Future<void> toggleHideBalances() async {
    await setHideBalances(!_hideBalances);
  }

  Future<void> setHideBalances(bool value) async {
    if (_hideBalances == value) return;
    _hideBalances = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_privacyKey, value);
    } catch (_) {}
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      final savedHidden = prefs.getBool(_privacyKey);
      var changed = false;
      if (saved != null &&
          currencies.any((c) => c['code'] == saved) &&
          saved != _code) {
        _code = saved;
        changed = true;
      }
      if (savedHidden != null && savedHidden != _hideBalances) {
        _hideBalances = savedHidden;
        changed = true;
      }
      if (changed) {
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> applyRestoredCurrency(String code) async {
    if (!currencies.any((c) => c['code'] == code)) return;
    if (_code == code) return;
    await _apply(code);
  }

  Future<void> setCurrency(String code) async {
    if (_code == code || !currencies.any((c) => c['code'] == code)) return;
    await _apply(code);
    _onDataChanged?.call();
  }

  Future<void> _apply(String code) async {
    _code = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, code);
    } catch (_) {}
  }
}
