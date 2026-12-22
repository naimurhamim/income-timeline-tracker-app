import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/account_provider.dart';
import '../providers/currency_provider.dart';
import '../services/auth_service.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';
import 'app_toast.dart';
import 'glass_surface.dart';

/// Unified collapsible Account, Google Drive sync, and local JSON/CSV
/// backup card shown at the top of Settings without nested double borders.
class AccountCard extends StatefulWidget {
  const AccountCard({super.key});

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;

    final String primaryName =
        account.isSignedIn && account.displayName.trim().isNotEmpty
            ? account.displayName.trim()
            : 'H-AssetFlow';
    final String gmailLine = account.isSignedIn
        ? (account.email.isNotEmpty
            ? account.email
            : 'Private Google Drive connected')
        : (account.isAvailable
            ? 'Tap to sign in or access backups'
            : 'Local profile · Tap for JSON & CSV backups');
    final String? syncLine = account.isSignedIn
        ? (account.lastSyncedAt != null
            ? 'Last synced · ${DateFormat('d MMM yyyy, h:mm a').format(account.lastSyncedAt!)}'
            : 'Last synced · Not synced yet')
        : null;

    return GlassContainer(
      borderRadius: AppRadius.lg,
      blur: 0,
      elevated: true,
      borderColor: account.isSignedIn ? g.primary : g.glassBorder,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('account_card_toggle'),
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    _AccountAvatar(
                      photoUrl: account.photoUrl,
                      isSignedIn: account.isSignedIn,
                      name: account.displayName,
                      email: account.email,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  primaryName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (account.isSignedIn) ...[
                                const SizedBox(width: AppSpacing.xs),
                                _SyncStatusBadge(
                                  isSyncing: account.isSyncing,
                                  g: g,
                                ),
                              ],
                              if (!_expanded && account.errorMessage != null) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: g.danger,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            gmailLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                          if (syncLine != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              syncLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.font(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: g.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    AnimatedRotation(
                      turns: _expanded ? -0.25 : 0.25,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.chevron_right_rounded,
                        key: const Key('account_card_arrow'),
                        size: 22,
                        color: g.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_expanded
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (account.isAvailable) ...[
                        const SizedBox(height: AppSpacing.md),
                        if (!account.isSignedIn)
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              key: const Key('google_sign_in_button'),
                              onPressed: account.isBusy
                                  ? null
                                  : () => _signIn(context, account),
                              icon: account.isBusy
                                  ? const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded, size: 18),
                              label: Text(
                                account.isBusy
                                    ? 'Connecting...'
                                    : 'Sign in with Google',
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              FilledButton.icon(
                                onPressed: account.isBusy
                                    ? null
                                    : () async {
                                        final rootOverlay = Overlay.maybeOf(
                                          context,
                                          rootOverlay: true,
                                        );
                                        final ok = await account.backupNow();
                                        if (ok && context.mounted) {
                                          showAppToast(
                                            context,
                                            'Google Drive backup updated.',
                                            type: AppToastType.success,
                                            overlay: rootOverlay,
                                          );
                                        }
                                      },
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 17,
                                ),
                                label: const Text('Backup'),
                              ),
                              OutlinedButton.icon(
                                onPressed: account.isBusy
                                    ? null
                                    : () => _confirmRestore(context, account),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.cloud_download_outlined,
                                  size: 17,
                                ),
                                label: const Text('Restore'),
                              ),
                              TextButton.icon(
                                key: const Key('sign_out_button'),
                                onPressed: account.isBusy
                                    ? null
                                    : () => _confirmSignOut(context, account),
                                style: TextButton.styleFrom(
                                  foregroundColor: g.danger,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(Icons.logout_rounded, size: 17),
                                label: const Text('Sign Out'),
                              ),
                            ],
                          ),
                      ],
                      const Divider(height: AppSpacing.lg),
                      const DataBackupTiles(),
                      if (account.errorMessage != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: AppIconSize.sm,
                              color: g.danger,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                account.errorMessage!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: g.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn(BuildContext context, AccountProvider account) async {
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final auth = context.read<AuthService>();
    final ok = await account.signIn();
    if (!context.mounted) return;
    if (ok) {
      if (auth.authEnabled && !auth.isAuthenticated) {
        return;
      }
      showAppToast(
        context,
        account.email.isNotEmpty
            ? 'Signed in as ${account.email} · Private Drive connected'
            : 'Connected to your private Google Drive.',
        type: AppToastType.success,
        overlay: rootOverlay,
      );
    }
  }

  Future<void> _confirmRestore(
    BuildContext context,
    AccountProvider account,
  ) async {
    final g = context.glass;
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Restore from Google Drive?'),
        content: const Text(
          'Replace current on-device entries, investments, cash accounts, categories, and currency with the snapshot in your private Google Drive?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await account.restoreFromDrive();
      if (ok && context.mounted) {
        showAppToast(
          context,
          'Restored from Google Drive.',
          type: AppToastType.success,
          overlay: rootOverlay,
        );
      }
    }
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    AccountProvider account,
  ) async {
    final g = context.glass;
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final confirmed = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Sign out & clear device?'),
        content: const Text(
          'Your latest data and App Lock settings will be backed up to your private Google Drive first. Then all entries, assets, and PIN lock on this device will be cleared for your privacy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: g.isMinimal ? g.primary : g.danger,
              foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out & Clear'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    var res = await account.signOut(syncFirst: true);
    if (res == SignOutResult.syncFailedNeedsConfirmation && context.mounted) {
      final force = await showAppAnimatedDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: const Text('Latest Changes Not Backed Up'),
          content: const Text(
            'Could not sync your latest changes to Google Drive (check your internet or reconnect Google). If you sign out now, unsynced local changes will be permanently erased from this device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: g.isMinimal ? g.primary : g.danger,
                foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign Out Anyway'),
            ),
          ],
        ),
      );
      if (force == true) {
        res = await account.signOut(
          syncFirst: false,
          allowWipeIfSyncFails: true,
        );
      }
    }

    if (res == SignOutResult.completed && context.mounted) {
      showAppToast(
        context,
        'Signed out and cleared device data.',
        type: AppToastType.info,
        overlay: rootOverlay,
      );
    }
  }
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({
    required this.photoUrl,
    required this.isSignedIn,
    required this.name,
    required this.email,
  });

  final String? photoUrl;
  final bool isSignedIn;
  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final hasPhoto = isSignedIn && photoUrl != null && photoUrl!.isNotEmpty;
    if (hasPhoto) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Image.network(
          photoUrl!,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const AppLogoMark(size: 52),
        ),
      );
    }
    if (isSignedIn) {
      final src = name.trim().isNotEmpty
          ? name.trim()
          : (email.trim().isNotEmpty ? email.trim() : 'H');
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: g.primary,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Center(
          child: Text(
            src.substring(0, 1).toUpperCase(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: g.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      );
    }
    return const AppLogoMark(size: 52);
  }
}

class _SyncStatusBadge extends StatelessWidget {
  const _SyncStatusBadge({required this.isSyncing, required this.g});

  final bool isSyncing;
  final GlassTokens g;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: g.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: g.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSyncing)
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: g.primary,
              ),
            )
          else
            Icon(Icons.check_rounded, size: 13, color: g.success),
          const SizedBox(width: 4),
          Text(
            isSyncing ? 'Syncing' : 'Synced',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isSyncing ? g.primary : g.success,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

/// Compact inline offline JSON Export & Import controls.
class DataBackupTiles extends StatelessWidget {
  const DataBackupTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Row(
          children: [
            Icon(Icons.storage_outlined, size: 18, color: g.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Local JSON',
                style:
                    textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('export_data_tile'),
              onPressed: account.isBusy ? null : () => _export(context),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.download_rounded, size: 15),
              label: Text(
                'Export',
                style: AppTheme.font(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              key: const Key('import_data_tile'),
              onPressed: account.isBusy ? null : () => _import(context),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.upload_file_outlined, size: 15),
              label: Text(
                'Import',
                style: AppTheme.font(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.description_rounded, size: 18, color: g.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'CSV Report',
                style:
                    textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('export_csv_tile'),
              onPressed: account.isBusy ? null : () => _exportCsv(context),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.download_rounded, size: 15),
              label: Text(
                'Export CSV',
                style: AppTheme.font(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _exportCsv(BuildContext context) async {
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final currency = context.read<CurrencyProvider>();
    try {
      await BackupService.instance.exportToCsv(currencyCode: currency.code);
      if (context.mounted) {
        showAppToast(
          context,
          'CSV report ready.',
          type: AppToastType.success,
          overlay: rootOverlay,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          'CSV export failed: $e',
          type: AppToastType.error,
          overlay: rootOverlay,
        );
      }
    }
  }

  Future<void> _export(BuildContext context) async {
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final currency = context.read<CurrencyProvider>();
    try {
      await BackupService.instance.exportToJson(currencyCode: currency.code);
      if (context.mounted) {
        showAppToast(
          context,
          'Backup JSON ready.',
          type: AppToastType.success,
          overlay: rootOverlay,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          'Export failed: $e',
          type: AppToastType.error,
          overlay: rootOverlay,
        );
      }
    }
  }

  Future<void> _import(BuildContext context) async {
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final currency = context.read<CurrencyProvider>();
    final account = context.read<AccountProvider>();
    final g = context.glass;

    try {
      final parsed = await BackupService.instance.pickBackupFile();
      if (parsed == null || !context.mounted) return;

      final choice = await showAppAnimatedDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: g.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: g.glassBorder),
          ),
          title: const Text('Import Backup File'),
          content: Text(
            'Found ${parsed.entries.length} entries, ${parsed.investments.length} investments, ${parsed.wallets.length} cash accounts, and ${parsed.categories.length} categories.\n\n'
            'Merge adds missing items without duplicates. Replace overwrites on-device data with this file.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'replace'),
              child: const Text('Replace'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'merge'),
              child: const Text('Merge'),
            ),
          ],
        ),
      );

      if (choice == null || !context.mounted) return;

      final result = await BackupService.instance.applyBackup(
        parsed,
        merge: choice == 'merge',
        currencyProvider: currency,
      );
      await account.reloadAfterImport();

      final skippedText = result.skipped > 0
          ? ' (${result.skipped} duplicates skipped)'
          : '';
      if (context.mounted) {
        showAppToast(
          context,
          choice == 'merge'
              ? 'Merged ${result.entries} entries, ${result.investments} investments, ${result.wallets} cash accounts & ${result.categories} categories$skippedText'
              : 'Restored ${result.entries} entries, ${result.investments} investments & ${result.wallets} cash accounts from file.',
          type: AppToastType.success,
          overlay: rootOverlay,
        );
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          e.message,
          type: AppToastType.error,
          overlay: rootOverlay,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAppToast(
          context,
          'Import failed: $e',
          type: AppToastType.error,
          overlay: rootOverlay,
        );
      }
    }
  }
}
