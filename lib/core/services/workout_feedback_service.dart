import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:just_audio/just_audio.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

class WorkoutFeedbackService {
  WorkoutFeedbackService({this.onNotificationTap});

  final void Function(String? payload)? onNotificationTap;
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  AudioPlayer? _audioPlayer;
  bool _initialized = false;

  static const int restTimerNotificationId = 4101;
  static const int activeWorkoutNotificationId = 4102;
  static const int prNotificationId = 4103;
  static const String openActiveWorkoutPayload = 'open_active_workout';

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }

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
      _initialized = true;
    } catch (_) {
      // Safe no-op in widget test / headless environments.
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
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

  Future<void> scheduleRestFinished({
    required int remainingSeconds,
    required String exerciseName,
  }) async {
    if (!_initialized || remainingSeconds <= 0) return;
    try {
      final when = tz.TZDateTime.now(tz.local)
          .add(Duration(seconds: remainingSeconds));
      const androidDetails = AndroidNotificationDetails(
        'ironlog_rest_timer',
        'Rest Timer',
        channelDescription: 'Alerts when your workout rest period finishes',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _notifications.zonedSchedule(
        id: restTimerNotificationId,
        title: 'Rest Complete',
        body: 'Ready for your next set of $exerciseName',
        scheduledDate: when,
        notificationDetails: const NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: openActiveWorkoutPayload,
      );
    } catch (_) {}
  }

  Future<void> cancelRestTimerNotification() async {
    if (!_initialized) return;
    try {
      await _notifications.cancel(id: restTimerNotificationId);
    } catch (_) {}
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

  Future<void> playRestAlert({
    required bool soundEnabled,
    required String soundKey,
    required int volumePercent,
    required bool hapticEnabled,
  }) async {
    if (hapticEnabled) {
      unawaited(HapticFeedback.heavyImpact());
    }
    if (!soundEnabled || volumePercent <= 0) return;
    try {
      _audioPlayer ??= AudioPlayer();
      final asset = soundKey == 'bell'
          ? 'assets/audio/rest_bell.wav'
          : 'assets/audio/rest_chime.wav';
      await _audioPlayer!.setVolume((volumePercent.clamp(0, 100)) / 100.0);
      await _audioPlayer!.setAsset(asset);
      await _audioPlayer!.play();
    } catch (_) {}
  }

  Future<void> triggerLightHaptic(bool enabled) async {
    if (!enabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> triggerMilestoneHaptic(bool enabled) async {
    if (!enabled) return;
    try {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 85));
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> setKeepScreenAwake(bool keepAwake) async {
    try {
      await WakelockPlus.toggle(enable: keepAwake);
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _audioPlayer?.dispose();
  }
}
