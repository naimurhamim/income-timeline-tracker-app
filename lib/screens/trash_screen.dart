import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/trash_item.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/trash_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_surface.dart';
import '../widgets/receipt_form_widgets.dart';
import 'add_investment_screen.dart';

/// Multi-select 30-day soft-delete Trash bin for Entries, Investments, and Wallets.
class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  String? _filterType;
  final Set<String> _selectedIds = <String>{};
  bool _busy = false;

  static const List<(String? type, String label)> _filters = [
    (null, 'All'),
    (TrashItem.typeEntry, 'Income'),
    (TrashItem.typeInvestment, 'Investments'),
    (TrashItem.typeWallet, 'Cash'),
  ];

  String _typeLabel(String itemType) {
    switch (itemType) {
      case TrashItem.typeInvestment:
        return 'Investment';
      case TrashItem.typeWallet:
        return 'Cash';
      default:
        return 'Income';
    }
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll(List<TrashItem> visible) {
    setState(() {
      final allSelected =
          visible.isNotEmpty && visible.every((i) => _selectedIds.contains(i.id));
      if (allSelected) {
        for (final i in visible) {
          _selectedIds.remove(i.id);
        }
      } else {
        for (final i in visible) {
          _selectedIds.add(i.id);
        }
      }
    });
  }

  Future<void> _restoreSelected(List<TrashItem> allVisible) async {
    final selected =
        allVisible.where((i) => _selectedIds.contains(i.id)).toList();
    if (selected.isEmpty) return;

    setState(() => _busy = true);
    final trash = context.read<TrashProvider>();
    final entryProvider = context.read<EntryProvider>();
    final invProvider = context.read<InvestmentProvider>();
    final walletProvider = context.read<WalletProvider>();
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);

    try {
      final res = await trash.restoreItems(
        selected,
        entryProvider: entryProvider,
        investmentProvider: invProvider,
        walletProvider: walletProvider,
      );
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      showAppToast(
        context,
        res.reversedEncashes > 0
            ? 'Restored ${res.restored} item(s) & reversed encash credit.'
            : 'Restored ${res.restored} item(s).',
        type: AppToastType.success,
        overlay: rootOverlay,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _deleteSelectedForever(List<String> ids) async {
    if (ids.isEmpty) return;
    final g = context.glass;
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Delete Forever?'),
        content: Text(
          'Permanently erase ${ids.length} selected item(s)? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_delete_forever_button'),
            style: FilledButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : g.danger,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final trash = context.read<TrashProvider>();
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    try {
      await trash.deleteForever(ids);
      if (!mounted) return;
      setState(() => _selectedIds.removeAll(ids));
      showAppToast(
        context,
        'Permanently deleted ${ids.length} item(s).',
        type: AppToastType.info,
        overlay: rootOverlay,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmEmptyTrash() async {
    final g = context.glass;
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Empty Trash?'),
        content: const Text(
          'Permanently delete every item currently in Trash? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_empty_trash_button'),
            style: FilledButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : g.danger,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Empty Trash'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final trash = context.read<TrashProvider>();
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    try {
      await trash.emptyTrash();
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      showAppToast(
        context,
        'Trash emptied.',
        type: AppToastType.info,
        overlay: rootOverlay,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);
    final trash = context.watch<TrashProvider>();
    final currency = context.watch<CurrencyProvider>();

    final visible = trash.itemsForFilter(_filterType);
    final visibleIds = visible.map((e) => e.id).toSet();
    final selectedVisibleCount =
        _selectedIds.where(visibleIds.contains).length;
    final allVisibleSelected =
        visible.isNotEmpty && selectedVisibleCount == visible.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GlassBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        GlassCircleButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Back',
                          size: 40,
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Trash',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                trash.isEmpty
                                    ? 'Auto-deletes items after 30 days'
                                    : '${trash.count} item(s) · Auto-deletes after 30 days',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: g.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (visible.isNotEmpty)
                          TextButton(
                            key: const Key('trash_select_all_btn'),
                            onPressed:
                                _busy ? null : () => _toggleSelectAll(visible),
                            child: Text(
                              allVisibleSelected ? 'Deselect' : 'Select All',
                            ),
                          ),
                        if (!trash.isEmpty)
                          TextButton(
                            key: const Key('trash_empty_btn'),
                            onPressed: _busy ? null : _confirmEmptyTrash,
                            style: TextButton.styleFrom(
                              foregroundColor: g.danger,
                            ),
                            child: const Text('Empty'),
                          ),
                      ],
                    ),
                  ),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < _filters.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          CompactSelectChip(
                            key: Key(
                              'trash_filter_${_filters[i].$1 ?? 'all'}',
                            ),
                            label: _filters[i].$2,
                            selected: _filterType == _filters[i].$1,
                            onTap: () => setState(() {
                              _filterType = _filters[i].$1;
                            }),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Content List
                  Expanded(
                    child: visible.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.xl),
                              child: GlassContainer(
                                borderRadius: AppRadius.lg,
                                blur: 0,
                                elevated: true,
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.delete_outline_rounded,
                                      size: 42,
                                      color: g.textSecondary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Trash is empty',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Deleted or encashed records stay here for 30 days so you can restore them anytime.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              4,
                              AppSpacing.lg,
                              AppSpacing.lg,
                            ),
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              final selected = _selectedIds.contains(item.id);
                              final deletedStr = DateFormat('dd MMM yyyy')
                                  .format(item.deletedAt);
                              final daysLeft = item.daysRemaining();

                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: Key('trash_item_${item.id}'),
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.lg),
                                  onTap: _busy
                                      ? null
                                      : () => _toggleSelection(item.id),
                                  child: GlassContainer(
                                    borderRadius: AppRadius.lg,
                                    blur: 0,
                                    elevated: true,
                                    borderColor:
                                        selected ? g.primary : g.glassBorder,
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          selected
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_off_rounded,
                                          size: 22,
                                          color: selected
                                              ? g.primary
                                              : g.textSecondary,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      item.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: theme
                                                          .textTheme.titleSmall
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: g.surfaceSubtle,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        6,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      _typeLabel(item.itemType),
                                                      style: AppTheme.font(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: g.textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (item.reason ==
                                                      TrashItem.reasonEncashed)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        left: 4,
                                                      ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: g.primarySoft,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                        ),
                                                        child: Text(
                                                          'Encashed',
                                                          style: AppTheme.font(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: g.primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                'Deleted $deletedStr · Auto-deletes in ${daysLeft}d',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: g.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          displayInvestmentAmount(
                                            currency,
                                            item.amount,
                                          ),
                                          style: AppTheme.font(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: g.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  // Multi-select Bottom Action Bar
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: selectedVisibleCount == 0
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.lg,
                              4,
                              AppSpacing.lg,
                              AppSpacing.md,
                            ),
                            child: GlassContainer(
                              borderRadius: AppRadius.lg,
                              blur: 0,
                              elevated: true,
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const Key(
                                        'trash_delete_forever_btn',
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _deleteSelectedForever(
                                                _selectedIds
                                                    .where(visibleIds.contains)
                                                    .toList(),
                                              ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: g.danger,
                                      ),
                                      icon: const Icon(
                                        Icons.delete_forever_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        'Delete ($selectedVisibleCount)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.icon(
                                      key: const Key(
                                        'trash_restore_selected_btn',
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _restoreSelected(visible),
                                      icon: const Icon(
                                        Icons.undo_rounded,
                                        size: 17,
                                      ),
                                      label: Text(
                                        'Restore ($selectedVisibleCount)',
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
}
