import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../models/investment.dart';
import '../models/trash_item.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/wallet_provider.dart';
import '../screens/add_investment_screen.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';
import 'app_toast.dart';
import 'calculator_keyboard.dart';
import 'receipt_form_widgets.dart';

EntryProvider? _maybeReadEntryProvider(BuildContext context) {
  try {
    return context.read<EntryProvider>();
  } catch (_) {
    return null;
  }
}

/// Prompts the user to either **Renew** a matured (or maturing-today)
/// investment to a new expiry date or **Encash** its principal into a Cash
/// wallet (moving the closed investment to Trash with cascading Restore).
Future<bool> showMaturedInvestmentDialog(
  BuildContext context, {
  required InvestmentModel investment,
}) async {
  final result = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (_) => _MaturedInvestmentDialog(investment: investment),
  );
  return result == true;
}

class _MaturedInvestmentDialog extends StatefulWidget {
  const _MaturedInvestmentDialog({required this.investment});

  final InvestmentModel investment;

  @override
  State<_MaturedInvestmentDialog> createState() =>
      _MaturedInvestmentDialogState();
}

class _MaturedInvestmentDialogState extends State<_MaturedInvestmentDialog> {
  static const List<(int months, String label)> _tenures = [
    (6, '+6m'),
    (12, '+1y'),
    (24, '+2y'),
    (36, '+3y'),
  ];

  bool _isRenewMode = true;
  late DateTime _renewDate;
  int? _selectedMonths = 12;
  bool _extendLinkedSchedule = true;

  // Null means credit into auto-created or existing "Bank Account".
  String? _selectedWalletId;
  bool _removeUpcomingLinked = true;
  bool _isSubmitting = false;

  late final TextEditingController _amountController;
  late double _amount;

  @override
  void initState() {
    super.initState();
    _amount = widget.investment.amount;
    _amountController = TextEditingController(
      text: _amount == _amount.roundToDouble()
          ? _amount.toStringAsFixed(0)
          : _amount.toStringAsFixed(2),
    );
    _renewDate = _computeRenewDate(12);
  }

  DateTime _computeRenewDate(int months) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final validity = widget.investment.validityDate;
    final base = validity == null ||
            DateTime(validity.year, validity.month, validity.day)
                .isBefore(today)
        ? today
        : validity;
    return EntryModel.addMonthsClamped(base, months);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _openAmountCalculator(CurrencyProvider currency) async {
    final calc = await showCalculatorKeyboard(
      context,
      title: _isRenewMode ? 'Renewed Principal' : 'Encashed Amount',
      initialValue: _amount,
      currencySymbol: currency.symbol,
      formatAmount: (v) => formatInvestmentAmount(currency, v),
    );
    if (calc != null && mounted) {
      setState(() {
        _amount = calc;
        _amountController.text = calc == calc.roundToDouble()
            ? calc.toStringAsFixed(0)
            : calc.toStringAsFixed(2);
      });
    }
  }

  Future<void> _pickCustomRenewDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _renewDate.isAfter(today) ? _renewDate : today,
      firstDate: today,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _renewDate = picked;
        _selectedMonths = null;
      });
    }
  }

  Future<void> _submitRenew({
    required InvestmentProvider invProvider,
    required EntryProvider? entryProvider,
  }) async {
    final parsed = double.tryParse(_amountController.text.trim()) ?? _amount;
    if (parsed <= 0) {
      showAppToast(
        context,
        'Enter an amount greater than 0.',
        type: AppToastType.error,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final navigator = Navigator.of(context);
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    try {
      final updated = widget.investment.copyWith(
        amount: parsed,
        validityDate: _renewDate,
        updatedAt: DateTime.now(),
      );
      await invProvider.updateInvestment(updated);

      var extendedCount = 0;
      if (_extendLinkedSchedule && entryProvider != null) {
        extendedCount = await entryProvider.extendLinkedRecurringEndDate(
          widget.investment.id,
          _renewDate,
        );
      }

      if (!mounted) return;
      final dateStr = DateFormat('dd MMM yyyy').format(_renewDate);
      showAppToast(
        context,
        extendedCount > 0
            ? 'Renewed till $dateStr & extended income schedule.'
            : 'Renewed "${widget.investment.title}" till $dateStr.',
        type: AppToastType.success,
        overlay: rootOverlay,
      );
      navigator.pop(true);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _submitEncash({
    required InvestmentProvider invProvider,
    required WalletProvider walletProvider,
    required EntryProvider? entryProvider,
    required CurrencyProvider currency,
  }) async {
    final parsed = double.tryParse(_amountController.text.trim()) ?? _amount;
    if (parsed <= 0) {
      showAppToast(
        context,
        'Enter an encashment amount greater than 0.',
        type: AppToastType.error,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final navigator = Navigator.of(context);
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    try {
      final encashSourceId =
          'encash_${widget.investment.id}_${DateTime.now().millisecondsSinceEpoch}';
      final creditedWallet = await walletProvider.recordEncashCredit(
        encashSourceId: encashSourceId,
        title: widget.investment.title,
        amount: parsed,
        targetWalletId: _selectedWalletId,
      );

      await invProvider.deleteInvestment(
        widget.investment.id,
        moveToTrash: true,
        reason: TrashItem.reasonEncashed,
        encashSourceId: encashSourceId,
      );

      if (_removeUpcomingLinked && entryProvider != null) {
        await entryProvider.deleteUpcomingEntriesForInvestment(
          widget.investment.id,
          moveToTrash: true,
        );
      }

      if (!mounted) return;
      showAppToast(
        context,
        'Credited ${formatInvestmentAmount(currency, parsed)} to ${creditedWallet.title} · Moved asset to Trash.',
        type: AppToastType.success,
        overlay: rootOverlay,
      );
      navigator.pop(true);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);
    final invProvider = context.read<InvestmentProvider>();
    final walletProvider = context.read<WalletProvider>();
    final entryProvider = _maybeReadEntryProvider(context);
    final currency = context.watch<CurrencyProvider>();

    final upcomingLinked =
        entryProvider?.upcomingEntriesForInvestment(widget.investment.id) ??
            const <EntryModel>[];
    final hasLinkedRecurring = upcomingLinked.any((e) => e.isRecurring);

    final wallets = walletProvider.allWallets;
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
        .where(
            (w) => existingDefaultBank == null || w.id != existingDefaultBank.id)
        .toList();

    final expiryLabel = widget.investment.validityDate != null
        ? DateFormat('dd MMM yyyy').format(widget.investment.validityDate!)
        : 'Matured';

    return AlertDialog(
      key: const Key('matured_investment_dialog'),
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: g.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              widget.investment.isMatured()
                  ? Icons.warning_rounded
                  : Icons.today_rounded,
              size: 18,
              color: g.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.investment.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.font(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: g.textPrimary,
                  ),
                ),
                Text(
                  '${widget.investment.isMatured() ? 'Matured' : 'Matures'} · $expiryLabel',
                  style: AppTheme.font(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: g.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.pop(context, false),
            icon: Icon(Icons.close_rounded, size: 20, color: g.textSecondary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: SizedBox(
        width: 350,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: CompactSelectChip(
                      key: const Key('matured_mode_renew'),
                      icon: Icons.repeat_rounded,
                      label: 'Renew Asset',
                      selected: _isRenewMode,
                      onTap: () => setState(() => _isRenewMode = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: CompactSelectChip(
                      key: const Key('matured_mode_encash'),
                      icon: Icons.currency_exchange_rounded,
                      label: 'Encash',
                      selected: !_isRenewMode,
                      onTap: () => setState(() => _isRenewMode = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: Key(
                  _isRenewMode
                      ? 'matured_renew_amount_input'
                      : 'matured_encash_amount_input',
                ),
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                onChanged: (v) => _amount = double.tryParse(v.trim()) ?? 0,
                decoration: InputDecoration(
                  labelText: _isRenewMode
                      ? 'Renewed Principal (${currency.symbol})'
                      : 'Amount to Credit (${currency.symbol})',
                  suffixIcon: IconButton(
                    tooltip: 'Calculator',
                    icon: Icon(
                      Icons.calculate_rounded,
                      size: 18,
                      color: g.primary,
                    ),
                    onPressed: () => _openAmountCalculator(currency),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_isRenewMode) ...[
                Text(
                  'EXTEND VALIDITY BY',
                  style: AppTheme.font(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: g.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final option in _tenures)
                      CompactSelectChip(
                        key: Key('renew_tenure_${option.$1}'),
                        label: option.$2,
                        selected: _selectedMonths == option.$1,
                        onTap: () => setState(() {
                          _selectedMonths = option.$1;
                          _renewDate = _computeRenewDate(option.$1);
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: _pickCustomRenewDate,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: g.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: g.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: g.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'New Expiry Date',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: g.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          DateFormat('dd MMM yyyy').format(_renewDate),
                          style: AppTheme.font(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: g.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasLinkedRecurring) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => setState(
                      () => _extendLinkedSchedule = !_extendLinkedSchedule,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _extendLinkedSchedule
                            ? g.primarySoft
                            : g.surfaceSubtle,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: _extendLinkedSchedule ? g.primary : g.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _extendLinkedSchedule
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_off_rounded,
                            size: 16,
                            color: _extendLinkedSchedule
                                ? g.primary
                                : g.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Extend linked income schedule to new expiry',
                              style: AppTheme.font(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: g.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ] else ...[
                Text(
                  'CREDIT TO ACCOUNT',
                  style: AppTheme.font(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: g.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    CompactSelectChip(
                      key: const Key('encash_wallet_default'),
                      icon: Icons.account_balance_rounded,
                      label: existingDefaultBank != null
                          ? existingDefaultBank.title
                          : '${WalletModel.defaultBankAccountTitle} (Auto)',
                      selected: _selectedWalletId == null,
                      onTap: () => setState(() => _selectedWalletId = null),
                    ),
                    for (final w in otherWallets)
                      CompactSelectChip(
                        key: Key('encash_wallet_${w.id}'),
                        label: w.title,
                        selected: _selectedWalletId == w.id,
                        onTap: () => setState(() => _selectedWalletId = w.id),
                      ),
                  ],
                ),
                if (upcomingLinked.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => setState(
                      () => _removeUpcomingLinked = !_removeUpcomingLinked,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _removeUpcomingLinked
                            ? g.primarySoft
                            : g.surfaceSubtle,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: _removeUpcomingLinked ? g.primary : g.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _removeUpcomingLinked
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_off_rounded,
                            size: 16,
                            color: _removeUpcomingLinked
                                ? g.primary
                                : g.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Move ${upcomingLinked.length} upcoming payout(s) to Trash (keeps received history)',
                              style: AppTheme.font(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: g.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Closed asset moves to Trash · Restoring reverses this credit automatically.',
                  style: AppTheme.font(
                    fontSize: 11,
                    color: g.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: Key(
            _isRenewMode
                ? 'confirm_renew_investment_button'
                : 'confirm_encash_investment_button',
          ),
          icon: Icon(
            _isRenewMode
                ? Icons.check_rounded
                : Icons.currency_exchange_rounded,
            size: 16,
          ),
          label: Text(_isRenewMode ? 'Renew' : 'Encash'),
          onPressed: _isSubmitting
              ? null
              : () => _isRenewMode
                  ? _submitRenew(
                      invProvider: invProvider,
                      entryProvider: entryProvider,
                    )
                  : _submitEncash(
                      invProvider: invProvider,
                      walletProvider: walletProvider,
                      entryProvider: entryProvider,
                      currency: currency,
                    ),
        ),
      ],
    );
  }
}
