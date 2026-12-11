import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';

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
  bool _obscurePassword = true;
  bool _showServerOverride = false;
  bool _submitting = false;
  bool _hasUnclaimedOfflineData = false;
  String? _statusNote;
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
      _statusNote = 'Connecting to cloud server (may take a moment if waking up)...';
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
    } on OfflineConnectivityFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
        _statusNote = null;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
        _statusNote = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Authentication failed: $e';
        _statusNote = null;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SvgPicture.asset(
                      'assets/branding/ironlog_logo.svg',
                      width: 52,
                      height: 52,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'IRONLOG',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        letterSpacing: 2.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Offline-First Performance & Cloud Sync',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                if (_hasUnclaimedOfflineData) ...[
                  AppCard(
                    backgroundColor: scheme.primary.withValues(alpha: 0.08),
                    borderColor: scheme.primary.withValues(alpha: 0.35),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, color: scheme.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Local workout & nutrition data on this device will stay '
                            'safely preserved and link to your account.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: false,
                              icon: Icon(Icons.login_rounded),
                              label: Text('Sign In'),
                            ),
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.person_add_outlined),
                              label: Text('Create Account'),
                            ),
                          ],
                          selected: {_isCreateMode},
                          onSelectionChanged: (sel) {
                            setState(() {
                              _isCreateMode = sel.first;
                              _errorText = null;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (_isCreateMode) ...[
                        AppTextField(
                          controller: _displayNameController,
                          label: 'Name',
                          hint: 'e.g. Alex',
                          prefixIcon: Icons.badge_outlined,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppTextField(
                        controller: _emailController,
                        label: 'Email Address',
                        hint: 'athlete@example.com',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: _isCreateMode
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!_isCreateMode && !_submitting) {
                            unawaited(_submit());
                          }
                        },
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline, size: 20),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      if (_isCreateMode) ...[
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _confirmController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) {
                            if (!_submitting) unawaited(_submit());
                          },
                          decoration: const InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: Icon(Icons.lock_reset_outlined, size: 20),
                          ),
                        ),
                      ],
                      if (!_isCreateMode) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _submitting
                                ? null
                                : () => context.push('/forgot-password'),
                            child: const Text('Forgot Password?'),
                          ),
                        ),
                      ] else
                        const SizedBox(height: AppSpacing.md),
                      if (_statusNote != null && _submitting) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Text(
                            _statusNote!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                      if (_errorText != null) ...[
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
                            _errorText!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                          ),
                        ),
                      ],
                      AppButton(
                        label: _isCreateMode ? 'Create Account & Continue' : 'Sign In',
                        icon: _isCreateMode
                            ? Icons.person_add_alt_1_rounded
                            : Icons.login_rounded,
                        isLoading: _submitting,
                        onPressed: _submitting ? null : _submit,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _showServerOverride = !_showServerOverride),
                  icon: Icon(
                    _showServerOverride ? Icons.expand_less : Icons.dns_outlined,
                    size: 16,
                  ),
                  label: Text(
                    _showServerOverride
                        ? 'Hide Server Endpoint'
                        : 'Configure Cloud Server URL',
                  ),
                ),
                if (_showServerOverride)
                  AppCard(
                    child: AppTextField(
                      controller: _serverUrlController,
                      label: 'Backend Server URL',
                      hint: 'https://ironlog-jgxq.onrender.com',
                      prefixIcon: Icons.cloud_outlined,
                      keyboardType: TextInputType.url,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
