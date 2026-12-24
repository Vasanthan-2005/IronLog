import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _serverUrlController = TextEditingController();

  bool _isCreateMode = false;
  bool _showServerOverride = false;
  bool _submitting = false;
  bool _hasUnclaimedOfflineData = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadInitialState);
  }

  Future<void> _loadInitialState() async {
    final db = ref.read(appDatabaseProvider);
    final syncService = ref.read(cloudAuthSyncServiceProvider);
    final hasLocal = await db.hasUnclaimedLocalData();
    final url = await syncService.resolveBackendBaseUrl();
    if (!mounted) return;
    setState(() {
      _hasUnclaimedOfflineData = hasLocal;
      _serverUrlController.text = url.isNotEmpty
          ? url
          : 'https://ironlog-jgxq.onrender.com';
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _displayNameController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorText = 'Email and password are required.');
      return;
    }
    if (_isCreateMode) {
      if (password.length < 6) {
        setState(
          () => _errorText = 'Password must be at least 6 characters long.',
        );
        return;
      }
      if (password != _confirmController.text) {
        setState(() => _errorText = 'Passwords do not match.');
        return;
      }
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final syncService = ref.read(cloudAuthSyncServiceProvider);
      final customUrl = _serverUrlController.text.trim();
      final overrideUrl = customUrl.isEmpty ? null : customUrl;

      if (_isCreateMode) {
        await syncService.registerAccount(
          email: email,
          password: password,
          displayName: _displayNameController.text.trim(),
          customBackendUrl: overrideUrl,
          pushExistingDataImmediately: true,
        );
      } else {
        await syncService.signInWithEmailPassword(
          email: email,
          password: password,
          customBackendUrl: overrideUrl,
          pushExistingDataImmediately: true,
        );
      }

      final settingsRepo = ref.read(settingsRepositoryProvider);
      final profile = await settingsRepo.ensureProfile();
      if (!mounted) return;
      if (profile.onboardingCompleted) {
        context.go('/home');
      } else {
        context.go('/onboarding');
      }
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = 'Authentication failed: $e');
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _setMode(bool isCreateMode) => setState(() {
    _isCreateMode = isCreateMode;
    _errorText = null;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void submit() {
      if (!_submitting) unawaited(_submit());
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AutofillGroup(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const Center(child: AppMark()),
                  const SizedBox(height: AppSpacing.xxl),
                  Text(_isCreateMode ? 'Create your account' : 'Welcome back', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _isCreateMode
                        ? 'Your training is saved on this phone and in the cloud.'
                        : 'Sign in to see your training on this phone.',
                    style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppSegments(
                    options: const [(false, 'Sign In'), (true, 'New Account')],
                    selected: _isCreateMode,
                    onChanged: _setMode,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_hasUnclaimedOfflineData) ...[
                    const FormNotice('What you logged on this phone stays and is added to your account.'),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_isCreateMode) ...[
                    TextFormField(
                      controller: _displayNameController,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PasswordField(
                    key: ValueKey(_isCreateMode),
                    controller: _passwordController,
                    label: 'Password',
                    helper: _isCreateMode ? 'At least 6 characters' : null,
                    isNew: _isCreateMode,
                    textInputAction: _isCreateMode ? TextInputAction.next : TextInputAction.done,
                    onSubmitted: _isCreateMode ? null : submit,
                  ),
                  if (_isCreateMode) ...[
                    const SizedBox(height: AppSpacing.sm),
                    PasswordField(
                      controller: _confirmController,
                      label: 'Repeat the password',
                      isNew: true,
                      textInputAction: TextInputAction.done,
                      onSubmitted: submit,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _submitting ? null : () => context.push('/forgot-password'),
                        child: const Text('Forgot Password?'),
                      ),
                    ),
                  if (_errorText != null) ...[
                    FormNotice(_errorText!, kind: NoticeKind.error),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppButton(
                    label: _isCreateMode ? 'Create Account' : 'Sign In',
                    isLoading: _submitting,
                    onPressed: submit,
                  ),
                  if (_submitting) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'The server may need a minute to wake up.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (_showServerOverride)
                    AppTextField(
                      controller: _serverUrlController,
                      label: 'Server address',
                      hint: 'https://ironlog-jgxq.onrender.com',
                      keyboardType: TextInputType.url,
                    )
                  else
                    TextButton(
                      onPressed: () => setState(() => _showServerOverride = true),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                        textStyle: theme.textTheme.bodySmall,
                      ),
                      child: const Text('Use another server'),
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
