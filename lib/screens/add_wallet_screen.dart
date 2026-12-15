import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_toast.dart';
import '../widgets/calculator_keyboard.dart';
import '../widgets/glass_surface.dart';
import '../widgets/receipt_form_widgets.dart';
import 'add_investment_screen.dart';

/// Add or edit a liquid cash account (Bank, bKash, Nagad, Cash, custom).
class AddWalletScreen extends StatefulWidget {
  final WalletModel? editWallet;

  const AddWalletScreen({super.key, this.editWallet});

  @override
  State<AddWalletScreen> createState() => _AddWalletScreenState();
}

class _AddWalletScreenState extends State<AddWalletScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedType;
  late String _selectedIcon;
  late String _selectedColor;
  late double _balance;
  final List<WalletTypePreset> _sessionCustomTypes = [];

  bool get isEditing => widget.editWallet != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.editWallet;
    if (existing != null) {
      _titleController.text = existing.title;
      _notesController.text = existing.notes ?? '';
      _selectedType = existing.type;
      _selectedIcon = existing.icon;
      _selectedColor = existing.color;
      _balance = existing.balance;
    } else {
      final first = WalletModel.defaultTypes.first;
      _selectedType = first.name;
      _selectedIcon = first.icon;
      _selectedColor = first.color;
      _balance = 0;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  List<WalletTypePreset> _collectTypes(WalletProvider provider) {
    final presets = <WalletTypePreset>[...provider.allAvailableTypePresets];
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
      initialValue: _balance > 0 ? _balance : null,
      title: title.isNotEmpty ? title : '$_selectedType Balance',
      currencySymbol: currency.symbol,
      formatAmount: (v) => formatInvestmentAmount(currency, v),
    );
    if (result == null || !mounted) return;
    setState(() => _balance = result);
    fieldState.didChange(result);
  }

  Future<void> _showCustomTypeDialog(BuildContext context) async {
    final nameController = TextEditingController();
    var chosenIcon = 'wallet';
    var chosenColor = '#14452F';
    String? nameError;
    final g = context.glass;

    final created = await showDialog<WalletTypePreset>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: const Text('Custom Account Type'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'e.g. Upay, Savings Box, PayPal',
                    errorText: nameError,
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Icon'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: WalletModel.iconOptions.entries.map((e) {
                    final isSelected = chosenIcon == e.key;
                    return GestureDetector(
                      onTap: () => setDialogState(() => chosenIcon = e.key),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isSelected ? g.primary : g.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          e.value,
                          color: isSelected ? g.onPrimary : g.textSecondary,
                          size: 20,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text('Color'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppColors.categoryColors.map((color) {
                    final hex =
                        '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                    final isSelected = chosenColor == hex;
                    return GestureDetector(
                      onTap: () => setDialogState(() => chosenColor = hex),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: Colors.white, width: 3)
                              : null,
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.5),
                                    blurRadius: 8,
                                  ),
                                ]
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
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
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => nameError = 'Type name is required');
                  return;
                }
                Navigator.pop(
                  ctx,
                  WalletTypePreset(
                    name: name,
                    icon: chosenIcon,
                    color: chosenColor,
                  ),
                );
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();

    if (created == null || !mounted) return;
    setState(() {
      _sessionCustomTypes.add(created);
      _selectedType = created.name;
      _selectedIcon = created.icon;
      _selectedColor = created.color;
    });
  }

  Future<void> _confirmDelete() async {
    final existing = widget.editWallet;
    if (existing == null) return;
    final g = context.glass;
    final currency = context.read<CurrencyProvider>();
    final provider = context.read<WalletProvider>();
    final navigator = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Delete Cash Account?'),
        content: Text(
          'Remove "${existing.title}" (${formatInvestmentAmount(currency, existing.balance)}) from your cash accounts?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : AppColors.error,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await provider.deleteWallet(existing.id);
    if (!mounted) return;
    showAppToast(context, 'Deleted "${existing.title}"');
    navigator.pop();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    final notesText = _notesController.text.trim();
    final notes = notesText.isEmpty ? null : notesText;
    final provider = context.read<WalletProvider>();
    final currency = context.read<CurrencyProvider>();
    final navigator = Navigator.of(context);

    if (isEditing) {
      final old = widget.editWallet!;
      final balanceChanged = (_balance - old.balance).abs() >= 0.01;
      if (balanceChanged) {
        final confirmed = await showAmountVerificationDialog(
          context,
          title: title,
          oldAmount: old.balance,
          newAmount: _balance,
          currency: currency,
        );
        if (!confirmed || !mounted) return;
      }

      final updated = old.copyWith(
        title: title,
        balance: _balance,
        type: _selectedType,
        icon: _selectedIcon,
        color: _selectedColor,
        notes: notes,
        updatedAt: DateTime.now(),
      );
      await provider.updateWallet(updated);
      if (!mounted) return;

      if (balanceChanged) {
        showAmountUpdatedSnackBar(
          context,
          title: title,
          oldAmount: old.balance,
          newAmount: _balance,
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

    final wallet = WalletModel(
      title: title,
      balance: _balance,
      type: _selectedType,
      icon: _selectedIcon,
      color: _selectedColor,
      notes: notes,
    );
    await provider.addWallet(wallet);
    if (!mounted) return;
    final totalAfter = provider.totalCashBalance;
    showAppToast(
      context,
      'Added $title (${formatInvestmentAmount(currency, _balance)}) · Total Cash: ${formatInvestmentAmount(currency, totalAfter)}',
      type: AppToastType.success,
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final provider = context.watch<WalletProvider>();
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
                    title: isEditing ? 'Edit Cash Account' : 'New Cash Account',
                    onClose: () => Navigator.pop(context),
                    trailing: isEditing
                        ? GlassCircleButton(
                            icon: Icons.delete_outline_rounded,
                            iconColor: g.isMinimal ? g.textPrimary : g.danger,
                            tooltip: 'Delete Cash Account',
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
                              _buildReceiptHeroSection(theme, g, currency),
                              const DashedReceiptDivider(),
                              _buildTypeSection(theme, g, isDark, types),
                              const DashedReceiptDivider(),
                              _buildNotesSection(theme, g),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  ReceiptPrimaryButton(
                    label: isEditing ? 'Update Account' : 'Add Account',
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
    final editDiff = isEditing ? _balance - widget.editWallet!.balance : 0.0;
    final hasEditDelta = isEditing && editDiff.abs() >= 0.01;
    final isAdded = editDiff > 0;
    final hasAmount = _balance > 0 || isEditing;

    return Column(
      children: [
        FormField<double>(
          initialValue: _balance,
          validator: (val) {
            final v = val ?? _balance;
            if (v < 0) return 'Balance cannot be negative';
            return null;
          },
          builder: (fieldState) {
            return Column(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('wallet_balance_tap'),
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
                            'AVAILABLE BALANCE',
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
                                  ? formatInvestmentAmount(currency, _balance)
                                  : '${currency.symbol}0',
                              style: TextStyle(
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
                          const ReceiptHeroCalculatorBadge(
                            label: 'Tap to calculate (+/-)',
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
                    style: TextStyle(color: g.danger, fontSize: 12),
                  ),
                ],
                if (hasEditDelta) ...[
                  const SizedBox(height: 10),
                  ReceiptEditDeltaPill(
                    isAdded: isAdded,
                    message: isAdded
                        ? 'Added ${formatInvestmentAmount(currency, editDiff.abs())} · New balance: ${formatInvestmentAmount(currency, _balance)}'
                        : 'Removed ${formatInvestmentAmount(currency, editDiff.abs())} · New balance: ${formatInvestmentAmount(currency, _balance)}',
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
            hintText: 'Title (e.g. Dutch-Bangla Bank, Personal bKash, Wallet)',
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
    List<WalletTypePreset> types,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ACCOUNT TYPE',
          style: theme.textTheme.labelSmall?.copyWith(
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: g.textSecondary,
          ),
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
                      icon: WalletModel.iconDataFor(preset.icon),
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
              const SizedBox(width: 8),
              ReceiptChoiceChip(
                label: 'Custom',
                icon: Icons.add_rounded,
                iconColor: g.isMinimal ? g.textPrimary : g.primary,
                selected: false,
                onTap: () => _showCustomTypeDialog(context),
              ),
            ],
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
            hintText: 'e.g. Spending budget, emergency cash...',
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
