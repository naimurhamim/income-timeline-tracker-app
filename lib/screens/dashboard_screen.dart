import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../providers/account_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/update_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/glass_surface.dart';
import '../widgets/mark_received_dialog.dart';
import '../widgets/privacy_eye_icon.dart';
import 'add_investment_screen.dart';
import 'entry_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  final void Function(int tabIndex)? onNavigateToEntries;
  final VoidCallback? onNavigateToInvest;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onOpenUpdate;
  final VoidCallback? onOpenCloudBackup;

  const DashboardScreen({
    super.key,
    this.onNavigateToEntries,
    this.onNavigateToInvest,
    this.onNavigateToSettings,
    this.onOpenUpdate,
    this.onOpenCloudBackup,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 17) return 'Good afternoon!';
    return 'Good evening!';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;

    final entryProvider = context.watch<EntryProvider>();
    final investmentProvider = context.watch<InvestmentProvider>();
    final walletProvider = context.watch<WalletProvider>();
    final notifProvider = context.watch<NotificationProvider>();
    final accountProvider = context.watch<AccountProvider>();
    final updateProvider = context.watch<UpdateProvider>();
    final currency = context.watch<CurrencyProvider>();

    final displayName = accountProvider.isSignedIn &&
            accountProvider.displayName.trim().isNotEmpty
        ? accountProvider.displayName.trim()
        : 'H-AssetFlow';

    final upcomingAll = entryProvider.allUpcoming;
    final monthRemaining = entryProvider.thisMonthRemaining;
    final monthReceived = entryProvider.thisMonthReceived;
    final monthTotal = monthRemaining + monthReceived;
    final monthProgress =
        monthTotal > 0 ? (monthReceived / monthTotal).clamp(0.0, 1.0) : 0.0;
    final pastOverdueTotal = entryProvider.pastMonthsOverdueTotal;
    final pastOverdueCount = entryProvider.pastMonthsOverdueCount;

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
                await entryProvider.loadAll();
                await investmentProvider.loadInvestments();
                await walletProvider.loadWallets();
                notifProvider.generateFromEntries(
                  entryProvider.allUpcoming,
                  investments: investmentProvider.allInvestments,
                );
              },
              color: g.primary,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // ─── Clean Greeting Header (Bell only) ───
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _greetingText(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: g.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _NotificationBell(
                            notifProvider: notifProvider,
                            updateProvider: updateProvider,
                            accountProvider: accountProvider,
                            isDark: isDark,
                            onOpenUpdate: widget.onOpenUpdate,
                            onOpenCloudBackup: widget.onOpenCloudBackup,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ─── Unified Assets + Monthly Cashflow Hero Card ───
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: _DashboardHeroCard(
                        isDark: isDark,
                        currency: currency,
                        totalAssetsValue: investmentProvider.totalInvested +
                            walletProvider.totalCashBalance,
                        splitBreakdownLabel:
                            'Invested: ${displayInvestmentAmount(currency, investmentProvider.totalInvested)} · Cash: ${displayInvestmentAmount(currency, walletProvider.totalCashBalance)}',
                        assetCount:
                            investmentProvider.allInvestments.length +
                                walletProvider.allWallets.length,
                        thisMonthRemainingValue: monthRemaining,
                        thisMonthReceivedValue: monthReceived,
                        monthProgress: monthProgress,
                        monthTotal: monthTotal,
                        pastOverdueCount: pastOverdueCount,
                        pastOverdueLabel: pastOverdueCount > 0
                            ? 'Past overdue: ${displayInvestmentAmount(currency, pastOverdueTotal)} ($pastOverdueCount)'
                            : null,
                        onInvestTap: widget.onNavigateToInvest,
                        onUpcomingTap: () =>
                            widget.onNavigateToEntries?.call(0),
                        onReceivedTap: () =>
                            widget.onNavigateToEntries?.call(1),
                      )
                          .animate()
                          .fade(duration: 380.ms)
                          .slideY(
                            begin: 0.05,
                            end: 0,
                            curve: Curves.easeOutQuad,
                          ),
                    ),
                  ),

                  // ─── Compact Upcoming Overview Card ───
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.sm,
                      ),
                      child: _UpcomingOverviewCard(
                        upcomingAll: upcomingAll,
                        currency: currency,
                        entryProvider: entryProvider,
                        onTapEntry: (entry) => showEntryDetailDialog(
                          context,
                          entryId: entry.id,
                        ),
                        onSeeAll: () => widget.onNavigateToEntries?.call(0),
                      )
                          .animate()
                          .fade(duration: 420.ms)
                          .slideY(
                            begin: 0.05,
                            end: 0,
                            curve: Curves.easeOutQuad,
                          ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: wide
                          ? AppSpacing.xl
                          : AppLayout.navBottomClearance(context, extra: 20),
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

class _DashboardHeroCard extends StatelessWidget {
  const _DashboardHeroCard({
    required this.isDark,
    required this.currency,
    required this.totalAssetsValue,
    required this.splitBreakdownLabel,
    required this.assetCount,
    required this.thisMonthRemainingValue,
    required this.thisMonthReceivedValue,
    required this.monthProgress,
    required this.monthTotal,
    required this.pastOverdueCount,
    this.pastOverdueLabel,
    this.onInvestTap,
    this.onUpcomingTap,
    this.onReceivedTap,
  });

  final bool isDark;
  final CurrencyProvider currency;
  final double totalAssetsValue;
  final String splitBreakdownLabel;
  final int assetCount;
  final double thisMonthRemainingValue;
  final double thisMonthReceivedValue;
  final double monthProgress;
  final double monthTotal;
  final int pastOverdueCount;
  final String? pastOverdueLabel;
  final VoidCallback? onInvestTap;
  final VoidCallback? onUpcomingTap;
  final VoidCallback? onReceivedTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return Container(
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
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onInvestTap,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Total Assets',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: g.heroSubFg,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(width: 6),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: const Key('privacy_toggle_button'),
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
                                size: 15,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: g.heroPillBg,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$assetCount ${assetCount == 1 ? 'asset' : 'assets'}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: g.heroFg,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 14,
                                color: g.heroFg,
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
                        value: totalAssetsValue,
                        formatter: (v) => displayInvestmentAmount(currency, v),
                        style: Theme.of(context)
                            .textTheme
                            .displayLarge
                            ?.copyWith(
                              color: g.heroFg,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.1,
                            ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        splitBreakdownLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: g.heroSubFg,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroInnerMetricCard(
                  icon: Icons.south_west_rounded,
                  label: 'This Month',
                  amount: thisMonthRemainingValue,
                  formatter: (v) => displayInvestmentAmount(currency, v),
                  onTap: onUpcomingTap,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _HeroInnerMetricCard(
                  icon: Icons.check_rounded,
                  label: 'Received',
                  amount: thisMonthReceivedValue,
                  formatter: (v) => displayInvestmentAmount(currency, v),
                  onTap: onReceivedTap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Merged slim monthly cashflow progress bar + % pill badge
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: monthProgress.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 620),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, _) {
              final pct = (animatedProgress * 100).round();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        monthTotal > 0
                            ? 'Collected this month'
                            : 'No payouts this month',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: g.heroSubFg,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: g.heroAccent,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '$pct%',
                          style: AppTheme.font(
                            color: ThemeData.estimateBrightnessForColor(
                                      g.heroAccent,
                                    ) ==
                                    Brightness.dark
                                ? Colors.white
                                : (g.isGoldSilver
                                    ? const Color(0xFF141006)
                                    : (g.isMinimal
                                        ? const Color(0xFF0A0A0B)
                                        : const Color(0xFF06160C))),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: animatedProgress,
                      minHeight: 6,
                      backgroundColor: g.heroPillBg,
                      color: g.heroAccent,
                    ),
                  ),
                ],
              );
            },
          ),
          if (pastOverdueCount > 0 && pastOverdueLabel != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: onUpcomingTap,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: !g.isForestGlass
                      ? g.heroPillBg
                      : g.danger.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: !g.isForestGlass
                        ? g.heroInnerBorder
                        : g.danger.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 14,
                      color:
                          !g.isForestGlass ? g.heroFg : const Color(0xFFFFD2D2),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pastOverdueLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.font(
                          color: !g.isForestGlass
                              ? g.heroFg
                              : const Color(0xFFFFECEC),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 15,
                      color:
                          !g.isForestGlass ? g.heroFg : const Color(0xFFFFECEC),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroInnerMetricCard extends StatelessWidget {
  const _HeroInnerMetricCard({
    required this.icon,
    required this.label,
    required this.amount,
    required this.formatter,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double amount;
  final String Function(double) formatter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return Material(
      color: g.heroInnerBg,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: g.heroInnerBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: g.heroAccent.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: g.heroAccent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: 10.5,
                          ),
                    ),
                    const SizedBox(height: 1),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedCurrencyText(
                        value: amount,
                        formatter: formatter,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingOverviewCard extends StatelessWidget {
  const _UpcomingOverviewCard({
    required this.upcomingAll,
    required this.currency,
    required this.entryProvider,
    required this.onTapEntry,
    required this.onSeeAll,
  });

  final List<EntryModel> upcomingAll;
  final CurrencyProvider currency;
  final EntryProvider entryProvider;
  final ValueChanged<EntryModel> onTapEntry;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);

    if (upcomingAll.isEmpty) {
      return GlassContainer(
        borderRadius: AppRadius.xl,
        blur: 0,
        elevated: true,
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: g.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.event_available_rounded,
                color: g.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No upcoming entries',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Schedule payouts from Income.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onSeeAll,
              child: const Text('Open Income →'),
            ),
          ],
        ),
      );
    }

    final next = upcomingAll.first;
    final previewRest = upcomingAll.skip(1).take(19).toList();
    final Color statusColor;
    final String statusLabel;
    if (next.isDueToday) {
      statusColor = g.warning;
      statusLabel = 'Due Today';
    } else if (next.isOverdue) {
      statusColor = g.danger;
      statusLabel = 'Overdue';
    } else {
      statusColor = g.primary;
      statusLabel = '${next.daysRemaining}d left';
    }

    return GlassContainer(
      borderRadius: AppRadius.xl,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row: NEXT UPCOMING + status chip + Receive button
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: g.accent,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        'NEXT UPCOMING',
                        style: AppTheme.font(
                          color: g.onAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        statusLabel,
                        style: AppTheme.font(
                          color: statusColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  showMarkReceivedDialog(
                    context,
                    provider: entryProvider,
                    entry: next,
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: g.primarySoft,
                  foregroundColor: g.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.check_rounded, size: 15),
                label: Text(
                  'Receive',
                  style: AppTheme.font(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Primary upcoming entry (tapping opens Entry Detail Dialog)
          InkWell(
            onTap: () => onTapEntry(next),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Row(
              children: [
                Container(
                  width: 48,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: g.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: g.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        DateFormat('dd').format(next.expectedDate),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: g.textPrimary,
                          height: 1.05,
                        ),
                      ),
                      Text(
                        DateFormat('MMM').format(next.expectedDate).toUpperCase(),
                        style: AppTheme.font(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: g.primary,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        next.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${next.type} · ${DateFormat('dd MMM yy').format(next.expectedDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          if (next.isRecurring) ...[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.repeat_rounded,
                              size: 13,
                              color: g.primary,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  currency.displayAmount(next.amount),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: g.primary,
                  ),
                ),
              ],
            ),
          ),

          // Compact preview rows for next up to 3 entries
          if (previewRest.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: g.border),
            const SizedBox(height: 8),
            for (var i = 0; i < previewRest.length; i++)
              () {
                final item = previewRest[i];
                return InkWell(
                  onTap: () => onTapEntry(item),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: g.surfaceSubtle,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            DateFormat('dd MMM').format(item.expectedDate),
                            textAlign: TextAlign.center,
                            style: AppTheme.font(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: g.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (item.isOverdue) ...[
                          _OverdueWarningIcon(
                            key: ValueKey('overdue_warning_${item.id}'),
                            daysLate: item.daysRemaining < 0
                                ? -item.daysRemaining
                                : 0,
                            g: g,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: g.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          currency.displayAmount(item.amount),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: g.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                    .animate(delay: (i.clamp(0, 7) * 28).ms)
                    .fade(duration: 240.ms)
                    .slideY(
                      begin: 0.08,
                      end: 0,
                      curve: Curves.easeOutCubic,
                    );
              }(),
          ],

          if (upcomingAll.length > 20) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: g.border),
            InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'View all ${upcomingAll.length} upcoming',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: g.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: g.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverdueWarningIcon extends StatefulWidget {
  const _OverdueWarningIcon({
    super.key,
    required this.daysLate,
    required this.g,
  });

  final int daysLate;
  final GlassTokens g;

  @override
  State<_OverdueWarningIcon> createState() => _OverdueWarningIconState();
}

class _OverdueWarningIconState extends State<_OverdueWarningIcon> {
  final GlobalKey<TooltipState> _tooltipKey = GlobalKey<TooltipState>();
  Timer? _dismissTimer;

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  void _showTip() {
    _dismissTimer?.cancel();
    _tooltipKey.currentState?.ensureTooltipVisible();
    _dismissTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      Tooltip.dismissAllToolTips();
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final message =
        widget.daysLate > 0 ? 'Overdue · ${widget.daysLate}d late' : 'Overdue';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _showTip,
      child: Tooltip(
        key: _tooltipKey,
        message: message,
        triggerMode: TooltipTriggerMode.manual,
        preferBelow: false,
        verticalOffset: 14,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: g.isMinimal ? g.primary : g.danger,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: AppTheme.font(
          color: g.isMinimal ? g.onPrimary : Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Icon(
            Icons.warning_amber_rounded,
            size: 14,
            color: g.isMinimal ? g.textPrimary : g.danger,
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
//  Notification Bell + Glassmorphism Popup
// ═══════════════════════════════════════════════════════

class _NotificationBell extends StatefulWidget {
  final NotificationProvider notifProvider;
  final UpdateProvider updateProvider;
  final AccountProvider accountProvider;
  final bool isDark;
  final VoidCallback? onOpenUpdate;
  final VoidCallback? onOpenCloudBackup;

  const _NotificationBell({
    required this.notifProvider,
    required this.updateProvider,
    required this.accountProvider,
    required this.isDark,
    this.onOpenUpdate,
    this.onOpenCloudBackup,
  });

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell>
    with SingleTickerProviderStateMixin {
  final _bellKey = GlobalKey();
  late AnimationController _shakeController;

  int get _badgeCount =>
      widget.notifProvider.unseenCount +
      (widget.updateProvider.hasUpdate ? 1 : 0) +
      (widget.accountProvider.showSignInReminder ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void didUpdateWidget(covariant _NotificationBell old) {
    super.didUpdateWidget(old);
    if (_badgeCount > 0 && !_shakeController.isAnimating) {
      _shakeController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _openPopup() {
    final anchorRect = rectFromKey(_bellKey);
    final anchorY = anchorRect != null ? anchorRect.bottom + 6 : 72.0;

    showAppAnchoredPopup<void>(
      context: context,
      scaleAlignment: Alignment.topRight,
      builder: (popupCtx) => _NotificationPopup(
        anchorY: anchorY,
        isDark: widget.isDark,
        notifProvider: widget.notifProvider,
        updateProvider: widget.updateProvider,
        accountProvider: widget.accountProvider,
        onOpenUpdate: widget.onOpenUpdate,
        onOpenCloudBackup: widget.onOpenCloudBackup,
        onDismiss: () => Navigator.of(popupCtx).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _badgeCount;

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        final angle = sin(_shakeController.value * pi * 4) * 0.14;
        return Transform.rotate(angle: angle, child: child);
      },
      child: KeyedSubtree(
        key: _bellKey,
        child: GlassCircleButton(
          icon: count > 0
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          tooltip: 'Notifications',
          badgeCount: count,
          size: 42,
          onTap: _openPopup,
        ),
      ),
    );
  }
}

class _NotificationPopup extends StatelessWidget {
  final double anchorY;
  final bool isDark;
  final NotificationProvider notifProvider;
  final UpdateProvider updateProvider;
  final AccountProvider accountProvider;
  final VoidCallback? onOpenUpdate;
  final VoidCallback? onOpenCloudBackup;
  final VoidCallback onDismiss;

  const _NotificationPopup({
    required this.anchorY,
    required this.isDark,
    required this.notifProvider,
    required this.updateProvider,
    required this.accountProvider,
    required this.onDismiss,
    this.onOpenUpdate,
    this.onOpenCloudBackup,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final popupWidth = min(screenWidth - 32.0, 480.0);
    final left = (screenWidth - popupWidth) / 2;
    final g = context.glass;
    final updateInfo = updateProvider.availableUpdate;
    final showDrivePrompt =
        accountProvider.isAvailable && !accountProvider.isSignedIn;
    final totalBadge = notifProvider.unseenCount +
        (updateInfo != null ? 1 : 0) +
        (accountProvider.showSignInReminder ? 1 : 0);
    final hasAnyItem =
        notifProvider.items.isNotEmpty || updateInfo != null || showDrivePrompt;

    final cardContent = Container(
      key: const Key('notification_popup_card'),
      constraints: const BoxConstraints(maxHeight: 420),
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: g.glassBorder),
        boxShadow: [
          BoxShadow(
            color: g.glassShadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_rounded,
                  size: 18,
                  color: g.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Notifications',
                  style: AppTheme.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: g.textPrimary,
                  ),
                ),
                const Spacer(),
                if (totalBadge > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: g.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$totalBadge new',
                      style: AppTheme.font(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: g.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: g.border),
          if (updateInfo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: InkWell(
                onTap: () {
                  onDismiss();
                  onOpenUpdate?.call();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: g.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: g.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.system_update_rounded,
                        size: 22,
                        color: g.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update Available · v${updateInfo.latestVersion}',
                              style: AppTheme.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: g.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap to open Settings -> Check for Updates',
                              style: AppTheme.font(
                                fontSize: 11.5,
                                color: g.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: g.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (showDrivePrompt)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: InkWell(
                onTap: () {
                  accountProvider.dismissSignInReminder();
                  onDismiss();
                  onOpenCloudBackup?.call();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: g.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: g.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_outlined,
                        size: 22,
                        color: g.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Google Drive Backup Off',
                              style: AppTheme.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: g.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sign in anytime to auto-backup privately',
                              style: AppTheme.font(
                                fontSize: 11.5,
                                color: g.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: g.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!hasAnyItem)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(
                    Icons.notifications_off_rounded,
                    size: 36,
                    color: g.textSecondary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All clear! No upcoming reminders.',
                    style: AppTheme.font(
                      fontSize: 13,
                      color: g.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else if (notifProvider.items.isNotEmpty)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: notifProvider.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (_, i) {
                  final item = notifProvider.items[i];
                  final isRead = notifProvider.isRead(item);
                  return _NotificationTile(
                    item: item,
                    isRead: isRead,
                    isDark: isDark,
                  );
                },
              ),
            ),
          if (notifProvider.unseenCount > 0) ...[
            Divider(height: 1, color: g.border),
            InkWell(
              onTap: () {
                notifProvider.markAllRead();
                onDismiss();
              },
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(22),
                bottomRight: Radius.circular(22),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Mark all as read',
                    style: AppTheme.font(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: g.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return Stack(
      children: [
        Positioned(
          left: left,
          top: anchorY,
          width: popupWidth,
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: cardContent,
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItem item;
  final bool isRead;
  final bool isDark;

  const _NotificationTile({
    required this.item,
    required this.isRead,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final accentColor = _typeColor(g, isDark);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isRead
            ? Colors.transparent
            : accentColor.withValues(alpha: isDark ? 0.1 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: isRead
            ? null
            : Border.all(
                color: accentColor.withValues(alpha: isDark ? 0.28 : 0.18),
              ),
      ),
      child: Row(
        children: [
          Icon(item.icon, size: 22, color: accentColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: AppTheme.font(
                    fontSize: 13,
                    fontWeight: isRead ? FontWeight.w500 : FontWeight.w700,
                    color: g.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.body,
                  style: AppTheme.font(
                    fontSize: 12,
                    color: g.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!isRead)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor,
              ),
            ),
        ],
      ),
    );
  }

  Color _typeColor(GlassTokens g, bool isDark) {
    if (g.isMinimal) {
      switch (item.type) {
        case 'overdue':
        case 'inv_matured':
        case 'today':
        case 'inv_today':
          return g.textPrimary;
        default:
          return g.textSecondary;
      }
    }
    switch (item.type) {
      case 'overdue':
      case 'inv_matured':
        return AppColors.error;
      case 'today':
      case 'inv_today':
        return AppColors.success;
      case '3day':
      case 'inv_7day':
        return AppColors.warning;
      case '7day':
      case 'inv_30day':
        return AppColors.info;
      default:
        return AppColors.adaptiveColor(AppColors.primaryTeal, isDark);
    }
  }
}
