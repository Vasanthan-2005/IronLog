import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_feedback.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_start);
  }

  Future<void> _start() async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      final (hasSession, profile, _) = await (
        ref.read(cloudAuthSyncServiceProvider).ensureSessionStatusLoaded(),
        settings.ensureProfile(),
        settings.getSettings(),
      ).wait;
      unawaited(ref.read(feedbackServiceProvider).initialize());
      if (!mounted) return;
      context.go(!hasSession ? '/login' : (profile.onboardingCompleted ? '/home' : '/onboarding'));
    } catch (_) {
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: _hasFailed
          ? AppErrorView(
              message: 'Your data could not be opened. It is still on this phone.',
              onRetry: () {
                setState(() => _hasFailed = false);
                unawaited(_start());
              },
            )
          : const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppMark(size: 72, isStacked: true),
                  SizedBox(height: AppSpacing.xl),
                  SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                ],
              ),
            ),
    ),
  );
}
