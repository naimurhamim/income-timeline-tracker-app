import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../providers/category_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/entry_list_tile.dart';
import '../widgets/glass_surface.dart';
import '../widgets/income_mini_calendar.dart';
import '../widgets/mark_received_dialog.dart';
import 'add_entry_screen.dart';
import 'entry_detail_screen.dart';

class EntriesScreen extends StatefulWidget {
  const EntriesScreen({super.key});

  @override
  State<EntriesScreen> createState() => EntriesScreenState();
}

class EntriesScreenState extends State<EntriesScreen>
    with SingleTickerProviderStateMixin {
  final _filterButtonKey = GlobalKey();
  late TabController _tabController;
  final _searchController = TextEditingController();
  bool _isSearching = false;
  bool _showCalendar = false;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedCalendarDate;

  List<InvestmentModel> _maybeWatchInvestments(BuildContext context) {
    try {
      return context.watch<InvestmentProvider>().allInvestments;
    } catch (_) {
      return const <InvestmentModel>[];
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (!_tabController.indexIsChanging && mounted) setState(() {});
      });
  }

  void switchToTab(int index) {
    if (index >= 0 && index < 2) {
      _tabController.animateTo(index);
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final entryProvider = context.watch<EntryProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final currency = context.watch<CurrencyProvider>();
    final investments = _maybeWatchInvestments(context);
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;

    final payoutDays = entryProvider.payoutDaysInMonth(
      _focusedMonth.year,
      _focusedMonth.month,
    );
    final maturityDays = <int>{
      for (final inv in investments)
        if (inv.validityDate != null &&
            inv.validityDate!.year == _focusedMonth.year &&
            inv.validityDate!.month == _focusedMonth.month)
          inv.validityDate!.day,
    };
    final List<EntryModel> upcomingSource;
    final List<EntryModel> receivedSource;
    final List<InvestmentModel> maturingOnSelectedDay;
    if (_selectedCalendarDate != null) {
      final d = _selectedCalendarDate!;
      final onDay = entryProvider.entriesOnDate(d);
      upcomingSource = onDay.where((e) => !e.isReceived).toList();
      receivedSource = onDay.where((e) => e.isReceived).toList();
      maturingOnSelectedDay = investments
          .where((inv) =>
              inv.validityDate != null &&
              inv.validityDate!.year == d.year &&
              inv.validityDate!.month == d.month &&
              inv.validityDate!.day == d.day)
          .toList();
    } else {
      upcomingSource = entryProvider.upcomingEntries;
      receivedSource = entryProvider.receivedEntries;
      maturingOnSelectedDay = const <InvestmentModel>[];
    }

    final yearlyEst = entryProvider.getEstimatedYearlyTotal(DateTime.now().year);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: Column(
              children: [
                // ─── Top Header ───
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _isSearching
                            ? GlassContainer(
                                borderRadius: AppRadius.pill,
                                blur: 0,
                                elevated: true,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: _searchController,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    hintText: 'Search income...',
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  onChanged: entryProvider.setSearchQuery,
                                ),
                              )
                            : Text(
                                'Income',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GlassCircleButton(
                        key: const Key('entries_calendar_toggle'),
                        icon: Icons.calendar_today_rounded,
                        iconColor: _showCalendar ? g.primary : g.textPrimary,
                        tooltip:
                            _showCalendar ? 'Hide calendar' : 'Show calendar',
                        size: 42,
                        onTap: () => setState(() {
                          _showCalendar = !_showCalendar;
                          if (!_showCalendar) {
                            _selectedCalendarDate = null;
                          }
                        }),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      GlassCircleButton(
                        icon: _isSearching
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        tooltip: _isSearching ? 'Close search' : 'Search income',
                        size: 42,
                        onTap: () {
                          setState(() {
                            _isSearching = !_isSearching;
                            if (!_isSearching) {
                              _searchController.clear();
                              entryProvider.setSearchQuery(null);
                            }
                          });
                        },
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Tooltip(
                        message: 'Filter by type',
                        child: GlassContainer(
                          key: const Key('entries_filter_button'),
                          borderRadius: AppRadius.pill,
                          blur: 0,
                          elevated: true,
                          borderColor: entryProvider.filterType != null
                              ? g.primary
                              : g.glassBorder,
                          onTap: () => _showFilterPopup(
                            context,
                            entryProvider: entryProvider,
                            categoryProvider: categoryProvider,
                          ),
                          child: SizedBox(
                            key: _filterButtonKey,
                            width: 42,
                            height: 42,
                            child: Icon(
                              Icons.filter_list_rounded,
                              size: AppIconSize.md,
                              color: entryProvider.filterType != null
                                  ? g.primary
                                  : g.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ─── Sliding Segmented Tabs ───
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: SlidingSegmentedPill(
                    indicatorKey: const Key('entries_segment_indicator'),
                    selectedIndex: _tabController.index,
                    onSelected: switchToTab,
                    items: [
                      (
                        label:
                            'Upcoming (${entryProvider.upcomingEntries.length})',
                        icon: Icons.schedule_rounded,
                      ),
                      (
                        label:
                            'Received (${entryProvider.receivedEntries.length})',
                        icon: Icons.check_circle_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: !_showCalendar
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.sm,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              IncomeMiniCalendar(
                                focusedMonth: _focusedMonth,
                                payoutDays: payoutDays,
                                maturityDays: maturityDays,
                                selectedDate: _selectedCalendarDate,
                                onMonthChanged: (m) =>
                                    setState(() => _focusedMonth = m),
                                onSelectDate: (d) =>
                                    setState(() => _selectedCalendarDate = d),
                              ),
                              if (maturingOnSelectedDay.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final inv in maturingOnSelectedDay)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: g.warning.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                          border: Border.all(
                                            color: g.warning
                                                .withValues(alpha: 0.4),
                                          ),
                                        ),
                                        child: Text(
                                          'Maturity: ${inv.title}',
                                          style: AppTheme.font(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: g.warning,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                ),

                // ─── Tab View ───
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildEntryList(
                        upcomingSource,
                        entryProvider,
                        currency,
                        theme,
                        wide: wide,
                        yearlyEst: yearlyEst,
                      ),
                      _buildEntryList(
                        receivedSource,
                        entryProvider,
                        currency,
                        theme,
                        wide: wide,
                        yearlyEst: yearlyEst,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryList(
    List<EntryModel> entries,
    EntryProvider provider,
    CurrencyProvider currency,
    ThemeData theme, {
    required bool wide,
    required double yearlyEst,
  }) {
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: GlassContainer(
            borderRadius: AppRadius.lg,
            blur: 0,
            elevated: true,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inbox_rounded,
                  size: 48,
                  color: g.textSecondary.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                Text(
                  'No income records found',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: g.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (provider.filterType != null) ...[
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () => provider.setFilterType(null),
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                    label: Text('Clear "${provider.filterType}" filter'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final currencyFormat = NumberFormat.currency(
      locale: currency.locale,
      symbol: currency.symbol,
      decimalDigits: 0,
    );
    final totalAmount = entries.fold(0.0, (sum, e) => sum + e.amount);

    return ListView.builder(
      padding: EdgeInsets.only(
        top: 4,
        bottom: wide
            ? AppSpacing.xl
            : AppLayout.navBottomClearance(context, extra: 20),
      ),
      itemCount: entries.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isSearching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    2,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: GlassContainer(
                    borderRadius: AppRadius.lg,
                    blur: 0,
                    elevated: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _StatBox(
                            label: 'Est. Yearly',
                            value: currency.displayCompact(yearlyEst),
                          ),
                        ),
                        Container(width: 1, height: 24, color: g.border),
                        Expanded(
                          child: _StatBox(
                            label: 'Next 3 Months',
                            value: currency.displayCompact(
                                provider.estimatedNext3MonthsTotal),
                          ),
                        ),
                        Container(width: 1, height: 24, color: g.border),
                        Expanded(
                          child: _StatBox(
                            label: 'Monthly Avg',
                            value: currency.displayCompact(yearlyEst / 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    if (provider.filterType != null)
                      InkWell(
                        onTap: () => provider.setFilterType(null),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: g.primarySoft,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                provider.filterType!,
                                style: AppTheme.font(
                                  color: g.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.close_rounded,
                                  size: 14, color: g.primary),
                            ],
                          ),
                        ),
                      )
                    else
                      Text(
                        'List',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: g.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: g.primarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: g.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        currency.hideBalances
                            ? 'Total ${currency.symbol}•••••'
                            : 'Total ${currencyFormat.format(totalAmount)}',
                        style: AppTheme.font(
                          color: g.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ).animate().fade(duration: 240.ms),
              ),
            ],
          );
        }

        final entry = entries[index - 1];
        return Slidable(
          key: ValueKey(entry.id),
          startActionPane: ActionPane(
            motion: const BehindMotion(),
            children: [
              SlidableAction(
                onPressed: (_) {
                  if (entry.isReceived) {
                    showUndoReceivedDialog(
                      context,
                      entryProvider: provider,
                      entry: entry,
                    );
                  } else {
                    showMarkReceivedDialog(
                      context,
                      provider: provider,
                      entry: entry,
                    );
                  }
                },
                backgroundColor:
                    g.isMinimal ? g.primary : AppColors.success,
                foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
                icon: entry.isReceived
                    ? Icons.undo_rounded
                    : Icons.check_rounded,
                label: entry.isReceived ? 'Undo' : 'Received',
                borderRadius: BorderRadius.circular(14),
              ),
            ],
          ),
          endActionPane: ActionPane(
            motion: const BehindMotion(),
            children: [
              SlidableAction(
                onPressed: (_) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddEntryScreen(editEntry: entry),
                    ),
                  );
                },
                backgroundColor: g.isMinimal
                    ? (isDark
                        ? const Color(0xFF3F3F46)
                        : const Color(0xFF52525B))
                    : AppColors.info,
                foregroundColor: Colors.white,
                icon: Icons.edit_rounded,
                label: 'Edit',
                borderRadius: BorderRadius.circular(14),
              ),
              SlidableAction(
                onPressed: (_) => _confirmDelete(provider, entry.id),
                backgroundColor: g.isMinimal
                    ? (isDark
                        ? const Color(0xFF27272A)
                        : const Color(0xFF18181B))
                    : AppColors.error,
                foregroundColor: Colors.white,
                icon: Icons.delete_rounded,
                label: 'Delete',
                borderRadius: BorderRadius.circular(14),
              ),
            ],
          ),
          child: EntryListTile(
            entry: entry,
            onTap: () => showEntryDetailDialog(
              context,
              entryId: entry.id,
            ),
            onMarkReceived: () {
              if (!entry.isReceived) {
                showMarkReceivedDialog(
                  context,
                  provider: provider,
                  entry: entry,
                );
              }
            },
          ),
        );
      },
    );
  }

  void _showFilterPopup(
    BuildContext context, {
    required EntryProvider entryProvider,
    required CategoryProvider categoryProvider,
  }) {
    final anchorRect = rectFromKey(_filterButtonKey);
    final screenSize = MediaQuery.sizeOf(context);
    final top = (anchorRect?.bottom ?? 96) + 8;
    final right = anchorRect != null
        ? (screenSize.width - anchorRect.right).clamp(12.0, screenSize.width)
        : 20.0;
    final selectedFilter = entryProvider.filterType;
    final options = <({String? value, String label})>[
      (value: null, label: 'All Types'),
      for (final cat in categoryProvider.categories)
        (value: cat.name, label: cat.name),
    ];

    showAppAnchoredPopup<void>(
      context: context,
      scaleAlignment: Alignment.topRight,
      builder: (popupCtx) {
        final g = popupCtx.glass;
        return Stack(
          children: [
            Positioned(
              top: top,
              right: right,
              child: Material(
                type: MaterialType.transparency,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 196,
                    maxWidth: 260,
                    maxHeight: 340,
                  ),
                  child: Container(
                    key: const Key('entries_filter_popup'),
                    decoration: BoxDecoration(
                      color: g.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: g.glassBorder),
                      boxShadow: [
                        BoxShadow(
                          color: g.glassShadow,
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final opt in options)
                              Builder(
                                builder: (_) {
                                  final isSelected =
                                      selectedFilter == opt.value;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.md,
                                        ),
                                        onTap: () {
                                          entryProvider
                                              .setFilterType(opt.value);
                                          Navigator.pop(popupCtx);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? g.primarySoft
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.md,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  opt.label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTheme.font(
                                                    fontSize: 13.5,
                                                    fontWeight: isSelected
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: isSelected
                                                        ? g.primary
                                                        : g.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (isSelected) ...[
                                                const SizedBox(width: 8),
                                                Icon(
                                                  Icons.check_circle_rounded,
                                                  size: 17,
                                                  color: g.primary,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _confirmDelete(EntryProvider provider, String id) {
    final g = context.glass;
    showAppAnimatedDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Move Entry to Trash?'),
        content: const Text(
          'You can restore this entry from Settings -> Trash within 30 days.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteEntry(id);
              showAppToast(context, 'Moved to Trash');
            },
            style: FilledButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : AppColors.error,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(color: g.textSecondary),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: g.textPrimary,
          ),
        ),
      ],
    );
  }
}
