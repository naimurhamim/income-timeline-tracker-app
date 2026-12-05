import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/account_provider.dart';
import '../providers/update_provider.dart';
import '../screens/dashboard_screen.dart';
import '../screens/entries_screen.dart';
import '../screens/investments_screen.dart';
import '../screens/summary_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/add_entry_screen.dart';
import '../screens/add_investment_screen.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/glass_tokens.dart';
import '../widgets/glass_surface.dart';
import '../widgets/slide_indexed_stack.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  int _openUpdateSignal = 0;
  int _openCloudSignal = 0;
  bool _updateDialogOpen = false;
  AccountProvider? _accountProvider;
  Timer? _syncBannerTimer;
  int? _lastSyncBannerId;

  final GlobalKey<EntriesScreenState> _entriesKey =
      GlobalKey<EntriesScreenState>();
  final GlobalKey<InvestmentsScreenState> _assetsKey =
      GlobalKey<InvestmentsScreenState>();

  @override
  void initState() {
    super.initState();
    NotificationService().setOnNotificationTap(_handleNotificationTap);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextAccount = context.read<AccountProvider>();
    if (_accountProvider != nextAccount) {
      _accountProvider?.removeListener(_onAccountChanged);
      _accountProvider = nextAccount;
      nextAccount.addListener(_onAccountChanged);
      _scheduleBannerDismissIfNeeded(nextAccount.statusBanner);
    }
  }

  @override
  void dispose() {
    _syncBannerTimer?.cancel();
    _accountProvider?.removeListener(_onAccountChanged);
    NotificationService().setOnNotificationTap(null);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    _scheduleBannerDismissIfNeeded(_accountProvider?.statusBanner);
  }

  void _scheduleBannerDismissIfNeeded(SyncStatusBanner? banner) {
    if (banner == null) {
      _syncBannerTimer?.cancel();
      _syncBannerTimer = null;
      _lastSyncBannerId = null;
      return;
    }
    if (banner.id == _lastSyncBannerId) return;
    _lastSyncBannerId = banner.id;
    _syncBannerTimer?.cancel();
    final duration = banner.kind == SyncBannerKind.error
        ? const Duration(seconds: 6)
        : const Duration(milliseconds: 3500);
    _syncBannerTimer = Timer(duration, () {
      if (mounted) {
        _accountProvider?.dismissStatusBanner();
      }
    });
  }

  void _handleNotificationTap(String? payload) {
    if (!mounted) return;
    if (payload == NotificationService.updatePayload) {
      _openCheckForUpdates();
    }
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  void _openCheckForUpdates() {
    context.read<UpdateProvider>().dismissTopBanner();
    setState(() {
      _currentIndex = 4;
      _openUpdateSignal++;
    });
  }

  void _openCloudBackupSettings() {
    _syncBannerTimer?.cancel();
    context.read<AccountProvider>().dismissStatusBanner();
    setState(() {
      _currentIndex = 4;
      _openCloudSignal++;
    });
  }

  Future<void> _showLaunchUpdatePopup(UpdateProvider updateProvider) async {
    final info = updateProvider.availableUpdate;
    if (info == null || _updateDialogOpen || !mounted) return;
    _updateDialogOpen = true;
    updateProvider.markLaunchPopupShown();

    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: Row(
            children: [
              Icon(Icons.system_update_rounded, color: g.primary),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(child: Text('New Version Available')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: g.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: g.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Current: v${info.currentVersion}',
                      style: textTheme.bodySmall,
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: g.textSecondary,
                    ),
                    Text(
                      'New: v${info.latestVersion}',
                      style: TextStyle(
                        color: g.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                "A new update for H-AssetFlow is ready. Open Settings -> Check for Updates to see what's new and download.",
                style: textTheme.bodyMedium?.copyWith(color: g.textSecondary),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Later'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openCheckForUpdates();
              },
              icon: const Icon(Icons.system_update_alt_rounded, size: 18),
              label: const Text('Check Update'),
            ),
          ],
        ),
      );
    } finally {
      _updateDialogOpen = false;
    }
  }

  void _openAddAction() {
    if (_currentIndex == 2) {
      final assetsState = _assetsKey.currentState;
      if (assetsState != null) {
        assetsState.openAddForCurrentTab();
        return;
      }
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _currentIndex == 2
            ? const AddInvestmentScreen()
            : const AddEntryScreen(),
      ),
    );
  }

  Widget _buildTopStatusBanner(
    BuildContext context,
    UpdateProvider updateProvider,
    AccountProvider account,
  ) {
    final updateInfo = updateProvider.availableUpdate;
    final showUpdate = updateProvider.showTopBanner && updateInfo != null;
    final syncBanner = account.statusBanner;

    final Widget? bannerChild;
    if (showUpdate) {
      bannerChild = _TopStatusBanner(
        key: ValueKey('update-${updateInfo.latestVersion}'),
        icon: Icons.system_update_rounded,
        message: 'New version v${updateInfo.latestVersion} is available',
        actionLabel: 'Update',
        isError: false,
        onAction: _openCheckForUpdates,
        onDismiss: updateProvider.dismissTopBanner,
      );
    } else if (syncBanner != null) {
      final isError = syncBanner.kind == SyncBannerKind.error;
      final icon = switch (syncBanner.kind) {
        SyncBannerKind.info => Icons.cloud_outlined,
        SyncBannerKind.loaded => Icons.cloud_download_outlined,
        SyncBannerKind.saved => Icons.cloud_upload_outlined,
        SyncBannerKind.synced => Icons.cloud_done_outlined,
        SyncBannerKind.error => Icons.cloud_off_rounded,
      };
      bannerChild = _TopStatusBanner(
        key: ValueKey('sync-${syncBanner.id}'),
        icon: icon,
        message: syncBanner.message,
        actionLabel: syncBanner.canRetry ? (syncBanner.actionLabel ?? 'Fix') : null,
        isError: isError,
        onAction: syncBanner.canRetry ? _openCloudBackupSettings : null,
        onDismiss: () {
          _syncBannerTimer?.cancel();
          account.dismissStatusBanner();
        },
      );
    } else if (account.showSignInReminder) {
      bannerChild = _TopStatusBanner(
        key: const ValueKey('signin-reminder'),
        icon: Icons.cloud_outlined,
        message: 'Back up safely to your Google Drive',
        actionLabel: 'Sign In',
        isError: false,
        onAction: () {
          account.dismissSignInReminder();
          _openCloudBackupSettings();
        },
        onDismiss: () => account.dismissSignInReminder(),
      );
    } else {
      bannerChild = null;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: bannerChild == null
          ? const SizedBox.shrink()
          : SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: bannerChild,
                  ),
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;
    final updateProvider = context.watch<UpdateProvider>();
    final account = context.watch<AccountProvider>();

    if (updateProvider.shouldShowLaunchPopup && !_updateDialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showLaunchUpdatePopup(updateProvider);
      });
    }

    final hasTopBanner =
        (updateProvider.showTopBanner && updateProvider.availableUpdate != null) ||
        account.statusBanner != null ||
        account.showSignInReminder;

    final stack = SlideIndexedStack(
      index: _currentIndex,
      duration: const Duration(milliseconds: 280),
      children: [
        DashboardScreen(
          onNavigateToEntries: (int tabIndex) {
            setState(() => _currentIndex = 1);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _entriesKey.currentState?.switchToTab(tabIndex);
            });
          },
          onNavigateToInvest: () => _selectTab(2),
          onNavigateToSettings: () => _selectTab(4),
          onOpenUpdate: _openCheckForUpdates,
          onOpenCloudBackup: _openCloudBackupSettings,
        ),
        EntriesScreen(key: _entriesKey),
        InvestmentsScreen(key: _assetsKey),
        const SummaryScreen(),
        SettingsScreen(
          openUpdateSignal: _openUpdateSignal,
          openCloudSignal: _openCloudSignal,
        ),
      ],
    );

    final bodyArea = Column(
      children: [
        _buildTopStatusBanner(context, updateProvider, account),
        Expanded(
          child: hasTopBanner
              ? MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: stack,
                )
              : stack,
        ),
      ],
    );

    if (wide) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: GlassBackdrop(
          child: Row(
            children: [
              GlassContainer(
                borderRadius: 0,
                blur: 14,
                child: NavigationRail(
                  backgroundColor: Colors.transparent,
                  selectedIndex: _currentIndex,
                  onDestinationSelected: _selectTab,
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: g.primarySoft,
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: Text('Dashboard'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.list_alt_outlined),
                      selectedIcon: Icon(Icons.list_alt_rounded),
                      label: Text('Entries'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                      label: Text('Assets'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(Icons.bar_chart_rounded),
                      label: Text('Summary'),
                    ),
                    NavigationRailDestination(
                      icon: _SettingsDotIcon(
                        icon: const Icon(Icons.person_outline_rounded),
                        showDot: updateProvider.hasUpdate,
                      ),
                      selectedIcon: _SettingsDotIcon(
                        icon: const Icon(Icons.person_rounded),
                        showDot: updateProvider.hasUpdate,
                      ),
                      label: const Text('Settings'),
                    ),
                  ],
                ),
              ),
              Expanded(child: bodyArea),
            ],
          ),
        ),
        floatingActionButton: _currentIndex <= 2
            ? FloatingActionButton(
                onPressed: _openAddAction,
                child: const Icon(Icons.add_rounded, size: 28),
              )
            : null,
      );
    }

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: GlassBackdrop(
        child: Stack(
          children: [
            Positioned.fill(child: bodyArea),
            Positioned(
              left: AppSpacing.md,
              right: AppSpacing.md,
              bottom: 0,
              child: SafeArea(
                top: false,
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: AppLayout.bottomSystemInset(context) + AppSpacing.md,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Row(
                        children: [
                          Expanded(
                            child: _FloatingGlassNav(
                              selectedIndex: _currentIndex,
                              hasUpdate: updateProvider.hasUpdate,
                              onSelect: _selectTab,
                            ),
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            child: _currentIndex <= 2
                                ? Padding(
                                    padding: const EdgeInsets.only(
                                      left: AppSpacing.sm,
                                    ),
                                    child: _InlineAddActionButton(
                                      tooltip: _currentIndex == 2
                                          ? 'Add Asset'
                                          : 'Add Entry',
                                      onTap: _openAddAction,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineAddActionButton extends StatelessWidget {
  const _InlineAddActionButton({
    required this.tooltip,
    required this.onTap,
  });

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = dark ? AppColors.accentMintLight : g.surface;
    final fg = dark ? const Color(0xFF06160C) : g.primary;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.28)
                    : g.primary.withValues(alpha: 0.24),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: dark
                      ? AppColors.accentMintLight.withValues(alpha: 0.28)
                      : g.glassShadow,
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(Icons.add_rounded, color: fg, size: 28),
          ),
        ),
      ),
    );
  }
}

class _FloatingGlassNav extends StatelessWidget {
  const _FloatingGlassNav({
    required this.selectedIndex,
    required this.hasUpdate,
    required this.onSelect,
  });

  final int selectedIndex;
  final bool hasUpdate;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: g.navDockFill,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: g.navDockBorder, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: g.glassShadow,
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _NavOrbButton(
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                tooltip: 'Dashboard',
                selected: selectedIndex == 0,
                onTap: () => onSelect(0),
              ),
              _NavOrbButton(
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long_rounded,
                tooltip: 'Entries',
                selected: selectedIndex == 1,
                onTap: () => onSelect(1),
              ),
              _NavOrbButton(
                icon: Icons.account_balance_wallet_outlined,
                activeIcon: Icons.account_balance_wallet_rounded,
                tooltip: 'Assets',
                selected: selectedIndex == 2,
                onTap: () => onSelect(2),
              ),
              _NavOrbButton(
                icon: Icons.bar_chart_outlined,
                activeIcon: Icons.bar_chart_rounded,
                tooltip: 'Summary',
                selected: selectedIndex == 3,
                onTap: () => onSelect(3),
              ),
              _NavOrbButton(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                tooltip: 'Settings',
                selected: selectedIndex == 4,
                showDot: hasUpdate,
                onTap: () => onSelect(4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavOrbButton extends StatelessWidget {
  const _NavOrbButton({
    required this.icon,
    required this.activeIcon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
    this.showDot = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Semantics(
      label: tooltip,
      button: true,
      selected: selected,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? g.navIconActiveBg : Colors.transparent,
            ),
            child: Center(
              child: _SettingsDotIcon(
                showDot: showDot,
                icon: Icon(
                  selected ? activeIcon : icon,
                  size: 22,
                  color: selected ? g.navIconActiveFg : g.navIconInactive,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsDotIcon extends StatelessWidget {
  const _SettingsDotIcon({
    required this.icon,
    required this.showDot,
  });

  final Widget icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        if (showDot)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: g.primary,
                border: Border.all(color: g.surface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _TopStatusBanner extends StatelessWidget {
  const _TopStatusBanner({
    super.key,
    required this.icon,
    required this.message,
    required this.isError,
    required this.onDismiss,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final bool isError;
  final VoidCallback onDismiss;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final accent = isError ? g.danger : g.primary;
    final textTheme = Theme.of(context).textTheme;

    return GlassContainer(
      borderRadius: AppRadius.pill,
      blur: 10,
      elevated: true,
      borderColor: accent.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 7,
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: accent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: g.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 30),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: g.textSecondary,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
