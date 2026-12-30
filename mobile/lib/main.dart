import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/app_updater_provider.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/core/services/idle_workout_watcher.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Started by Android's JobScheduler when changes are waiting, the phone has a connection
/// and the app is not open.
@pragma('vm:entry-point')
Future<void> dailySyncBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const bgChannel = MethodChannel('com.ironlog.app/daily_sync_bg');
  final db = AppDatabase();
  var ok = false;
  var tryAgain = false;
  try {
    // First, so that a workout finished here is sent along.
    final workouts = WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));
    await IdleWorkoutWatcher(workouts, WorkoutFeedbackService()).check();
    // One run, then the database closes: Android starts the next one, not a timer.
    final service = CloudAuthSyncService(db, enableBackgroundTimers: false);
    final res = await service.runDueSyncIfNeeded(triggerSource: 'event_connectivity_bg');
    ok = res.success;
    tryAgain = !ok && !res.skippedUnauthenticated && res.remainingPendingCount > 0;
  } catch (_) {
    tryAgain = true;
  } finally {
    await db.close();
  }
  try {
    await bgChannel.invokeMethod<void>('bgSyncDone', {'ok': ok, 'tryAgain': tryAgain});
  } catch (_) {}
}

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

class _IronLogAppState extends ConsumerState<IronLogApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Run notification & offline-first sync scheduling after the first frame paints so startup stays snappy.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final GoRouter router = widget.routerOverride ?? ref.read(appRouterProvider);
      final service = ref.read(feedbackServiceProvider)
        ..onNotificationTap = (payload) {
          if (payload == WorkoutFeedbackService.openActiveWorkoutPayload) {
            unawaited(router.push('/workout/active'));
          }
        };
      unawaited(service.initialize().then((_) => _finishForgottenWorkout()));

      final syncService = ref.read(cloudAuthSyncServiceProvider);
      syncService.startEventDrivenSync();
      // Wake cloud backend immediately on open even before account creation/login.
      unawaited(syncService.wakeBackend());
      unawaited(syncService.runDueSyncIfNeeded(triggerSource: 'app_startup'));
      unawaited(ref.read(appUpdaterProvider).start());
    });
  }

  /// Also shows what the background job did while the app was not in front.
  Future<void> _finishForgottenWorkout() async {
    if (!mounted) return;
    final watcher = ref.read(idleWorkoutWatcherProvider);
    final db = ref.read(appDatabaseProvider);
    await watcher.check();
    await db.noticeOtherWrites();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final syncService = ref.read(cloudAuthSyncServiceProvider);
      unawaited(syncService.wakeBackend());
      unawaited(
        _finishForgottenWorkout().whenComplete(() => syncService.runDueSyncIfNeeded(triggerSource: 'app_resumed')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = widget.routerOverride ?? ref.watch(appRouterProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final bodyModel =
        ref.watch(userProfileProvider).asData?.value?.gender.dbValue ?? settings?.bodyModel.dbValue ?? 'male';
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
      builder: (context, child) => AthleteScope(bodyModel: bodyModel, child: child ?? const SizedBox.shrink()),
    );
  }
}
