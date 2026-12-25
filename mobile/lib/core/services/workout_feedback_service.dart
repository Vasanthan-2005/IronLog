import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class WorkoutFeedbackService {
  /// Called with what the tapped notification stands for.
  void Function(String? payload)? onNotificationTap;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const int restTimerNotificationId = 4101;
  static const int activeWorkoutNotificationId = 4102;
  static const int prNotificationId = 4103;
  static const int autoFinishedNotificationId = 4104;
  static const String openActiveWorkoutPayload = 'open_active_workout';

  static const MethodChannel _hapticChannel = MethodChannel(
    'com.ironlog.app/haptics',
  );
  static const MethodChannel _restTimerChannel = MethodChannel(
    'com.ironlog.app/rest_timer',
  );

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _notifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          onNotificationTap?.call(response.payload);
        },
      );

      final launchDetails = await _notifications
          .getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        onNotificationTap?.call(launchDetails?.notificationResponse?.payload);
      }
    } catch (_) {
      // Safe fallback in headless tests / desktop environments.
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!_initialized) await initialize();
    if (_isAndroid) {
      try {
        await _restTimerChannel.invokeMethod<void>(
          'requestNotificationPermission',
        );
      } catch (_) {}
    }
    try {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    if (!_isAndroid) return true;
    try {
      final enabled = await _restTimerChannel.invokeMethod<bool>(
        'areNotificationsEnabled',
      );
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!_isAndroid) return true;
    try {
      final allowed = await _restTimerChannel.invokeMethod<bool>(
        'canScheduleExactAlarms',
      );
      return allowed ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> requestExactAlarmPermission() async {
    if (!_isAndroid) return;
    try {
      await _restTimerChannel.invokeMethod<void>(
        'requestExactAlarmPermission',
      );
    } catch (_) {}
  }

  Future<void> showActiveWorkoutOngoing({
    required String workoutName,
    required String subtitle,
  }) async {
    if (!_initialized) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'ironlog_active_workout',
        'Active Workout',
        channelDescription: 'Quick return to your active IRONLOG workout',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
      );
      await _notifications.show(
        id: activeWorkoutNotificationId,
        title: workoutName,
        body: subtitle,
        notificationDetails: const NotificationDetails(android: androidDetails),
        payload: openActiveWorkoutPayload,
      );
    } catch (_) {}
  }

  Future<void> cancelActiveWorkoutNotification() async {
    if (!_initialized) return;
    try {
      await _notifications.cancel(id: activeWorkoutNotificationId);
    } catch (_) {}
  }

  /// Schedules a lock-screen-capable native exact alarm synchronized to [targetAtMs].
  Future<void> scheduleRestFinished({
    required int remainingSeconds,
    required String exerciseName,
    int? targetAtMs,
    bool soundEnabled = true,
    bool vibrateEnabled = true,
    bool notificationEnabled = true,
    String soundKey = 'cling',
    String vibratePattern = 'pulse',
    int volumePercent = 85,
  }) async {
    if (remainingSeconds <= 0) return;
    if (_isAndroid) {
      try {
        final effectiveTargetMs =
            targetAtMs ??
            (DateTime.now().millisecondsSinceEpoch + remainingSeconds * 1000);
        await _restTimerChannel.invokeMethod<void>('scheduleRestAlarm', {
          'targetAtMs': effectiveTargetMs,
          'exerciseName': exerciseName,
          'soundEnabled': soundEnabled,
          'vibrateEnabled': vibrateEnabled,
          'notifEnabled': notificationEnabled,
          'soundKey': soundKey,
          'vibratePattern': vibratePattern,
          'volume': volumePercent.clamp(0, 100),
        });
      } catch (_) {}
    }
  }

  Future<void> cancelRestTimerNotification() async {
    if (_isAndroid) {
      try {
        await _restTimerChannel.invokeMethod<void>('cancelRestAlarm');
      } catch (_) {}
    }
    if (!_initialized) return;
    try {
      await _notifications.cancel(id: restTimerNotificationId);
    } catch (_) {}
  }

  Future<bool> markRestAlarmHandled(int targetAtMs) async {
    if (!_isAndroid || targetAtMs <= 0) return true;
    try {
      final allowed = await _restTimerChannel.invokeMethod<bool>(
        'markTargetHandled',
        {'targetAtMs': targetAtMs},
      );
      return allowed ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<int?> consumeFiredAlarmTargetMs() async {
    if (!_isAndroid) return null;
    try {
      final value = await _restTimerChannel.invokeMethod<int>(
        'consumeFiredTargetMs',
      );
      if (value != null && value > 0) return value;
    } catch (_) {}
    return null;
  }

  Future<void> showPersonalRecordNotification({
    required String exerciseName,
    required String detail,
  }) async {
    if (!_initialized) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'ironlog_prs',
        'Personal Records',
        channelDescription: 'Notifications for new IRONLOG personal records',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      await _notifications.show(
        id: prNotificationId,
        title: 'New Personal Record: $exerciseName',
        body: detail,
        notificationDetails: const NotificationDetails(android: androidDetails),
      );
    } catch (_) {}
  }

  /// Tells someone who is not in the app that a forgotten workout was finished.
  Future<void> showAutoFinishedNotification(AutoFinishedWorkout workout) async {
    if (!_initialized) await initialize();
    try {
      await _notifications.show(
        id: autoFinishedNotificationId,
        title: '${workout.name} finished',
        body: autoFinishedText(workout),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'ironlog_auto_finished',
            'Finished Workouts',
            channelDescription: 'Tells you when a workout was finished automatically',
            importance: Importance.low,
            priority: Priority.low,
          ),
        ),
      );
    } catch (_) {
      // Without the permission there is no notification; the app shows it at the next start.
    }
  }

  Future<void> playRestAlert({
    required bool soundEnabled,
    required String soundKey,
    required int volumePercent,
    required bool hapticEnabled,
    bool notificationEnabled = true,
    String vibratePattern = 'pulse',
    String exerciseName = '',
    int? targetAtMs,
  }) async {
    if (targetAtMs != null && targetAtMs > 0) {
      final shouldFire = await markRestAlarmHandled(targetAtMs);
      if (!shouldFire) return;
    }

    if (_isAndroid) {
      try {
        await _restTimerChannel.invokeMethod<void>('fireCompletionAlert', {
          'exerciseName': exerciseName,
          'soundEnabled': soundEnabled,
          'vibrateEnabled': hapticEnabled,
          'notifEnabled': notificationEnabled,
          'soundKey': soundKey,
          'vibratePattern': vibratePattern,
          'volume': volumePercent.clamp(0, 100),
        });
        return;
      } catch (_) {}
    }

    if (hapticEnabled) {
      await _vibrate(
        vibratePattern,
        fallback: () async {
          await HapticFeedback.heavyImpact();
          await Future<void>.delayed(const Duration(milliseconds: 110));
          await HapticFeedback.heavyImpact();
        },
      );
    }
  }

  Future<void> testRestSound({
    required String soundKey,
    required int volumePercent,
  }) async {
    if (_isAndroid) {
      try {
        await _restTimerChannel.invokeMethod<void>('playSound', {
          'soundKey': soundKey,
          'volume': volumePercent.clamp(0, 100),
        });
      } catch (_) {}
    }
  }

  static final Set<String> _recentCelebratedPrKeys = <String>{};

  static bool consumePrCelebratedFlag(String dedupKey) {
    return _recentCelebratedPrKeys.contains(dedupKey);
  }

  static void markPrCelebrated(String dedupKey) {
    if (_recentCelebratedPrKeys.length > 100) {
      _recentCelebratedPrKeys.clear();
    }
    _recentCelebratedPrKeys.add(dedupKey);
  }

  static DateTime? _lastPrChimeAt;

  static const List<({String key, String title, String subtitle})> prSoundOptions = [
    (key: 'victory', title: 'Victory', subtitle: 'Epic & Inspiring'),
    (key: 'power_up', title: 'Power Up', subtitle: 'Energetic'),
    (key: 'beast_mode', title: 'Beast Mode', subtitle: 'Intense'),
    (key: 'champion', title: 'Champion', subtitle: 'Cinematic'),
  ];

  /// Plays the selected motivational fanfare and milestone haptic on a genuine new PR.
  Future<void> playPrAchievementChime({
    bool soundEnabled = true,
    String soundKey = 'champion',
    int volumePercent = 85,
    bool hapticEnabled = true,
  }) async {
    final now = DateTime.now();
    if (_lastPrChimeAt != null &&
        now.difference(_lastPrChimeAt!) < const Duration(milliseconds: 1200)) {
      return;
    }
    _lastPrChimeAt = now;
    if (hapticEnabled) {
      unawaited(triggerMilestoneHaptic(true));
    }
    if (!soundEnabled || volumePercent <= 0) return;
    await previewPrSound(soundKey: soundKey, volumePercent: volumePercent);
  }

  /// Previews one of the 4 motivational PR sounds immediately without triggering PR haptics.
  Future<void> previewPrSound({
    required String soundKey,
    int volumePercent = 85,
  }) async {
    final safeVol = volumePercent.clamp(0, 100);
    if (safeVol <= 0) return;
    if (_isAndroid) {
      try {
        await _restTimerChannel.invokeMethod<void>('playPrChime', {
          'soundKey': soundKey,
          'volume': safeVol,
        });
        return;
      } catch (_) {
        try {
          await _restTimerChannel.invokeMethod<void>('playSound', {
            'soundKey': 'chime',
            'volume': safeVol,
          });
          return;
        } catch (_) {}
      }
    }
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {}
  }

  Future<void> testRestVibration({required String pattern}) async {
    await _vibrate(
      pattern,
      fallback: () => HapticFeedback.heavyImpact(),
    );
  }

  Future<void> _vibrate(
    String pattern, {
    required Future<void> Function() fallback,
  }) async {
    try {
      await _hapticChannel.invokeMethod<void>('vibrate', {
        'pattern': pattern,
      });
      return;
    } catch (_) {
      // Fallback for non-Android / unit tests.
    }
    try {
      await fallback();
    } catch (_) {}
  }

  Future<void> triggerLightHaptic(bool enabled) async {
    if (!enabled) return;
    await _vibrate('tick', fallback: () => HapticFeedback.selectionClick());
  }

  Future<void> triggerSetCheckedHaptic(bool enabled) async {
    if (!enabled) return;
    await _vibrate('set', fallback: () => HapticFeedback.mediumImpact());
  }

  Future<void> triggerMilestoneHaptic(bool enabled) async {
    if (!enabled) return;
    await _vibrate(
      'milestone',
      fallback: () async {
        await HapticFeedback.heavyImpact();
        await Future<void>.delayed(const Duration(milliseconds: 85));
        await HapticFeedback.mediumImpact();
      },
    );
  }

  Future<void> setKeepScreenAwake(bool keepAwake) async {
    try {
      await WakelockPlus.toggle(enable: keepAwake);
    } catch (_) {}
  }

  Future<void> dispose() async {
    await cancelRestTimerNotification();
    await cancelActiveWorkoutNotification();
  }
}
