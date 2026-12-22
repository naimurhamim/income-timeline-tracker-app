import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'glass_surface.dart';

/// Compact monthly mini-calendar showing income payout dates (solid dot)
/// and investment maturity/expiry dates (outer ring).
class IncomeMiniCalendar extends StatelessWidget {
  const IncomeMiniCalendar({
    super.key,
    required this.focusedMonth,
    required this.payoutDays,
    required this.maturityDays,
    required this.selectedDate,
    required this.onMonthChanged,
    required this.onSelectDate,
  });

  final DateTime focusedMonth;
  final Set<int> payoutDays;
  final Set<int> maturityDays;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime?> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final now = DateTime.now();
    final monthStart = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth =
        DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
    // Start week on Sunday (weekday 7 -> offset 0, Mon 1 -> 1 .. Sat 6 -> 6).
    final leadingBlanks = monthStart.weekday % 7;
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return GlassContainer(
      key: const Key('income_mini_calendar'),
      borderRadius: AppRadius.lg,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                DateFormat('MMMM yyyy').format(monthStart),
                style: AppTheme.font(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: g.textPrimary,
                ),
              ),
              const Spacer(),
              if (selectedDate != null)
                TextButton(
                  onPressed: () => onSelectDate(null),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Clear'),
                ),
              IconButton(
                key: const Key('calendar_prev_month'),
                tooltip: 'Previous month',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  size: 20,
                  color: g.textPrimary,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onMonthChanged(
                    DateTime(focusedMonth.year, focusedMonth.month - 1, 1),
                  );
                },
              ),
              IconButton(
                key: const Key('calendar_next_month'),
                tooltip: 'Next month',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: g.textPrimary,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onMonthChanged(
                    DateTime(focusedMonth.year, focusedMonth.month + 1, 1),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final dayName in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      dayName,
                      style: AppTheme.font(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: g.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingBlanks + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, index) {
              if (index < leadingBlanks) {
                return const SizedBox.shrink();
              }
              final day = index - leadingBlanks + 1;
              final cellDate = DateTime(
                focusedMonth.year,
                focusedMonth.month,
                day,
              );
              final isSelected = selectedDate != null &&
                  selectedDate!.year == cellDate.year &&
                  selectedDate!.month == cellDate.month &&
                  selectedDate!.day == cellDate.day;
              final isToday = now.year == cellDate.year &&
                  now.month == cellDate.month &&
                  now.day == cellDate.day;
              final hasPayout = payoutDays.contains(day);
              final hasMaturity = maturityDays.contains(day);

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  key: Key(
                    'calendar_day_${cellDate.year}_${cellDate.month}_$day',
                  ),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelectDate(isSelected ? null : cellDate);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? g.primary
                          : (isToday ? g.primarySoft : Colors.transparent),
                      borderRadius: BorderRadius.circular(10),
                      border: hasMaturity && !isSelected
                          ? Border.all(
                              color: g.warning.withValues(alpha: 0.78),
                              width: 1.3,
                            )
                          : (isToday && !isSelected
                              ? Border.all(
                                  color: g.primary.withValues(alpha: 0.45),
                                )
                              : null),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$day',
                          style: AppTheme.font(
                            fontSize: 12,
                            fontWeight: (isSelected || hasPayout || hasMaturity)
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected ? g.onPrimary : g.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (hasPayout)
                              Container(
                                width: 4.5,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: isSelected ? g.onPrimary : g.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            if (hasPayout && hasMaturity)
                              const SizedBox(width: 2),
                            if (hasMaturity)
                              Container(
                                width: 4.5,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        isSelected ? g.onPrimary : g.warning,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: g.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Payout',
                style: AppTheme.font(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: g.textSecondary,
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: g.warning, width: 1.3),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'Investment Maturity',
                style: AppTheme.font(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: g.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
