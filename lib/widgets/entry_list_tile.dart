import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../providers/currency_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'bouncy_tap.dart';
import 'glass_surface.dart';

class EntryListTile extends StatelessWidget {
  final EntryModel entry;
  final VoidCallback? onTap;
  final VoidCallback? onMarkReceived;

  const EntryListTile({
    super.key,
    required this.entry,
    this.onTap,
    this.onMarkReceived,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final currency = context.watch<CurrencyProvider>();
    final currencyFormat = NumberFormat.currency(
      locale: currency.locale,
      symbol: currency.symbol,
      decimalDigits: 0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 4),
      child: BouncyTap(
        onPressed: onTap,
        child: GlassContainer(
          borderRadius: AppRadius.lg,
          blur: 0,
          elevated: true,
          borderColor: entry.isOverdue
              ? g.danger.withValues(alpha: 0.4)
              : g.glassBorder,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _buildLeadingIcon(context, theme),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: entry.isReceived
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${entry.type} · ${DateFormat('dd MMM yy').format(entry.expectedDate)}',
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (entry.isRecurring) ...[
                          const SizedBox(width: 6),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currency.hideBalances
                        ? currency.displayAmount(entry.amount)
                        : currencyFormat.format(entry.amount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: entry.isReceived ? g.success : g.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _buildStatusBadge(context),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingIcon(BuildContext context, ThemeData theme) {
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final iconColor = _getCategoryColor(isDark);

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: g.isMinimal
            ? g.surfaceSubtle
            : iconColor.withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: g.isMinimal
              ? g.border
              : iconColor.withValues(alpha: isDark ? 0.42 : 0.2),
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              _getTypeIcon(),
              color: g.isMinimal ? g.textPrimary : iconColor,
              size: 21,
            ),
          ),
          if (entry.isReceived)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: g.isMinimal ? g.primary : g.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: g.surface, width: 2),
                ),
                child: Icon(
                  Icons.check,
                  color: g.isMinimal ? g.onPrimary : Colors.white,
                  size: 9,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context) {
    final g = context.glass;
    final Color color;
    final String text;

    if (entry.isReceived) {
      color = g.success;
      text = 'Received';
    } else if (entry.isDueToday) {
      color = g.warning;
      text = 'Due Today';
    } else if (entry.isOverdue) {
      color = g.danger;
      text = 'Overdue';
    } else {
      color = g.primary;
      text = '${entry.daysRemaining}d left';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: AppTheme.font(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  IconData _getTypeIcon() {
    switch (entry.type.toLowerCase()) {
      case 'fd':
        return Icons.account_balance_rounded;
      case 'savings':
        return Icons.savings_rounded;
      case 'dps':
        return Icons.trending_up_rounded;
      case 'bond':
        return Icons.description_rounded;
      case 'insurance':
        return Icons.security_rounded;
      default:
        return Icons.attach_money_rounded;
    }
  }

  Color _getCategoryColor(bool isDark) {
    switch (entry.type.toLowerCase()) {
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
        return AppColors.adaptiveColor(AppColors.primaryTeal, isDark);
    }
  }
}
