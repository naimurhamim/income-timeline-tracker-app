import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/wallet.dart';
import '../models/wallet_transaction.dart';
import '../providers/currency_provider.dart';
import '../providers/wallet_provider.dart';
import '../screens/add_investment_screen.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';
import 'app_toast.dart';
import 'calculator_keyboard.dart';

/// Opens a centered blurred transfer dialog between any two liquid wallets,
/// automatically linking any unallocated income deposit from [initialFromWalletId]
/// so downstream transfers undo cleanly if the original income is reversed.
Future<bool> showWalletTransferDialog(
  BuildContext context, {
  String? initialFromWalletId,
  String? initialSourceEntryId,
  double? suggestedAmount,
}) async {
  final walletProvider = context.read<WalletProvider>();
  final currency = context.read<CurrencyProvider>();
  final wallets = walletProvider.allWallets;

  if (wallets.length < 2) {
    showAppToast(
      context,
      'Add at least 2 accounts to transfer funds.',
      type: AppToastType.info,
    );
    return false;
  }

  final result = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (ctx) => _WalletTransferDialog(
      wallets: wallets,
      walletProvider: walletProvider,
      currency: currency,
      initialFromWalletId: initialFromWalletId,
      initialSourceEntryId: initialSourceEntryId,
      suggestedAmount: suggestedAmount,
    ),
  );

  if (result == true && context.mounted) {
    showAppToast(
      context,
      'Transfer recorded & history updated.',
      type: AppToastType.success,
    );
    return true;
  }
  return false;
}

class _WalletTransferDialog extends StatefulWidget {
  const _WalletTransferDialog({
    required this.wallets,
    required this.walletProvider,
    required this.currency,
    this.initialFromWalletId,
    this.initialSourceEntryId,
    this.suggestedAmount,
  });

  final List<WalletModel> wallets;
  final WalletProvider walletProvider;
  final CurrencyProvider currency;
  final String? initialFromWalletId;
  final String? initialSourceEntryId;
  final double? suggestedAmount;

  @override
  State<_WalletTransferDialog> createState() => _WalletTransferDialogState();
}

class _WalletTransferDialogState extends State<_WalletTransferDialog> {
  late String _fromId;
  late String _toId;
  late double _amount;
  bool _linkToDeposit = true;
  String? _selectedSourceEntryId;
  late final TextEditingController _amountController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final wallets = widget.wallets;
    var fromId = widget.initialFromWalletId ??
        wallets
            .firstWhere(
              (w) => w.id == WalletModel.defaultBankAccountId,
              orElse: () => wallets.first,
            )
            .id;
    if (!wallets.any((w) => w.id == fromId)) {
      fromId = wallets.first.id;
    }
    _fromId = fromId;
    _toId = wallets.firstWhere((w) => w.id != fromId).id;
    _amount = (widget.suggestedAmount ?? 0) > 0 ? widget.suggestedAmount! : 0.0;
    _selectedSourceEntryId = widget.initialSourceEntryId;
    _amountController = TextEditingController(
      text: _amount > 0
          ? (_amount == _amount.roundToDouble()
              ? _amount.toStringAsFixed(0)
              : _amount.toStringAsFixed(2))
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final wallets = widget.wallets;
    final walletProvider = widget.walletProvider;
    final currency = widget.currency;

    final fromWallet = wallets.firstWhere((w) => w.id == _fromId);
    final toCandidates = wallets.where((w) => w.id != _fromId).toList();
    if (!toCandidates.any((w) => w.id == _toId)) {
      _toId = toCandidates.first.id;
    }
    final activeSources = walletProvider.activeDepositSourcesForWallet(_fromId);
    if (activeSources.isNotEmpty) {
      final hasSelected = _selectedSourceEntryId != null &&
          activeSources.any((s) => s.sourceEntryId == _selectedSourceEntryId);
      if (!hasSelected) {
        _selectedSourceEntryId = activeSources.first.sourceEntryId;
      }
    } else {
      _selectedSourceEntryId = null;
    }
    final currentSource = _selectedSourceEntryId == null
        ? null
        : activeSources.firstWhere(
            (s) => s.sourceEntryId == _selectedSourceEntryId,
          );

    return AlertDialog(
      key: const Key('wallet_transfer_dialog'),
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      title: Row(
        children: [
          Icon(Icons.currency_exchange_rounded, size: 20, color: g.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Transfer Funds',
              style: AppTheme.font(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: g.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context, false),
            icon: Icon(Icons.close_rounded, size: 20, color: g.textSecondary),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'FROM ACCOUNT',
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
                children: wallets.map((w) {
                  final selected = w.id == _fromId;
                  return ChoiceChip(
                    key: Key('transfer_from_${w.id}'),
                    label: Text(
                      '${w.title} (${formatInvestmentAmount(currency, w.balance)})',
                      style: AppTheme.font(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? g.onPrimary : g.textPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: g.primary,
                    backgroundColor: g.surfaceSubtle,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? g.primary : g.border,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _fromId = w.id;
                        _selectedSourceEntryId = null;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                'TO ACCOUNT',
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
                children: toCandidates.map((w) {
                  final selected = w.id == _toId;
                  return ChoiceChip(
                    key: Key('transfer_to_${w.id}'),
                    label: Text(
                      w.title,
                      style: AppTheme.font(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? g.onPrimary : g.textPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: g.primary,
                    backgroundColor: g.surfaceSubtle,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? g.primary : g.border,
                    ),
                    onSelected: (_) => setState(() => _toId = w.id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('wallet_transfer_amount_input'),
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                onChanged: (v) {
                  _amount = double.tryParse(v.trim()) ?? 0;
                },
                decoration: InputDecoration(
                  labelText: 'Amount (${currency.symbol})',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () {
                          final fill = currentSource != null && _linkToDeposit
                              ? math.min(
                                  fromWallet.balance,
                                  currentSource.remaining,
                                )
                              : fromWallet.balance;
                          setState(() {
                            _amount = fill;
                            _amountController.text =
                                fill == fill.roundToDouble()
                                    ? fill.toStringAsFixed(0)
                                    : fill.toStringAsFixed(2);
                          });
                        },
                        child: Text(
                          currentSource != null && _linkToDeposit
                              ? 'Deposit'
                              : 'Max',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Calculator',
                        icon: Icon(
                          Icons.calculate_rounded,
                          size: 18,
                          color: g.primary,
                        ),
                        onPressed: () async {
                          final calc = await showCalculatorKeyboard(
                            context,
                            title: 'Transfer Amount',
                            initialValue: _amount,
                            currencySymbol: currency.symbol,
                            formatAmount: (v) =>
                                formatInvestmentAmount(currency, v),
                          );
                          if (calc != null && mounted) {
                            setState(() {
                              _amount = calc;
                              _amountController.text =
                                  calc == calc.roundToDouble()
                                      ? calc.toStringAsFixed(0)
                                      : calc.toStringAsFixed(2);
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (currentSource != null) ...[
                const SizedBox(height: 10),
                InkWell(
                  key: const Key('wallet_transfer_link_toggle'),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: () =>
                      setState(() => _linkToDeposit = !_linkToDeposit),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _linkToDeposit ? g.primarySoft : g.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: _linkToDeposit ? g.primary : g.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _linkToDeposit
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_off_rounded,
                          size: 16,
                          color:
                              _linkToDeposit ? g.primary : g.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Track from "${currentSource.label}"',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.font(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: g.textPrimary,
                                ),
                              ),
                              Text(
                                '${formatInvestmentAmount(currency, currentSource.remaining)} left · Reverses automatically if income undone',
                                style: AppTheme.font(
                                  fontSize: 10.5,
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
              ],
              const SizedBox(height: 10),
              TextField(
                key: const Key('wallet_transfer_note_input'),
                controller: _noteController,
                maxLines: 1,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'e.g. Monthly expenses split',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('wallet_transfer_submit_button'),
          icon: const Icon(Icons.currency_exchange_rounded, size: 16),
          label: const Text('Transfer'),
          onPressed: () async {
            final parsed =
                double.tryParse(_amountController.text.trim()) ?? _amount;
            if (parsed <= 0) {
              showAppToast(
                context,
                'Enter an amount greater than 0.',
                type: AppToastType.error,
              );
              return;
            }
            if (parsed > fromWallet.balance + 0.005) {
              showAppToast(
                context,
                'Insufficient balance in ${fromWallet.title}.',
                type: AppToastType.error,
              );
              return;
            }
            final navigator = Navigator.of(context);
            final ok = await walletProvider.transferBetweenWallets(
              fromWalletId: _fromId,
              toWalletId: _toId,
              amount: parsed,
              linkedSourceEntryId:
                  _linkToDeposit ? _selectedSourceEntryId : null,
              note: _noteController.text,
            );
            if (!mounted) return;
            navigator.pop(ok);
          },
        ),
      ],
    );
  }
}

/// Opens a centered dialog showing timestamped balance history for [walletId]
/// along with quick Transfer and Edit actions.
Future<void> showWalletHistoryDialog(
  BuildContext context, {
  required String walletId,
  required VoidCallback onEditWallet,
}) async {
  await showAppAnimatedDialog<void>(
    context: context,
    builder: (ctx) {
      final g = ctx.glass;
      final currency = ctx.watch<CurrencyProvider>();
      final walletProvider = ctx.watch<WalletProvider>();
      final wallet = walletProvider.getById(walletId);
      if (wallet == null) {
        return AlertDialog(
          backgroundColor: g.surface,
          title: const Text('Account not found'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        );
      }

      final txs = walletProvider.transactionsForWallet(walletId);
      final nameMap = {
        for (final w in walletProvider.allWallets) w.id: w.title,
      };
      final timeFmt = DateFormat('dd MMM yyyy · h:mm a');

      return AlertDialog(
        key: const Key('wallet_history_dialog'),
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: g.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                WalletModel.iconDataFor(wallet.icon),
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
                    wallet.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.font(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: g.textPrimary,
                    ),
                  ),
                  Text(
                    '${wallet.type} · ${displayInvestmentAmount(currency, wallet.balance)}',
                    style: AppTheme.font(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: g.primary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: Icon(Icons.close_rounded, size: 20, color: g.textSecondary),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('wallet_history_transfer_btn'),
                      onPressed: () async {
                        await showWalletTransferDialog(
                          ctx,
                          initialFromWalletId: wallet.id,
                        );
                      },
                      icon: const Icon(Icons.currency_exchange_rounded, size: 16),
                      label: const Text('Transfer'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('wallet_history_edit_btn'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        onEditWallet();
                      },
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 14,
                    color: g.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'ACTIVITY HISTORY',
                    style: AppTheme.font(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: g.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (txs.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: g.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    'No deposits or transfers logged yet.',
                    textAlign: TextAlign.center,
                    style: AppTheme.font(
                      fontSize: 12.5,
                      color: g.textSecondary,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: txs.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 10, color: g.border),
                    itemBuilder: (_, index) {
                      final tx = txs[index];
                      final isIncoming = tx.toWalletId == walletId;
                      final sign = isIncoming ? '+' : '-';
                      final amountColor =
                          isIncoming ? g.success : g.danger;
                      final String title;
                      if (tx.type == WalletTransaction.typeIncomeCredit) {
                        title = tx.note ?? 'Income Received';
                      } else if (tx.type == WalletTransaction.typeTransfer) {
                        if (isIncoming) {
                          final fromName =
                              nameMap[tx.fromWalletId] ?? 'Account';
                          title = 'From $fromName';
                        } else {
                          final toName = nameMap[tx.toWalletId] ?? 'Account';
                          title = 'To $toName';
                        }
                      } else {
                        title = tx.note ?? 'Balance Adjustment';
                      }

                      final remainingFromSource = isIncoming &&
                              tx.sourceEntryId != null &&
                              walletProvider.allWallets.length >= 2
                          ? walletProvider.remainingUnallocatedForSource(
                              walletId,
                              tx.sourceEntryId!,
                            )
                          : 0.0;

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            tx.type == WalletTransaction.typeTransfer
                                ? Icons.currency_exchange_rounded
                                : (tx.type ==
                                        WalletTransaction.typeIncomeCredit
                                    ? Icons.check_circle_rounded
                                    : Icons.edit_rounded),
                            size: 16,
                            color: isIncoming ? g.primary : g.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: g.textPrimary,
                                  ),
                                ),
                                Text(
                                  timeFmt.format(tx.timestamp),
                                  style: AppTheme.font(
                                    fontSize: 11,
                                    color: g.textSecondary,
                                  ),
                                ),
                                if (remainingFromSource >= 0.01) ...[
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () => showWalletTransferDialog(
                                      ctx,
                                      initialFromWalletId: walletId,
                                      initialSourceEntryId: tx.sourceEntryId,
                                      suggestedAmount: remainingFromSource,
                                    ),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.pill),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: g.primarySoft,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        '${displayInvestmentAmount(currency, remainingFromSource)} unallocated · Transfer',
                                        style: AppTheme.font(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: g.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            currency.hideBalances
                                ? '$sign${currency.symbol}•••'
                                : '$sign${formatInvestmentAmount(currency, tx.amount)}',
                            style: AppTheme.font(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: g.isMinimal ? g.textPrimary : amountColor,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
