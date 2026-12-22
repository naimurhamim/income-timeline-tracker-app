import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_surface.dart';
import '../widgets/mark_received_dialog.dart';
import 'add_entry_screen.dart';

/// Opens a compact centered dialog displaying full entry details along with
/// Mark Received / Unreceived, Edit, and Delete actions.
Future<void> showEntryDetailDialog(
  BuildContext context, {
  required String entryId,
}) {
  return showAppAnimatedDialog<void>(
    context: context,
    builder: (dialogCtx) => _EntryDetailDialog(entryId: entryId),
  );
}

class _EntryDetailDialog extends StatelessWidget {
  const _EntryDetailDialog({required this.entryId});

  final String entryId;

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
    final entryProvider = context.watch<EntryProvider>();
    final entry = entryProvider.getById(entryId);

    if (entry == null) {
      return AlertDialog(
        key: const Key('entry_detail_dialog'),
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        content: const Text('Entry not found or deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      );
    }

    InvestmentModel? linkedInvestment;
    if (entry.linkedInvestmentId != null) {
      try {
        for (final inv in context.watch<InvestmentProvider>().allInvestments) {
          if (inv.id == entry.linkedInvestmentId) {
            linkedInvestment = inv;
            break;
          }
        }
      } catch (_) {}
    }

    final String statusText;
    final IconData statusIcon;
    if (entry.isReceived) {
      statusText =
          'Received on ${DateFormat('dd MMM yyyy').format(entry.receivedDate ?? DateTime.now())}';
      statusIcon = Icons.check_circle_rounded;
    } else if (entry.isDueToday) {
      statusText = 'Due Today';
      statusIcon = Icons.today_rounded;
    } else if (entry.isOverdue) {
      statusText = 'Overdue by ${-entry.daysRemaining}d';
      statusIcon = Icons.warning_rounded;
    } else {
      statusText = '${entry.daysRemaining}d remaining';
      statusIcon = Icons.timelapse_rounded;
    }

    return AlertDialog(
      key: const Key('entry_detail_dialog'),
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      contentPadding: EdgeInsets.zero,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact hero header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [g.heroGradientStart, g.heroGradientEnd],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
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
                              Icon(statusIcon, size: 13, color: g.heroAccent),
                              const SizedBox(width: 5),
                              Text(
                                statusText,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: g.heroFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(Icons.close_rounded,
                              size: 20, color: g.heroFg),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                              minWidth: 32, minHeight: 32),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        currency.hideBalances
                            ? currency.displayAmount(entry.amount)
                            : currencyFormat.format(entry.amount),
                        style: theme.textTheme.displayMedium?.copyWith(
                          color: g.heroFg,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: g.heroSubFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // Metadata rows (no Priority)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Column(
                  children: [
                    _compactRow(
                      theme,
                      g,
                      icon: Icons.category_rounded,
                      label: 'Category',
                      value: entry.type,
                    ),
                    const Divider(height: 16),
                    _compactRow(
                      theme,
                      g,
                      icon: Icons.calendar_today_rounded,
                      label: 'Expected Date',
                      value: DateFormat('dd MMM yyyy').format(entry.expectedDate),
                    ),
                    if (entry.isRecurring) ...[
                      const Divider(height: 16),
                      _compactRow(
                        theme,
                        g,
                        icon: Icons.repeat_rounded,
                        label: 'Recurring',
                        value: _recurringText(entry),
                      ),
                    ],
                    if (linkedInvestment != null) ...[
                      const Divider(height: 16),
                      _compactRow(
                        theme,
                        g,
                        icon: Icons.account_balance_wallet_rounded,
                        label: 'Linked Asset',
                        value: entry.taxRatePercent != null &&
                                entry.taxRatePercent! > 0
                            ? '${linkedInvestment.title} (${entry.taxRatePercent!.toStringAsFixed(0)}% tax applied)'
                            : linkedInvestment.title,
                      ),
                    ],
                    if (entry.notes != null &&
                        entry.notes!.trim().isNotEmpty) ...[
                      const Divider(height: 16),
                      _compactRow(
                        theme,
                        g,
                        icon: Icons.notes_rounded,
                        label: 'Notes',
                        value: entry.notes!.trim(),
                        multiline: true,
                      ),
                    ],
                  ],
                ),
              ),

              // Action bar
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 44,
                      child: entry.isReceived
                          ? OutlinedButton.icon(
                              onPressed: () async {
                                final undone = await showUndoReceivedDialog(
                                  context,
                                  entryProvider: entryProvider,
                                  entry: entry,
                                );
                                if (undone && context.mounted) {
                                  Navigator.pop(context);
                                }
                              },
                              icon: const Icon(Icons.undo_rounded, size: 18),
                              label: const Text('Mark Unreceived'),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: g.warning),
                                foregroundColor: g.warning,
                              ),
                            )
                          : FilledButton.icon(
                              onPressed: () async {
                                final confirmed = await showMarkReceivedDialog(
                                  context,
                                  provider: entryProvider,
                                  entry: entry,
                                );
                                if (confirmed && context.mounted) {
                                  Navigator.pop(context);
                                }
                              },
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('Mark as Received'),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final navigator = Navigator.of(context);
                              Navigator.pop(context);
                              navigator.push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AddEntryScreen(editEntry: entry),
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit_rounded, size: 16),
                            label: const Text('Edit'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _confirmDelete(context, entryProvider, entry),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: g.danger,
                            ),
                            label: Text(
                              'Delete',
                              style: AppTheme.font(
                                fontWeight: FontWeight.w600,
                                color: g.danger,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: g.danger.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _compactRow(
    ThemeData theme,
    GlassTokens g, {
    required IconData icon,
    required String label,
    required String value,
    bool multiline = false,
  }) {
    return Row(
      crossAxisAlignment:
          multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 17, color: g.textSecondary),
        const SizedBox(width: 10),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(color: g.textSecondary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: multiline ? 4 : 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: g.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  String _recurringText(EntryModel entry) {
    switch (entry.recurringType) {
      case 'monthly':
        return 'Monthly';
      case 'quarterly':
        return 'Quarterly';
      case 'half_yearly':
        return 'Half Yearly';
      case 'yearly':
        return 'Yearly';
      default:
        return 'None';
    }
  }

  Future<void> _confirmDelete(
    BuildContext dialogContext,
    EntryProvider provider,
    EntryModel entry,
  ) async {
    final g = dialogContext.glass;
    final rootOverlay = Overlay.maybeOf(dialogContext, rootOverlay: true);
    final confirmed = await showAppAnimatedDialog<bool>(
      context: dialogContext,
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
    await provider.deleteEntry(entry.id);
    if (dialogContext.mounted) {
      showAppToast(
        dialogContext,
        'Moved "${entry.title}" to Trash',
        overlay: rootOverlay,
      );
      Navigator.pop(dialogContext);
    }
  }
}

class EntryDetailScreen extends StatelessWidget {
  final String entryId;

  const EntryDetailScreen({super.key, required this.entryId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final currency = context.watch<CurrencyProvider>();
    final currencyFormat = NumberFormat.currency(
      locale: currency.locale,
      symbol: currency.symbol,
      decimalDigits: 0,
    );
    final entryProvider = context.watch<EntryProvider>();
    final entry = entryProvider.getById(entryId);

    if (entry == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: GlassBackdrop(
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: GlassCircleButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onTap: () => Navigator.pop(context),
                    ),
                  ),
                ),
                const Expanded(
                  child: Center(child: Text('Entry not found or deleted')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackdrop(
        child: SafeArea(
          minimum: EdgeInsets.only(bottom: AppLayout.bottomSystemInset(context)),
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: CustomScrollView(
                slivers: [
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
                          GlassCircleButton(
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back',
                            size: 42,
                            onTap: () => Navigator.pop(context),
                          ),
                          const Spacer(),
                          GlassCircleButton(
                            icon: Icons.edit_rounded,
                            tooltip: 'Edit Entry',
                            size: 42,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    AddEntryScreen(editEntry: entry),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          GlassCircleButton(
                            icon: Icons.delete_outline_rounded,
                            iconColor: g.danger,
                            tooltip: 'Delete Entry',
                            size: 42,
                            onTap: () => _confirmDelete(context, entry),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          gradient: !g.isForestGlass
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    g.heroGradientStart,
                                    g.heroGradientMid,
                                    g.heroGradientEnd,
                                  ],
                                )
                              : (isDark
                                  ? AppColors.headerGradientDark
                                  : AppColors.headerGradient),
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                          border: Border.all(
                            color: !g.isForestGlass
                                ? g.heroInnerBorder
                                : Colors.white
                                    .withValues(alpha: isDark ? 0.16 : 0.24),
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              currency.hideBalances
                                  ? currency.displayAmount(entry.amount)
                                  : currencyFormat.format(entry.amount),
                              style: AppTheme.font(
                                color: !g.isForestGlass
                                    ? g.heroFg
                                    : Colors.white,
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              entry.title,
                              textAlign: TextAlign.center,
                              style: AppTheme.font(
                                color: !g.isForestGlass
                                    ? g.heroSubFg
                                    : Colors.white.withValues(alpha: 0.9),
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        children: [
                          _buildStatusCard(theme, g, entry),
                          const SizedBox(height: AppSpacing.md),
                          _buildDetailsCard(
                            theme,
                            g,
                            currencyFormat,
                            entry,
                            linkedInvestment: () {
                              if (entry.linkedInvestmentId == null) return null;
                              try {
                                for (final inv in context
                                    .watch<InvestmentProvider>()
                                    .allInvestments) {
                                  if (inv.id == entry.linkedInvestmentId) {
                                    return inv;
                                  }
                                }
                              } catch (_) {}
                              return null;
                            }(),
                          ),
                          if (entry.notes != null &&
                              entry.notes!.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            _buildNotesCard(theme, g, entry),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          _buildActionButtons(context, g, entry),
                          const SizedBox(height: AppSpacing.xl),
                        ],
                      ),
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

  Widget _buildStatusCard(
      ThemeData theme, GlassTokens g, EntryModel entry) {
    final Color statusColor;
    final String statusText;
    final IconData statusIcon;

    if (entry.isReceived) {
      statusColor = g.success;
      statusText =
          'Received on ${DateFormat('dd MMM yyyy').format(entry.receivedDate ?? DateTime.now())}';
      statusIcon = Icons.check_circle_rounded;
    } else if (entry.isDueToday) {
      statusColor = g.warning;
      statusText = 'Due Today!';
      statusIcon = Icons.today_rounded;
    } else if (entry.isOverdue) {
      statusColor = g.danger;
      statusText = 'Overdue by ${-entry.daysRemaining} days';
      statusIcon = Icons.warning_rounded;
    } else {
      statusColor = g.isForestGlass ? AppColors.info : g.primary;
      statusText = '${entry.daysRemaining} days remaining';
      statusIcon = Icons.timelapse_rounded;
    }

    return GlassContainer(
      borderRadius: AppRadius.md,
      blur: 0,
      fillColor: statusColor.withValues(alpha: 0.14),
      borderColor: statusColor.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(statusIcon, color: statusColor, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              statusText,
              style: AppTheme.font(
                color: statusColor,
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(
    ThemeData theme,
    GlassTokens g,
    NumberFormat currencyFormat,
    EntryModel entry, {
    InvestmentModel? linkedInvestment,
  }) {
    return GlassContainer(
      borderRadius: AppRadius.lg,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildDetailRow(
              theme, g, 'Category', entry.type, Icons.category_rounded),
          const Divider(height: 24),
          _buildDetailRow(
            theme,
            g,
            'Expected Date',
            DateFormat('EEEE, dd MMMM yyyy').format(entry.expectedDate),
            Icons.calendar_today_rounded,
          ),
          if (entry.isRecurring) ...[
            const Divider(height: 24),
            _buildDetailRow(
              theme,
              g,
              'Recurring',
              _getRecurringLabel(entry),
              Icons.repeat_rounded,
            ),
          ],
          if (linkedInvestment != null) ...[
            const Divider(height: 24),
            _buildDetailRow(
              theme,
              g,
              'Linked Asset',
              linkedInvestment.title,
              Icons.account_balance_wallet_rounded,
            ),
          ],
          if (entry.taxRatePercent != null && entry.taxRatePercent! > 0) ...[
            const Divider(height: 24),
            _buildDetailRow(
              theme,
              g,
              'Source Tax Applied',
              '${entry.taxRatePercent!.toStringAsFixed(0)}%',
              Icons.receipt_long_rounded,
            ),
          ],
          const Divider(height: 24),
          _buildDetailRow(
            theme,
            g,
            'Created',
            DateFormat('dd MMM yyyy, HH:mm').format(entry.createdAt),
            Icons.access_time_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    ThemeData theme,
    GlassTokens g,
    String label,
    String value,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, size: 20, color: g.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard(
      ThemeData theme, GlassTokens g, EntryModel entry) {
    return GlassContainer(
      borderRadius: AppRadius.lg,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notes_rounded, size: 20, color: g.textSecondary),
              const SizedBox(width: 8),
              Text('Notes', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(entry.notes!, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }

  Widget _buildActionButtons(
      BuildContext context, GlassTokens g, EntryModel entry) {
    final provider = context.read<EntryProvider>();

    if (entry.isReceived) {
      return SizedBox(
        width: double.infinity,
        height: 54,
        child: OutlinedButton.icon(
          onPressed: () async {
            final undone = await showUndoReceivedDialog(
              context,
              entryProvider: provider,
              entry: entry,
            );
            if (undone && context.mounted) {
              Navigator.pop(context);
            }
          },
          icon: const Icon(Icons.undo_rounded),
          label: const Text('Mark as Unreceived'),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: g.warning),
            foregroundColor: g.warning,
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: () async {
          final confirmed = await showMarkReceivedDialog(
            context,
            provider: provider,
            entry: entry,
          );
          if (confirmed && context.mounted) {
            Navigator.pop(context);
          }
        },
        icon: const Icon(Icons.check_rounded),
        label: const Text('Mark as Received'),
      ),
    );
  }

  String _getRecurringLabel(EntryModel entry) {
    switch (entry.recurringType) {
      case 'monthly':
        return 'Monthly';
      case 'quarterly':
        return 'Quarterly';
      case 'half_yearly':
        return 'Half Yearly';
      case 'yearly':
        return 'Yearly';
      default:
        return 'None';
    }
  }

  void _confirmDelete(BuildContext context, EntryModel entry) {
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
              context.read<EntryProvider>().deleteEntry(entry.id);
              Navigator.pop(context);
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
