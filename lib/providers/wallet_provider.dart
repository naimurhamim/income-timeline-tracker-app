import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/wallet.dart';

/// Manages liquid cash & spending accounts (Bank, bKash, Nagad, Cash, custom).
class WalletProvider extends ChangeNotifier {
  WalletProvider() {
    DataStore.instance.addListener(_onRepositoryChanged);
  }

  DataRepository get _repo => DataStore.instance.repo;

  List<WalletModel> _wallets = [];
  bool _isLoading = false;
  String? _selectedTypeFilter;
  String _searchQuery = '';
  VoidCallback? _onDataChanged;

  List<WalletModel> get allWallets => _wallets;
  bool get isLoading => _isLoading;
  String? get selectedTypeFilter => _selectedTypeFilter;
  String get searchQuery => _searchQuery;

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  List<WalletModel> get filteredWallets {
    final filter = _selectedTypeFilter?.trim().toLowerCase();
    final query = _searchQuery.trim().toLowerCase();

    return _wallets.where((wallet) {
      if (filter != null &&
          filter.isNotEmpty &&
          wallet.type.trim().toLowerCase() != filter) {
        return false;
      }
      if (query.isNotEmpty) {
        final inTitle = wallet.title.toLowerCase().contains(query);
        final inType = wallet.type.toLowerCase().contains(query);
        final inNotes = wallet.notes?.toLowerCase().contains(query) ?? false;
        if (!inTitle && !inType && !inNotes) return false;
      }
      return true;
    }).toList();
  }

  double get totalCashBalance =>
      _wallets.fold(0.0, (sum, w) => sum + w.balance);

  double get filteredTotal =>
      filteredWallets.fold(0.0, (sum, w) => sum + w.balance);

  /// Total cash grouped by account type, sorted from largest to smallest.
  Map<String, double> get totalsByType {
    final grouped = <String, double>{};
    final labels = <String, String>{};
    for (final wallet in _wallets) {
      final key = wallet.type.trim().toLowerCase();
      final canonical =
          WalletModel.presetForType(wallet.type)?.name ?? wallet.type.trim();
      labels.putIfAbsent(key, () => canonical);
      grouped[key] = (grouped[key] ?? 0.0) + wallet.balance;
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) => grouped[b]!.compareTo(grouped[a]!));

    return {
      for (final key in sortedKeys) labels[key]!: grouped[key]!,
    };
  }

  /// Built-in types followed by any custom types used in existing cash accounts.
  List<WalletTypePreset> get allAvailableTypePresets {
    final presets = <WalletTypePreset>[...WalletModel.defaultTypes];
    final seen = presets.map((p) => p.name.trim().toLowerCase()).toSet();

    for (final wallet in _wallets) {
      final normalized = wallet.type.trim().toLowerCase();
      if (normalized.isEmpty || seen.contains(normalized)) continue;
      seen.add(normalized);
      presets.add(WalletTypePreset(
        name: wallet.type.trim(),
        icon: wallet.icon,
        color: wallet.color,
      ));
    }
    return presets;
  }

  void _onRepositoryChanged() {
    _selectedTypeFilter = null;
    _searchQuery = '';
    loadWallets(preferServer: true);
  }

  Future<void> loadWallets({bool preferServer = false}) async {
    final repo = _repo;
    _isLoading = true;
    notifyListeners();

    try {
      final loaded = await repo.getWallets();
      if (!identical(repo, DataStore.instance.repo)) return;
      _wallets = loaded;

      if (repo.isCloud && preferServer) {
        repo.getWallets(preferServer: true).then((fresh) {
          if (!identical(repo, DataStore.instance.repo)) return;
          _wallets = fresh;
          notifyListeners();
        }).catchError((Object e) {
          debugPrint('Background wallet refresh failed: $e');
        });
      }
    } catch (e) {
      debugPrint('Failed to load wallets: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addWallet(WalletModel wallet) async {
    await _repo.saveWallet(wallet);
    await loadWallets();
    _onDataChanged?.call();
  }

  Future<void> updateWallet(WalletModel wallet) async {
    await _repo.saveWallet(wallet);
    await loadWallets();
    _onDataChanged?.call();
  }

  Future<void> deleteWallet(String id) async {
    await _repo.deleteWallet(id);
    await loadWallets();
    _onDataChanged?.call();
  }

  void setTypeFilter(String? type) {
    final normalized = type?.trim();
    if (_selectedTypeFilter?.toLowerCase() == normalized?.toLowerCase()) {
      _selectedTypeFilter = null;
    } else {
      _selectedTypeFilter = normalized;
    }
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  @override
  void dispose() {
    DataStore.instance.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
