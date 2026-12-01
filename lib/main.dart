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
    // Notification tap deep-link initialization when running inside full app.
    Future.microtask(() async {
      final GoRouter router =
          widget.routerOverride ?? ref.read(appRouterProvider);
      final service = WorkoutFeedbackService(
        onNotificationTap: (payload) {
          if (payload == WorkoutFeedbackService.openActiveWorkoutPayload) {
            unawaited(router.push('/workout/active'));
          }
        },
      );
      await service.initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = widget.routerOverride ?? ref.watch(appRouterProvider);
    final settingsAsync = ref.watch(userSettingsProvider);
    final pref =
        settingsAsync.asData?.value.themeMode ?? AppThemePreference.dark;

    final themeMode = switch (pref) {
      AppThemePreference.dark => ThemeMode.dark,
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.system => ThemeMode.system,
    };

    return MaterialApp.router(
      title: 'IRONLOG',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}
