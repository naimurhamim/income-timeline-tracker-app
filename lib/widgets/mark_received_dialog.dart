import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/wallet_provider.dart';
import '../screens/add_investment_screen.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';
import 'app_toast.dart';
import 'calculator_keyboard.dart';

WalletProvider? _maybeReadWalletProvider(BuildContext context) {
  try {
    return context.read<WalletProvider>();
  } catch (_) {
    return null;
  }
}

CurrencyProvider? _maybeReadCurrencyProvider(BuildContext context) {
  try {
    return context.read<CurrencyProvider>();
  } catch (_) {
    return null;
  }
}

/// Prompts to mark [entry] as received, optionally adjusting the net amount
/// received, picking the received date (for overdue entries), and selecting
/// which wallet to credit (defaults to automatic `"Bank Account"` when skipped).
Future<bool> showMarkReceivedDialog(
  BuildContext context, {
  required EntryProvider provider,
  required EntryModel entry,
  WalletProvider? walletProvider,
}) async {
  final resolvedWallet = walletProvider ?? _maybeReadWalletProvider(context);
  final currency = _maybeReadCurrencyProvider(context);

  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);
  final isFromPastMonth = entry.expectedDate.isBefore(monthStart);
  var useDueDate = entry.isOverdue && isFromPastMonth;

  final dueDateLabel = DateFormat('dd MMM yyyy').format(entry.expectedDate);
  final dueMonthLabel = DateFormat('MMM yyyy').format(entry.expectedDate);
  final todayLabel = DateFormat('dd MMM yyyy').format(now);
  final todayMonthLabel = DateFormat('MMM yyyy').format(now);

  // Null means use/create automatic default "Bank Account".
  String? selectedWalletId;
  var actualAmount = entry.amount;

  final wallets = resolvedWallet?.allWallets ?? const <WalletModel>[];
  WalletModel? existingDefaultBank;
  for (final w in wallets) {
    if (w.id == WalletModel.defaultBankAccountId ||
        w.title.trim().toLowerCase() ==
            WalletModel.defaultBankAccountTitle.toLowerCase()) {
      existingDefaultBank = w;
      break;
    }
  }
  final otherWallets = wallets
      .where((w) => existingDefaultBank == null || w.id != existingDefaultBank.id)
      .toList();

  final confirmed = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final theme = Theme.of(ctx);
        final dialogGlass = ctx.glass;
        final amountLabel = currency != null
            ? formatInvestmentAmount(currency, actualAmount)
            : actualAmount.toStringAsFixed(0);

        return AlertDialog(
          key: const Key('mark_received_dialog'),
          backgroundColor: dialogGlass.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: dialogGlass.glassBorder),
          ),
          title: const Text('Mark as Received?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entry.isOverdue) ...[
                  Text(
                    isFromPastMonth
                        ? 'This entry was due in ${DateFormat('MMMM yyyy').format(entry.expectedDate)}. Choose which date to record it under:'
                        : 'This entry is overdue. Choose the received date:',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: dialogGlass.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _DateOptionTile(
                    title: 'On due date ($dueDateLabel)',
                    subtitle: 'Counts in $dueMonthLabel cashflow',
                    selected: useDueDate,
                    onTap: () => setState(() => useDueDate = true),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _DateOptionTile(
                    title: 'Today ($todayLabel)',
                    subtitle: 'Counts in $todayMonthLabel cashflow',
                    selected: !useDueDate,
                    onTap: () => setState(() => useDueDate = false),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else ...[
                  Text(
                    'Record "${entry.title}" as received. You can undo later.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: dialogGlass.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],

                if (currency != null) ...[
                  InkWell(
                    key: const Key('mark_received_adjust_amount_row'),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () async {
                      final edited = await showCalculatorKeyboard(
                        ctx,
                        title: 'Net Amount Received',
                        initialValue: actualAmount,
                        currencySymbol: currency.symbol,
                        formatAmount: (v) =>
                            formatInvestmentAmount(currency, v),
                      );
                      if (edited != null && edited > 0) {
                        setState(() => actualAmount = edited);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: dialogGlass.surfaceSubtle,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: dialogGlass.border),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Net Amount',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: dialogGlass.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            amountLabel,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: dialogGlass.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_rounded,
                            size: 14,
                            color: dialogGlass.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (resolvedWallet != null) ...[
                  Text(
                    'CREDIT TO WALLET',
                    style: AppTheme.font(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: dialogGlass.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        key: const Key('credit_wallet_default'),
                        avatar: Icon(
                          Icons.account_balance_rounded,
                          size: 14,
                          color: selectedWalletId == null
                              ? dialogGlass.onPrimary
                              : dialogGlass.primary,
                        ),
                        label: Text(
                          existingDefaultBank != null
                              ? existingDefaultBank.title
                              : '${WalletModel.defaultBankAccountTitle} (Auto)',
                          style: AppTheme.font(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: selectedWalletId == null
                                ? dialogGlass.onPrimary
                                : dialogGlass.textPrimary,
                          ),
                        ),
                        selected: selectedWalletId == null,
                        selectedColor: dialogGlass.primary,
                        backgroundColor: dialogGlass.surfaceSubtle,
                        showCheckmark: false,
                        side: BorderSide(
                          color: selectedWalletId == null
                              ? dialogGlass.primary
                              : dialogGlass.border,
                        ),
                        onSelected: (_) =>
                            setState(() => selectedWalletId = null),
                      ),
                      for (final w in otherWallets)
                        ChoiceChip(
                          key: Key('credit_wallet_${w.id}'),
                          label: Text(
                            w.title,
                            style: AppTheme.font(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: selectedWalletId == w.id
                                  ? dialogGlass.onPrimary
                                  : dialogGlass.textPrimary,
                            ),
                          ),
                          selected: selectedWalletId == w.id,
                          selectedColor: dialogGlass.primary,
                          backgroundColor: dialogGlass.surfaceSubtle,
                          showCheckmark: false,
                          side: BorderSide(
                            color: selectedWalletId == w.id
                                ? dialogGlass.primary
                                : dialogGlass.border,
                          ),
                          onSelected: (_) =>
                              setState(() => selectedWalletId = w.id),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_mark_received_button'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(entry.isOverdue ? 'Confirm' : 'Yes, Received'),
            ),
          ],
        );
      },
    ),
  );

  if (confirmed != true) return false;
  HapticFeedback.lightImpact();

  final pickedDate = entry.isOverdue
      ? (useDueDate ? entry.expectedDate : now)
      : now;

  final savedEntry = await provider.markReceived(
    entry.id,
    receivedDate: pickedDate,
    actualAmount: (actualAmount - entry.amount).abs() >= 0.01
        ? actualAmount
        : null,
  );

  if (savedEntry != null && resolvedWallet != null) {
    final targetId = selectedWalletId ?? existingDefaultBank?.id;
    await resolvedWallet.recordIncomeCredit(
      receivedEntry: savedEntry,
      targetWalletId: targetId,
    );
  }
  return true;
}

/// Reverses a received income entry. When linked wallet deposits/transfers exist,
/// asks confirmation and automatically rolls back every linked downstream transfer.
Future<bool> showUndoReceivedDialog(
  BuildContext context, {
  required EntryProvider entryProvider,
  WalletProvider? walletProvider,
  required EntryModel entry,
}) async {
  final resolvedWallet = walletProvider ?? _maybeReadWalletProvider(context);
  final currency = _maybeReadCurrencyProvider(context);
  final impact = resolvedWallet?.previewUndoForEntry(entry.id);

  if (impact == null || impact.isEmpty || resolvedWallet == null) {
    HapticFeedback.lightImpact();
    await entryProvider.markUnreceived(entry.id);
    return true;
  }

  final confirmed = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (ctx) {
      final g = ctx.glass;
      return AlertDialog(
        key: const Key('undo_received_confirm_dialog'),
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: Row(
          children: [
            Icon(Icons.undo_rounded, color: g.warning, size: 22),
            const SizedBox(width: 8),
            const Expanded(child: Text('Undo Received & Transfers?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              impact.transferCount > 0
                  ? 'Undoing "${entry.title}" will also reverse ${impact.transferCount} linked ${impact.transferCount == 1 ? 'transfer' : 'transfers'} across your accounts:'
                  : 'Undoing "${entry.title}" will reverse its deposit from your wallet:',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: g.textSecondary,
                  ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: g.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: g.border),
              ),
              child: Column(
                children: [
                  for (final item in impact.walletDeltas.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 15,
                            color: g.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              resolvedWallet.getById(item.key)?.title ??
                                  'Deleted Account',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.font(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: g.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '-${currency != null ? formatInvestmentAmount(currency, item.value.abs()) : item.value.abs().toStringAsFixed(0)}',
                            style: AppTheme.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: g.isMinimal ? g.textPrimary : g.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_undo_received_button'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Undo All'),
          ),
        ],
      );
    },
  );

  if (confirmed != true) return false;
  HapticFeedback.lightImpact();
  final reverted = await resolvedWallet.undoTransactionsForEntry(entry.id);
  await entryProvider.markUnreceived(entry.id);
  if (context.mounted && reverted > 0) {
    showAppToast(
      context,
      impact.transferCount > 0
          ? 'Reverted receipt and ${impact.transferCount} linked transfers.'
          : 'Reverted receipt and wallet balance.',
      type: AppToastType.info,
    );
  }
  return true;
}

class _DateOptionTile extends StatelessWidget {
  const _DateOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? g.primarySoft : g.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? g.primary : g.glassBorder,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? g.primary : g.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: g.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: g.textSecondary,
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
