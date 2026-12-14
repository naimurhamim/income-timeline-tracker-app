import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/category.dart';
import '../providers/category_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/entry_provider.dart';
import '../providers/investment_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/update_provider.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../theme/app_colors.dart';
import '../theme/glass_tokens.dart';
import '../widgets/account_card.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_surface.dart';
import 'pin_setup_screen.dart';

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
  String _appVersion = '3.1.3';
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
    final isDark = theme.brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.railBreakpoint;

    final themeProvider = context.watch<ThemeProvider>();
    final categoryProvider = context.watch<CategoryProvider>();
    final entryProvider = context.read<EntryProvider>();
    final authService = context.watch<AuthService>();
    final currencyProvider = context.watch<CurrencyProvider>();
    final updateProvider = context.watch<UpdateProvider>();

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
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: _ThemeStyleOptionTile(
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
                                    final picked = await showTimePicker(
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

                        // 5. Categories (flat rows)
                        _AccordionSection(
                          icon: Icons.category_outlined,
                          title: 'Categories',
                          subtitle:
                              '${categoryProvider.categories.length} entry categories configured',
                          expanded: _expandedSection == 'categories',
                          onToggle: () => _toggleSection('categories'),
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
                                for (var i = 0;
                                    i < categoryProvider.categories.length;
                                    i++) ...[
                                  () {
                                    final cat = categoryProvider.categories[i];
                                    final rawColor = Color(
                                      int.parse(cat.color.replaceFirst('#', '0xFF')),
                                    );
                                    final catColor = AppColors.adaptiveColor(
                                      rawColor,
                                      isDark,
                                    );
                                    return ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: g.isMinimal
                                              ? g.surfaceSubtle
                                              : catColor.withValues(
                                                  alpha: isDark ? 0.22 : 0.14,
                                                ),
                                          borderRadius:
                                              BorderRadius.circular(9),
                                        ),
                                        child: Icon(
                                          _getCategoryIcon(cat.icon),
                                          color: g.isMinimal
                                              ? g.textPrimary
                                              : catColor,
                                          size: 18,
                                        ),
                                      ),
                                      title: Text(cat.name),
                                      trailing: !cat.isDefault
                                          ? IconButton(
                                              icon: Icon(
                                                Icons.delete_outline_rounded,
                                                color: g.danger,
                                                size: 19,
                                              ),
                                              onPressed: () =>
                                                  _confirmDeleteCategory(
                                                context,
                                                categoryProvider,
                                                cat.id,
                                              ),
                                            )
                                          : Icon(
                                              Icons.lock_rounded,
                                              size: 15,
                                              color: g.textSecondary,
                                            ),
                                    );
                                  }(),
                                  if (i <
                                      categoryProvider.categories.length - 1)
                                    const Divider(height: 1),
                                ],
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showAddCategoryDialog(
                                      context, categoryProvider),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add Custom Category'),
                                ),
                              ],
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
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Select Currency'),
        contentPadding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
          0,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ...CurrencyProvider.currencies.map((c) {
                final isSelected = provider.code == c['code'];
                return ListTile(
                  leading: Text(
                    c['symbol']!,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  title: Text(c['name']!),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: g.success)
                      : null,
                  onTap: () {
                    provider.setCurrency(c['code']!);
                    Navigator.pop(ctx);
                    showAppToast(
                      context,
                      'Currency set to ${c['code']}',
                      type: AppToastType.success,
                    );
                  },
                );
              }),
            ],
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
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('App Lock Options'),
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
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Change PIN'),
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
              leading: Icon(Icons.lock_open_rounded, color: g.danger),
              title: Text(
                'Disable App Lock',
                style: TextStyle(color: g.danger),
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

  void _showAddCategoryDialog(
      BuildContext context, CategoryProvider provider) {
    final g = context.glass;
    final nameController = TextEditingController();
    var selectedColor = '#1B3A4B';
    var selectedIcon = 'category';

    final icons = {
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

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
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
                  controller: nameController,
                  decoration: const InputDecoration(
                    hintText: 'Category name',
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Icon'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: icons.entries.map((e) {
                    final isSelected = selectedIcon == e.key;
                    return GestureDetector(
                      onTap: () =>
                          setDialogState(() => selectedIcon = e.key),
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
                    final isSelected = selectedColor == hex;
                    return GestureDetector(
                      onTap: () =>
                          setDialogState(() => selectedColor = hex),
                      child: Container(
                        width: 36,
                        height: 36,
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
                if (nameController.text.trim().isEmpty) return;
                provider.addCategory(CategoryModel(
                  name: nameController.text.trim(),
                  icon: selectedIcon,
                  color: selectedColor,
                ));
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteCategory(
      BuildContext context, CategoryProvider provider, String id) {
    final g = context.glass;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Delete Category?'),
        content: const Text(
          'Entries using this category will keep their current type label.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteCategory(id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : AppColors.error,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _ThemeStyleOptionTile extends StatelessWidget {
  const _ThemeStyleOptionTile({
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      padding: const EdgeInsets.only(right: 4),
                      child: Container(
                        width: 12,
                        height: 12,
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
                        size: 16, color: g.primary),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? g.primary : g.textPrimary,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
