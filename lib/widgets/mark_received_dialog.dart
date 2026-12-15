import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/entry.dart';
import '../providers/entry_provider.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';

/// Prompts to mark [entry] as received, letting overdue entries choose between
/// their original due date and today's date so backfilling stays accurate.
Future<bool> showMarkReceivedDialog(
  BuildContext context, {
  required EntryProvider provider,
  required EntryModel entry,
}) async {
  final g = context.glass;

  if (!entry.isOverdue) {
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Mark as Received?'),
        content: const Text(
          'This will mark the entry as received. You can undo this later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Received'),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    HapticFeedback.lightImpact();
    await provider.markReceived(entry.id);
    return true;
  }

  final now = DateTime.now();
  final monthStart = DateTime(now.year, now.month, 1);
  final isFromPastMonth = entry.expectedDate.isBefore(monthStart);
  var useDueDate = isFromPastMonth;

  final dueDateLabel = DateFormat('dd MMM yyyy').format(entry.expectedDate);
  final dueMonthLabel = DateFormat('MMM yyyy').format(entry.expectedDate);
  final todayLabel = DateFormat('dd MMM yyyy').format(now);
  final todayMonthLabel = DateFormat('MMM yyyy').format(now);

  final pickedDate = await showAppAnimatedDialog<DateTime?>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final theme = Theme.of(ctx);
        final dialogGlass = ctx.glass;
        return AlertDialog(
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
                Text(
                  isFromPastMonth
                      ? 'This entry was due in ${DateFormat('MMMM yyyy').format(entry.expectedDate)}. Choose which date to record it under:'
                      : 'This entry is overdue. Choose the received date:',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: dialogGlass.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _DateOptionTile(
                  title: 'On due date ($dueDateLabel)',
                  subtitle: 'Counts in $dueMonthLabel cashflow',
                  selected: useDueDate,
                  onTap: () => setState(() => useDueDate = true),
                ),
                const SizedBox(height: AppSpacing.sm),
                _DateOptionTile(
                  title: 'Today ($todayLabel)',
                  subtitle: 'Counts in $todayMonthLabel cashflow',
                  selected: !useDueDate,
                  onTap: () => setState(() => useDueDate = false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                useDueDate ? entry.expectedDate : now,
              ),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    ),
  );

  if (pickedDate == null) return false;
  HapticFeedback.lightImpact();
  await provider.markReceived(entry.id, receivedDate: pickedDate);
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
