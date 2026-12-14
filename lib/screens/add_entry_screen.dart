import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/entry.dart';
import '../providers/category_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../theme/app_colors.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_surface.dart';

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
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final isDark = theme.brightness == Brightness.dark;
    final categoryProvider = context.watch<CategoryProvider>();
    final currency = context.watch<CurrencyProvider>();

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
                        Text(
                          isEditing ? 'Edit Entry' : 'Add Entry',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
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
                            _buildAmountHeroCard(theme, g, currency),
                            const SizedBox(height: 16),
                            _buildLabel(theme, g, 'Title', Icons.title_rounded),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _titleController,
                              decoration: const InputDecoration(
                                hintText: 'e.g. DBBL FD Interest',
                              ),
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Title is required'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            _buildLabel(theme, g, 'Expected Date',
                                Icons.calendar_today_rounded),
                            const SizedBox(height: 8),
                            _buildDatePicker(theme, g),
                            if (isEditing && widget.editEntry!.isReceived) ...[
                              const SizedBox(height: 14),
                              _buildLabel(
                                theme,
                                g,
                                'Received Date',
                                Icons.event_available_rounded,
                              ),
                              const SizedBox(height: 8),
                              _buildReceivedDatePicker(theme, g),
                            ],
                            const SizedBox(height: 14),
                            _buildLabel(
                                theme, g, 'Category', Icons.category_rounded),
                            const SizedBox(height: 8),
                            _buildCategorySelector(
                                theme, g, isDark, categoryProvider),
                            const SizedBox(height: 14),
                            _buildRecurringToggle(theme, g),
                            if (_isRecurring) ...[
                              const SizedBox(height: 10),
                              _buildRecurringTypeSelector(theme, g),
                              const SizedBox(height: 10),
                              _buildRecurringExpiryToggle(theme, g),
                            ],
                            const SizedBox(height: 14),
                            _buildLabel(theme, g, 'Notes (Optional)',
                                Icons.notes_rounded),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _notesController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                hintText: 'Add any notes...',
                              ),
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: FilledButton.icon(
                                onPressed: _saveEntry,
                                icon: Icon(isEditing
                                    ? Icons.save_rounded
                                    : Icons.add_rounded),
                                label: Text(
                                  isEditing ? 'Update Entry' : 'Add Entry',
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

  Widget _buildAmountHeroCard(
    ThemeData theme,
    GlassTokens g,
    CurrencyProvider currency,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: g.glassFillElevated,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: g.primary.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: g.glassShadow,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'EXPECTED AMOUNT (${currency.symbol})',
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: g.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.9,
              color: g.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: '${currency.symbol}0',
              hintStyle: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                color: g.textSecondary.withValues(alpha: 0.45),
              ),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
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
        ],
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

  Widget _buildDatePicker(ThemeData theme, GlassTokens g) {
    return GlassContainer(
      borderRadius: AppRadius.md,
      blur: 0,
      elevated: true,
      onTap: _pickDate,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Icon(Icons.calendar_month_rounded, color: g.primary),
          const SizedBox(width: 12),
          Text(
            DateFormat('EEEE, dd MMMM yyyy').format(_selectedDate),
            style: theme.textTheme.bodyLarge,
          ),
          const Spacer(),
          Icon(Icons.arrow_forward_ios_rounded,
              size: 16, color: g.textSecondary),
        ],
      ),
    );
  }

  Widget _buildReceivedDatePicker(ThemeData theme, GlassTokens g) {
    final displayDate = _receivedDate ?? DateTime.now();
    return GlassContainer(
      borderRadius: AppRadius.md,
      blur: 0,
      elevated: true,
      onTap: _pickReceivedDate,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Icon(Icons.event_available_rounded, color: g.success),
          const SizedBox(width: 12),
          Text(
            DateFormat('EEEE, dd MMMM yyyy').format(displayDate),
            style: theme.textTheme.bodyLarge,
          ),
          const Spacer(),
          Icon(Icons.arrow_forward_ios_rounded,
              size: 16, color: g.textSecondary),
        ],
      ),
    );
  }

  Widget _buildCategorySelector(
    ThemeData theme,
    GlassTokens g,
    bool isDark,
    CategoryProvider categoryProvider,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: categoryProvider.categories.map((cat) {
        final isSelected = _selectedType == cat.name;
        final rawColor = Color(
          int.parse(cat.color.replaceFirst('#', '0xFF')),
        );
        final color = AppColors.adaptiveColor(rawColor, isDark);
        final selectedBg = g.isMinimal
            ? g.primary
            : color.withValues(alpha: isDark ? 0.24 : 0.16);
        final selectedBorder = g.isMinimal ? g.primary : color;
        final selectedFg = g.isMinimal ? g.onPrimary : color;

        return GlassContainer(
          borderRadius: AppRadius.pill,
          blur: 0,
          elevated: isSelected,
          fillColor: isSelected ? selectedBg : g.glassFill,
          borderColor: isSelected ? selectedBorder : g.glassBorder,
          onTap: () {
            setState(() {
              _selectedType = cat.name;
              _selectedCategoryId = cat.id;
            });
          },
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _getCategoryIcon(cat.icon),
                size: 17,
                color: isSelected ? selectedFg : g.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                cat.name,
                style: TextStyle(
                  color: isSelected ? selectedFg : g.textPrimary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecurringToggle(ThemeData theme, GlassTokens g) {
    return GlassContainer(
      borderRadius: AppRadius.md,
      blur: 0,
      elevated: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.repeat_rounded,
            color: _isRecurring ? g.primary : g.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recurring',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Auto-create next entry when received',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Switch(
            value: _isRecurring,
            onChanged: (v) => setState(() => _isRecurring = v),
            activeThumbColor: g.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildRecurringTypeSelector(ThemeData theme, GlassTokens g) {
    final types = [
      {'value': 'monthly', 'label': 'Monthly'},
      {'value': 'quarterly', 'label': 'Quarterly'},
      {'value': 'half_yearly', 'label': 'Half Yearly'},
      {'value': 'yearly', 'label': 'Yearly'},
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: types.map((t) {
        final value = t['value'] as String;
        final label = t['label'] as String;
        final isSelected = _recurringType == value;

        return GlassContainer(
          borderRadius: AppRadius.pill,
          blur: 0,
          elevated: isSelected,
          fillColor: isSelected ? g.primarySoft : g.glassFill,
          borderColor: isSelected ? g.primary : g.glassBorder,
          onTap: () => setState(() => _recurringType = value),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? g.primary : g.textPrimary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecurringExpiryToggle(ThemeData theme, GlassTokens g) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassContainer(
          borderRadius: AppRadius.md,
          blur: 0,
          elevated: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.event_busy_rounded,
                color: _hasRecurringEndDate ? g.primary : g.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set Expiry Date',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Stop recurring after a certain date',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(
                value: _hasRecurringEndDate,
                onChanged: (v) {
                  setState(() {
                    _hasRecurringEndDate = v;
                    if (v && _recurringEndDate == null) {
                      _recurringEndDate =
                          DateTime.now().add(const Duration(days: 180));
                    }
                  });
                },
                activeThumbColor: g.primary,
              ),
            ],
          ),
        ),
        if (_hasRecurringEndDate) ...[
          const SizedBox(height: 10),
          GlassContainer(
            borderRadius: AppRadius.md,
            blur: 0,
            elevated: true,
            borderColor: g.primary.withValues(alpha: 0.45),
            onTap: () async {
              final firstAllowed = DateTime(2020);
              final candidate = _recurringEndDate ?? DateTime.now();
              final safeInitial =
                  candidate.isBefore(firstAllowed) ? firstAllowed : candidate;
              final picked = await showDatePicker(
                context: context,
                initialDate: safeInitial,
                firstDate: firstAllowed,
                lastDate: DateTime(2100),
              );
              if (picked != null && mounted) {
                setState(() => _recurringEndDate = picked);
              }
            },
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.date_range_rounded, color: g.primary),
                const SizedBox(width: 12),
                Text('Ends on: ', style: theme.textTheme.titleSmall),
                Text(
                  _recurringEndDate != null
                      ? DateFormat('MMM d, yyyy').format(_recurringEndDate!)
                      : 'Select Date',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: g.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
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
      default:
        return Icons.category_rounded;
    }
  }

  Future<void> _pickDate() async {
    final firstAllowed = DateTime(2020);
    final safeInitial =
        _selectedDate.isBefore(firstAllowed) ? firstAllowed : _selectedDate;
    final picked = await showDatePicker(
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
    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: firstAllowed,
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _receivedDate = picked);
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
      isEditing ? 'Entry updated!' : 'Entry added!',
      type: AppToastType.success,
    );
    Navigator.pop(context);
  }
}
