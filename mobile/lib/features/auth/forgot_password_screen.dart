import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _adminIdentifierController = TextEditingController();
  final _adminPasswordController = TextEditingController();
  final _userIdentifierController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _submitting = false;
  bool _obscureAdmin = true;
  bool _obscureNew = true;
  String? _verificationToken;
  int? _verificationExpiresAtMs;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    final activeSession = ref.read(authSessionProvider).asData?.value;
    if (activeSession != null && activeSession.email.isNotEmpty) {
      _userIdentifierController.text = activeSession.email;
    }
  }

  @override
  void dispose() {
    _adminIdentifierController.dispose();
    _adminPasswordController.dispose();
    _userIdentifierController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _isStep2Unlocked =>
      _verificationToken != null &&
      _verificationToken!.isNotEmpty &&
      (_verificationExpiresAtMs == null ||
          DateTime.now().toUtc().millisecondsSinceEpoch <
              _verificationExpiresAtMs!);

  Future<void> _verifyAdminStep1() async {
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      final result = await ref
          .read(cloudAuthSyncServiceProvider)
          .verifyAdminForPasswordReset(
            adminIdentifier: _adminIdentifierController.text,
            adminPassword: _adminPasswordController.text,
          );
      if (!mounted) return;
      _adminPasswordController.clear();
      setState(() {
        _verificationToken = result.verificationToken;
        _verificationExpiresAtMs = result.expiresAtMs;
      });
    } on AppFailure catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitResetStep2() async {
    final token = _verificationToken;
    if (token == null || !_isStep2Unlocked) {
      setState(() {
        _verificationToken = null;
        _errorMessage =
            'Administrator verification expired. Please verify admin credentials again.';
      });
      return;
    }
    final newPwd = _newPasswordController.text;
    final confirmPwd = _confirmPasswordController.text;
    if (_userIdentifierController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Enter the target user email or ID.');
      return;
    }
    if (newPwd != confirmPwd) {
      setState(
        () => _errorMessage = 'New password and confirmation do not match.',
      );
      return;
    }
    if (newPwd.length < 8 ||
        !RegExp(r'[a-zA-Z]').hasMatch(newPwd) ||
        !RegExp(r'\d').hasMatch(newPwd)) {
      setState(
        () => _errorMessage =
            'New password must be at least 8 characters and include letters and numbers.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      await ref.read(cloudAuthSyncServiceProvider).forgotPasswordAdminReset(
            verificationToken: token,
            userIdentifier: _userIdentifierController.text,
            newPassword: newPwd,
            confirmPassword: confirmPwd,
          );
      if (!mounted) return;
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      setState(() {
        _verificationToken = null;
        _verificationExpiresAtMs = null;
        _successMessage =
            'Password reset succeeded and prior sessions were signed out. Return to Sign In with the new password.';
      });
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          if (e.message.toLowerCase().contains('expired') ||
              e.message.toLowerCase().contains('verification')) {
            _verificationToken = null;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final step2 = _isStep2Unlocked;

    return Scaffold(
      appBar: AppBar(title: const Text('Admin-Authorised Reset')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _StepBadge(
                        stepNumber: 1,
                        label: 'Verify Admin',
                        active: !step2 && _successMessage == null,
                        completed: step2 || _successMessage != null,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Container(
                          height: 2,
                          color: (step2 || _successMessage != null)
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _StepBadge(
                        stepNumber: 2,
                        label: 'New Password',
                        active: step2 && _successMessage == null,
                        completed: _successMessage != null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!step2 && _successMessage == null) ...[
                          Text(
                            'Step 1 · Administrator Verification',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter valid administrator credentials below. Verification runs strictly on the backend before allowing a password reset.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          TextFormField(
                            controller: _adminIdentifierController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'Admin Username / Email',
                              hintText: 'admin@ironlog.app',
                              prefixIcon:
                                  Icon(Icons.admin_panel_settings_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _adminPasswordController,
                            obscureText: _obscureAdmin,
                            textInputAction: TextInputAction.done,
                            enabled: !_submitting,
                            onFieldSubmitted: (_) {
                              if (!_submitting) _verifyAdminStep1();
                            },
                            decoration: InputDecoration(
                              labelText: 'Admin Password',
                              prefixIcon: const Icon(Icons.security_outlined),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscureAdmin = !_obscureAdmin,
                                ),
                                icon: Icon(
                                  _obscureAdmin
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                        ] else if (step2) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.md),
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: scheme.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  color: scheme.primary,
                                  size: 18,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'Administrator verified. Enter target account email/ID and set a strong new password.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextFormField(
                            controller: _userIdentifierController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'User Email or Account ID',
                              hintText: 'athlete@example.com or usr_...',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _newPasswordController,
                            obscureText: _obscureNew,
                            textInputAction: TextInputAction.next,
                            enabled: !_submitting,
                            decoration: InputDecoration(
                              labelText: 'New Password',
                              helperText:
                                  'At least 8 characters with letters and numbers',
                              prefixIcon: const Icon(Icons.lock_reset_outlined),
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscureNew = !_obscureNew),
                                icon: Icon(
                                  _obscureNew
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _confirmPasswordController,
                            obscureText: _obscureNew,
                            textInputAction: TextInputAction.done,
                            enabled: !_submitting,
                            onFieldSubmitted: (_) {
                              if (!_submitting) _submitResetStep2();
                            },
                            decoration: const InputDecoration(
                              labelText: 'Confirm New Password',
                              prefixIcon: Icon(Icons.lock_outline_rounded),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        if (_errorMessage != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.md),
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: scheme.error.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: scheme.error.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                          ),
                        ],
                        if (_successMessage != null) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.md),
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: Colors.green.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              _successMessage!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.brightness == Brightness.dark
                                    ? Colors.greenAccent
                                    : const Color(0xFF15803D),
                              ),
                            ),
                          ),
                        ],
                        if (!step2 && _successMessage == null)
                          AppButton(
                            label: 'Verify Admin',
                            icon: Icons.verified_user_rounded,
                            isLoading: _submitting,
                            onPressed: _submitting ? null : _verifyAdminStep1,
                          )
                        else if (step2) ...[
                          AppButton(
                            label: 'Reset Password',
                            icon: Icons.lock_reset_rounded,
                            isLoading: _submitting,
                            onPressed: _submitting ? null : _submitResetStep2,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          AppButton(
                            label: 'Re-Verify Admin Credentials',
                            variant: AppButtonVariant.ghost,
                            onPressed: _submitting
                                ? null
                                : () => setState(() {
                                      _verificationToken = null;
                                      _verificationExpiresAtMs = null;
                                      _errorMessage = null;
                                    }),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                        AppButton(
                          label: Navigator.of(context).canPop()
                              ? 'Back'
                              : 'Back to Sign In',
                          variant: AppButtonVariant.ghost,
                          onPressed: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              context.go('/login');
                            }
                          },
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
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({
    required this.stepNumber,
    required this.label,
    required this.active,
    required this.completed,
  });

  final int stepNumber;
  final String label;
  final bool active;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = completed || active
        ? scheme.primary
        : scheme.surfaceContainerHighest;
    final fg = completed || active ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: completed
              ? Icon(Icons.check_rounded, size: 15, color: fg)
              : Text(
                  '$stepNumber',
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: active || completed ? FontWeight.w800 : FontWeight.w500,
                color: active || completed ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
