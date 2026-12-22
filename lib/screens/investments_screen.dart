import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/investment.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/bouncy_tap.dart';
import '../widgets/calculator_keyboard.dart';
import '../widgets/finance_charts.dart';
import '../widgets/glass_surface.dart';
import '../widgets/matured_investment_dialog.dart';
import '../widgets/privacy_eye_icon.dart';
import '../widgets/wallet_transfer_and_history.dart';
import 'add_investment_screen.dart';
import 'add_wallet_screen.dart';

class _TypeSummaryItem {
  final String name;
  final IconData icon;
  final Color color;

  const _TypeSummaryItem({
    required this.name,
    required this.icon,
    required this.color,
  });
}

class InvestmentsScreen extends StatefulWidget {
  const InvestmentsScreen({super.key});

  @override
  State<InvestmentsScreen> createState() => InvestmentsScreenState();
}

class InvestmentsScreenState extends State<InvestmentsScreen> {
  final _searchController = TextEditingController();
  int _activeTab = 0; // 0 = Investments, 1 = Cash
  bool _isSearching = false;
  bool _showAllocationChart = false;

  int get activeTab => _activeTab;

  void switchToTab(int index) {
    if (index < 0 || index > 1 || _activeTab == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _activeTab = index;
    });
    if (_isSearching) {
      final invProvider = context.read<InvestmentProvider>();
      final walletProvider = context.read<WalletProvider>();
      final query = _searchController.text;
      if (index == 0) {
        invProvider.setSearchQuery(query);
        walletProvider.setSearchQuery('');
      } else {
        walletProvider.setSearchQuery(query);
        invProvider.setSearchQuery('');
      }
    }
  }

  void openAddForCurrentTab({
    Rect? originRect,
    Color? bubbleColor,
    Color? originIconColor,
  }) {
    if (_activeTab == 1) {
      _openAddWalletScreen(
        originRect: originRect,
        bubbleColor: bubbleColor,
        originIconColor: originIconColor,
      );
    } else {
      _openAddInvestmentScreen(
        originRect: originRect,
        bubbleColor: bubbleColor,
        originIconColor: originIconColor,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _quickEditAmount({
    required BuildContext context,
    required String title,
    required double currentAmount,
    required CurrencyProvider currency,
    required Future<void> Function(double newAmount) onSave,
  }) async {
    final newAmount = await showCalculatorKeyboard(
      context,
      initialValue: currentAmount > 0 ? currentAmount : null,
      title: title,
      currencySymbol: currency.symbol,
      formatAmount: (v) => formatInvestmentAmount(currency, v),
    );
    if (newAmount == null || !context.mounted) return;
    if ((newAmount - currentAmount).abs() < 0.01) return;

    final confirmed = await showAmountVerificationDialog(
      context,
      title: title,
      oldAmount: currentAmount,
      newAmount: newAmount,
      currency: currency,
    );
    if (!confirmed || !context.mounted) return;

    await onSave(newAmount);
    if (!context.mounted) return;
    showAmountUpdatedSnackBar(
      context,
      title: title,
      oldAmount: currentAmount,
      newAmount: newAmount,
      currency: currency,
    );
  }

  Future<void> _confirmDelete({
    required BuildContext context,
    required String dialogTitle,
    required String message,
    required String itemTitle,
    required Future<void> Function() onDelete,
  }) async {
    final g = context.glass;
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: Text(dialogTitle),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : AppColors.error,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await onDelete();
    if (!context.mounted) return;
    showAppToast(context, 'Moved "$itemTitle" to Trash');
  }

  void _openAddInvestmentScreen({
    InvestmentModel? edit,
    Rect? originRect,
    Color? bubbleColor,
    Color? originIconColor,
  }) {
    final route = originRect != null && edit == null
        ? BubbleRevealPageRoute<void>(
            originRect: originRect,
            bubbleColor: bubbleColor,
            originIcon: Icons.add_rounded,
            originIconColor: originIconColor,
            builder: (_) => AddInvestmentScreen(editInvestment: edit),
          )
        : MaterialPageRoute<void>(
            builder: (_) => AddInvestmentScreen(editInvestment: edit),
          );
    Navigator.push(context, route);
  }

  void _openAddWalletScreen({
    WalletModel? edit,
    Rect? originRect,
    Color? bubbleColor,
    Color? originIconColor,
  }) {
    final route = originRect != null && edit == null
        ? BubbleRevealPageRoute<void>(
            originRect: originRect,
            bubbleColor: bubbleColor,
            originIcon: Icons.add_rounded,
            originIconColor: originIconColor,
            builder: (_) => AddWalletScreen(editWallet: edit),
          )
        : MaterialPageRoute<void>(
            builder: (_) => AddWalletScreen(editWallet: edit),
          );
    Navigator.push(context, route);
  }

  void _clearActiveFilters(
    InvestmentProvider invProvider,
    WalletProvider walletProvider,
  ) {
    if (_activeTab == 0) {
      if (invProvider.selectedTypeFilter != null) {
        invProvider.setTypeFilter(null);
      }
      if (invProvider.searchQuery.isNotEmpty) {
        invProvider.setSearchQuery('');
      }
    } else {
      if (walletProvider.selectedTypeFilter != null) {
        walletProvider.setTypeFilter(null);
      }
      if (walletProvider.searchQuery.isNotEmpty) {
        walletProvider.setSearchQuery('');
      }
    }
    if (_isSearching) {
      setState(() {
        _isSearching = false;
        _searchController.clear();
      });
    }
  }

  void _onSearchChanged(
    String value,
    InvestmentProvider invProvider,
    WalletProvider walletProvider,
  ) {
    if (_activeTab == 0) {
      invProvider.setSearchQuery(value);
    } else {
      walletProvider.setSearchQuery(value);
    }
  }

  void _toggleSearch(
    InvestmentProvider invProvider,
    WalletProvider walletProvider,
  ) {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        invProvider.setSearchQuery('');
        walletProvider.setSearchQuery('');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;
    final invProvider = context.watch<InvestmentProvider>();
    final walletProvider = context.watch<WalletProvider>();
    final entryProvider = context.watch<EntryProvider>();
    final currency = context.watch<CurrencyProvider>();

    final isCashTab = _activeTab == 1;
    final invTotals = invProvider.totalsByType;
    final walletTotals = walletProvider.totalsByType;

    final invPresets = {
      for (final p in invProvider.allAvailableTypePresets)
        p.name.trim().toLowerCase(): _TypeSummaryItem(
          name: p.name,
          icon: InvestmentModel.iconDataFor(p.icon),
          color: p.displayColor,
        ),
    };
    final walletPresets = {
      for (final p in walletProvider.allAvailableTypePresets)
        p.name.trim().toLowerCase(): _TypeSummaryItem(
          name: p.name,
          icon: WalletModel.iconDataFor(p.icon),
          color: p.displayColor,
        ),
    };

    final activeTotals = isCashTab ? walletTotals : invTotals;
    final activePresets = isCashTab ? walletPresets : invPresets;
    final activeTotalAmount = isCashTab
        ? walletProvider.totalCashBalance
        : invProvider.totalInvested;
    final activeSelectedFilter = isCashTab
        ? walletProvider.selectedTypeFilter
        : invProvider.selectedTypeFilter;
    final activeSearchQuery =
        isCashTab ? walletProvider.searchQuery : invProvider.searchQuery;
    final activeFilteredTotal =
        isCashTab ? walletProvider.filteredTotal : invProvider.filteredTotal;
    final activeAllCount = isCashTab
        ? walletProvider.allWallets.length
        : invProvider.allInvestments.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  invProvider.loadInvestments(preferServer: true),
                  walletProvider.loadWallets(preferServer: true),
                ]);
              },
              color: g.primary,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // ─── Glass Top Header ───
                  SliverToBoxAdapter(
                    child: Padding(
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
                                      decoration: InputDecoration(
                                        hintText: isCashTab
                                            ? 'Search cash accounts...'
                                            : 'Search investments...',
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                      onChanged: (v) => _onSearchChanged(
                                        v,
                                        invProvider,
                                        walletProvider,
                                      ),
                                    ),
                                  )
                                : Text(
                                    'Assets',
                                    style:
                                        theme.textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          if (activeTotals.length >= 2) ...[
                            GlassCircleButton(
                              icon: _showAllocationChart
                                  ? Icons.bar_chart_rounded
                                  : Icons.bar_chart_outlined,
                              iconColor: _showAllocationChart
                                  ? g.primary
                                  : g.textPrimary,
                              tooltip: _showAllocationChart
                                  ? 'Hide breakdown chart'
                                  : 'Show breakdown chart',
                              size: 42,
                              onTap: () => setState(() =>
                                  _showAllocationChart = !_showAllocationChart),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          GlassCircleButton(
                            icon: _isSearching
                                ? Icons.close_rounded
                                : Icons.search_rounded,
                            tooltip:
                                _isSearching ? 'Close search' : 'Search',
                            size: 42,
                            onTap: () =>
                                _toggleSearch(invProvider, walletProvider),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ─── Total Assets Hero Card (tabs switch inside hero) ───
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: _buildHeroCard(
                    theme: theme,
                    isDark: isDark,
                    invProvider: invProvider,
                    walletProvider: walletProvider,
                    currency: currency,
                    activeFilterLabel: activeSelectedFilter ??
                        (activeSearchQuery.isNotEmpty ? 'Search' : null),
                    activeFilteredTotal: activeFilteredTotal,
                  )
                          .animate()
                          .fade(duration: 380.ms)
                          .slideY(
                            begin: 0.08,
                            end: 0,
                            curve: Curves.easeOutQuad,
                          ),
                    ),
                  ),

                  // ─── Toggleable Allocation Donut (when 2+ types) ───
                  if (activeTotals.length >= 2 && _showAllocationChart)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          0,
                          AppSpacing.lg,
                          AppSpacing.sm,
                        ),
                        child: _buildAllocationCard(
                          theme: theme,
                          title: isCashTab
                              ? 'Cash Distribution'
                              : 'Portfolio Allocation',
                          centerLabel: isCashTab ? 'Cash' : 'Principal',
                          totalAmount: activeTotalAmount,
                          totalsByType: activeTotals,
                          presetsByKey: activePresets,
                          currency: currency,
                        ),
                      ),
                    ),

                  // ─── Breakdown & Filter Chips ───
                  if (activeAllCount > 0)
                    SliverToBoxAdapter(
                      child: _buildTypeFilterBar(
                        theme: theme,
                        isDark: isDark,
                        allCount: activeAllCount,
                        totalAmount: activeTotalAmount,
                        totalsByType: activeTotals,
                        presetsByKey: activePresets,
                        selectedFilter: activeSelectedFilter,
                        fallbackIcon: isCashTab
                            ? Icons.payments_rounded
                            : Icons.account_balance_wallet_rounded,
                        currency: currency,
                        onSelectFilter: (type) {
                          if (isCashTab) {
                            walletProvider.setTypeFilter(type);
                          } else {
                            invProvider.setTypeFilter(type);
                          }
                        },
                      ),
                    ),

                  // ─── Sub-tab Content ───
                  if (!isCashTab)
                    ..._buildInvestmentsSlivers(
                      theme: theme,
                      g: g,
                      isDark: isDark,
                      wide: wide,
                      provider: invProvider,
                      walletProvider: walletProvider,
                      entryProvider: entryProvider,
                      currency: currency,
                    )
                  else
                    ..._buildWalletsSlivers(
                      theme: theme,
                      g: g,
                      wide: wide,
                      invProvider: invProvider,
                      provider: walletProvider,
                      currency: currency,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildInvestmentsSlivers({
    required ThemeData theme,
    required GlassTokens g,
    required bool isDark,
    required bool wide,
    required InvestmentProvider provider,
    required WalletProvider walletProvider,
    required EntryProvider entryProvider,
    required CurrencyProvider currency,
  }) {
    final all = provider.allInvestments;
    final filtered = provider.filteredInvestments;

    if (all.isEmpty && !provider.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildEmptyState(
            theme: theme,
            g: g,
            icon: Icons.account_balance_wallet_rounded,
            title: 'No Investments Yet',
            subtitle:
                'Track your principal capital across FD, Savings, Gold, Pension, or any custom type, with optional maturity reminders.',
            buttonLabel: 'Add Investment',
            onAdd: () => _openAddInvestmentScreen(),
          ),
        ),
      ];
    }

    if (filtered.isEmpty && !provider.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildFilteredEmptyState(
            theme: theme,
            g: g,
            title: 'No matching investments',
            onClear: () => _clearActiveFilters(provider, walletProvider),
          ),
        ),
      ];
    }

    return [
      if (provider.selectedTypeFilter != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text(
              '${provider.selectedTypeFilter} Records',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: g.textSecondary,
              ),
            ),
          ),
        ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final inv = filtered[index];
            final validityBadge = _buildValidityBadgeData(inv, g, isDark);
            final daysLeft = inv.daysUntilValidity();
            final isMaturedOrToday = daysLeft != null && daysLeft <= 0;
            final earnedTotal = entryProvider.totalEarnedForInvestment(inv.id);
            return Slidable(
              key: ValueKey('inv_${inv.id}'),
              endActionPane: ActionPane(
                motion: const BehindMotion(),
                children: [
                  SlidableAction(
                    onPressed: (_) => _openAddInvestmentScreen(edit: inv),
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
                    onPressed: (_) => _confirmDelete(
                      context: context,
                      dialogTitle: 'Delete Investment?',
                      message:
                          'Remove "${inv.title}" (${formatInvestmentAmount(currency, inv.amount)}) from your principal investments?',
                      itemTitle: inv.title,
                      onDelete: () => provider.deleteInvestment(inv.id),
                    ),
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
              child: _AssetRecordTile(
                title: inv.title,
                type: inv.type,
                iconData: InvestmentModel.iconDataFor(inv.icon),
                rawColor: inv.displayColor,
                formattedAmount: displayInvestmentAmount(currency, inv.amount),
                notes: inv.notes,
                dateLabel: DateFormat('dd MMM yy').format(inv.investedDate),
                earnedBadgeText: earnedTotal > 0
                    ? 'Earned ${displayInvestmentAmount(currency, earnedTotal)}'
                    : null,
                validityBadge: validityBadge,
                validityBadgeKey:
                    isMaturedOrToday ? Key('matured_badge_${inv.id}') : null,
                onTapValidityBadge: isMaturedOrToday
                    ? () => showMaturedInvestmentDialog(
                          context,
                          investment: inv,
                        )
                    : null,
                onTapCard: () => _openAddInvestmentScreen(edit: inv),
                onTapAmount: () => _quickEditAmount(
                  context: context,
                  title: inv.title,
                  currentAmount: inv.amount,
                  currency: currency,
                  onSave: (newAmount) => provider.updateInvestment(
                    inv.copyWith(amount: newAmount, updatedAt: DateTime.now()),
                  ),
                ),
              )
                  .animate(
                    key: ValueKey('inv_anim_${_activeTab}_${inv.id}'),
                    delay: (index.clamp(0, 7) * 22).ms,
                  )
                  .fade(duration: 200.ms)
                  .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
            );
          },
          childCount: filtered.length,
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: wide
              ? AppSpacing.xl
              : AppLayout.navBottomClearance(context, extra: 36),
        ),
      ),
    ];
  }

  List<Widget> _buildWalletsSlivers({
    required ThemeData theme,
    required GlassTokens g,
    required bool wide,
    required InvestmentProvider invProvider,
    required WalletProvider provider,
    required CurrencyProvider currency,
  }) {
    final all = provider.allWallets;
    final filtered = provider.filteredWallets;
    final isDark = theme.brightness == Brightness.dark;

    if (all.isEmpty && !provider.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildEmptyState(
            theme: theme,
            g: g,
            icon: Icons.payments_rounded,
            title: 'No Cash Accounts Yet',
            subtitle:
                'Track ready spending balances in Bank, bKash, Nagad, or Cash—just use +/- whenever you spend or save.',
            buttonLabel: 'Add Cash Account',
            onAdd: () => _openAddWalletScreen(),
          ),
        ),
      ];
    }

    if (filtered.isEmpty && !provider.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildFilteredEmptyState(
            theme: theme,
            g: g,
            title: 'No matching cash accounts',
            onClear: () => _clearActiveFilters(invProvider, provider),
          ),
        ),
      ];
    }

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  provider.selectedTypeFilter != null
                      ? '${provider.selectedTypeFilter} Accounts'
                      : 'Cash Accounts',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: g.textSecondary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('cash_transfer_button'),
                onPressed: () => showWalletTransferDialog(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.currency_exchange_rounded, size: 15),
                label: Text(
                  'Transfer',
                  style: AppTheme.font(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final wallet = filtered[index];
            return Slidable(
              key: ValueKey('wallet_${wallet.id}'),
              endActionPane: ActionPane(
                motion: const BehindMotion(),
                children: [
                  SlidableAction(
                    onPressed: (_) => _openAddWalletScreen(edit: wallet),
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
                    onPressed: (_) => _confirmDelete(
                      context: context,
                      dialogTitle: 'Delete Cash Account?',
                      message:
                          'Remove "${wallet.title}" (${formatInvestmentAmount(currency, wallet.balance)}) from your cash accounts?',
                      itemTitle: wallet.title,
                      onDelete: () => provider.deleteWallet(wallet.id),
                    ),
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
              child: _AssetRecordTile(
                title: wallet.title,
                type: wallet.type,
                iconData: WalletModel.iconDataFor(wallet.icon),
                rawColor: wallet.displayColor,
                formattedAmount: displayInvestmentAmount(
                  currency,
                  wallet.balance,
                ),
                notes: wallet.notes,
                onTapCard: () => showWalletHistoryDialog(
                  context,
                  walletId: wallet.id,
                  onEditWallet: () => _openAddWalletScreen(edit: wallet),
                ),
                onTapAmount: () => _quickEditAmount(
                  context: context,
                  title: wallet.title,
                  currentAmount: wallet.balance,
                  currency: currency,
                  onSave: (newBalance) => provider.adjustWalletBalance(
                    wallet: wallet,
                    newBalance: newBalance,
                  ),
                ),
              )
                  .animate(
                    key: ValueKey('wallet_anim_${_activeTab}_${wallet.id}'),
                    delay: (index.clamp(0, 7) * 22).ms,
                  )
                  .fade(duration: 200.ms)
                  .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
            );
          },
          childCount: filtered.length,
        ),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: wide
              ? AppSpacing.xl
              : AppLayout.navBottomClearance(context, extra: 36),
        ),
      ),
    ];
  }

  _ValidityBadgeData? _buildValidityBadgeData(
    InvestmentModel inv,
    GlassTokens g,
    bool isDark,
  ) {
    final text = inv.validityBadgeText();
    if (text == null) return null;

    if (inv.isMatured() || (inv.daysUntilValidity() ?? 999) == 0) {
      return _ValidityBadgeData(
        text: text,
        color: g.isMinimal
            ? g.textPrimary
            : (isDark ? const Color(0xFFFF8A80) : AppColors.error),
        icon: inv.isMatured()
            ? Icons.warning_amber_rounded
            : Icons.event_available_rounded,
      );
    }

    if (inv.isExpiringSoon()) {
      return _ValidityBadgeData(
        text: text,
        color: g.isMinimal
            ? g.textSecondary
            : (isDark ? const Color(0xFFFFD180) : AppColors.warning),
        icon: Icons.schedule_rounded,
      );
    }

    return _ValidityBadgeData(
      text: text,
      color: g.primary,
      icon: Icons.event_available_rounded,
    );
  }

  Widget _buildHeroCard({
    required ThemeData theme,
    required bool isDark,
    required InvestmentProvider invProvider,
    required WalletProvider walletProvider,
    required CurrencyProvider currency,
    required String? activeFilterLabel,
    required double activeFilteredTotal,
  }) {
    final g = context.glass;
    final totalAssets =
        invProvider.totalInvested + walletProvider.totalCashBalance;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            g.heroGradientStart,
            g.heroGradientMid,
            g.heroGradientEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: g.heroInnerBorder,
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: g.heroGradientStart.withValues(alpha: isDark ? 0.28 : 0.24),
            blurRadius: g.isMinimal ? 18 : 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Total Assets',
                    style: AppTheme.font(
                      color: g.heroSubFg,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('assets_privacy_toggle_button'),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        currency.toggleHideBalances();
                      },
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: g.heroPillBg,
                          shape: BoxShape.circle,
                        ),
                        child: PrivacyEyeIcon(
                          hidden: currency.hideBalances,
                          color: g.heroFg,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: g.heroPillBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      color: g.heroAccent,
                      size: 13.5,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Tap below to switch',
                      style: AppTheme.font(
                        color: g.heroFg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AnimatedCurrencyText(
              value: totalAssets,
              formatter: (v) => displayInvestmentAmount(currency, v),
              style: AppTheme.font(
                color: g.heroFg,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.9,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: g.heroInnerBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    onTap: () => switchToTab(0),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        color: _activeTab == 0
                            ? g.heroAccent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        border: Border.all(
                          color: _activeTab == 0
                              ? g.heroAccent
                              : g.heroInnerBorder,
                          width: _activeTab == 0 ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (_activeTab == 0) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: g.heroAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Expanded(
                                child: Text(
                                  'Investments (${invProvider.allInvestments.length})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    color: _activeTab == 0
                                        ? g.heroAccent
                                        : Colors.white.withValues(alpha: 0.72),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: AnimatedCurrencyText(
                              value: invProvider.totalInvested,
                              formatter: (v) =>
                                  displayInvestmentAmount(currency, v),
                              style: AppTheme.font(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: g.heroInnerBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    onTap: () => switchToTab(1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        color: _activeTab == 1
                            ? g.heroAccent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        border: Border.all(
                          color: _activeTab == 1
                              ? g.heroAccent
                              : g.heroInnerBorder,
                          width: _activeTab == 1 ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (_activeTab == 1) ...[
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: g.heroAccent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Expanded(
                                child: Text(
                                  'Available Cash (${walletProvider.allWallets.length})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    color: _activeTab == 1
                                        ? g.heroAccent
                                        : Colors.white.withValues(alpha: 0.72),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: AnimatedCurrencyText(
                              value: walletProvider.totalCashBalance,
                              formatter: (v) =>
                                  displayInvestmentAmount(currency, v),
                              style: AppTheme.font(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (activeFilterLabel != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: g.heroInnerBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: g.heroInnerBorder),
              ),
              child: Text(
                '$activeFilterLabel: ${displayInvestmentAmount(currency, activeFilteredTotal)}',
                style: AppTheme.font(
                  color: g.heroAccent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAllocationCard({
    required ThemeData theme,
    required String title,
    required String centerLabel,
    required double totalAmount,
    required Map<String, double> totalsByType,
    required Map<String, _TypeSummaryItem> presetsByKey,
    required CurrencyProvider currency,
  }) {
    final segments = totalsByType.entries.map((entry) {
      final preset = presetsByKey[entry.key.trim().toLowerCase()];
      return DonutSegment(
        label: entry.key,
        value: entry.value,
        color: preset?.color ?? AppColors.deepForest,
      );
    }).toList();

    return GlassContainer(
      borderRadius: AppRadius.xl,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          CategoryDonutChart(
            segments: segments,
            centerValue: currency.displayCompact(totalAmount),
            centerLabel: centerLabel,
            size: 114,
            strokeWidth: 15,
          ),
        ],
      ),
    );
  }

  Widget _buildTypeFilterBar({
    required ThemeData theme,
    required bool isDark,
    required int allCount,
    required double totalAmount,
    required Map<String, double> totalsByType,
    required Map<String, _TypeSummaryItem> presetsByKey,
    required String? selectedFilter,
    required IconData fallbackIcon,
    required CurrencyProvider currency,
    required ValueChanged<String?> onSelectFilter,
  }) {
    final g = context.glass;

    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 6),
        children: [
          _buildFilterChip(
            g: g,
            label: 'All ($allCount)',
            icon: Icons.apps_rounded,
            color: g.primary,
            isSelected: selectedFilter == null,
            onTap: () => onSelectFilter(null),
          ),
          const SizedBox(width: 8),
          ...totalsByType.entries.map((entry) {
            final typeName = entry.key;
            final typeAmount = entry.value;
            final pct =
                totalAmount > 0 ? ((typeAmount / totalAmount) * 100).round() : 0;
            final preset = presetsByKey[typeName.trim().toLowerCase()];
            final color = g.isMinimal
                ? g.primary
                : AppColors.adaptiveColor(
                    preset?.color ?? AppColors.primaryTeal,
                    isDark,
                  );
            final icon = preset?.icon ?? fallbackIcon;
            final isSelected = selectedFilter?.trim().toLowerCase() ==
                typeName.trim().toLowerCase();

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildFilterChip(
                g: g,
                label: '$typeName · ${currency.displayCompact(typeAmount)} ($pct%)',
                icon: icon,
                color: color,
                isSelected: isSelected,
                onTap: () => onSelectFilter(typeName),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required GlassTokens g,
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final selectedFg = g.isMinimal
        ? g.onPrimary
        : (ThemeData.estimateBrightnessForColor(color) == Brightness.dark
            ? Colors.white
            : const Color(0xFF06160C));
    return GlassContainer(
      borderRadius: AppRadius.pill,
      blur: 0,
      elevated: !isSelected,
      fillColor: isSelected ? color : null,
      borderColor: isSelected ? color : g.glassBorder,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: isSelected ? selectedFg : g.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.font(
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? selectedFg : g.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required ThemeData theme,
    required GlassTokens g,
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onAdd,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.lg,
        ),
        child: GlassContainer(
          borderRadius: AppRadius.lg,
          blur: 0,
          elevated: true,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: g.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 38, color: g.primary),
              ),
              const SizedBox(height: 16),
              Text(title, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: Text(buttonLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredEmptyState({
    required ThemeData theme,
    required GlassTokens g,
    required String title,
    required VoidCallback onClear,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.lg,
        ),
        child: GlassContainer(
          borderRadius: AppRadius.lg,
          blur: 0,
          elevated: true,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 52,
                color: g.textSecondary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Try a different search term or clear your active filter.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Clear Filter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValidityBadgeData {
  final String text;
  final Color color;
  final IconData icon;

  const _ValidityBadgeData({
    required this.text,
    required this.color,
    required this.icon,
  });
}

class _AssetRecordTile extends StatelessWidget {
  final String title;
  final String type;
  final IconData iconData;
  final Color rawColor;
  final String formattedAmount;
  final String? notes;
  final String? dateLabel;
  final String? earnedBadgeText;
  final _ValidityBadgeData? validityBadge;
  final Key? validityBadgeKey;
  final VoidCallback? onTapValidityBadge;
  final VoidCallback onTapCard;
  final VoidCallback onTapAmount;

  const _AssetRecordTile({
    required this.title,
    required this.type,
    required this.iconData,
    required this.rawColor,
    required this.formattedAmount,
    required this.onTapCard,
    required this.onTapAmount,
    this.notes,
    this.dateLabel,
    this.earnedBadgeText,
    this.validityBadge,
    this.validityBadgeKey,
    this.onTapValidityBadge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final color = AppColors.adaptiveColor(rawColor, isDark);
    final useBlackLightPill = g.isMinimal && !isDark;
    final pillFill = useBlackLightPill
        ? g.accent
        : (g.isMinimal ? g.surfaceSubtle : g.primarySoft);
    final pillTextFg = useBlackLightPill
        ? g.onAccent
        : (g.isMinimal ? g.textPrimary : g.primary);
    final pillIconFg = useBlackLightPill
        ? g.onAccent
        : (g.isMinimal ? g.textPrimary : g.primary);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 4),
      child: BouncyTap(
        onPressed: onTapCard,
        child: GlassContainer(
          borderRadius: AppRadius.lg,
          blur: 0,
          elevated: true,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: g.isMinimal
                      ? g.surfaceSubtle
                      : color.withValues(alpha: isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: g.isMinimal
                        ? g.border
                        : color.withValues(alpha: isDark ? 0.44 : 0.22),
                  ),
                ),
                child: Icon(
                  iconData,
                  color: g.isMinimal ? g.textPrimary : color,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      dateLabel != null ? '$type · $dateLabel' : type,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (earnedBadgeText != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: g.primarySoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          earnedBadgeText!,
                          style: AppTheme.font(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: g.primary,
                          ),
                        ),
                      ),
                    ],
                    if (validityBadge != null) ...[
                      const SizedBox(height: 4),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: validityBadgeKey,
                          onTap: onTapValidityBadge,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  validityBadge!.color.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: validityBadge!.color
                                    .withValues(alpha: 0.28),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  validityBadge!.icon,
                                  size: 11,
                                  color: validityBadge!.color,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    onTapValidityBadge != null
                                        ? '${validityBadge!.text} · Renew / Encash'
                                        : validityBadge!.text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: validityBadge!.color,
                                    ),
                                  ),
                                ),
                                if (onTapValidityBadge != null) ...[
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 12,
                                    color: validityBadge!.color,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (notes != null && notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        notes!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: pillFill,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: InkWell(
                  onTap: onTapAmount,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: useBlackLightPill
                            ? Colors.transparent
                            : (g.isMinimal
                                ? g.border
                                : g.primary.withValues(alpha: 0.3)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formattedAmount,
                          style: AppTheme.font(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: pillTextFg,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.calculate_outlined,
                          size: 15,
                          color: pillIconFg,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
