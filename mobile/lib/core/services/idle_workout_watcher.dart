import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/workout_idle_rule.dart';

/// Finishes a workout nobody logs in any more.
///
/// The times come from the database (see [WorkoutIdleRule]); this only decides when to look:
/// at the moment the workout is over while the app runs, and at every start and return to the
/// app. For the time the app is closed, Android gets a job for the same moment.
class IdleWorkoutWatcher {
  IdleWorkoutWatcher(this._workouts, this._feedback, {int Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch);

  final WorkoutRepository _workouts;
  final WorkoutFeedbackService _feedback;
  final int Function() _now;

  static const _channel = MethodChannel('com.ironlog.app/daily_sync');

  Timer? _timer;
  int? _deadlineMs;
  bool _isFollowing = false;
  bool _isDisposed = false;

  /// Call this with the workout under way whenever it changes, and with null without one.
  void follow(WorkoutDetailEntity? workout) {
    final deadline = workout == null ? null : WorkoutIdleRule.deadlineMs(workout.lastEntryMs);
    if (_isFollowing && deadline == _deadlineMs) return;
    final hasEnded = _deadlineMs != null && deadline == null;
    _isFollowing = true;
    _deadlineMs = deadline;
    _arm();
    unawaited(_scheduleJob(deadline));
    if (hasEnded) unawaited(_clearNotifications());
  }

  /// Finishes the workout if it is over by now.
  Future<void> check() async {
    try {
      final finished = await _workouts.finishIdleWorkout(nowMs: _now());
      if (finished != null || await _workouts.getActiveWorkout() == null) {
        await _feedback.initialize();
        await _clearNotifications();
        if (finished != null && WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
          await _feedback.showAutoFinishedNotification(finished);
        }
        return;
      }
    } catch (e, stack) {
      // The background job may be writing at this moment. Nothing is lost: the end is worked
      // out from the last entry, whenever that happens.
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'workouts'));
    }
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    final deadline = _deadlineMs;
    if (deadline == null || _isDisposed) return;
    _timer = Timer(Duration(milliseconds: max(5000, deadline - _now())), check);
  }

  Future<void> _clearNotifications() async {
    await _feedback.cancelRestTimerNotification();
    await _feedback.cancelActiveWorkoutNotification();
  }

  Future<void> _scheduleJob(int? atMs) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('scheduleWorkoutEnd', {'atMs': atMs});
    } on PlatformException catch (_) {
      // The next start of the app finishes it.
    } on MissingPluginException catch (_) {}
  }

  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
  }
}
