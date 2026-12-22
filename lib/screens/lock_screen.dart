import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/data_repository.dart';
import '../providers/account_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';
import 'pin_setup_screen.dart';

class LockScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;

  const LockScreen({super.key, required this.onAuthenticated});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  String _enteredPin = '';
  String _errorMessage = '';
  Timer? _lockoutTimer;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
    );

    if (_authService.isLockedOut) {
      _startLockoutTimer();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_authService.biometricEnabled &&
          _authService.hasBiometrics &&
          !_authService.isLockedOut) {
        _tryBiometric();
      }
    });
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_authService.isLockedOut) {
        _lockoutTimer?.cancel();
        setState(() => _errorMessage = '');
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _tryBiometric() async {
    final success = await _authService.authenticateWithBiometrics();
    if (mounted && success) widget.onAuthenticated();
  }

  void _onDigitPressed(String digit) {
    if (_authService.isLockedOut) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (_enteredPin.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() {
      _enteredPin += digit;
      _errorMessage = '';
    });

    if (_enteredPin.length == 4) {
      _verifyPin();
    }
  }

  void _onDelete() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorMessage = '';
    });
  }

  Future<void> _verifyPin() async {
    final correct = await _authService.verifyPin(_enteredPin);
    if (!mounted) return;
    if (correct) {
      widget.onAuthenticated();
      return;
    }

    HapticFeedback.heavyImpact();
    _shakeController.forward(from: 0);
    if (_authService.isLockedOut) {
      _startLockoutTimer();
    }
    setState(() {
      _enteredPin = '';
      _errorMessage = _authService.isLockedOut
          ? ''
          : 'Wrong PIN! Try again';
    });
  }

  AccountProvider? _maybeWatchAccount(BuildContext context) {
    try {
      return context.watch<AccountProvider>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _showForgotPinDialog(
    BuildContext context,
    AccountProvider? account,
  ) async {
    final g = context.glass;
    final canVerifyGoogle =
        account != null && account.isSignedIn && account.isAvailable;
    final hasQuestion = _authService.hasRecoveryQuestion;

    await showAppAnimatedDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        title: const Text('Reset Forgotten PIN'),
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
              if (canVerifyGoogle)
                ListTile(
                  key: const Key('forgot_pin_google_option'),
                  leading: Icon(Icons.verified_user_outlined, color: g.primary),
                  title: const Text('Verify with Google Account'),
                  subtitle: Text(
                    'Re-verify ${account.email} to reset your PIN without losing data',
                  ),
                  onTap: () async {
                    Navigator.pop(dialogCtx);
                    await _resetViaGoogle(account);
                  },
                ),
              if (hasQuestion)
                ListTile(
                  key: const Key('forgot_pin_question_option'),
                  leading: Icon(Icons.help_outline_rounded, color: g.primary),
                  title: const Text('Answer Security Question'),
                  subtitle: const Text('Works offline · Keeps all your data'),
                  onTap: () async {
                    Navigator.pop(dialogCtx);
                    await _resetViaRecoveryQuestion();
                  },
                ),
              if (canVerifyGoogle || hasQuestion) const Divider(height: 1),
              ListTile(
                key: const Key('forgot_pin_reset_wipe_option'),
                leading: Icon(Icons.delete_forever_rounded, color: g.danger),
                title: Text(
                  'Reset App & Erase Local Data',
                  style: TextStyle(
                    color: g.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  account?.isSignedIn == true
                      ? 'Clears this device & removes PIN. Your Google Drive backup remains safe.'
                      : 'Permanently erases all data on this device & removes PIN lock.',
                ),
                onTap: () async {
                  Navigator.pop(dialogCtx);
                  await _resetAndWipeDevice(account);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetViaGoogle(AccountProvider account) async {
    final res = await account.verifySignedInAccountForPinReset();
    if (!mounted) return;

    if (!res.verified) {
      if (!res.cancelled) {
        showAppToast(
          context,
          res.error ?? 'Google verification failed.',
          type: AppToastType.error,
        );
      }
      return;
    }

    final resetDone = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PinSetupScreen(
          isReset: true,
          promptRecoveryQuestion: !_authService.hasRecoveryQuestion,
        ),
      ),
    );
    if (resetDone == true && mounted) {
      widget.onAuthenticated();
    }
  }

  Future<void> _resetViaRecoveryQuestion() async {
    final verified = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (_) => _SecurityAnswerDialog(authService: _authService),
    );
    if (verified != true || !mounted) return;

    final resetDone = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const PinSetupScreen(
          isReset: true,
          promptRecoveryQuestion: false,
        ),
      ),
    );
    if (resetDone == true && mounted) {
      widget.onAuthenticated();
    }
  }

  Future<void> _resetAndWipeDevice(AccountProvider? account) async {
    final wiped = await showAppAnimatedDialog<bool>(
      context: context,
      builder: (_) => _ConfirmWipeDialog(
        account: account,
        authService: _authService,
      ),
    );
    if (wiped == true && mounted) {
      widget.onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final account = _maybeWatchAccount(context);
    final locked = _authService.isLockedOut;
    final remainingSecs = _authService.remainingLockout.inSeconds + 1;
    final displayError = locked
        ? 'Too many attempts. Try again in ${remainingSecs}s'
        : _errorMessage;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: g.isGoldSilver
                ? const [Color(0xFF14110C), Color(0xFF090705)]
                : (g.isMinimal
                    ? const [Color(0xFF000000), Color(0xFF141416)]
                    : const [Color(0xFF0B1A12), Color(0xFF14452F)]),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image.asset(
                            g.appIconAsset,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'H-AssetFlow',
                        style: AppTheme.font(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter your PIN',
                        style: AppTheme.font(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 14,
                        ),
                      ),
                      if (account != null &&
                          account.isSignedIn &&
                          account.email.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 14,
                                  color: g.isGoldSilver
                                      ? const Color(0xFFE6C26D)
                                      : (g.isMinimal
                                          ? Colors.white
                                          : AppColors.accentLime),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    account.email,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 36),
                      AnimatedBuilder(
                        animation: _shakeAnimation,
                        builder: (context, child) {
                          final offset = _shakeController.isAnimating
                              ? (_shakeAnimation.value *
                                  8 *
                                  ((_shakeAnimation.value * 4).round() % 2 == 0
                                      ? 1
                                      : -1))
                              : 0.0;
                          return Transform.translate(
                            offset: Offset(offset, 0),
                            child: child,
                          );
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(4, (i) {
                            final filled = i < _enteredPin.length;
                            return Container(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: filled
                                    ? (g.isGoldSilver
                                        ? const Color(0xFFE6C26D)
                                        : (g.isMinimal
                                            ? Colors.white
                                            : AppColors.accentLime))
                                    : Colors.white.withValues(alpha: 0.3),
                                border: Border.all(
                                  color: filled
                                      ? (g.isGoldSilver
                                          ? const Color(0xFFE6C26D)
                                          : (g.isMinimal
                                              ? Colors.white
                                              : AppColors.accentLime))
                                      : Colors.white.withValues(alpha: 0.5),
                                  width: 2,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 12),
                      AnimatedOpacity(
                        opacity: displayError.isEmpty ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            displayError,
                            textAlign: TextAlign.center,
                            style: AppTheme.font(
                              color: g.isMinimal
                                  ? const Color(0xFFD4D4D8)
                                  : const Color(0xFFFF6B6B),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        child: Column(
                          children: [
                            _buildRow(['1', '2', '3'], locked: locked),
                            const SizedBox(height: 14),
                            _buildRow(['4', '5', '6'], locked: locked),
                            const SizedBox(height: 14),
                            _buildRow(['7', '8', '9'], locked: locked),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                if (_authService.biometricEnabled &&
                                    _authService.hasBiometrics)
                                  _buildSpecialButton(
                                    icon: Icons.fingerprint_rounded,
                                    onTap: _tryBiometric,
                                  )
                                else
                                  const SizedBox(width: 72),
                                _buildDigitButton('0', disabled: locked),
                                _buildSpecialButton(
                                  icon: Icons.backspace_rounded,
                                  onTap: _onDelete,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        key: const Key('forgot_pin_button'),
                        onPressed: () => _showForgotPinDialog(context, account),
                        child: Text(
                          'Forgot PIN?',
                          style: AppTheme.font(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor:
                                Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 20 + AppLayout.bottomSystemInset(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(List<String> digits, {required bool locked}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children:
          digits.map((d) => _buildDigitButton(d, disabled: locked)).toList(),
    );
  }

  Widget _buildDigitButton(String digit, {required bool disabled}) {
    return GestureDetector(
      onTap: disabled ? null : () => _onDigitPressed(digit),
      child: Opacity(
        opacity: disabled ? 0.45 : 1,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.1),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          child: Center(
            child: Text(
              digit,
              style: AppTheme.font(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 72,
        height: 72,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.transparent,
        ),
        child: Center(
          child: Icon(
            icon,
            color: Colors.white.withValues(alpha: 0.8),
            size: 28,
          ),
        ),
      ),
    );
  }
}

class _SecurityAnswerDialog extends StatefulWidget {
  const _SecurityAnswerDialog({required this.authService});

  final AuthService authService;

  @override
  State<_SecurityAnswerDialog> createState() => _SecurityAnswerDialogState();
}

class _SecurityAnswerDialogState extends State<_SecurityAnswerDialog> {
  final TextEditingController _controller = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _verify() {
    if (widget.authService.verifyRecoveryAnswer(_controller.text)) {
      Navigator.pop(context, true);
      return;
    }
    setState(() => _error = 'Incorrect answer. Please try again.');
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
      title: const Text('Security Question'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.authService.recoveryQuestion ?? '',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('recovery_answer_field'),
              controller: _controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Your Answer',
              ),
              onSubmitted: (_) => _verify(),
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: g.danger),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('verify_recovery_answer_button'),
          onPressed: _verify,
          child: const Text('Verify'),
        ),
      ],
    );
  }
}

class _ConfirmWipeDialog extends StatefulWidget {
  const _ConfirmWipeDialog({
    required this.account,
    required this.authService,
  });

  final AccountProvider? account;
  final AuthService authService;

  @override
  State<_ConfirmWipeDialog> createState() => _ConfirmWipeDialogState();
}

class _ConfirmWipeDialogState extends State<_ConfirmWipeDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _wiping = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _wipe() async {
    if (_wiping) return;
    setState(() => _wiping = true);
    if (widget.account != null) {
      await widget.account!.wipeAllLocalDataForPinReset();
    } else {
      await DataStore.instance.repo.clearAll();
      await widget.authService.clearLocalSecurityForSignOut();
    }
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final canErase =
        !_wiping && _controller.text.trim().toUpperCase() == 'RESET';

    return AlertDialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      title: const Text('Erase Local Data & Reset?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.account?.isSignedIn == true
                  ? 'This will clear all local entries, investments, cash accounts, and PIN lock from this device. Your Google Drive backup stays safe so you can restore anytime after signing back in.\n\nType RESET to confirm.'
                  : 'This will permanently erase all local entries, investments, cash accounts, and PIN lock on this device.\n\nType RESET to confirm.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: g.textSecondary,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('confirm_reset_field'),
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                hintText: 'Type RESET to confirm',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _wiping ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirm_reset_button'),
          style: FilledButton.styleFrom(
            backgroundColor: g.isMinimal ? g.primary : g.danger,
            foregroundColor: g.isMinimal ? g.onPrimary : Colors.white,
          ),
          onPressed: canErase ? _wipe : null,
          child: Text(_wiping ? 'Erasing...' : 'Erase & Reset'),
        ),
      ],
    );
  }
}
