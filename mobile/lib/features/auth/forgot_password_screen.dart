import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';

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
            'The confirmation has expired. Please confirm the administrator again.';
      });
      return;
    }
    final newPwd = _newPasswordController.text;
    final confirmPwd = _confirmPasswordController.text;
    if (_userIdentifierController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Enter the email or ID of the account.');
      return;
    }
    if (newPwd != confirmPwd) {
      setState(
        () => _errorMessage = 'The two passwords are not the same.',
      );
      return;
    }
    if (newPwd.length < 8 ||
        !RegExp(r'[a-zA-Z]').hasMatch(newPwd) ||
        !RegExp(r'\d').hasMatch(newPwd)) {
      setState(
        () => _errorMessage =
            'The new password needs at least 8 characters with letters and numbers.',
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
            'The new password is set, and the account was signed out everywhere. Sign in with the new password.';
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
    final isDone = _successMessage != null;
    final isVerified = _isStep2Unlocked;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (isDone) ...[
                  FormNotice(_successMessage!, kind: NoticeKind.success),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: canPop ? 'Back' : 'Back to Sign In',
                    onPressed: () => canPop ? Navigator.of(context).pop() : context.go('/login'),
                  ),
                ] else ...[
                  Text(
                    isVerified ? 'Step 2 of 2 · New password' : 'Step 1 of 2 · Administrator',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    isVerified
                        ? 'The administrator is confirmed. Choose the account and its new password.'
                        : 'An administrator has to confirm a new password with their own sign-in.',
                    style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ...isVerified ? _newPasswordFields() : _administratorFields(),
                  const SizedBox(height: AppSpacing.md),
                  if (_errorMessage != null) ...[
                    FormNotice(_errorMessage!, kind: NoticeKind.error),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppButton(
                    label: isVerified ? 'Save New Password' : 'Continue',
                    isLoading: _submitting,
                    onPressed: isVerified ? _submitResetStep2 : _verifyAdminStep1,
                  ),
                  if (isVerified) ...[
                    const SizedBox(height: AppSpacing.xs),
                    AppButton(
                      label: 'Confirm the Administrator Again',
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
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _administratorFields() => [
    TextFormField(
      key: const ValueKey('admin'),
      controller: _adminIdentifierController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enabled: !_submitting,
      decoration: const InputDecoration(labelText: 'Administrator email or name'),
    ),
    const SizedBox(height: AppSpacing.sm),
    PasswordField(
      key: const ValueKey('admin-password'),
      controller: _adminPasswordController,
      label: 'Administrator password',
      enabled: !_submitting,
      textInputAction: TextInputAction.done,
      onSubmitted: _submitting ? null : _verifyAdminStep1,
    ),
  ];

  List<Widget> _newPasswordFields() => [
    TextFormField(
      key: const ValueKey('user'),
      controller: _userIdentifierController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      enabled: !_submitting,
      decoration: const InputDecoration(labelText: 'Email or account ID'),
    ),
    const SizedBox(height: AppSpacing.sm),
    PasswordField(
      key: const ValueKey('new-password'),
      controller: _newPasswordController,
      label: 'New password',
      helper: 'At least 8 characters with letters and numbers',
      isNew: true,
      enabled: !_submitting,
      textInputAction: TextInputAction.next,
    ),
    const SizedBox(height: AppSpacing.sm),
    PasswordField(
      key: const ValueKey('repeat-password'),
      controller: _confirmPasswordController,
      label: 'Repeat the new password',
      isNew: true,
      enabled: !_submitting,
      textInputAction: TextInputAction.done,
      onSubmitted: _submitting ? null : _submitResetStep2,
    ),
  ];
}
