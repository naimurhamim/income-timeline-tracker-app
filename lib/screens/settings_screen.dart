import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/trash_provider.dart';
import '../providers/update_provider.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/account_card.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_surface.dart';
import 'pin_setup_screen.dart';
import 'trash_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.openUpdateSignal = 0,
    this.openCloudSignal = 0,
  });

  final int openUpdateSignal;
  final int openCloudSignal;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _checkUpdatesKey = GlobalKey();
  final GlobalKey _cloudSectionKey = GlobalKey();

  String? _expandedSection;
  String _appVersion = '3.1.4';
  bool _notificationsEnabled = true;
  int _handledUpdateSignal = 0;
  int _handledCloudSignal = 0;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _checkNotificationPermission();
    _checkNavigationSignals();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkNavigationSignals();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _checkNavigationSignals() {
    if (widget.openUpdateSignal > _handledUpdateSignal) {
      _handledUpdateSignal = widget.openUpdateSignal;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToKey(_checkUpdatesKey);
        _handleCheckForUpdates();
      });
    }
    if (widget.openCloudSignal > _handledCloudSignal) {
      _handledCloudSignal = widget.openCloudSignal;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToKey(_cloudSectionKey);
      });
    }
  }

  void _scrollToKey(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: 0.35,
      );
    }
  }

  Future<void> _handleCheckForUpdates() async {
    final updateProvider = context.read<UpdateProvider>();
    final available = updateProvider.availableUpdate;
    if (available != null) {
      await UpdateService.showUpdateAvailableDialog(context, available);
      return;
    }
    await UpdateService.checkForUpdate(
      context,
      onUpToDate: updateProvider.markUpToDate,
      onUpdateFound: updateProvider.recordFoundUpdate,
    );
  }

  Future<void> _loadVersion() async {
    final version = await UpdateService.getCurrentVersion();
    if (mounted) setState(() => _appVersion = version);
  }

  Future<void> _checkNotificationPermission() async {
    final granted = await NotificationService().isPermissionGranted();
    if (mounted) setState(() => _notificationsEnabled = granted);
  }

  void _toggleSection(String key) {
    setState(() {
      _expandedSection = (_expandedSection == key) ? null : key;
    });
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        showAppToast(context, 'Could not open link', type: AppToastType.error);
      }
    } catch (_) {
      if (mounted) {
        showAppToast(context, 'Could not open link', type: AppToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;

    final themeProvider = context.watch<ThemeProvider>();
    final entryProvider = context.read<EntryProvider>();
    final authService = context.watch<AuthService>();
    final currencyProvider = context.watch<CurrencyProvider>();
    final updateProvider = context.watch<UpdateProvider>();
    TrashProvider? trashProvider;
    try {
      trashProvider = context.watch<TrashProvider>();
    } catch (_) {}
    final trashCount = trashProvider?.count ?? 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppLayout.maxContentWidth),
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                wide
                    ? AppSpacing.xl
                    : AppLayout.navBottomClearance(context, extra: 16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── Header ───
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Settings',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (authService.authEnabled)
                        GlassCircleButton(
                          icon: Icons.lock_outline_rounded,
                          tooltip: 'Lock app now',
                          onTap: authService.lock,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // ─── Unified Account, Google Drive Sync & JSON Backup Card ───
                  KeyedSubtree(
                    key: _cloudSectionKey,
                    child: const AccountCard(),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // ─── Preferences & Security Card ───
                  GlassContainer(
                    borderRadius: AppRadius.lg,
                    blur: 0,
                    elevated: true,
                    child: Column(
                      children: [
                        // 1. Appearance (Dual Theme Style + Brightness)
                        _AccordionSection(
                          icon: Icons.palette_outlined,
                          title: 'Appearance',
                          subtitle:
                              '${_styleLabel(themeProvider.themeStyle)} · ${_themeLabel(themeProvider.themeMode)}',
                          expanded: _expandedSection == 'appearance',
                          onToggle: () => _toggleSection('appearance'),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _ThemeStyleOptionTile(
                                        key: const Key(
                                          'theme_style_forest_glass',
                                        ),
                                        title: 'Forest Glass',
                                        swatches: const [
                                          Color(0xFF14452F),
                                          Color(0xFF8BF29C),
                                          Color(0xFFEFF3EF),
                                        ],
                                        selected: themeProvider.themeStyle ==
                                            AppThemeStyle.forestGlass,
                                        onTap: () => themeProvider.setThemeStyle(
                                          AppThemeStyle.forestGlass,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: _ThemeStyleOptionTile(
                                        key: const Key(
                                          'theme_style_monochrome',
                                        ),
                                        title: 'Black & White',
                                        swatches: const [
                                          Color(0xFF000000),
                                          Color(0xFF71717A),
                                          Color(0xFFFFFFFF),
                                        ],
                                        selected: themeProvider.themeStyle ==
                                            AppThemeStyle.monochrome,
                                        onTap: () => themeProvider.setThemeStyle(
                                          AppThemeStyle.monochrome,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: _ThemeStyleOptionTile(
                                        key: const Key(
                                          'theme_style_gold_silver',
                                        ),
                                        title: 'Gold & Silver',
                                        swatches: const [
                                          Color(0xFFE6C26D),
                                          Color(0xFFD8DDE6),
                                          Color(0xFF14110C),
                                        ],
                                        selected: themeProvider.themeStyle ==
                                            AppThemeStyle.goldSilver,
                                        onTap: () => themeProvider.setThemeStyle(
                                          AppThemeStyle.goldSilver,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                SizedBox(
                                  width: double.infinity,
                                  child: SegmentedButton<ThemeMode>(
                                    segments: const [
                                      ButtonSegment(
                                        value: ThemeMode.system,
                                        icon: Icon(
                                            Icons.brightness_auto_outlined),
                                        label: Text('System'),
                                      ),
                                      ButtonSegment(
                                        value: ThemeMode.light,
                                        icon: Icon(Icons.light_mode_outlined),
                                        label: Text('Light'),
                                      ),
                                      ButtonSegment(
                                        value: ThemeMode.dark,
                                        icon: Icon(Icons.dark_mode_outlined),
                                        label: Text('Dark'),
                                      ),
                                    ],
                                    selected: {themeProvider.themeMode},
                                    onSelectionChanged: (selected) {
                                      themeProvider
                                          .setThemeMode(selected.first);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1),

                        // 2. Currency
                        _SettingsRow(
                          icon: Icons.currency_exchange_rounded,
                          title: 'Currency',
                          subtitle: currencyProvider.name,
                          onTap: () =>
                              _showCurrencyPicker(context, currencyProvider),
                        ),
                        const Divider(height: 1),

                        // 3. Notifications & Reminders
                        _AccordionSection(
                          icon: Icons.notifications_none_rounded,
                          title: 'Notifications & Reminders',
                          subtitle: _notificationsEnabled
                              ? 'Alerts at ${NotificationService().formattedReminderTime} (7d, 3d & due day)'
                              : 'Notification permission paused',
                          expanded: _expandedSection == 'notifications',
                          onToggle: () => _toggleSection('notifications'),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                InkWell(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.sm),
                                  onTap: () async {
                                    final notifService = NotificationService();
                                    final investmentProvider =
                                        context.read<InvestmentProvider>();
                                    final picked = await showAppTimePicker(
                                      context: context,
                                      initialTime: TimeOfDay(
                                        hour: notifService.reminderHour,
                                        minute: notifService.reminderMinute,
                                      ),
                                    );
                                    if (picked == null || !context.mounted) {
                                      return;
                                    }
                                    await notifService.setReminderTime(
                                      picked.hour,
                                      picked.minute,
                                      upcomingEntries:
                                          entryProvider.allUpcoming,
                                      investments:
                                          investmentProvider.allInvestments,
                                    );
                                    final count = await notifService
                                        .pendingNotificationCount();
                                    if (mounted) setState(() {});
                                    if (!context.mounted) return;
                                    showAppToast(
                                      context,
                                      'Reminder time set to ${notifService.formattedReminderTime} ($count active).',
                                      type: AppToastType.success,
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.schedule_rounded,
                                          size: 18,
                                          color: g.primary,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Reminder Time',
                                                style:
                                                    theme.textTheme.labelLarge,
                                              ),
                                              Text(
                                                'Entry & maturity alerts',
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: g.primarySoft,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                          ),
                                          child: Text(
                                            NotificationService()
                                                .formattedReminderTime,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: g.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (!_notificationsEnabled) ...[
                                  const Divider(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final investmentProvider =
                                          context.read<InvestmentProvider>();
                                      final notifService =
                                          NotificationService();
                                      await notifService.requestPermission();
                                      await notifService
                                          .scheduleAllEntryNotifications(
                                        entryProvider.allUpcoming,
                                      );
                                      await notifService
                                          .scheduleInvestmentValidityNotifications(
                                        investmentProvider.allInvestments,
                                      );
                                      await _checkNotificationPermission();
                                      if (!context.mounted) return;
                                      showAppToast(
                                        context,
                                        _notificationsEnabled
                                            ? 'Notifications enabled.'
                                            : 'Please enable notifications in system settings.',
                                        type: _notificationsEnabled
                                            ? AppToastType.success
                                            : AppToastType.info,
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.notifications_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Enable Notifications'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1),

                        // 4. Privacy & App Lock (flat rows)
                        _AccordionSection(
                          icon: authService.authEnabled
                              ? Icons.lock_rounded
                              : Icons.lock_outline_rounded,
                          title: 'Privacy & App Lock',
                          subtitle: authService.authEnabled
                              ? (authService.biometricEnabled
                                  ? 'PIN + Fingerprint Lock enabled'
                                  : 'PIN Lock enabled')
                              : 'Protect records with PIN + Fingerprint',
                          expanded: _expandedSection == 'privacy',
                          onToggle: () => _toggleSection('privacy'),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.sm,
                              0,
                              AppSpacing.sm,
                              AppSpacing.sm,
                            ),
                            child: Column(
                              children: [
                                ListTile(
                                  dense: true,
                                  leading: Icon(
                                    authService.authEnabled
                                        ? Icons.lock_rounded
                                        : Icons.lock_open_rounded,
                                    color: authService.authEnabled
                                        ? g.primary
                                        : g.textSecondary,
                                  ),
                                  title: Text(authService.authEnabled
                                      ? 'App Lock Enabled'
                                      : 'Set Up App Lock'),
                                  subtitle: Text(authService.authEnabled
                                      ? 'Change or disable PIN'
                                      : 'Require PIN on launch'),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                  onTap: () async {
                                    if (authService.authEnabled) {
                                      _showAuthOptions(context, authService);
                                    } else {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const PinSetupScreen(),
                                        ),
                                      );
                                    }
                                  },
                                ),
                                if (authService.authEnabled) ...[
                                  const Divider(height: 1),
                                  ListTile(
                                    dense: true,
                                    leading: Icon(
                                      Icons.help_outline_rounded,
                                      color: g.primary,
                                    ),
                                    title: const Text('Recovery Question'),
                                    subtitle: Text(
                                      authService.hasRecoveryQuestion
                                          ? 'Configured (offline reset ready)'
                                          : 'Not set · Recommended',
                                    ),
                                    trailing:
                                        const Icon(Icons.chevron_right_rounded),
                                    onTap: () async {
                                      final ok = await showVerifyPinDialog(
                                        context,
                                        authService: authService,
                                        title: 'Verify Current PIN',
                                      );
                                      if (!ok || !context.mounted) return;
                                      await showRecoveryQuestionDialog(
                                        context,
                                        authService: authService,
                                      );
                                    },
                                  ),
                                ],
                                if (authService.authEnabled &&
                                    authService.hasBiometrics) ...[
                                  const Divider(height: 1),
                                  SwitchListTile(
                                    dense: true,
                                    secondary: Icon(
                                      Icons.fingerprint_rounded,
                                      color: g.primary,
                                    ),
                                    title: const Text('Fingerprint'),
                                    subtitle:
                                        const Text('Unlock with Fingerprint'),
                                    value: authService.biometricEnabled,
                                    onChanged: authService.setBiometricEnabled,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1),

                        // 5. Trash Bin (30-day recovery)
                        KeyedSubtree(
                          key: const Key('settings_trash_row'),
                          child: _SettingsRow(
                            icon: Icons.delete_outline_rounded,
                            title: 'Trash',
                            subtitle: trashCount > 0
                                ? '$trashCount item${trashCount == 1 ? '' : 's'} · Auto-deletes after 30 days'
                                : 'Restore deleted records · 30-day auto-delete',
                            badgeText: trashCount > 0 ? '$trashCount' : null,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const TrashScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // ─── Compact About & Developer Card ───
                  GlassContainer(
                    borderRadius: AppRadius.lg,
                    blur: 0,
                    elevated: true,
                    child: Column(
                      children: [
                        KeyedSubtree(
                          key: _checkUpdatesKey,
                          child: _SettingsRow(
                            icon: Icons.system_update_rounded,
                            title: 'Check for Updates',
                            subtitle: updateProvider.availableUpdate != null
                                ? 'New v${updateProvider.availableUpdate!.latestVersion} available · Tap to update now'
                                : 'Version $_appVersion · Tap to verify release',
                            badgeText: updateProvider.hasUpdate ? 'New' : null,
                            onTap: _handleCheckForUpdates,
                          ),
                        ),
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: g.glassBorder),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/Naimur_Hamim.jpg',
                                    width: 34,
                                    height: 34,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const AppLogoMark(size: 34),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'MD Naimur Rashid',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Creator',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: g.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Website',
                                icon: Icon(Icons.language_rounded,
                                    size: 19, color: g.primary),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _openExternalUrl(
                                    'https://naimurrashid.dev/'),
                              ),
                              IconButton(
                                tooltip: 'GitHub',
                                icon: Icon(Icons.code_rounded,
                                    size: 19, color: g.primary),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _openExternalUrl(
                                    'https://github.com/naimurhamim'),
                              ),
                              IconButton(
                                tooltip: 'LinkedIn',
                                icon: Icon(Icons.work_outline_rounded,
                                    size: 19, color: g.primary),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _openExternalUrl(
                                  'https://www.linkedin.com/in/md-naimur-rashid/',
                                ),
                              ),
                            ],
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
    );
  }

  static String _styleLabel(AppThemeStyle style) {
    switch (style) {
      case AppThemeStyle.forestGlass:
        return 'Forest Glass';
      case AppThemeStyle.monochrome:
        return 'Black & White';
      case AppThemeStyle.goldSilver:
        return 'Gold & Silver';
    }
  }

  static String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System';
    }
  }

  void _showCurrencyPicker(BuildContext context, CurrencyProvider provider) {
    final g = context.glass;
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);

    showAppAnimatedDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('currency_picker_dialog'),
        backgroundColor: g.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
        contentPadding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
        actionsPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: Row(
          children: [
            Icon(Icons.currency_exchange_rounded, size: 20, color: g.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Select Currency',
                style: AppTheme.font(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: g.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380, maxHeight: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final c in CurrencyProvider.currencies)
                  Builder(
                    builder: (_) {
                      final code = c['code']!;
                      final symbol = c['symbol']!;
                      final label = c['label'] ?? c['name']!;
                      final isSelected = provider.code == code;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: Key('currency_option_$code'),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              provider.setCurrency(code);
                              Navigator.pop(ctx);
                              showAppToast(
                                context,
                                'Currency set to $code',
                                type: AppToastType.success,
                                overlay: rootOverlay,
                              );
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? g.primarySoft
                                    : Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                                border: Border.all(
                                  color: isSelected
                                      ? g.primary
                                      : Colors.transparent,
                                  width: 1.4,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? g.primary
                                          : g.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color:
                                            isSelected ? g.primary : g.border,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        symbol,
                                        textAlign: TextAlign.center,
                                        style: AppTheme.font(
                                          fontSize:
                                              symbol.length > 1 ? 11.5 : 19,
                                          fontWeight: FontWeight.w700,
                                          height: 1.0,
                                          letterSpacing:
                                              symbol.length > 1 ? 0.3 : 0,
                                          color: isSelected
                                              ? g.onPrimary
                                              : g.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.font(
                                            fontSize: 14,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: g.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          code,
                                          style: AppTheme.font(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: g.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 20,
                                      color:
                                          g.isMinimal ? g.primary : g.success,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showAuthOptions(BuildContext context, AuthService authService) {
    final g = context.glass;
    showAppAnimatedDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: Text(
          'App Lock Options',
          style: AppTheme.font(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: g.textPrimary,
          ),
        ),
        contentPadding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
          0,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              leading: Icon(Icons.edit_rounded, color: g.primary),
              title: Text(
                'Change PIN',
                style: AppTheme.font(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: g.textPrimary,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showVerifyPinDialog(
                  context,
                  authService: authService,
                  title: 'Verify Current PIN',
                );
                if (!ok || !context.mounted) return;
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PinSetupScreen(
                      promptRecoveryQuestion: false,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              leading: Icon(Icons.lock_open_rounded, color: g.danger),
              title: Text(
                'Disable App Lock',
                style: AppTheme.font(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: g.danger,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showVerifyPinDialog(
                  context,
                  authService: authService,
                  title: 'Verify PIN to Disable Lock',
                );
                if (!ok || !context.mounted) return;
                await authService.disableAuth();
                if (!context.mounted) return;
                showAppToast(context, 'App Lock disabled');
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _ThemeStyleOptionTile extends StatelessWidget {
  const _ThemeStyleOptionTile({
    super.key,
    required this.title,
    required this.swatches,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final List<Color> swatches;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final theme = Theme.of(context);

    return Material(
      color: selected ? g.primarySoft : g.surfaceSubtle,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? g.primary : g.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final color in swatches)
                    Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: g.glassBorder,
                            width: 0.8,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (selected)
                    Icon(Icons.check_circle_rounded,
                        size: 14, color: g.primary),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  maxLines: 1,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? g.primary : g.textPrimary,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.quarterTurns = 0,
    this.badgeText,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double quarterTurns;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: g.surfaceSubtle,
              ),
              child: Icon(icon, size: 18, color: g.textPrimary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: g.primary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badgeText!,
                  style: textTheme.labelSmall?.copyWith(
                    color: g.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            AnimatedRotation(
              turns: quarterTurns,
              duration: const Duration(milliseconds: 180),
              child: Icon(Icons.chevron_right_rounded, color: g.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccordionSection extends StatelessWidget {
  const _AccordionSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SettingsRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          onTap: onToggle,
          quarterTurns: expanded ? 0.25 : 0,
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: child,
          crossFadeState:
              expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 220),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}
