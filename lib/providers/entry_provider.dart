import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../data/data_repository.dart';
import '../models/entry.dart';
import '../models/trash_item.dart';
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
  VoidCallback? onTrashChanged;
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

  /// All received entries ignoring search and filter.
  List<EntryModel> get allReceived => _allReceived;

  /// Every entry ignoring search and filter.
  List<EntryModel> get allEntries => List.unmodifiable(_all);

  double get estimatedNext3MonthsTotal =>
      estimatedNext3MonthsTotalFor(DateTime.now());

  double estimatedNext3MonthsTotalFor(DateTime now) {
    final startDate = DateTime(now.year, now.month, now.day);
    final clampedEnd = EntryModel.addMonthsClamped(startDate, 3);
    final endDate = DateTime(
      clampedEnd.year,
      clampedEnd.month,
      clampedEnd.day,
      23,
      59,
      59,
      999,
    );
    bool inWindow(DateTime d) =>
        !d.isBefore(startDate) && !d.isAfter(endDate);

    double total = 0.0;
    for (final entry in _allUpcoming) {
      if (!entry.isRecurring) {
        if (inWindow(entry.expectedDate)) {
          total += entry.amount;
        }
        continue;
      }

      if (inWindow(entry.expectedDate)) {
        total += entry.amount;
      }

      if (entry.recurringType != null) {
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && !nextDate.isAfter(endDate)) {
          if (!nextDate.isBefore(startDate)) {
            total += entry.amount;
          }
          final prev = nextDate;
          nextDate = entry.copyWith(expectedDate: nextDate).getNextRecurringDate();
          if (nextDate != null && !nextDate.isAfter(prev)) break;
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

  double get thisMonthRemaining => thisMonthRemainingFor(DateTime.now());

  double thisMonthRemainingFor(DateTime now) {
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonthStart = DateTime(now.year, now.month + 1, 1);
    bool inThisMonth(DateTime d) =>
        !d.isBefore(monthStart) && d.isBefore(nextMonthStart);

    double total = 0.0;
    for (final entry in _allUpcoming) {
      if (!entry.isRecurring) {
        if (inThisMonth(entry.expectedDate)) {
          total += entry.amount;
        }
        continue;
      }

      if (inThisMonth(entry.expectedDate)) {
        total += entry.amount;
      }

      if (entry.recurringType != null) {
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && nextDate.isBefore(nextMonthStart)) {
          if (!nextDate.isBefore(monthStart)) {
            total += entry.amount;
          }
          final prev = nextDate;
          nextDate = entry.copyWith(expectedDate: nextDate).getNextRecurringDate();
          if (nextDate != null && !nextDate.isAfter(prev)) break;
        }
      }
    }
    return total;
  }

  double get thisMonthReceived => thisMonthReceivedFor(DateTime.now());

  double thisMonthReceivedFor(DateTime now) {
    return _allReceived
        .where((e) {
          final rDate = e.receivedDate ?? e.expectedDate;
          return rDate.year == now.year && rDate.month == now.month;
        })
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  List<EntryModel> pastMonthsOverdueEntriesFor(DateTime now) {
    final monthStart = DateTime(now.year, now.month, 1);
    return _allUpcoming
        .where((e) => e.expectedDate.isBefore(monthStart))
        .toList();
  }

  double pastMonthsOverdueTotalFor(DateTime now) {
    return pastMonthsOverdueEntriesFor(now)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  List<EntryModel> get pastMonthsOverdueEntries =>
      pastMonthsOverdueEntriesFor(DateTime.now());

  double get pastMonthsOverdueTotal =>
      pastMonthsOverdueTotalFor(DateTime.now());

  int get pastMonthsOverdueCount => pastMonthsOverdueEntries.length;

  bool get isLoading => _isLoading;
  String? get searchQuery => _searchQuery;
  String? get filterType => _filterType;

  EntryModel? get nextUpcoming =>
      _allUpcoming.isNotEmpty ? _allUpcoming.first : null;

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

  Future<void> deleteEntry(String id, {bool moveToTrash = true}) async {
    if (moveToTrash) {
      final existing = getById(id);
      if (existing != null) {
        await _repo.saveTrashItem(
          TrashItem(
            itemType: TrashItem.typeEntry,
            originalId: existing.id,
            title: existing.title,
            subtitle:
                '${existing.type} · ${existing.isReceived ? 'Received' : 'Upcoming'}',
            amount: existing.amount,
            payloadJson: jsonEncode(existing.toMap()),
          ),
        );
      }
    }
    await _repo.deleteEntry(id);
    await _reloadAfterWrite();
    if (moveToTrash) {
      onTrashChanged?.call();
    }
  }

  Future<EntryModel?> markReceived(
    String id, {
    DateTime? receivedDate,
    double? actualAmount,
  }) async {
    final entry = getById(id);
    if (entry == null) return null;
    final effectiveReceivedDate = receivedDate ?? DateTime.now();
    final effectiveAmount = (actualAmount != null && actualAmount > 0)
        ? actualAmount
        : entry.amount;
    late final EntryModel savedReceived;

    if (entry.isRecurring && entry.recurringType != null) {
      final nextDate = entry.getNextRecurringDate();

      // 1) Insert a received snapshot copy so it appears in the received list
      savedReceived = entry.copyWith(
        id: EntryModel.newId(), // new record
        amount: effectiveAmount,
        isRecurring: false,
        recurringType: null,
        recurringEndDate: null,
        isReceived: true,
        receivedDate: effectiveReceivedDate,
        parentId: entry.id, // link back to the recurring original
      );
      await _repo.saveEntry(savedReceived);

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
      savedReceived = entry.copyWith(
        amount: effectiveAmount,
        isReceived: true,
        receivedDate: effectiveReceivedDate,
      );
      await _repo.saveEntry(savedReceived);
    }

    await _reloadAfterWrite();
    return savedReceived;
  }

  Future<void> markUnreceived(String id) async {
    final entry = getById(id);
    if (entry == null) return;

    if (entry.parentId != null) {
      // This is a received snapshot of a recurring entry.
      // Roll back the original recurring entry by one cycle if it still exists.
      final parent = getById(entry.parentId!);
      if (parent != null) {
        final rolledBack = parent.copyWith(
          expectedDate: entry.expectedDate, // restore original due date
          isReceived: false,
          receivedDate: null,
        );
        await _repo.saveEntry(rolledBack);
        // Delete the snapshot — don't just mark unreceived (avoids duplicate)
        await _repo.deleteEntry(id);
      } else {
        // Recurring parent was auto-deleted after reaching recurringEndDate;
        // restore this snapshot as an unreceived entry instead of deleting it.
        await _repo.saveEntry(entry.copyWith(
          isReceived: false,
          receivedDate: null,
          parentId: null,
        ));
      }
    } else {
      // Regular non-recurring entry: simply un-mark received
      await _repo.saveEntry(entry.copyWith(
        isReceived: false,
        receivedDate: null,
      ));
    }

    await _reloadAfterWrite();
  }

  /// Total received earnings attributed to [investmentId].
  double totalEarnedForInvestment(String investmentId) {
    return _allReceived
        .where((e) => e.linkedInvestmentId == investmentId)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  /// All income entries (upcoming and received) linked to [investmentId].
  List<EntryModel> entriesForInvestment(String investmentId) {
    return _all
        .where((e) => e.linkedInvestmentId == investmentId)
        .toList();
  }

  /// Upcoming income entries linked to [investmentId].
  List<EntryModel> upcomingEntriesForInvestment(String investmentId) {
    return _allUpcoming
        .where((e) => e.linkedInvestmentId == investmentId)
        .toList();
  }

  /// Removes upcoming scheduled payouts linked to [investmentId] while
  /// preserving all already-received historical records.
  Future<void> deleteUpcomingEntriesForInvestment(
    String investmentId, {
    bool moveToTrash = true,
  }) async {
    final toRemove = upcomingEntriesForInvestment(investmentId);
    if (toRemove.isEmpty) return;
    for (final entry in toRemove) {
      if (moveToTrash) {
        await _repo.saveTrashItem(
          TrashItem(
            itemType: TrashItem.typeEntry,
            originalId: entry.id,
            title: entry.title,
            subtitle: '${entry.type} · Upcoming',
            amount: entry.amount,
            payloadJson: jsonEncode(entry.toMap()),
          ),
        );
      }
      await _repo.deleteEntry(entry.id);
    }
    await _reloadAfterWrite();
    if (moveToTrash) {
      onTrashChanged?.call();
    }
  }

  /// Updates the recurring expiry date of upcoming scheduled income entries
  /// linked to [investmentId] when renewing a matured investment.
  Future<int> extendLinkedRecurringEndDate(
    String investmentId,
    DateTime newEndDate,
  ) async {
    var updated = 0;
    for (final entry in _allUpcoming) {
      if (entry.linkedInvestmentId != investmentId || !entry.isRecurring) {
        continue;
      }
      await _repo.saveEntry(
        entry.copyWith(
          recurringEndDate: newEndDate,
          updatedAt: DateTime.now(),
        ),
      );
      updated++;
    }
    if (updated > 0) {
      await _reloadAfterWrite();
    }
    return updated;
  }

  /// Entries occurring on calendar [date], including recurring projections in
  /// that month for non-received schedules.
  List<EntryModel> entriesOnDate(DateTime date) {
    final targetDay = DateTime(date.year, date.month, date.day);
    final matches = <EntryModel>[];

    for (final entry in _all) {
      if (entry.isReceived) {
        final r = entry.receivedDate ?? entry.expectedDate;
        if (r.year == targetDay.year &&
            r.month == targetDay.month &&
            r.day == targetDay.day) {
          matches.add(entry);
        }
        continue;
      }

      if (entry.expectedDate.year == targetDay.year &&
          entry.expectedDate.month == targetDay.month &&
          entry.expectedDate.day == targetDay.day) {
        matches.add(entry);
        continue;
      }

      if (entry.isRecurring && entry.recurringType != null) {
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null &&
            DateTime(nextDate.year, nextDate.month, nextDate.day)
                .compareTo(targetDay) <=
                0) {
          if (nextDate.year == targetDay.year &&
              nextDate.month == targetDay.month &&
              nextDate.day == targetDay.day) {
            matches.add(entry);
            break;
          }
          final prev = nextDate;
          nextDate =
              entry.copyWith(expectedDate: nextDate).getNextRecurringDate();
          if (nextDate != null && !nextDate.isAfter(prev)) break;
        }
      }
    }
    return matches;
  }

  /// Day numbers (1..31) in [year]/[month] that have at least one payout.
  Set<int> payoutDaysInMonth(int year, int month) {
    final days = <int>{};
    final nextMonthStart = DateTime(year, month + 1, 1);

    for (final entry in _all) {
      if (entry.isReceived) {
        final r = entry.receivedDate ?? entry.expectedDate;
        if (r.year == year && r.month == month) {
          days.add(r.day);
        }
        continue;
      }

      if (entry.expectedDate.year == year && entry.expectedDate.month == month) {
        days.add(entry.expectedDate.day);
      }

      if (entry.isRecurring && entry.recurringType != null) {
        DateTime? nextDate = entry.getNextRecurringDate();
        while (nextDate != null && nextDate.isBefore(nextMonthStart)) {
          if (nextDate.year == year && nextDate.month == month) {
            days.add(nextDate.day);
          }
          final prev = nextDate;
          nextDate =
              entry.copyWith(expectedDate: nextDate).getNextRecurringDate();
          if (nextDate != null && !nextDate.isAfter(prev)) break;
        }
      }
    }
    return days;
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
