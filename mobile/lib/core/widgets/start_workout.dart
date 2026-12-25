import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/routine_models.dart';

class _Start {
  bool isBusy = false;
}

final _startProvider = Provider<_Start>((ref) => _Start());

/// Starts a workout, of a routine or an empty one, and opens it. One that is already under way
/// is opened instead; a second tap while this one starts does nothing.
Future<void> startWorkout(BuildContext context, WidgetRef ref, {String? routineId}) => _start(
  context,
  ref,
  begin: () async {
    final workouts = ref.read(workoutRepositoryProvider);
    routineId == null ? await workouts.startEmptyWorkout() : await workouts.startRoutineWorkout(routineId);
    return true;
  },
  isRunning: routineId == null ? null : (runningRoutineId) => runningRoutineId == routineId,
);

/// Starts a workout with the exercises and sets of an earlier one.
Future<void> startWorkoutAgain(BuildContext context, WidgetRef ref, String workoutId) => _start(
  context,
  ref,
  begin: () async {
    await ref.read(workoutRepositoryProvider).startFromPreviousWorkout(workoutId);
    return true;
  },
  isRunning: (_) => false,
);

/// Starts the routine of a [day] of [split]. If it does not exist yet, or was deleted from the
/// routine list, activating the split creates it.
Future<void> startSplitDay(BuildContext context, WidgetRef ref, WorkoutSplitEntity split, SplitDayTemplate day) =>
    _start(
      context,
      ref,
      begin: () async {
        final workouts = ref.read(workoutRepositoryProvider);
        if (day.linkedRoutineId case final linkedId?) {
          try {
            await workouts.startRoutineWorkout(linkedId);
            return true;
          } on NotFoundFailure {
            // Created again below.
          }
        }
        // Two days can have the same name, so the position decides.
        final index = split.days.indexOf(day);
        final activated = await ref.read(routineRepositoryProvider).activateSplit(split.id);
        final created = index >= 0 && index < activated.days.length
            ? activated.days[index]
            : activated.days.where((d) => !d.isRestDay && d.dayName == day.dayName).firstOrNull;
        final routineId = created?.linkedRoutineId;
        if (routineId == null) return false;
        await workouts.startRoutineWorkout(routineId);
        return true;
      },
      isRunning: (runningRoutineId) => day.linkedRoutineId != null && runningRoutineId == day.linkedRoutineId,
    );

Future<void> _start(
  BuildContext context,
  WidgetRef ref, {
  required Future<bool> Function() begin,
  bool Function(String? routineId)? isRunning,
}) async {
  final start = ref.read(_startProvider);
  if (start.isBusy) return;
  start.isBusy = true;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final workouts = ref.read(workoutRepositoryProvider);
    await workouts.finishIdleWorkout(); // One that was forgotten is not in progress any more.
    final active = await workouts.getActiveWorkout();
    if (active == null) {
      if (!await begin()) return;
    } else if (isRunning != null && !isRunning(active.workout.routineId)) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text('"${active.workout.name}" is still in progress. Finish it before you start another one.'),
        ),
      );
    }
    if (context.mounted) unawaited(context.push('/workout/active'));
  } catch (e, stack) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'workouts'));
    messenger?.showSnackBar(const SnackBar(content: Text('The workout could not be started. Please try again.')));
  } finally {
    start.isBusy = false;
  }
}
