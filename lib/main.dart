import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (FlutterErrorDetails details) => const Material(
    color: Color(0xFF0F172A),
    child: SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'IRONLOG recovered from a rendering glitch.\nPlease navigate back or reopen this screen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ),
      ),
    ),
  );
  runApp(const ProviderScope(child: IronLogApp()));
}

class IronLogApp extends ConsumerStatefulWidget {
  const IronLogApp({super.key, this.routerOverride});

  final GoRouter? routerOverride;

  @override
  ConsumerState<IronLogApp> createState() => _IronLogAppState();
}

class _IronLogAppState extends ConsumerState<IronLogApp> {
  @override
  void initState() {
    super.initState();
    // Run notification setup asynchronously after the first frame paints so startup stays snappy.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final GoRouter router =
          widget.routerOverride ?? ref.read(appRouterProvider);
      final service = WorkoutFeedbackService(
        onNotificationTap: (payload) {
          if (payload == WorkoutFeedbackService.openActiveWorkoutPayload) {
            unawaited(router.push('/workout/active'));
          }
        },
      );
      unawaited(service.initialize());
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = widget.routerOverride ?? ref.watch(appRouterProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final pref = settings?.themeMode ?? AppThemePreference.dark;
    final variant = settings?.themeVariant ?? AppThemeVariant.obsidianOrange;

    final themeMode = switch (pref) {
      AppThemePreference.dark => ThemeMode.dark,
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.system => ThemeMode.system,
    };

    return MaterialApp.router(
      title: 'IRONLOG',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightThemeFor(variant),
      darkTheme: AppTheme.darkThemeFor(variant),
      routerConfig: router,
    );
  }
}
