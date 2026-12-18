import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_toast.dart';

class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({
    super.key,
    this.isReset = false,
    this.promptRecoveryQuestion = true,
  });

  final bool isReset;
  final bool promptRecoveryQuestion;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  static const String _customQuestionOption = '__custom__';

  final AuthService _authService = AuthService();
  final TextEditingController _customQuestionController =
      TextEditingController();
  final TextEditingController _answerController = TextEditingController();

  String _pin = '';
  String _confirmPin = '';
  bool _isConfirming = false;
  bool _isSettingRecovery = false;
  bool _saving = false;
  String _errorMessage = '';
  String _recoverySelection = AuthService.presetRecoveryQuestions.first;
  String _recoveryError = '';

  @override
  void dispose() {
    _customQuestionController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_saving || _isSettingRecovery) return;
    HapticFeedback.lightImpact();
    final current = _isConfirming ? _confirmPin : _pin;
    if (current.length >= 4) return;

    setState(() {
      _errorMessage = '';
      if (_isConfirming) {
        _confirmPin += digit;
      } else {
        _pin += digit;
      }
    });

    final updated = _isConfirming ? _confirmPin : _pin;
    if (updated.length == 4) {
      if (!_isConfirming) {
        setState(() => _isConfirming = true);
      } else {
        _finalizePin();
      }
    }
  }

  void _onDelete() {
    if (_saving || _isSettingRecovery) return;
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = '';
      if (_isConfirming) {
        if (_confirmPin.isNotEmpty) {
          _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
        } else {
          _isConfirming = false;
          _pin = '';
        }
      } else {
        if (_pin.isNotEmpty) {
          _pin = _pin.substring(0, _pin.length - 1);
        }
      }
    });
  }

  Future<void> _finalizePin() async {
    if (_pin != _confirmPin) {
      HapticFeedback.heavyImpact();
      setState(() {
        _errorMessage = "PIN doesn't match! Try again";
        _confirmPin = '';
        _pin = '';
        _isConfirming = false;
      });
      return;
    }

    if (widget.promptRecoveryQuestion && !_authService.hasRecoveryQuestion) {
      setState(() {
        _isSettingRecovery = true;
        _recoveryError = '';
      });
      return;
    }

    await _savePinOnly();
  }

  Future<void> _savePinOnly() async {
    if (_saving) return;
    setState(() => _saving = true);
    await _authService.setPin(_pin, markAuthenticated: true);
    if (!mounted) return;
    showAppToast(
      context,
      widget.isReset ? 'PIN has been reset!' : 'PIN has been set!',
      type: AppToastType.success,
    );
    Navigator.pop(context, true);
  }

  Future<void> _savePinWithRecovery() async {
    if (_saving) return;
    final question = _recoverySelection == _customQuestionOption
        ? _customQuestionController.text.trim()
        : _recoverySelection;
    final answer = _answerController.text.trim();

    if (question.isEmpty) {
      setState(() => _recoveryError = 'Please enter a recovery question.');
      return;
    }
    if (answer.length < 2) {
      setState(
        () => _recoveryError = 'Please enter an answer (at least 2 characters).',
      );
      return;
    }

    setState(() {
      _saving = true;
      _recoveryError = '';
    });

    await _authService.setPin(
      _pin,
      recoveryQuestion: question,
      recoveryAnswer: answer,
      markAuthenticated: true,
    );

    if (!mounted) return;
    showAppToast(
      context,
      'PIN & recovery question saved!',
      type: AppToastType.success,
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = context.glass;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isSettingRecovery
              ? 'Recovery Question'
              : (widget.isReset ? 'Reset PIN' : 'Set PIN'),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isSettingRecovery
          ? _buildRecoveryStep(theme, g)
          : _buildPinStep(theme, g),
    );
  }

  Widget _buildPinStep(ThemeData theme, GlassTokens g) {
    final current = _isConfirming ? _confirmPin : _pin;

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(
            child: Column(
              children: [
                const Spacer(),
                Icon(
                  _isConfirming
                      ? Icons.lock_reset_rounded
                      : Icons.lock_rounded,
                  size: 56,
                  color: g.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  _isConfirming
                      ? 'Confirm PIN'
                      : (widget.isReset
                          ? 'Enter a new 4-digit PIN'
                          : 'Enter a 4-digit PIN'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isConfirming
                      ? 'Type the same PIN again'
                      : 'This PIN will lock the app',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 36),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (i) {
                    final filled = i < current.length;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? g.primary : Colors.transparent,
                        border: Border.all(
                          color: filled ? g.primary : theme.dividerColor,
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                AnimatedOpacity(
                  opacity: _errorMessage.isEmpty ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    _errorMessage,
                    style: AppTheme.font(
                      color: g.danger,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: Column(
                    children: [
                      _buildRow(theme, ['1', '2', '3']),
                      const SizedBox(height: 12),
                      _buildRow(theme, ['4', '5', '6']),
                      const SizedBox(height: 12),
                      _buildRow(theme, ['7', '8', '9']),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          const SizedBox(width: 72),
                          _buildDigitButton(theme, '0'),
                          _buildSpecialButton(
                            theme: theme,
                            icon: Icons.backspace_rounded,
                            onTap: _onDelete,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24 + AppLayout.bottomSystemInset(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecoveryStep(ThemeData theme, GlassTokens g) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + AppLayout.bottomSystemInset(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.md),
                Icon(
                  Icons.verified_user_outlined,
                  size: 52,
                  color: g.primary,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Set Offline Recovery Question',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'If you ever forget your PIN while offline, this lets you reset it without losing your data. Your answer is stored hashed and backed up with Google Drive.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: g.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                DropdownButtonFormField<String>(
                  initialValue: _recoverySelection,
                  isExpanded: true,
                  dropdownColor: g.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  style: AppTheme.font(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: g.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Security Question',
                  ),
                  items: [
                    for (final q in AuthService.presetRecoveryQuestions)
                      DropdownMenuItem(value: q, child: Text(q)),
                    const DropdownMenuItem(
                      value: _customQuestionOption,
                      child: Text('Write my own question...'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _recoverySelection = value;
                      _recoveryError = '';
                    });
                  },
                ),
                if (_recoverySelection == _customQuestionOption) ...[
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    key: const Key('custom_recovery_question_field'),
                    controller: _customQuestionController,
                    decoration: const InputDecoration(
                      labelText: 'Custom Question',
                      hintText: 'e.g. What was my first phone model?',
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('recovery_setup_answer_field'),
                  controller: _answerController,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Your Answer',
                    hintText: 'Case-insensitive (e.g. Dhaka)',
                  ),
                  onSubmitted: (_) => _savePinWithRecovery(),
                ),
                if (_recoveryError.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _recoveryError,
                    style: theme.textTheme.bodySmall?.copyWith(color: g.danger),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  key: const Key('save_pin_recovery_button'),
                  onPressed: _saving ? null : _savePinWithRecovery,
                  child: Text(_saving ? 'Saving...' : 'Save PIN & Recovery'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  key: const Key('skip_recovery_button'),
                  onPressed: _saving ? null : _savePinOnly,
                  child: const Text('Skip for now'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(ThemeData theme, List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) => _buildDigitButton(theme, d)).toList(),
    );
  }

  Widget _buildDigitButton(ThemeData theme, String digit) {
    return GestureDetector(
      onTap: () => _onDigit(digit),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
            ),
          ],
        ),
        child: Center(
          child: Text(
            digit,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialButton({
    required ThemeData theme,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 72,
        height: 72,
        child: Center(
          child: Icon(icon, color: theme.iconTheme.color, size: 26),
        ),
      ),
    );
  }
}

/// Prompts the user to verify their current PIN (or fingerprint) before sensitive actions.
Future<bool> showVerifyPinDialog(
  BuildContext context, {
  required AuthService authService,
  String title = 'Verify Current PIN',
}) async {
  final result = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (_) => _VerifyPinDialog(
      authService: authService,
      title: title,
    ),
  );
  return result == true;
}

class _VerifyPinDialog extends StatefulWidget {
  const _VerifyPinDialog({
    required this.authService,
    required this.title,
  });

  final AuthService authService;
  final String title;

  @override
  State<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends State<_VerifyPinDialog> {
  final TextEditingController _controller = TextEditingController();
  Timer? _timer;
  String _error = '';
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    if (widget.authService.isLockedOut) {
      _startLockoutTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startLockoutTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!widget.authService.isLockedOut) {
        _timer?.cancel();
        setState(() => _error = '');
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _submit() async {
    if (_verifying || widget.authService.isLockedOut) return;
    final pin = _controller.text.trim();
    if (pin.length != 4) {
      setState(() => _error = 'Enter your 4-digit PIN.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = '';
    });
    final ok = await widget.authService.verifyPinForAction(pin);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
      return;
    }

    _controller.clear();
    if (widget.authService.isLockedOut) {
      _startLockoutTimer();
    }
    setState(() {
      _verifying = false;
      _error = widget.authService.isLockedOut
          ? 'Too many attempts. Wait ${widget.authService.remainingLockout.inSeconds + 1}s.'
          : 'Incorrect PIN. Please try again.';
    });
  }

  Future<void> _tryBiometric() async {
    final ok = await widget.authService.authenticateWithBiometrics();
    if (mounted && ok) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final locked = widget.authService.isLockedOut;
    final secs = widget.authService.remainingLockout.inSeconds + 1;

    return AlertDialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('verify_current_pin_field'),
              controller: _controller,
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Current 4-digit PIN',
                counterText: '',
              ),
              onChanged: (value) {
                if (value.length == 4) {
                  _submit();
                }
              },
              onSubmitted: (_) => _submit(),
            ),
            if (locked || _error.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                locked ? 'Too many attempts. Try again in ${secs}s.' : _error,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: g.danger),
              ),
            ],
            if (widget.authService.biometricEnabled &&
                widget.authService.hasBiometrics) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _tryBiometric,
                icon: const Icon(Icons.fingerprint_rounded, size: 18),
                label: const Text('Use Fingerprint'),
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
          onPressed: (_verifying || locked) ? null : _submit,
          child: const Text('Verify'),
        ),
      ],
    );
  }
}

/// Lets the user set or update their offline recovery question & answer.
Future<bool> showRecoveryQuestionDialog(
  BuildContext context, {
  required AuthService authService,
}) async {
  final result = await showAppAnimatedDialog<bool>(
    context: context,
    builder: (_) => _RecoveryQuestionDialog(authService: authService),
  );
  return result == true;
}

class _RecoveryQuestionDialog extends StatefulWidget {
  const _RecoveryQuestionDialog({required this.authService});

  final AuthService authService;

  @override
  State<_RecoveryQuestionDialog> createState() =>
      _RecoveryQuestionDialogState();
}

class _RecoveryQuestionDialogState extends State<_RecoveryQuestionDialog> {
  static const String _customOption = '__custom__';

  late String _selection;
  final TextEditingController _customController = TextEditingController();
  final TextEditingController _answerController = TextEditingController();
  String _error = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.authService.recoveryQuestion;
    if (existing != null &&
        AuthService.presetRecoveryQuestions.contains(existing)) {
      _selection = existing;
    } else if (existing != null && existing.trim().isNotEmpty) {
      _selection = _customOption;
      _customController.text = existing;
    } else {
      _selection = AuthService.presetRecoveryQuestions.first;
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final q = _selection == _customOption
        ? _customController.text.trim()
        : _selection;
    final a = _answerController.text.trim();

    if (q.isEmpty) {
      setState(() => _error = 'Please enter a recovery question.');
      return;
    }
    if (a.length < 2) {
      setState(() => _error = 'Answer must be at least 2 characters.');
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    await widget.authService.setRecoveryQuestion(question: q, answer: a);
    if (!mounted) return;
    showAppToast(
      context,
      'Recovery question saved.',
      type: AppToastType.success,
    );
    Navigator.pop(context, true);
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
      title: Text(
        widget.authService.hasRecoveryQuestion
            ? 'Update Recovery Question'
            : 'Set Recovery Question',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _selection,
              isExpanded: true,
              dropdownColor: g.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              style: AppTheme.font(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: g.textPrimary,
              ),
              decoration: const InputDecoration(
                labelText: 'Security Question',
              ),
              items: [
                for (final q in AuthService.presetRecoveryQuestions)
                  DropdownMenuItem(value: q, child: Text(q)),
                const DropdownMenuItem(
                  value: _customOption,
                  child: Text('Write my own question...'),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _selection = value;
                  _error = '';
                });
              },
            ),
            if (_selection == _customOption) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _customController,
                decoration: const InputDecoration(
                  labelText: 'Custom Question',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _answerController,
              decoration: const InputDecoration(
                labelText: 'Answer',
                hintText: 'Case-insensitive',
              ),
              onSubmitted: (_) => _save(),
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
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
