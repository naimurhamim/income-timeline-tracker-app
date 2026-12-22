import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/net_worth_snapshot.dart';

/// Tracks monthly `Investments + Cash` net worth snapshots automatically
/// whenever balances change so users can monitor long-term growth.
class NetWorthProvider extends ChangeNotifier {
  NetWorthProvider() {
    DataStore.instance.addListener(_onRepositoryChanged);
  }

  DataRepository get _repo => DataStore.instance.repo;

  List<NetWorthSnapshot> _snapshots = [];
  bool _isLoading = false;
  VoidCallback? _onDataChanged;

  List<NetWorthSnapshot> get allSnapshots => List.unmodifiable(_snapshots);
  bool get isLoading => _isLoading;

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  void _onRepositoryChanged() {
    loadSnapshots(preferServer: true);
  }

  Future<void> loadSnapshots({bool preferServer = false}) async {
    final repo = _repo;
    _isLoading = true;
    notifyListeners();

    try {
      final loaded = await repo.getNetWorthSnapshots();
      if (!identical(repo, DataStore.instance.repo)) return;
      _snapshots = _sorted(loaded);

      if (repo.isCloud && preferServer) {
        repo.getNetWorthSnapshots(preferServer: true).then((fresh) {
          if (!identical(repo, DataStore.instance.repo)) return;
          _snapshots = _sorted(fresh);
          notifyListeners();
        }).catchError((Object e) {
          debugPrint('Background net worth refresh failed: $e');
        });
      }
    } catch (e) {
      debugPrint('Failed to load net worth snapshots: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Captures or updates the snapshot for [now]'s month (`YYYY-MM`).
  /// Skips persisting an all-zero snapshot when no history exists yet.
  Future<void> captureSnapshot({
    required double totalInvested,
    required double totalCash,
    DateTime? now,
    bool notifySync = true,
  }) async {
    final effectiveNow = now ?? DateTime.now();
    final key = NetWorthSnapshot.monthKeyFor(effectiveNow);
    final existingIdx = _snapshots.indexWhere((s) => s.monthKey == key);

    if (existingIdx < 0 && totalInvested <= 0 && totalCash <= 0) {
      return;
    }

    if (existingIdx >= 0) {
      final existing = _snapshots[existingIdx];
      if ((existing.totalInvested - totalInvested).abs() < 0.01 &&
          (existing.totalCash - totalCash).abs() < 0.01) {
        return;
      }
    }

    final snapshot = NetWorthSnapshot(
      monthKey: key,
      totalInvested: totalInvested < 0 ? 0 : totalInvested,
      totalCash: totalCash < 0 ? 0 : totalCash,
      updatedAt: effectiveNow,
    );

    await _repo.saveNetWorthSnapshot(snapshot);
    final updated = List<NetWorthSnapshot>.from(_snapshots);
    if (existingIdx >= 0) {
      updated[existingIdx] = snapshot;
    } else {
      updated.add(snapshot);
    }
    _snapshots = _sorted(updated);
    notifyListeners();
    if (notifySync) {
      _onDataChanged?.call();
    }
  }

  List<NetWorthSnapshot> recentSnapshots({int maxMonths = 12}) {
    if (_snapshots.length <= maxMonths) return List.unmodifiable(_snapshots);
    return List.unmodifiable(_snapshots.sublist(_snapshots.length - maxMonths));
  }

  /// Change in total net worth compared to the previous recorded month.
  double? get deltaFromPreviousMonth {
    if (_snapshots.length < 2) return null;
    final current = _snapshots.last;
    final prev = _snapshots[_snapshots.length - 2];
    return current.totalAssets - prev.totalAssets;
  }

  /// Percentage change compared to the previous recorded month (null if base <= 0).
  double? get percentFromPreviousMonth {
    if (_snapshots.length < 2) return null;
    final prev = _snapshots[_snapshots.length - 2];
    if (prev.totalAssets <= 0) return null;
    final current = _snapshots.last;
    return ((current.totalAssets - prev.totalAssets) / prev.totalAssets) * 100.0;
  }

  static List<NetWorthSnapshot> _sorted(List<NetWorthSnapshot> input) {
    final copy = List<NetWorthSnapshot>.from(input);
    copy.sort((a, b) => a.monthKey.compareTo(b.monthKey));
    return copy;
  }

  @override
  void dispose() {
    DataStore.instance.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
