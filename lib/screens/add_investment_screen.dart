import 'dart:math' as math;
import 'package:flutter/material.dart';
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
import '../widgets/calculator_keyboard.dart';
import '../widgets/glass_surface.dart';
import '../widgets/matured_investment_dialog.dart';
import '../widgets/receipt_form_widgets.dart';

/// Formats an investment amount cleanly (omits `.00` for whole numbers).
String formatInvestmentAmount(CurrencyProvider currency, double amount) {
  final isWhole = (amount - amount.roundToDouble()).abs() < 0.005;
  return currency.format(amount, decimalDigits: isWhole ? 0 : 2);
}

/// Privacy-aware wrapper around [formatInvestmentAmount] that masks figures
/// when Privacy Mode is enabled on [currency].
String displayInvestmentAmount(CurrencyProvider currency, double amount) {
  if (currency.hideBalances) return '${currency.symbol}•••••';
  return formatInvestmentAmount(currency, amount);
}

/// Calculates net periodic/maturity payout after deducting source tax [taxRatePercent].
({double gross, double tax, double net, DateTime defaultFirstPayoutDate})
    computeScheduledNetPayout({
  required double principal,
  required double annualRatePercent,
  required double taxRatePercent,
  required String frequency,
  required DateTime investedDate,
  DateTime? validityDate,
}) {
  final safePrincipal = math.max(0.0, principal);
  final safeRate = math.max(0.0, annualRatePercent);
  final clampedTax = taxRatePercent.clamp(0.0, 100.0);

  double periodsPerYear;
  int stepMonths;
  switch (frequency) {
    case 'monthly':
      periodsPerYear = 12.0;
      stepMonths = 1;
      break;
    case 'quarterly':
      periodsPerYear = 4.0;
      stepMonths = 3;
      break;
    case 'half_yearly':
      periodsPerYear = 2.0;
      stepMonths = 6;
      break;
    case 'yearly':
      periodsPerYear = 1.0;
      stepMonths = 12;
      break;
    default: // 'one_time'
      periodsPerYear = 1.0;
      stepMonths = 12;
  }

  final double gross;
  final DateTime defaultFirstDate;
  if (frequency == 'one_time') {
    if (validityDate != null && validityDate.isAfter(investedDate)) {
      final days = math.max(1, validityDate.difference(investedDate).inDays);
      gross = safePrincipal * (safeRate / 100.0) * (days / 365.0);
      defaultFirstDate = validityDate;
    } else {
      gross = safePrincipal * (safeRate / 100.0);
      defaultFirstDate = EntryModel.addMonthsClamped(investedDate, 12);
    }
  } else {
    gross = (safePrincipal * (safeRate / 100.0)) / periodsPerYear;
    defaultFirstDate = EntryModel.addMonthsClamped(investedDate, stepMonths);
  }

  final tax = gross * (clampedTax / 100.0);
  final net = math.max(0.0, gross - tax);
  return (
    gross: gross,
    tax: tax,
    net: net,
    defaultFirstPayoutDate: defaultFirstDate,
  );
}

/// Shows a verification dialog confirming how much principal capital was added or removed.
Future<bool> showAmountVerificationDialog(
  BuildContext context, {
  required String title,
  required double oldAmount,
  required double newAmount,
  required CurrencyProvider currency,
}) async {
  final diff = newAmount - oldAmount;
  final isAdded = diff > 0;
  final absDiff = diff.abs();
  final diffFormatted = formatInvestmentAmount(currency, absDiff);
  final oldFormatted = formatInvestmentAmount(currency, oldAmount);
  final newFormatted = formatInvestmentAmount(currency, newAmount);
  final result = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final g = ctx.glass;
      final accentColor = isAdded ? g.success : g.danger;
      return AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isAdded
                    ? Icons.add_circle_rounded
                    : Icons.remove_circle_rounded,
                color: accentColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Confirm Amount Update',
                style: AppTheme.font(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: g.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isAdded ? '+$diffFormatted Added' : '-$diffFormatted Removed',
                style: AppTheme.font(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAdded
                  ? '$diffFormatted has been added to $title. New amount will be $newFormatted.'
                  : '$diffFormatted has been removed from $title. New amount will be $newFormatted.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: g.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: g.surfaceSubtle,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _summaryRow(theme, g, 'Previous', oldFormatted),
                  const SizedBox(height: 8),
                  _summaryRow(
                    theme,
                    g,
                    'Change',
                    isAdded ? '+$diffFormatted' : '-$diffFormatted',
                    valueColor: accentColor,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1),
                  ),
                  _summaryRow(
                    theme,
                    g,
                    'New Amount',
                    newFormatted,
                    isBold: true,
                    valueColor: g.primary,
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

Widget _summaryRow(
  ThemeData theme,
  GlassTokens g,
  String label,
  String value, {
  Color? valueColor,
  bool isBold = false,
}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: theme.textTheme.bodySmall),
      Text(
        value,
        style: AppTheme.font(
          fontSize: isBold ? 15 : 13.5,
          fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          color: valueColor ?? g.textPrimary,
        ),
      ),
    ],
  );
}

/// Shows a top toast summarizing the verified addition or removal of capital.
void showAmountUpdatedSnackBar(
  BuildContext context, {
  required String title,
  required double oldAmount,
  required double newAmount,
  required CurrencyProvider currency,
  OverlayState? overlay,
}) {
  final diff = newAmount - oldAmount;
  final isAdded = diff > 0;
  final diffFormatted = formatInvestmentAmount(currency, diff.abs());
  final newFormatted = formatInvestmentAmount(currency, newAmount);

  showAppToast(
    context,
    isAdded
        ? 'Added $diffFormatted to $title · Now $newFormatted'
        : 'Removed $diffFormatted from $title · Now $newFormatted',
    type: AppToastType.success,
    overlay: overlay,
  );
}

/// Screen for adding or editing a principal investment record.
class AddInvestmentScreen extends StatefulWidget {
  final InvestmentModel? editInvestment;

  const AddInvestmentScreen({super.key, this.editInvestment});

  @override
  State<AddInvestmentScreen> createState() => _AddInvestmentScreenState();
}

class _AddInvestmentScreenState extends State<AddInvestmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _rateController = TextEditingController(text: '9');
  final _fixedPayoutController = TextEditingController();

  late String _selectedType;
  late String _selectedIcon;
  late String _selectedColor;
  late DateTime _selectedDate;
  DateTime? _validityDate;
  late double _amount;
  final List<InvestmentTypePreset> _sessionCustomTypes = [];

  bool _scheduleReturn = false;
  bool _useRateMode = true;
  double _taxRatePercent = 10.0;
  String _returnFrequency = 'monthly';
  DateTime? _firstPayoutDate;

  bool get isEditing => widget.editInvestment != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.editInvestment;
    if (existing != null) {
      _titleController.text = existing.title;
      _notesController.text = existing.notes ?? '';
      _selectedType = existing.type;
      _selectedIcon = existing.icon;
      _selectedColor = existing.color;
      _selectedDate = existing.investedDate;
      _validityDate = existing.validityDate;
      _amount = existing.amount;
    } else {
      final first = InvestmentModel.defaultTypes.first;
      _selectedType = first.name;
      _selectedIcon = first.icon;
      _selectedColor = first.color;
      _selectedDate = DateTime.now();
      _validityDate = null;
      _amount = 0;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _rateController.dispose();
    _fixedPayoutController.dispose();
    super.dispose();
  }

  List<InvestmentTypePreset> _collectTypes(InvestmentProvider provider) {
    final presets = <InvestmentTypePreset>[...provider.allAvailableTypePresets];
    final seen = presets.map((p) => p.name.trim().toLowerCase()).toSet();

    for (final custom in _sessionCustomTypes) {
      final key = custom.name.trim().toLowerCase();
      if (key.isNotEmpty && !seen.contains(key)) {
        seen.add(key);
        presets.add(custom);
      }
    }
    return presets;
  }

  Future<void> _openCalculator(
    CurrencyProvider currency,
    FormFieldState<double> fieldState,
  ) async {
    final title = _titleController.text.trim();
    final result = await showCalculatorKeyboard(
      context,
      initialValue: _amount > 0 ? _amount : null,
      title: title.isNotEmpty ? title : '$_selectedType Principal',
      currencySymbol: currency.symbol,
      formatAmount: (v) => formatInvestmentAmount(currency, v),
    );
    if (result == null || !mounted) return;
    setState(() => _amount = result);
    fieldState.didChange(result);
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickValidityDate() async {
    final now = DateTime.now();
    final fallbackBase = _selectedDate.isAfter(now) ? _selectedDate : now;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _validityDate ?? fallbackBase.add(const Duration(days: 365)),
      firstDate: DateTime(1990),
      lastDate: DateTime(2150),
    );
    if (picked != null && mounted) {
      setState(() => _validityDate = picked);
    }
  }

  Future<void> _showCustomTypeDialog(BuildContext context) async {
    final created = await showReceiptCustomTypeDialog(
      context: context,
      title: 'Custom Investment Type',
      hintText: 'e.g. Business, Land, Crypto',
      iconOptions: InvestmentModel.iconOptions,
      initialIcon: 'wallet',
      initialColor: '#1B3A4B',
      inputKey: const Key('custom_investment_type_name_input'),
    );

    if (created == null || !mounted) return;
    final preset = InvestmentTypePreset(
      name: created.name,
      icon: created.icon,
      color: created.color,
    );
    setState(() {
      _sessionCustomTypes.add(preset);
      _selectedType = preset.name;
      _selectedIcon = preset.icon;
      _selectedColor = preset.color;
    });
  }

  EntryProvider? _maybeReadEntryProvider(BuildContext context) {
    try {
      return context.read<EntryProvider>();
    } catch (_) {
      return null;
    }
  }

  EntryProvider? _maybeWatchEntryProvider(BuildContext context) {
    try {
      return context.watch<EntryProvider>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _confirmDelete() async {
    final existing = widget.editInvestment;
    if (existing == null) return;
    final g = context.glass;
    final currency = context.read<CurrencyProvider>();
    final provider = context.read<InvestmentProvider>();
    final entryProvider = _maybeReadEntryProvider(context);
    final navigator = Navigator.of(context);
    final upcomingLinked = entryProvider?.upcomingEntriesForInvestment(
          existing.id,
        ) ??
        const <EntryModel>[];
    var removeUpcomingLinked = upcomingLinked.isNotEmpty;

    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: const Text('Delete Investment?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Remove "${existing.title}" (${formatInvestmentAmount(currency, existing.amount)}) from your principal investments?',
              ),
              if (upcomingLinked.isNotEmpty) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: removeUpcomingLinked,
                  onChanged: (v) =>
                      setDialogState(() => removeUpcomingLinked = v ?? false),
                  title: Text(
                    'Also remove ${upcomingLinked.length} upcoming scheduled ${upcomingLinked.length == 1 ? 'payout' : 'payouts'}',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ],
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
      ),
    );

    if (confirmed != true) return;
    await provider.deleteInvestment(existing.id);
    if (removeUpcomingLinked && entryProvider != null) {
      await entryProvider.deleteUpcomingEntriesForInvestment(existing.id);
    }
    if (!mounted) return;
    showAppToast(context, 'Moved "${existing.title}" to Trash');
    navigator.pop();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    final notesText = _notesController.text.trim();
    final notes = notesText.isEmpty ? null : notesText;
    final provider = context.read<InvestmentProvider>();
    final currency = context.read<CurrencyProvider>();
    final navigator = Navigator.of(context);

    if (isEditing) {
      final old = widget.editInvestment!;
      final amountChanged = (_amount - old.amount).abs() >= 0.01;
      if (amountChanged) {
        final confirmed = await showAmountVerificationDialog(
          context,
          title: title,
          oldAmount: old.amount,
          newAmount: _amount,
          currency: currency,
        );
        if (!confirmed || !mounted) return;
      }

      final updated = old.copyWith(
        title: title,
        amount: _amount,
        type: _selectedType,
        icon: _selectedIcon,
        color: _selectedColor,
        investedDate: _selectedDate,
        validityDate: _validityDate,
        notes: notes,
        updatedAt: DateTime.now(),
      );
      await provider.updateInvestment(updated);
      if (!mounted) return;

      if (amountChanged) {
        showAmountUpdatedSnackBar(
          context,
          title: title,
          oldAmount: old.amount,
          newAmount: _amount,
          currency: currency,
        );
      } else {
        showAppToast(
          context,
          'Updated $title',
          type: AppToastType.success,
        );
      }
      navigator.pop();
      return;
    }

    final investment = InvestmentModel(
      title: title,
      amount: _amount,
      type: _selectedType,
      icon: _selectedIcon,
      color: _selectedColor,
      investedDate: _selectedDate,
      validityDate: _validityDate,
      notes: notes,
    );
    await provider.addInvestment(investment);
    if (!mounted) return;

    var createdLinkedIncome = false;
    double? scheduledNetAmount;
    if (_scheduleReturn) {
      final rateVal = double.tryParse(_rateController.text.trim()) ?? 0;
      final fixedVal = double.tryParse(_fixedPayoutController.text.trim()) ?? 0;
      final calc = computeScheduledNetPayout(
        principal: _amount,
        annualRatePercent: rateVal,
        taxRatePercent: _taxRatePercent,
        frequency: _returnFrequency,
        investedDate: _selectedDate,
        validityDate: _validityDate,
      );
      final netPayout = _useRateMode ? calc.net : fixedVal;
      if (netPayout > 0) {
        final entryProvider = context.read<EntryProvider>();
        final cats = context.read<CategoryProvider>().categories;
        String? matchedCategoryId;
        for (final c in cats) {
          if (c.name.trim().toLowerCase() ==
              _selectedType.trim().toLowerCase()) {
            matchedCategoryId = c.id;
            break;
          }
        }
        final isRec = _returnFrequency != 'one_time';
        final payoutDate = _firstPayoutDate ?? calc.defaultFirstPayoutDate;
        final scheduledEntry = EntryModel(
          title: '$title Return',
          amount: double.parse(netPayout.toStringAsFixed(2)),
          expectedDate: payoutDate,
          type: _selectedType,
          categoryId: matchedCategoryId,
          isRecurring: isRec,
          recurringType: isRec ? _returnFrequency : null,
          recurringEndDate: isRec ? _validityDate : null,
          linkedInvestmentId: investment.id,
          taxRatePercent: _useRateMode ? _taxRatePercent : null,
        );
        await entryProvider.addEntry(scheduledEntry);
        createdLinkedIncome = true;
        scheduledNetAmount = scheduledEntry.amount;
      }
    }

    if (!mounted) return;
    final totalAfter = provider.totalInvested;
    showAppToast(
      context,
      createdLinkedIncome && scheduledNetAmount != null
          ? 'Added $title & scheduled net ${formatInvestmentAmount(currency, scheduledNetAmount)} return!'
          : 'Added ${formatInvestmentAmount(currency, _amount)} to $title · Total Invested: ${formatInvestmentAmount(currency, totalAfter)}',
      type: AppToastType.success,
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final provider = context.watch<InvestmentProvider>();
    final currency = context.watch<CurrencyProvider>();
    final types = _collectTypes(provider);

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
                children: [
                  ReceiptHeaderBar(
                    title: isEditing ? 'Edit Investment' : 'New Investment',
                    onClose: () => Navigator.pop(context),
                    trailing: isEditing
                        ? GlassCircleButton(
                            icon: Icons.delete_outline_rounded,
                            iconColor: g.isMinimal ? g.textPrimary : g.danger,
                            tooltip: 'Delete Investment',
                            size: 40,
                            onTap: _confirmDelete,
                          )
                        : null,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xl,
                      ),
                      child: Form(
                        key: _formKey,
                        child: ReceiptSlipCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (isEditing &&
                                  widget.editInvestment!.daysUntilValidity() !=
                                      null &&
                                  widget.editInvestment!
                                          .daysUntilValidity()! <=
                                      0) ...[
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    key: const Key('edit_matured_action_banner'),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    onTap: () async {
                                      final navigator = Navigator.of(context);
                                      final handled =
                                          await showMaturedInvestmentDialog(
                                        context,
                                        investment: widget.editInvestment!,
                                      );
                                      if (handled && mounted) {
                                        navigator.pop();
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: g.primarySoft,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.md,
                                        ),
                                        border: Border.all(
                                          color: g.primary
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            widget.editInvestment!.isMatured()
                                                ? Icons.warning_rounded
                                                : Icons.today_rounded,
                                            size: 16,
                                            color: g.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              widget.editInvestment!.isMatured()
                                                  ? 'Investment Matured · Tap to Renew or Encash'
                                                  : 'Matures Today · Tap to Renew or Encash',
                                              style: AppTheme.font(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: g.primary,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 18,
                                            color: g.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              _buildReceiptHeroSection(theme, g, currency),
                              const DashedReceiptDivider(),
                              _buildTypeSection(theme, g, isDark, types),
                              const DashedReceiptDivider(),
                              ReceiptKeyValueRow(
                                label: 'Invested Date',
                                onTap: _pickDate,
                                showChevron: true,
                                value: Text(
                                  DateFormat('EEE, MMM d, yyyy')
                                      .format(_selectedDate),
                                ),
                              ),
                              ReceiptExpiryRow(
                                rowKey: const Key('investment_expiry_row'),
                                label: 'Expiry Date',
                                date: _validityDate,
                                formattedDate: _validityDate != null
                                    ? DateFormat('MMM d, yyyy')
                                        .format(_validityDate!)
                                    : null,
                                helperText: _validityDate != null
                                    ? 'You will be notified 30 days, 7 days, and on maturity day.'
                                    : null,
                                onPick: _pickValidityDate,
                                onClear: () =>
                                    setState(() => _validityDate = null),
                              ),
                              if (!isEditing)
                                _buildScheduleReturnSection(
                                  theme,
                                  g,
                                  currency,
                                )
                              else
                                _buildExistingReturnSummary(
                                  theme,
                                  g,
                                  currency,
                                ),
                              const SizedBox(height: AppSpacing.md),
                              _buildNotesSection(theme, g),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  ReceiptPrimaryButton(
                    label: isEditing ? 'Update Investment' : 'Add Investment',
                    icon: isEditing ? Icons.save_rounded : Icons.add_rounded,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptHeroSection(
    ThemeData theme,
    GlassTokens g,
    CurrencyProvider currency,
  ) {
    final editDiff = isEditing ? _amount - widget.editInvestment!.amount : 0.0;
    final hasEditDelta = isEditing && editDiff.abs() >= 0.01;
    final isAdded = editDiff > 0;
    final hasAmount = _amount > 0 || isEditing;

    return Column(
      children: [
        FormField<double>(
          initialValue: _amount,
          validator: (val) {
            final v = val ?? _amount;
            if (!isEditing && v <= 0) {
              return 'Please enter a principal amount greater than 0';
            }
            if (v < 0) return 'Amount cannot be negative';
            return null;
          },
          builder: (fieldState) {
            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('investment_amount_tap'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openCalculator(currency, fieldState),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: fieldState.hasError
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: g.danger.withValues(alpha: 0.7),
                              ),
                            )
                          : null,
                      child: Column(
                        children: [
                          Text(
                            'PRINCIPAL AMOUNT',
                            style: theme.textTheme.labelSmall?.copyWith(
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                              color: g.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              hasAmount
                                  ? formatInvestmentAmount(currency, _amount)
                                  : '${currency.symbol}0',
                              style: AppTheme.font(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.0,
                                color: hasAmount
                                    ? g.textPrimary
                                    : g.textSecondary.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          ReceiptHeroCalculatorBadge(
                            label: hasAmount
                                ? 'Tap to recalculate'
                                : 'Tap to calculate',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (fieldState.hasError) ...[
                  const SizedBox(height: 6),
                  Text(
                    fieldState.errorText!,
                    textAlign: TextAlign.center,
                    style: AppTheme.font(color: g.danger, fontSize: 12),
                  ),
                ],
                if (hasEditDelta) ...[
                  const SizedBox(height: 10),
                  ReceiptEditDeltaPill(
                    isAdded: isAdded,
                    message: isAdded
                        ? 'Added ${formatInvestmentAmount(currency, editDiff.abs())} · New amount: ${formatInvestmentAmount(currency, _amount)}'
                        : 'Removed ${formatInvestmentAmount(currency, editDiff.abs())} · New amount: ${formatInvestmentAmount(currency, _amount)}',
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _titleController,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.sentences,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: g.textPrimary,
          ),
          decoration: receiptBorderlessDecoration(
            hintText: 'Title (e.g. Sonali Bank FD, 2 Vori Gold)',
            hintStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: g.textSecondary.withValues(alpha: 0.65),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'Title is required' : null,
        ),
      ],
    );
  }

  Widget _buildTypeSection(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    List<InvestmentTypePreset> types,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'INVESTMENT TYPE',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: g.textSecondary,
              ),
            ),
            const Spacer(),
            ReceiptHeaderCustomChip(
              chipKey: const Key('investment_custom_type_chip'),
              onTap: () => _showCustomTypeDialog(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < types.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Builder(
                  builder: (context) {
                    final preset = types[i];
                    final isSelected = _selectedType.trim().toLowerCase() ==
                        preset.name.trim().toLowerCase();
                    final color = AppColors.adaptiveColor(
                      preset.displayColor,
                      isDark,
                    );

                    return ReceiptChoiceChip(
                      label: preset.name,
                      icon: InvestmentModel.iconDataFor(preset.icon),
                      iconColor: g.textSecondary,
                      accentColor: color,
                      selected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedType = preset.name;
                          _selectedIcon = preset.icon;
                          _selectedColor = preset.color;
                        });
                      },
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExistingReturnSummary(
    ThemeData theme,
    GlassTokens g,
    CurrencyProvider currency,
  ) {
    final existing = widget.editInvestment;
    if (existing == null) return const SizedBox.shrink();
    final entryProvider = _maybeWatchEntryProvider(context);
    if (entryProvider == null) return const SizedBox.shrink();
    final linked = entryProvider.entriesForInvestment(existing.id);
    if (linked.isEmpty) return const SizedBox.shrink();
    final earned = entryProvider.totalEarnedForInvestment(existing.id);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: g.surfaceSubtle,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: g.border),
        ),
        child: Row(
          children: [
            Icon(Icons.trending_up_rounded, size: 17, color: g.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${linked.length} linked income ${linked.length == 1 ? 'schedule' : 'entries'}',
                style: AppTheme.font(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: g.textPrimary,
                ),
              ),
            ),
            Text(
              'Earned ${formatInvestmentAmount(currency, earned)}',
              style: AppTheme.font(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: g.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleReturnSection(
    ThemeData theme,
    GlassTokens g,
    CurrencyProvider currency,
  ) {
    final rateVal = double.tryParse(_rateController.text.trim()) ?? 0;
    final calc = computeScheduledNetPayout(
      principal: _amount,
      annualRatePercent: rateVal,
      taxRatePercent: _taxRatePercent,
      frequency: _returnFrequency,
      investedDate: _selectedDate,
      validityDate: _validityDate,
    );
    final firstDate = _firstPayoutDate ?? calc.defaultFirstPayoutDate;
    const freqLabels = [
      ('monthly', 'Monthly'),
      ('quarterly', 'Quarterly'),
      ('half_yearly', 'Half-Yearly'),
      ('yearly', 'Yearly'),
      ('one_time', 'One-time'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReceiptKeyValueRow(
          rowKey: const Key('investment_schedule_return_row'),
          label: 'Schedule Return to Income',
          onTap: () => setState(() => _scheduleReturn = !_scheduleReturn),
          showBottomBorder: !_scheduleReturn,
          value: Switch(
            key: const Key('investment_schedule_return_toggle'),
            value: _scheduleReturn,
            onChanged: (v) => setState(() => _scheduleReturn = v),
            activeThumbColor: g.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_scheduleReturn
              ? const SizedBox.shrink()
              : Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: g.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: g.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CompactSelectChip(
                            label: '% Rate & Tax',
                            selected: _useRateMode,
                            onTap: () => setState(() => _useRateMode = true),
                          ),
                          const SizedBox(width: 8),
                          CompactSelectChip(
                            label: 'Fixed Net',
                            selected: !_useRateMode,
                            onTap: () => setState(() => _useRateMode = false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_useRateMode) ...[
                        TextFormField(
                          key: const Key('investment_rate_input'),
                          controller: _rateController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Annual Return Rate (%)',
                            hintText: 'e.g. 9.6',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'SOURCE TAX (AIT %)',
                          style: AppTheme.font(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                            color: g.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final taxOpt in [0.0, 10.0, 15.0, 20.0])
                              CompactSelectChip(
                                key: Key('tax_chip_${taxOpt.toInt()}'),
                                label: '${taxOpt.toInt()}%',
                                selected:
                                    (_taxRatePercent - taxOpt).abs() < 0.01,
                                onTap: () => setState(
                                  () => _taxRatePercent = taxOpt,
                                ),
                              ),
                          ],
                        ),
                      ] else
                        TextFormField(
                          key: const Key('investment_fixed_payout_input'),
                          controller: _fixedPayoutController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Net Payout per Cycle (${currency.symbol})',
                            hintText: 'Amount received after tax',
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        'PAYOUT FREQUENCY',
                        style: AppTheme.font(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: g.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < freqLabels.length; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              CompactSelectChip(
                                label: freqLabels[i].$2,
                                selected:
                                    _returnFrequency == freqLabels[i].$1,
                                onTap: () => setState(() {
                                  _returnFrequency = freqLabels[i].$1;
                                  _firstPayoutDate = null;
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final picked = await showAppDatePicker(
                            context: context,
                            initialDate: firstDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null && mounted) {
                            setState(() => _firstPayoutDate = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Text(
                                'First Payout Date',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: g.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                DateFormat('dd MMM yyyy').format(firstDate),
                                style: AppTheme.font(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: g.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_useRateMode && _amount > 0 && calc.net > 0) ...[
                        const Divider(height: 12),
                        Text(
                          _taxRatePercent > 0
                              ? 'Gross ${formatInvestmentAmount(currency, calc.gross)} - ${_taxRatePercent.toInt()}% tax = Net ${formatInvestmentAmount(currency, calc.net)}'
                              : 'Estimated Net Payout: ${formatInvestmentAmount(currency, calc.net)}',
                          style: AppTheme.font(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: g.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildNotesSection(ThemeData theme, GlassTokens g) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'NOTES',
          style: theme.textTheme.labelSmall?.copyWith(
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: g.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _notesController,
          maxLines: 3,
          minLines: 1,
          style: theme.textTheme.bodyMedium?.copyWith(color: g.textPrimary),
          decoration: receiptBorderlessDecoration(
            hintText: 'e.g. Bank name, account no., gold weight...',
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: g.textSecondary.withValues(alpha: 0.6),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
          ),
        ),
      ],
    );
  }
}
