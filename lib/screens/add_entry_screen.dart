import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/category.dart';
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
import '../widgets/glass_surface.dart';
import '../widgets/receipt_form_widgets.dart';

class AddEntryScreen extends StatefulWidget {
  final EntryModel? editEntry;

  const AddEntryScreen({super.key, this.editEntry});

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 30));
  String _selectedType = 'FD';
  String? _selectedCategoryId;
  bool _isRecurring = false;
  String? _recurringType;
  bool _hasRecurringEndDate = false;
  DateTime? _recurringEndDate;
  DateTime? _receivedDate;
  String? _linkedInvestmentId;

  bool get isEditing => widget.editEntry != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      final e = widget.editEntry!;
      _titleController.text = e.title;
      _amountController.text = e.amount.toStringAsFixed(0);
      _notesController.text = e.notes ?? '';
      _selectedDate = e.expectedDate;
      _selectedType = e.type;
      _selectedCategoryId = e.categoryId;
      _isRecurring = e.isRecurring;
      _recurringType = e.recurringType;
      if (e.recurringEndDate != null) {
        _hasRecurringEndDate = true;
        _recurringEndDate = e.recurringEndDate;
      }
      if (e.isReceived) {
        _receivedDate = e.receivedDate ?? e.expectedDate;
      }
      _linkedInvestmentId = e.linkedInvestmentId;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  List<InvestmentModel> _maybeWatchInvestments(BuildContext context) {
    try {
      return context.watch<InvestmentProvider>().allInvestments;
    } catch (_) {
      return const <InvestmentModel>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final categoryProvider = context.watch<CategoryProvider>();
    final currency = context.watch<CurrencyProvider>();
    final availableInvestments = _maybeWatchInvestments(context);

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
                    title: isEditing ? 'Edit Income' : 'New Income',
                    onClose: () => Navigator.pop(context),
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
                              _buildCategorySection(
                                theme,
                                g,
                                isDark,
                                categoryProvider,
                              ),
                              const DashedReceiptDivider(),
                              ReceiptKeyValueRow(
                                label: 'Expected Date',
                                onTap: _pickDate,
                                showChevron: true,
                                value: Text(
                                  DateFormat('EEE, MMM d, yyyy')
                                      .format(_selectedDate),
                                ),
                              ),
                              if (isEditing && widget.editEntry!.isReceived)
                                ReceiptKeyValueRow(
                                  label: 'Received Date',
                                  onTap: _pickReceivedDate,
                                  showChevron: true,
                                  value: Text(
                                    DateFormat('EEE, MMM d, yyyy')
                                        .format(_receivedDate ?? DateTime.now()),
                                    style: AppTheme.font(
                                      color: g.isMinimal
                                          ? g.textPrimary
                                          : g.success,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              if (availableInvestments.isNotEmpty)
                                _buildLinkedAssetRow(
                                  theme,
                                  g,
                                  availableInvestments,
                                ),
                              ReceiptKeyValueRow(
                                rowKey: const Key('entry_repeat_row'),
                                label: 'Repeat',
                                onTap: () => setState(
                                  () => _isRecurring = !_isRecurring,
                                ),
                                showBottomBorder: true,
                                value: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isRecurring ? 'Auto-repeat' : 'One-time',
                                      style: AppTheme.font(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: _isRecurring
                                            ? g.primary
                                            : g.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Switch(
                                      value: _isRecurring,
                                      onChanged: (v) =>
                                          setState(() => _isRecurring = v),
                                      activeThumbColor: g.primary,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                alignment: Alignment.topCenter,
                                child: _isRecurring
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _buildFrequencyStrip(theme, g),
                                          ReceiptExpiryRow(
                                            rowKey: const Key('entry_expiry_row'),
                                            label: 'Expiry Date',
                                            date: _hasRecurringEndDate
                                                ? _recurringEndDate
                                                : null,
                                            formattedDate:
                                                _recurringEndDate != null
                                                    ? DateFormat('MMM d, yyyy')
                                                        .format(
                                                            _recurringEndDate!)
                                                    : null,
                                            onPick: _pickRecurringEndDate,
                                            onClear: () => setState(() {
                                              _hasRecurringEndDate = false;
                                              _recurringEndDate = null;
                                            }),
                                          ),
                                        ],
                                      )
                                    : const SizedBox.shrink(),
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
                    label: isEditing ? 'Update Income' : 'Add Income',
                    icon: isEditing ? Icons.save_rounded : Icons.add_rounded,
                    onPressed: _saveEntry,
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
    return Column(
      children: [
        Text(
          'EXPECTED AMOUNT (${currency.symbol})',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: g.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: AppTheme.font(
            fontSize: 34,
            fontWeight: FontWeight.w900,
            letterSpacing: -1.0,
            color: g.textPrimary,
          ),
          decoration: receiptBorderlessDecoration(
            hintText: '${currency.symbol}0',
            hintStyle: AppTheme.font(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.0,
              color: g.textSecondary.withValues(alpha: 0.4),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
          ),
          validator: (v) {
            final raw = (v ?? '').trim().replaceAll(',', '');
            if (raw.isEmpty) {
              return 'Amount is required';
            }
            final parsed = double.tryParse(raw);
            if (parsed == null || parsed <= 0) {
              return 'Invalid amount';
            }
            return null;
          },
        ),
        const SizedBox(height: 4),
        TextFormField(
          controller: _titleController,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.sentences,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: g.textPrimary,
          ),
          decoration: receiptBorderlessDecoration(
            hintText: 'Title (e.g. DBBL FD Interest)',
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

  Widget _buildCategorySection(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    CategoryProvider categoryProvider,
  ) {
    final hasCustom = categoryProvider.categories.any((c) => !c.isDefault);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'CATEGORY',
              style: theme.textTheme.labelSmall?.copyWith(
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: g.textSecondary,
              ),
            ),
            const Spacer(),
            ReceiptHeaderCustomChip(
              chipKey: const Key('entry_custom_category_chip'),
              onTap: () => _showAddCategoryDialog(categoryProvider),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < categoryProvider.categories.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Builder(
                  builder: (context) {
                    final cat = categoryProvider.categories[i];
                    final isSelected = _selectedType == cat.name;
                    final rawColor = Color(
                      int.parse(cat.color.replaceFirst('#', '0xFF')),
                    );
                    final color = AppColors.adaptiveColor(rawColor, isDark);

                    return ReceiptChoiceChip(
                      label: cat.name,
                      icon: _getCategoryIcon(cat.icon),
                      iconColor: g.textSecondary,
                      accentColor: color,
                      selected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedType = cat.name;
                          _selectedCategoryId = cat.id;
                        });
                      },
                      onLongPress: !cat.isDefault
                          ? () {
                              HapticFeedback.mediumImpact();
                              _confirmDeleteCategory(cat, categoryProvider);
                            }
                          : null,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        if (hasCustom) ...[
          const SizedBox(height: 8),
          Text(
            'Tip: Long-press a custom category to delete',
            style: theme.textTheme.bodySmall?.copyWith(
              color: g.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _showAddCategoryDialog(CategoryProvider provider) async {
    final added = await showAppAnimatedDialog<CategoryModel>(
      context: context,
      builder: (ctx) => _AddCustomCategoryDialog(provider: provider),
    );
    if (added == null || !mounted) return;
    setState(() {
      _selectedType = added.name;
      _selectedCategoryId = added.id;
    });
  }

  Future<void> _confirmDeleteCategory(
    CategoryModel cat,
    CategoryProvider provider,
  ) async {
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) {
        final g = ctx.glass;
        return AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: const Text('Delete Category?'),
          content: Text(
            'Remove "${cat.name}" from categories? Existing records keep their current label.',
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
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await provider.deleteCategory(cat.id);
    if (!mounted) return;
    if (_selectedCategoryId == cat.id || _selectedType == cat.name) {
      final fallback = provider.categories.isNotEmpty
          ? provider.categories.first
          : null;
      setState(() {
        _selectedType = fallback?.name ?? 'FD';
        _selectedCategoryId = fallback?.id;
      });
    }
    showAppToast(context, 'Category "${cat.name}" removed');
  }

  Widget _buildFrequencyStrip(ThemeData theme, GlassTokens g) {
    const types = [
      {'value': 'monthly', 'label': 'Monthly'},
      {'value': 'quarterly', 'label': 'Quarterly'},
      {'value': 'half_yearly', 'label': 'Half Yearly'},
      {'value': 'yearly', 'label': 'Yearly'},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: g.border.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Frequency',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: g.textSecondary,
              fontWeight: FontWeight.w500,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < types.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  ReceiptChoiceChip(
                    label: types[i]['label']!,
                    selected: _recurringType == types[i]['value'],
                    onTap: () => setState(
                      () => _recurringType = types[i]['value'],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkedAssetRow(
    ThemeData theme,
    GlassTokens g,
    List<InvestmentModel> investments,
  ) {
    InvestmentModel? linked;
    if (_linkedInvestmentId != null) {
      for (final inv in investments) {
        if (inv.id == _linkedInvestmentId) {
          linked = inv;
          break;
        }
      }
    }
    return ReceiptKeyValueRow(
      rowKey: const Key('entry_linked_asset_row'),
      label: 'Linked Asset',
      showChevron: true,
      onTap: () => _pickLinkedInvestment(investments),
      value: Text(
        linked?.title ?? 'None',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: linked != null ? g.primary : g.textSecondary,
          fontWeight: linked != null ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }

  Future<void> _pickLinkedInvestment(List<InvestmentModel> investments) async {
    final g = context.glass;
    final picked = await showAppAnimatedDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Link Asset (Optional)'),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  dense: true,
                  leading: Icon(Icons.close_rounded, color: g.textSecondary),
                  title: const Text('None (Standalone Income)'),
                  trailing: _linkedInvestmentId == null
                      ? Icon(Icons.check_rounded, color: g.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, ''),
                ),
                for (final inv in investments)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      InvestmentModel.iconDataFor(inv.icon),
                      color: g.primary,
                    ),
                    title: Text(inv.title),
                    subtitle: Text(inv.type),
                    trailing: _linkedInvestmentId == inv.id
                        ? Icon(Icons.check_rounded, color: g.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, inv.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _linkedInvestmentId = picked.isEmpty ? null : picked;
    });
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
          style: theme.textTheme.bodyMedium?.copyWith(
            color: g.textPrimary,
          ),
          decoration: receiptBorderlessDecoration(
            hintText: 'Add optional notes...',
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: g.textSecondary.withValues(alpha: 0.6),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
          ),
        ),
      ],
    );
  }

  IconData _getCategoryIcon(String iconName) {
    switch (iconName) {
      case 'account_balance':
        return Icons.account_balance_rounded;
      case 'savings':
        return Icons.savings_rounded;
      case 'trending_up':
        return Icons.trending_up_rounded;
      case 'description':
        return Icons.description_rounded;
      case 'security':
        return Icons.security_rounded;
      case 'wallet':
        return Icons.wallet_rounded;
      case 'home':
        return Icons.home_rounded;
      case 'business':
        return Icons.business_rounded;
      case 'school':
        return Icons.school_rounded;
      default:
        return Icons.category_rounded;
    }
  }

  Future<void> _pickDate() async {
    final firstAllowed = DateTime(2020);
    final safeInitial =
        _selectedDate.isBefore(firstAllowed) ? firstAllowed : _selectedDate;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: firstAllowed,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickReceivedDate() async {
    final firstAllowed = DateTime(2020);
    final candidate = _receivedDate ?? DateTime.now();
    final safeInitial =
        candidate.isBefore(firstAllowed) ? firstAllowed : candidate;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: firstAllowed,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _receivedDate = picked);
    }
  }

  Future<void> _pickRecurringEndDate() async {
    final firstAllowed = DateTime(2020);
    final candidate =
        _recurringEndDate ?? DateTime.now().add(const Duration(days: 180));
    final safeInitial =
        candidate.isBefore(firstAllowed) ? firstAllowed : candidate;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: firstAllowed,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _hasRecurringEndDate = true;
        _recurringEndDate = picked;
      });
    }
  }

  void _saveEntry() {
    if (!_formKey.currentState!.validate()) return;

    if (_isRecurring && _recurringType == null) {
      showAppToast(
        context,
        'Please select a recurring frequency',
        type: AppToastType.error,
      );
      return;
    }

    final entry = EntryModel(
      id: widget.editEntry?.id,
      title: _titleController.text.trim(),
      amount: double.parse(_amountController.text.trim().replaceAll(',', '')),
      expectedDate: _selectedDate,
      type: _selectedType,
      categoryId: _selectedCategoryId,
      priority: widget.editEntry?.priority ?? 2,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      isRecurring: _isRecurring,
      recurringType: _isRecurring ? _recurringType : null,
      recurringEndDate:
          (_isRecurring && _hasRecurringEndDate) ? _recurringEndDate : null,
      isReceived: widget.editEntry?.isReceived ?? false,
      receivedDate: (isEditing && widget.editEntry!.isReceived)
          ? _receivedDate
          : widget.editEntry?.receivedDate,
      parentId: widget.editEntry?.parentId,
      linkedInvestmentId: _linkedInvestmentId,
      taxRatePercent: widget.editEntry?.taxRatePercent,
      createdAt: widget.editEntry?.createdAt,
    );

    final provider = context.read<EntryProvider>();
    if (isEditing) {
      provider.updateEntry(entry);
    } else {
      provider.addEntry(entry);
    }

    showAppToast(
      context,
      isEditing ? 'Income updated!' : 'Income added!',
      type: AppToastType.success,
    );
    Navigator.pop(context);
  }
}

class _AddCustomCategoryDialog extends StatefulWidget {
  final CategoryProvider provider;

  const _AddCustomCategoryDialog({required this.provider});

  @override
  State<_AddCustomCategoryDialog> createState() =>
      _AddCustomCategoryDialogState();
}

class _AddCustomCategoryDialogState extends State<_AddCustomCategoryDialog> {
  final _nameController = TextEditingController();
  String _selectedColor = '#1B3A4B';
  String _selectedIcon = 'category';

  static const _icons = <String, IconData>{
    'category': Icons.category_rounded,
    'account_balance': Icons.account_balance_rounded,
    'savings': Icons.savings_rounded,
    'trending_up': Icons.trending_up_rounded,
    'description': Icons.description_rounded,
    'security': Icons.security_rounded,
    'wallet': Icons.wallet_rounded,
    'home': Icons.home_rounded,
    'business': Icons.business_rounded,
    'school': Icons.school_rounded,
  };

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) return;

    final existing = widget.provider.categories.where(
      (c) => c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (existing.isNotEmpty) {
      final matched = existing.first;
      if (!mounted) return;
      showAppToast(
        context,
        '"${matched.name}" selected',
        type: AppToastType.info,
      );
      Navigator.pop(context, matched);
      return;
    }

    final newCat = CategoryModel(
      name: trimmed,
      icon: _selectedIcon,
      color: _selectedColor,
    );
    await widget.provider.addCategory(newCat);
    if (!mounted) return;
    showAppToast(
      context,
      'Category "${newCat.name}" added',
      type: AppToastType.success,
    );
    Navigator.pop(context, newCat);
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return AlertDialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      title: const Text('Add Category'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('custom_category_name_input'),
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Category name'),
            ),
            const SizedBox(height: 16),
            Text(
              'Icon',
              style: AppTheme.font(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: g.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _icons.entries.map((e) {
                final isSelected = _selectedIcon == e.key;
                return GestureDetector(
                  onTap: () => setState(() => _selectedIcon = e.key),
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
            if (!g.isMinimal) ...[
              const SizedBox(height: 16),
              Text(
                'Color',
                style: AppTheme.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: g.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppColors.categoryColors.map((color) {
                  final hex =
                      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                  final isSelected = _selectedColor == hex;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = hex),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(color: Colors.white, width: 3)
                            : null,
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 17,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}
