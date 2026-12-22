import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/net_worth_snapshot.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/net_worth_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/finance_charts.dart';
import '../widgets/glass_surface.dart';
import 'add_investment_screen.dart';

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  int _selectedYear = DateTime.now().year;
  int _yearDirection = 1;

  NetWorthProvider? _maybeWatchNetWorth(BuildContext context) {
    try {
      return context.watch<NetWorthProvider>();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;
    final currency = context.watch<CurrencyProvider>();
    final currencyFormat = NumberFormat.currency(
      locale: currency.locale,
      symbol: currency.symbol,
      decimalDigits: 0,
    );
    final entryProvider = context.watch<EntryProvider>();
    final netWorthProvider = _maybeWatchNetWorth(context);
    final netWorthSnapshots = netWorthProvider?.recentSnapshots() ??
        const <NetWorthSnapshot>[];
    final momDelta = netWorthProvider?.deltaFromPreviousMonth;
    final momPct = netWorthProvider?.percentFromPreviousMonth;

    final monthlySummary = entryProvider.getEstimatedMonthlySummary(_selectedYear);
    final nonEmptyMonths = monthlySummary
        .where((m) =>
            (m['received'] as double) > 0 || (m['upcoming'] as double) > 0)
        .toList();
    final amountByType = entryProvider.getEstimatedAmountByType(_selectedYear);
    final totalByType =
        amountByType.values.fold<double>(0, (sum, v) => sum + v);
    final chartPoints = monthlySummary.map((m) {
      final monthNum = m['month'] as int;
      final dt = DateTime(_selectedYear, monthNum);
      return MonthlyChartPoint(
        shortLabel: DateFormat.MMMM().format(dt).substring(0, 1),
        fullLabel: DateFormat.MMMM().format(dt),
        received: m['received'] as double,
        upcoming: m['upcoming'] as double,
      );
    }).toList();
    final nonZeroTypeEntries =
        amountByType.entries.where((e) => e.value > 0).toList();
    final overridePalette = g.isMinimal
        ? (isDark ? GlassTokens.monoChartDark : GlassTokens.monoChartLight)
        : (g.isGoldSilver
            ? (isDark ? GlassTokens.goldChartDark : GlassTokens.goldChartLight)
            : null);
    final donutSegments = List<DonutSegment>.generate(nonZeroTypeEntries.length, (i) {
      final e = nonZeroTypeEntries[i];
      return DonutSegment(
        label: e.key,
        value: e.value,
        color: overridePalette != null
            ? overridePalette[i % overridePalette.length]
            : _getCategoryColor(e.key, isDark, g: g),
      );
    });

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: CustomScrollView(
              slivers: [
                // ─── Header + Inline Year Selector ───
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
                          child: Text(
                            'Summary',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        GlassCircleButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Previous year',
                          size: 36,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _yearDirection = -1;
                              _selectedYear--;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        GlassContainer(
                          borderRadius: AppRadius.pill,
                          blur: 0,
                          elevated: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) {
                              final beginDx = _yearDirection >= 0 ? 0.35 : -0.35;
                              return ClipRect(
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: Offset(beginDx, 0),
                                    end: Offset.zero,
                                  ).animate(anim),
                                  child: FadeTransition(
                                    opacity: anim,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              '$_selectedYear',
                              key: ValueKey(_selectedYear),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlassCircleButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Next year',
                          size: 36,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _yearDirection = 1;
                              _selectedYear++;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // ─── Yearly Totals ───
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildTotalCard(
                            theme,
                            g,
                            isDark,
                            _selectedYear == DateTime.now().year
                                ? 'Est. This Year'
                                : 'Est. $_selectedYear',
                            entryProvider.getEstimatedYearlyTotal(_selectedYear),
                            currency,
                            Icons.schedule_rounded,
                            g.isMinimal
                                ? g.textPrimary
                                : (g.isGoldSilver
                                    ? g.warning
                                    : AppColors.warning),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _buildTotalCard(
                            theme,
                            g,
                            isDark,
                            'Received',
                            entryProvider.getYearlyReceived(_selectedYear),
                            currency,
                            Icons.check_circle_rounded,
                            g.isMinimal
                                ? g.textPrimary
                                : (g.isGoldSilver
                                    ? g.success
                                    : AppColors.success),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ─── Net Worth Growth Trend ───
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                    child: Row(
                      children: [
                        Text(
                          'Net Worth Trend',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        if (momDelta != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: g.primarySoft,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              currency.hideBalances
                                  ? 'Hidden'
                                  : '${momDelta >= 0 ? '+' : '-'}${formatInvestmentAmountCompact(currency, momDelta.abs())}${momPct != null ? ' (${momPct >= 0 ? '+' : ''}${momPct.toStringAsFixed(1)}%)' : ''}',
                              style: AppTheme.font(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: momDelta >= 0 ? g.success : g.danger,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    child: GlassContainer(
                      borderRadius: AppRadius.lg,
                      blur: 0,
                      elevated: true,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: NetWorthTrendChart(
                        key: const Key('net_worth_trend_chart'),
                        snapshots: netWorthSnapshots,
                        hideBalances: currency.hideBalances,
                        formatAmount: (v) =>
                            displayInvestmentAmount(currency, v),
                      ),
                    ),
                  ),
                ),

                // ─── Monthly Cashflow Chart ───
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                    child: Text(
                      'Monthly Cashflow ($_selectedYear)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    child: GlassContainer(
                      borderRadius: AppRadius.lg,
                      blur: 0,
                      elevated: true,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: MonthlyBarChart(
                        key: ValueKey('monthly_bar_$_selectedYear'),
                        points: chartPoints,
                        formatAmount: (v) => currency.hideBalances
                            ? '${currency.symbol}•••••'
                            : formatInvestmentAmountCompact(currency, v),
                      ),
                    ),
                  ),
                ),

                // ─── By Category ───
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                    child: Text(
                      'Income by Category',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                if (amountByType.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg),
                      child: GlassContainer(
                        borderRadius: AppRadius.lg,
                        blur: 0,
                        elevated: true,
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Center(
                          child: Text(
                            'No income data for $_selectedYear',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: GlassContainer(
                        borderRadius: AppRadius.lg,
                        blur: 0,
                        elevated: true,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            CategoryDonutChart(
                              key: ValueKey('category_donut_$_selectedYear'),
                              segments: donutSegments,
                              centerValue: currency.displayCompact(totalByType),
                              centerLabel: '$_selectedYear',
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Divider(height: 1, color: g.border),
                            const SizedBox(height: AppSpacing.xs),
                            for (var i = 0;
                                i < nonZeroTypeEntries.length;
                                i++) ...[
                              () {
                                final e = nonZeroTypeEntries[i];
                                final percentage = totalByType > 0
                                    ? (e.value / totalByType * 100)
                                    : 0.0;
                                final dotColor = overridePalette != null
                                    ? overridePalette[
                                        i % overridePalette.length]
                                    : _getCategoryColor(e.key, isDark, g: g);

                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          e.key,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: g.textPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${percentage.toStringAsFixed(0)}%',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: g.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Text(
                                        currency.hideBalances
                                            ? currency.displayAmount(e.value)
                                            : currencyFormat.format(e.value),
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                // ─── Monthly Breakdown (Single Card) ───
                if (nonEmptyMonths.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                      child: Text(
                        'Monthly Breakdown',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: GlassContainer(
                        borderRadius: AppRadius.lg,
                        blur: 0,
                        elevated: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < nonEmptyMonths.length; i++) ...[
                              _buildMonthRow(
                                theme,
                                g,
                                currency,
                                currencyFormat,
                                nonEmptyMonths[i],
                              ),
                              if (i < nonEmptyMonths.length - 1)
                                Divider(height: 1, color: g.border),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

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
    );
  }

  Widget _buildMonthRow(
    ThemeData theme,
    GlassTokens g,
    CurrencyProvider currency,
    NumberFormat currencyFormat,
    Map<String, dynamic> month,
  ) {
    final monthNum = month['month'] as int;
    final monthDate = DateTime(_selectedYear, monthNum);
    final received = month['received'] as double;
    final upcoming = month['upcoming'] as double;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: g.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Center(
              child: Text(
                DateFormat.MMM().format(monthDate),
                style: AppTheme.font(
                  color: g.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat.MMMM().format(monthDate),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 10,
                  children: [
                    if (upcoming > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 12, color: g.warning),
                          const SizedBox(width: 3),
                          Text(
                            currency.hideBalances
                                ? currency.displayAmount(upcoming)
                                : currencyFormat.format(upcoming),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: g.warning,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    if (received > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded,
                              size: 12, color: g.success),
                          const SizedBox(width: 3),
                          Text(
                            currency.hideBalances
                                ? currency.displayAmount(received)
                                : currencyFormat.format(received),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: g.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            currency.hideBalances
                ? currency.displayAmount(upcoming + received)
                : currencyFormat.format(upcoming + received),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  static String formatInvestmentAmountCompact(
    CurrencyProvider currency,
    double amount,
  ) {
    final isWhole = (amount - amount.roundToDouble()).abs() < 0.005;
    return currency.format(amount, decimalDigits: isWhole ? 0 : 2);
  }

  Widget _buildTotalCard(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    String title,
    double amount,
    CurrencyProvider currency,
    IconData icon,
    Color color,
  ) {
    final adapted = AppColors.adaptiveColor(color, isDark);
    return GlassContainer(
      borderRadius: AppRadius.lg,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: g.isMinimal
                      ? g.surfaceSubtle
                      : adapted.withValues(alpha: isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: g.isMinimal ? g.textPrimary : adapted,
                  size: 17,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: g.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedCurrencyText(
              value: amount,
              formatter: (v) => displayInvestmentAmount(currency, v),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: g.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(
    String type,
    bool isDark, {
    required GlassTokens g,
  }) {
    if (g.isMinimal || g.isGoldSilver) {
      final palette = g.isGoldSilver
          ? (isDark ? GlassTokens.goldChartDark : GlassTokens.goldChartLight)
          : (isDark ? GlassTokens.monoChartDark : GlassTokens.monoChartLight);
      switch (type.toLowerCase()) {
        case 'fd':
          return palette[0];
        case 'savings':
          return palette[1];
        case 'dps':
          return palette[2];
        case 'bond':
          return palette[3];
        case 'insurance':
          return palette[4];
        default:
          return palette[5];
      }
    }
    switch (type.toLowerCase()) {
      case 'fd':
        return AppColors.adaptiveColor(AppColors.primaryTeal, isDark);
      case 'savings':
        return AppColors.adaptiveColor(AppColors.secondaryGreen, isDark);
      case 'dps':
        return AppColors.adaptiveColor(AppColors.info, isDark);
      case 'bond':
        return AppColors.adaptiveColor(const Color(0xFFAB47BC), isDark);
      case 'insurance':
        return AppColors.adaptiveColor(AppColors.warning, isDark);
      default:
        return AppColors.adaptiveColor(AppColors.accentLavender, isDark);
    }
  }
}
