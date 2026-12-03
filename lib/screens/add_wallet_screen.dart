import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/wallet.dart';
import '../providers/currency_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/glass_tokens.dart';
import '../widgets/calculator_keyboard.dart';
import '../widgets/glass_surface.dart';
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
    final messenger = ScaffoldMessenger.of(context);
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
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await provider.deleteWallet(existing.id);
    if (!mounted) return;
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Deleted "${existing.title}"'),
        ),
      );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();
    final notesText = _notesController.text.trim();
    final notes = notesText.isEmpty ? null : notesText;
    final provider = context.read<WalletProvider>();
    final currency = context.read<CurrencyProvider>();
    final messenger = ScaffoldMessenger.of(context);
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
      navigator.pop();

      if (balanceChanged) {
        showAmountUpdatedSnackBar(
          context,
          title: title,
          oldAmount: old.balance,
          newAmount: _balance,
          currency: currency,
          messenger: messenger,
        );
      } else {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('Updated $title'),
            ),
          );
      }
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
    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Added $title (${formatInvestmentAmount(currency, _balance)}) · Total Cash: ${formatInvestmentAmount(currency, totalAfter)}',
          ),
        ),
      );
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
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        GlassCircleButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          size: 42,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            isEditing
                                ? 'Edit Cash Account'
                                : 'Add Cash Account',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (isEditing)
                          GlassCircleButton(
                            icon: Icons.delete_outline_rounded,
                            iconColor: g.danger,
                            tooltip: 'Delete Cash Account',
                            size: 42,
                            onTap: _confirmDelete,
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xxl,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildBalanceHeroCard(
                              theme,
                              g,
                              isDark,
                              currency,
                            ),
                            const SizedBox(height: 22),
                            _buildLabel(theme, g, 'Account Type',
                                Icons.account_balance_wallet_rounded),
                            const SizedBox(height: 10),
                            _buildTypeSelector(theme, g, isDark, types),
                            const SizedBox(height: 20),
                            _buildLabel(theme, g, 'Title', Icons.title_rounded),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _titleController,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                hintText:
                                    'e.g. Dutch-Bangla Bank, Personal bKash, Wallet',
                              ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Title is required'
                                  : null,
                            ),
                            const SizedBox(height: 20),
                            _buildLabel(theme, g, 'Notes (Optional)',
                                Icons.notes_rounded),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _notesController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                hintText:
                                    'e.g. Spending budget, emergency cash...',
                              ),
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: FilledButton.icon(
                                onPressed: _save,
                                icon: Icon(
                                  isEditing
                                      ? Icons.save_rounded
                                      : Icons.add_rounded,
                                ),
                                label: Text(
                                  isEditing
                                      ? 'Update Account'
                                      : 'Add Account',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildLabel(
      ThemeData theme, GlassTokens g, String text, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: g.textSecondary),
        const SizedBox(width: 6),
        Text(text, style: theme.textTheme.labelLarge),
      ],
    );
  }

  Widget _buildTypeSelector(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    List<WalletTypePreset> types,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...types.map((preset) {
          final isSelected = _selectedType.trim().toLowerCase() ==
              preset.name.trim().toLowerCase();
          final color = AppColors.adaptiveColor(preset.displayColor, isDark);

          return GlassContainer(
            borderRadius: AppRadius.pill,
            blur: 0,
            elevated: isSelected,
            fillColor: isSelected
                ? color.withValues(alpha: isDark ? 0.24 : 0.16)
                : g.glassFill,
            borderColor: isSelected ? color : g.glassBorder,
            onTap: () {
              setState(() {
                _selectedType = preset.name;
                _selectedIcon = preset.icon;
                _selectedColor = preset.color;
              });
            },
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  WalletModel.iconDataFor(preset.icon),
                  size: 17,
                  color: isSelected ? color : g.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  preset.name,
                  style: TextStyle(
                    color: isSelected ? color : g.textPrimary,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          );
        }),
        GlassPillButton(
          icon: Icons.add_rounded,
          label: 'Custom',
          iconColor: g.primary,
          selected: true,
          onTap: () => _showCustomTypeDialog(context),
        ),
      ],
    );
  }

  Widget _buildBalanceHeroCard(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    CurrencyProvider currency,
  ) {
    final editDiff = isEditing ? _balance - widget.editWallet!.balance : 0.0;
    final hasEditDelta = isEditing && editDiff.abs() >= 0.01;
    final isAdded = editDiff > 0;
    final hasAmount = _balance > 0 || isEditing;

    return FormField<double>(
      initialValue: _balance,
      validator: (val) {
        final v = val ?? _balance;
        if (v < 0) return 'Balance cannot be negative';
        return null;
      },
      builder: (fieldState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: isDark
                    ? const RadialGradient(
                        center: Alignment(0, -0.9),
                        radius: 1.25,
                        colors: [
                          Color(0xFF173D28),
                          Color(0xFF09140E),
                        ],
                      )
                    : const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFFFFFFF),
                          Color(0xFFEAF2EC),
                        ],
                      ),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(
                  color: fieldState.hasError
                      ? g.danger
                      : isDark
                          ? AppColors.accentMintLight.withValues(alpha: 0.34)
                          : g.primary.withValues(alpha: 0.24),
                  width: 1.3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? AppColors.accentMintLight.withValues(alpha: 0.14)
                        : g.glassShadow,
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  onTap: () => _openCalculator(currency, fieldState),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: 22,
                    ),
                    child: Column(
                      children: [
                        Text(
                          'AVAILABLE BALANCE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            color: g.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            hasAmount
                                ? formatInvestmentAmount(currency, _balance)
                                : '${currency.symbol}0',
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.1,
                              color: hasAmount
                                  ? g.textPrimary
                                  : g.textSecondary.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: g.primarySoft,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(
                              color: g.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calculate_rounded,
                                size: 16,
                                color: g.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Tap to calculate (+/-)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: g.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (fieldState.hasError) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  fieldState.errorText!,
                  style: TextStyle(color: g.danger, fontSize: 12),
                ),
              ),
            ],
            if (hasEditDelta) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: (isAdded ? AppColors.success : AppColors.error)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isAdded ? AppColors.success : AppColors.error)
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isAdded
                          ? Icons.add_circle_outline_rounded
                          : Icons.remove_circle_outline_rounded,
                      size: 18,
                      color: isAdded ? AppColors.success : AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isAdded
                            ? 'Added ${formatInvestmentAmount(currency, editDiff.abs())} · New balance: ${formatInvestmentAmount(currency, _balance)}'
                            : 'Removed ${formatInvestmentAmount(currency, editDiff.abs())} · New balance: ${formatInvestmentAmount(currency, _balance)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isAdded ? AppColors.success : AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
