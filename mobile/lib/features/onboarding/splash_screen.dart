import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrap);
  }

  Future<void> _bootstrap() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final authService = ref.read(cloudAuthSyncServiceProvider);
    final profileFuture = settingsRepo.ensureProfile();
    final settingsFuture = settingsRepo.getSettings();
    final hasSession = await authService.ensureSessionStatusLoaded();
    final profile = await profileFuture;
    await settingsFuture;
    unawaited(ref.read(feedbackServiceProvider).initialize());

    if (!mounted) return;
    if (!hasSession) {
      context.go('/login');
      return;
    }
    if (profile.onboardingCompleted) {
      context.go('/home');
    } else {
      context.go('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(
                'assets/branding/ironlog_logo.svg',
                width: 88,
                height: 88,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'IRONLOG',
                style: theme.textTheme.headlineMedium?.copyWith(
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
