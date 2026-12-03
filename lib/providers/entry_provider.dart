import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/entry.dart';
import '../services/notification_service.dart';

class EntryProvider extends ChangeNotifier {
  EntryProvider() {
    DataStore.instance.addListener(_onRepositoryChanged);
  }

  DataRepository get _repo => DataStore.instance.repo;

  /// Every entry from storage, sorted by expected date.
  List<EntryModel> _all = [];

  List<EntryModel> _entries = [];
  List<EntryModel> _upcomingEntries = [];
  List<EntryModel> _receivedEntries = [];
  double _totalUpcoming = 0;
  double _totalReceived = 0;
  double _totalAll = 0;
  bool _isLoading = false;
  String? _searchQuery;
  String? _filterType;

  /// Called after the entry list changes (used to refresh in-app alerts).
  void Function(List<EntryModel> upcoming)? onEntriesChanged;
  VoidCallback? _onDataChanged;

  void setOnDataChanged(VoidCallback? callback) {
    _onDataChanged = callback;
  }

  // Getters
  List<EntryModel> get entries => _entries;
  List<EntryModel> get upcomingEntries => _upcomingEntries;
  List<EntryModel> get receivedEntries => _receivedEntries;
  double get totalUpcoming => _totalUpcoming;
  double get totalReceived => _totalReceived;
  double get totalAll => _totalAll;

  /// Unfiltered upcoming/received partitions used by global summary & dashboard metrics.
  List<EntryModel> get _allUpcoming =>
      _all.where((e) => !e.isReceived).toList();

  List<EntryModel> get _allReceived =>
      _all.where((e) => e.isReceived).toList();

  /// All upcoming entries ignoring search and filter.
  List<EntryModel> get allUpcoming => _allUpcoming;

  double get estimatedNext3MonthsTotal {
    final now = DateTime.now();
    final endDate = DateTime(now.year, now.month + 3, now.day, 23, 59, 59);
    double total = 0.0;
    
    for (var entry in _allUpcoming) {
      // Add non-recurring entries that fall within the window
      if (!entry.isRecurring) {
        if (entry.expectedDate.isBefore(endDate) || entry.expectedDate.isAtSameMomentAs(endDate)) {
          total += entry.amount;
        }
        continue;
      }
      
      // For recurring: add current expected date if within window
      if (entry.expectedDate.isBefore(endDate) || entry.expectedDate.isAtSameMomentAs(endDate)) {
        total += entry.amount;
      }
      
      // Then project future recurring occurrences
      if (entry.recurringType != null) {
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && (nextDate.isBefore(endDate) || nextDate.isAtSameMomentAs(endDate))) {
          total += entry.amount;
          final temp = entry.copyWith(expectedDate: nextDate);
          nextDate = temp.getNextRecurringDate();
        }
      }
    }
    return total;
  }

  double getEstimatedYearlyTotal(int year) {
    double yearlyReceived = _allReceived
        .where((e) => (e.receivedDate ?? e.expectedDate).year == year)
        .fold(0.0, (sum, e) => sum + e.amount);

    double projected = 0.0;
    for (var entry in _allUpcoming) {
      if (entry.expectedDate.year == year && !entry.isRecurring) {
        projected += entry.amount;
      } else if (entry.isRecurring && entry.recurringType != null) {
        // Add the current upcoming expected date if it falls in this year
        if (entry.expectedDate.year == year) {
          projected += entry.amount;
        }
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && nextDate.year <= year) {
          if (nextDate.year == year) {
            projected += entry.amount;
          }
          final temp = entry.copyWith(expectedDate: nextDate);
          nextDate = temp.getNextRecurringDate();
        }
      }
    }
    return yearlyReceived + projected;
  }

  double getYearlyReceived(int year) {
    return _allReceived
        .where((e) => (e.receivedDate ?? e.expectedDate).year == year)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  double get thisMonthRemaining {
    final now = DateTime.now();
    return _allUpcoming
        .where((e) =>
            e.expectedDate.isBefore(DateTime(now.year, now.month + 1, 1)))
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  double get thisMonthReceived {
    final now = DateTime.now();
    return _allReceived
        .where((e) =>
            (e.receivedDate ?? e.expectedDate).year == now.year &&
            (e.receivedDate ?? e.expectedDate).month == now.month)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  bool get isLoading => _isLoading;
  String? get searchQuery => _searchQuery;
  String? get filterType => _filterType;

  EntryModel? get nextUpcoming =>
      _upcomingEntries.isNotEmpty ? _upcomingEntries.first : null;

  EntryModel? getById(String id) {
    for (final e in _all) {
      if (e.id == id) return e;
    }
    return null;
  }

  void _onRepositoryChanged() {
    _searchQuery = null;
    _filterType = null;
    loadAll(preferServer: true);
  }

  Future<void> loadAll({bool preferServer = false}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final repo = _repo;
      _all = await repo.getEntries();
      _applyFilters();

      // For cloud storage: show cached data instantly, then refresh from
      // the server in the background.
      if (repo.isCloud && preferServer) {
        repo.getEntries(preferServer: true).then((fresh) {
          if (!identical(repo, _repo)) return;
          _all = fresh;
          _applyFilters();
          notifyListeners();
          _afterChange();
        }).catchError((Object e) {
          debugPrint('Background refresh failed: $e');
        });
      }
    } catch (e) {
      debugPrint('Failed to load entries: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Rebuilds the derived lists and totals from [_all] in memory.
  void _applyFilters() {
    final query = _searchQuery?.toLowerCase();
    bool matches(EntryModel e) {
      if (_filterType != null && _filterType!.isNotEmpty && e.type != _filterType) {
        return false;
      }
      if (query != null && query.isNotEmpty) {
        final inTitle = e.title.toLowerCase().contains(query);
        final inNotes = (e.notes ?? '').toLowerCase().contains(query);
        if (!inTitle && !inNotes) return false;
      }
      return true;
    }

    _entries = _all.where(matches).toList();
    _upcomingEntries = _entries.where((e) => !e.isReceived).toList();
    _receivedEntries = _entries.where((e) => e.isReceived).toList();

    _totalUpcoming = _all
        .where((e) => !e.isReceived)
        .fold(0.0, (sum, e) => sum + e.amount);
    _totalReceived = _all
        .where((e) => e.isReceived)
        .fold(0.0, (sum, e) => sum + e.amount);
    _totalAll = _all.fold(0.0, (sum, e) => sum + e.amount);
  }

  Future<void> addEntry(EntryModel entry) async {
    await _repo.saveEntry(entry);
    await _reloadAfterWrite();
  }

  Future<void> updateEntry(EntryModel entry) async {
    await _repo.saveEntry(entry);
    await _reloadAfterWrite();
  }

  Future<void> deleteEntry(String id) async {
    await _repo.deleteEntry(id);
    await _reloadAfterWrite();
  }

  Future<void> markReceived(String id) async {
    final entry = getById(id);
    if (entry == null) return;

    if (entry.isRecurring && entry.recurringType != null) {
      final nextDate = entry.getNextRecurringDate();

      // 1) Insert a received snapshot copy so it appears in the received list
      final receivedCopy = entry.copyWith(
        id: EntryModel.newId(), // new record
        isRecurring: false,
        recurringType: null,
        recurringEndDate: null,
        isReceived: true,
        receivedDate: DateTime.now(),
        parentId: entry.id, // link back to the recurring original
      );
      await _repo.saveEntry(receivedCopy);

      if (nextDate != null) {
        // 2a) Advance the recurring entry to its next cycle
        final advanced = entry.copyWith(
          expectedDate: nextDate,
          isReceived: false,
          receivedDate: null,
        );
        await _repo.saveEntry(advanced);
      } else {
        // 2b) No more future cycles — delete the recurring entry
        await _repo.deleteEntry(id);
      }
    } else {
      // Non-recurring: simply mark as received
      await _repo.saveEntry(entry.copyWith(
        isReceived: true,
        receivedDate: DateTime.now(),
      ));
    }

    await _reloadAfterWrite();
  }

  Future<void> markUnreceived(String id) async {
    final entry = getById(id);
    if (entry == null) return;

    if (entry.parentId != null) {
      // This is a received snapshot of a recurring entry.
      // Roll back the original recurring entry by one cycle.
      final parent = getById(entry.parentId!);
      if (parent != null) {
        final rolledBack = parent.copyWith(
          expectedDate: entry.expectedDate, // restore original due date
          isReceived: false,
          receivedDate: null,
        );
        await _repo.saveEntry(rolledBack);
      }
      // Delete the snapshot — don't just mark unreceived (avoids duplicate)
      await _repo.deleteEntry(id);
    } else {
      // Regular non-recurring entry: simply un-mark received
      await _repo.saveEntry(entry.copyWith(
        isReceived: false,
        receivedDate: null,
      ));
    }

    await _reloadAfterWrite();
  }

  Future<void> _reloadAfterWrite() async {
    try {
      _all = await _repo.getEntries();
    } catch (e) {
      debugPrint('Reload failed: $e');
    }
    _applyFilters();
    notifyListeners();
    _afterChange();
    _onDataChanged?.call();
  }

  void _afterChange() {
    _rescheduleNotifications();
    onEntriesChanged?.call(allUpcoming);
  }

  /// Re-schedules device alarms and refreshes in-app alerts from current SQLite entries.
  void syncNotificationsAndAlerts() {
    _afterChange();
  }

  void setSearchQuery(String? query) {
    _searchQuery = (query != null && query.isEmpty) ? null : query;
    _applyFilters();
    notifyListeners();
  }

  void setFilterType(String? type) {
    _filterType = type;
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = null;
    _filterType = null;
    _applyFilters();
    notifyListeners();
  }

  Map<String, double> getEstimatedAmountByType(int year) {
    final map = <String, double>{};

    // Include received entries for this year
    for (var entry in _allReceived) {
      final rDate = entry.receivedDate ?? entry.expectedDate;
      if (rDate.year == year) {
        map[entry.type] = (map[entry.type] ?? 0) + entry.amount;
      }
    }

    // Include upcoming entries for this year
    for (var entry in _allUpcoming) {
      if (entry.expectedDate.year == year && !entry.isRecurring) {
        map[entry.type] = (map[entry.type] ?? 0) + entry.amount;
      } else if (entry.isRecurring && entry.recurringType != null) {
        if (entry.expectedDate.year == year) {
          map[entry.type] = (map[entry.type] ?? 0) + entry.amount;
        }
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && nextDate.year <= year) {
          if (nextDate.year == year) {
            map[entry.type] = (map[entry.type] ?? 0) + entry.amount;
          }
          final temp = entry.copyWith(expectedDate: nextDate);
          nextDate = temp.getNextRecurringDate();
        }
      }
    }
    
    return map;
  }

  List<Map<String, dynamic>> getEstimatedMonthlySummary(int year) {
    final List<Map<String, dynamic>> results = [];
    for (int month = 1; month <= 12; month++) {
      double received = 0;
      double upcoming = 0;

      for (var entry in _all) {
        if (entry.isReceived) {
          final rDate = entry.receivedDate ?? entry.expectedDate;
          if (rDate.year == year && rDate.month == month) {
            received += entry.amount;
          }
        } else {
          if (entry.expectedDate.year == year && entry.expectedDate.month == month) {
            upcoming += entry.amount;
          }

          if (entry.isRecurring && entry.recurringType != null) {
            DateTime? nextDate = entry.getNextRecurringDate();
            while (nextDate != null && nextDate.year <= year) {
              if (nextDate.year == year && nextDate.month == month) {
                upcoming += entry.amount;
              }
              final temp = entry.copyWith(expectedDate: nextDate);
              nextDate = temp.getNextRecurringDate();
            }
          }
        }
      }

      results.add({
        'month': month,
        'received': received,
        'upcoming': upcoming,
      });
    }
    return results;
  }

  /// Reschedule all notifications in background
  void _rescheduleNotifications() {
    NotificationService()
        .scheduleAllEntryNotifications(allUpcoming)
        .catchError((e) => debugPrint('Notification reschedule error: $e'));
  }

  @override
  void dispose() {
    DataStore.instance.removeListener(_onRepositoryChanged);
    super.dispose();
  }
}
