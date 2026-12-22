import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/wallet_provider.dart';
import '../screens/add_investment_screen.dart';
import '../screens/add_wallet_screen.dart';
import '../screens/entry_detail_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'glass_surface.dart';

/// Unified Global Quick Search overlay across Income, Investments, and Cash.
class GlobalQuickSearchScreen extends StatefulWidget {
  const GlobalQuickSearchScreen({super.key});

  @override
  State<GlobalQuickSearchScreen> createState() =>
      _GlobalQuickSearchScreenState();
}

class _GlobalQuickSearchScreenState extends State<GlobalQuickSearchScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(
    String queryLower,
    CurrencyProvider currency, {
    required String title,
    required String type,
    required double amount,
    String? notes,
  }) {
    if (queryLower.isEmpty) return true;
    final formatted =
        formatInvestmentAmount(currency, amount).toLowerCase();
    final rawNum = amount.toStringAsFixed(0);
    return title.toLowerCase().contains(queryLower) ||
        type.toLowerCase().contains(queryLower) ||
        (notes != null && notes.toLowerCase().contains(queryLower)) ||
        formatted.contains(queryLower) ||
        rawNum.contains(queryLower);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final entryProvider = context.watch<EntryProvider>();
    final invProvider = context.watch<InvestmentProvider>();
    final walletProvider = context.watch<WalletProvider>();
    final currency = context.watch<CurrencyProvider>();

    final allEntries = entryProvider.allEntries;
    final allInvestments = invProvider.allInvestments;
    final allWallets = walletProvider.allWallets;

    final rawQuery = _query.trim();
    final queryLower = rawQuery.toLowerCase();

    final matchingEntries = queryLower.isEmpty
        ? entryProvider.allUpcoming.take(5).toList()
        : allEntries
            .where(
              (e) => _matches(
                queryLower,
                currency,
                title: e.title,
                type: e.type,
                amount: e.amount,
                notes: e.notes,
              ),
            )
            .toList();

    final matchingInvestments = queryLower.isEmpty
        ? allInvestments.take(3).toList()
        : allInvestments
            .where(
              (inv) => _matches(
                queryLower,
                currency,
                title: inv.title,
                type: inv.type,
                amount: inv.amount,
                notes: inv.notes,
              ),
            )
            .toList();

    final matchingWallets = queryLower.isEmpty
        ? allWallets.take(3).toList()
        : allWallets
            .where(
              (w) => _matches(
                queryLower,
                currency,
                title: w.title,
                type: w.type,
                amount: w.balance,
                notes: w.notes,
              ),
            )
            .toList();

    final hasResults = matchingEntries.isNotEmpty ||
        matchingInvestments.isNotEmpty ||
        matchingWallets.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackdrop(
        child: SafeArea(
          minimum: EdgeInsets.only(bottom: AppLayout.bottomSystemInset(context)),
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── Header Search Pill + Minimize Close Button ───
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
                          child: GlassContainer(
                            borderRadius: AppRadius.pill,
                            blur: 0,
                            elevated: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 2,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                  color: g.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    key: const Key('global_search_input'),
                                    controller: _searchController,
                                    autofocus: true,
                                    textInputAction: TextInputAction.search,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'Search income, investments, cash...',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    onChanged: (value) =>
                                        setState(() => _query = value),
                                  ),
                                ),
                                if (rawQuery.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Clear query',
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: g.textSecondary,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        GlassCircleButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Close search',
                          size: 42,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.pop(context);
                          },
                        ),
                      ],
                    ),
                  ),

                  // ─── Summary Scope Chips (when idle) ───
                  if (queryLower.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        2,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _ScopeSummaryPill(
                              icon: Icons.receipt_long_rounded,
                              label: 'Income (${allEntries.length})',
                            ),
                            const SizedBox(width: 8),
                            _ScopeSummaryPill(
                              icon: Icons.account_balance_wallet_rounded,
                              label: 'Investments (${allInvestments.length})',
                            ),
                            const SizedBox(width: 8),
                            _ScopeSummaryPill(
                              icon: Icons.payments_rounded,
                              label: 'Cash (${allWallets.length})',
                            ),
                          ],
                        ),
                      ),
                    ),

                  // ─── Search Results ───
                  Expanded(
                    child: !hasResults
                        ? Center(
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
                                      Icons.search_rounded,
                                      size: 42,
                                      color: g.textSecondary
                                          .withValues(alpha: 0.5),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      rawQuery.isEmpty
                                          ? 'Nothing recorded yet'
                                          : 'No matches for "$rawQuery"',
                                      textAlign: TextAlign.center,
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        color: g.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              AppSpacing.xs,
                              AppSpacing.lg,
                              AppSpacing.xxl,
                            ),
                            children: [
                              if (matchingEntries.isNotEmpty) ...[
                                _SectionHeader(
                                  title: queryLower.isEmpty
                                      ? 'UPCOMING INCOME'
                                      : 'INCOME (${matchingEntries.length})',
                                ),
                                for (final entry in matchingEntries)
                                  _IncomeResultRow(
                                    entry: entry,
                                    formattedAmount: displayInvestmentAmount(
                                      currency,
                                      entry.amount,
                                    ),
                                    onTap: () => showEntryDetailDialog(
                                      context,
                                      entryId: entry.id,
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (matchingInvestments.isNotEmpty) ...[
                                _SectionHeader(
                                  title: queryLower.isEmpty
                                      ? 'INVESTMENTS'
                                      : 'INVESTMENTS (${matchingInvestments.length})',
                                ),
                                for (final inv in matchingInvestments)
                                  _AssetResultRow(
                                    title: inv.title,
                                    subtitle:
                                        '${inv.type} · ${DateFormat('dd MMM yy').format(inv.investedDate)}',
                                    amountLabel: displayInvestmentAmount(
                                      currency,
                                      inv.amount,
                                    ),
                                    icon: InvestmentModel.iconDataFor(inv.icon),
                                    accent: AppColors.adaptiveColor(
                                      inv.displayColor,
                                      isDark,
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => AddInvestmentScreen(
                                          editInvestment: inv,
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (matchingWallets.isNotEmpty) ...[
                                _SectionHeader(
                                  title: queryLower.isEmpty
                                      ? 'CASH ACCOUNTS'
                                      : 'CASH ACCOUNTS (${matchingWallets.length})',
                                ),
                                for (final wallet in matchingWallets)
                                  _AssetResultRow(
                                    title: wallet.title,
                                    subtitle: wallet.type,
                                    amountLabel: displayInvestmentAmount(
                                      currency,
                                      wallet.balance,
                                    ),
                                    icon: WalletModel.iconDataFor(wallet.icon),
                                    accent: AppColors.adaptiveColor(
                                      wallet.displayColor,
                                      isDark,
                                    ),
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AddWalletScreen(editWallet: wallet),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopeSummaryPill extends StatelessWidget {
  const _ScopeSummaryPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: g.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: g.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: g.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.font(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: g.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6, top: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: g.textSecondary,
            ),
      ),
    );
  }
}

class _IncomeResultRow extends StatelessWidget {
  const _IncomeResultRow({
    required this.entry,
    required this.formattedAmount,
    required this.onTap,
  });

  final EntryModel entry;
  final String formattedAmount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);
    final IconData statusIcon;
    final Color statusColor;
    final String statusLabel;

    if (entry.isReceived) {
      statusIcon = Icons.check_circle_rounded;
      statusColor = g.isMinimal ? g.textPrimary : g.success;
      statusLabel = 'Received';
    } else if (entry.isOverdue) {
      statusIcon = Icons.warning_amber_rounded;
      statusColor = g.isMinimal ? g.textPrimary : g.danger;
      statusLabel = 'Overdue';
    } else {
      statusIcon = Icons.schedule_rounded;
      statusColor = g.isMinimal ? g.textSecondary : g.primary;
      statusLabel = DateFormat('dd MMM').format(entry.expectedDate);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassContainer(
        borderRadius: AppRadius.md,
        blur: 0,
        elevated: true,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: g.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: g.border.withValues(alpha: 0.7)),
              ),
              child: Icon(statusIcon, size: 17, color: statusColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: g.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.type} · $statusLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: g.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formattedAmount,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: g.primary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: g.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _AssetResultRow extends StatelessWidget {
  const _AssetResultRow({
    required this.title,
    required this.subtitle,
    required this.amountLabel,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String amountLabel;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);
    final resolvedAccent = g.isMinimal ? g.textPrimary : accent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassContainer(
        borderRadius: AppRadius.md,
        blur: 0,
        elevated: true,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: g.isMinimal
                    ? g.surfaceSubtle
                    : resolvedAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: g.isMinimal
                      ? g.border
                      : resolvedAccent.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(icon, size: 17, color: resolvedAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: g.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: g.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountLabel,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: g.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: g.textSecondary),
          ],
        ),
      ),
    );
  }
}
