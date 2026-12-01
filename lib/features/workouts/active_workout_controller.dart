import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';

@immutable
class SetToggleResult {
  const SetToggleResult({this.scrollToExerciseId, this.encouragementMessage});

  final String? scrollToExerciseId;
  final String? encouragementMessage;
}

/// Encapsulates rest timer transitions, drop-set suppression, superset routing,
/// and live progressive-overload encouragement detection.
class WorkoutInteractionCoordinator {
  WorkoutInteractionCoordinator({
    required WorkoutRepository workoutRepository,
    required WorkoutFeedbackService feedbackService,
  }) : _repo = workoutRepository,
       _feedback = feedbackService;

  final WorkoutRepository _repo;
  final WorkoutFeedbackService _feedback;

  /// Persists set completion/uncompletion, cancels active rest timers on untick,
  /// checks weight/set/volume breakthroughs, and returns navigation & celebration info.
  Future<SetToggleResult> toggleSetCompletion({
    required WorkoutDetailEntity detail,
    required WorkoutExerciseEntity exercise,
    required WorkoutSetEntity set,
    required bool smartSupersetScrolling,
    required bool hapticEnabled,
    required bool restTimerEnabled,
    required int defaultRestSeconds,
    WeightUnit weightUnit = WeightUnit.kg,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final nextCompleted = !set.isCompleted;
    final updated = set.copyWith(
      isCompleted: nextCompleted,
      completedAtMs: () => nextCompleted ? nowMs : null,
    );

    await _repo.updateSet(updated);

    // Unticking a completed set clears any running rest timer cleanly.
    if (!nextCompleted) {
      unawaited(_feedback.triggerLightHaptic(hapticEnabled));
      await skipRestTimer(detail.workout.id);
      return const SetToggleResult();
    }

    // Detect live volume / weight / set-count milestone against previous session.
    final milestone = _detectMilestone(
      exercise: exercise,
      completedSet: updated,
      weightUnit: weightUnit,
    );
    if (milestone != null) {
      unawaited(_feedback.triggerMilestoneHaptic(hapticEnabled));
    } else {
      unawaited(_feedback.triggerLightHaptic(hapticEnabled));
    }

    // Check drop-set rule: do NOT auto-start rest when current set is a drop set
    // and the immediately following set is also a drop set.
    final setIndex = exercise.sets.indexWhere((s) => s.id == set.id);
    if (set.setType == SetType.dropSet &&
        setIndex >= 0 &&
        setIndex + 1 < exercise.sets.length &&
        exercise.sets[setIndex + 1].setType == SetType.dropSet) {
      return SetToggleResult(encouragementMessage: milestone);
    }

    // Check superset progression.
    if (exercise.supersetGroupId != null) {
      final group =
          detail.exercises
              .where((e) => e.supersetGroupId == exercise.supersetGroupId)
              .toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      final currentIdx = group.indexWhere((e) => e.id == exercise.id);
      if (currentIdx >= 0 && group.length >= 2) {
        final roundIndex = setIndex >= 0 ? setIndex : 0;
        for (var offset = 1; offset < group.length; offset++) {
          final candidate = group[(currentIdx + offset) % group.length];
          final hasPendingInRound =
              candidate.sets.length > roundIndex &&
              candidate.sets[roundIndex].id != set.id &&
              !candidate.sets[roundIndex].isCompleted;
          if (hasPendingInRound) {
            return SetToggleResult(
              scrollToExerciseId: smartSupersetScrolling ? candidate.id : null,
              encouragementMessage: milestone,
            );
          }
        }
      }
    }

    // Start persisted rest timer only if rest timer between sets is enabled.
    if (restTimerEnabled) {
      final restDur = exercise.restSeconds > 0
          ? exercise.restSeconds
          : defaultRestSeconds;
      if (restDur > 0) {
        await startRestTimer(
          workoutId: detail.workout.id,
          durationSeconds: restDur,
          exerciseName: exercise.exerciseName,
          exerciseId: exercise.id,
        );
      }
    }

    return SetToggleResult(encouragementMessage: milestone);
  }

  String? _detectMilestone({
    required WorkoutExerciseEntity exercise,
    required WorkoutSetEntity completedSet,
    required WeightUnit weightUnit,
  }) {
    if (completedSet.setType == SetType.warmup) return null;

    var prevRunningVol = 0;
    var prevCompletedCount = 0;
    for (final s in exercise.sets) {
      if (s.id != completedSet.id && s.isCompleted) {
        prevCompletedCount++;
        prevRunningVol += (s.weightGrams ?? 0) * (s.reps ?? 0);
      }
    }

    final thisSetVol =
        (completedSet.weightGrams ?? 0) * (completedSet.reps ?? 0);
    final newRunningVol = prevRunningVol + thisSetVol;
    final newCompletedCount = prevCompletedCount + 1;

    if (exercise.previousBestWeightGrams > 0 &&
        (completedSet.weightGrams ?? 0) > exercise.previousBestWeightGrams) {
      final gain = UnitConverter.formatWeight(
        completedSet.weightGrams! - exercise.previousBestWeightGrams,
        weightUnit,
      );
      return 'Heavier Weight! +$gain over previous best on ${exercise.exerciseName}';
    }

    if (exercise.previousSessionVolumeGramReps > 0 &&
        prevRunningVol <= exercise.previousSessionVolumeGramReps &&
        newRunningVol > exercise.previousSessionVolumeGramReps) {
      final delta = UnitConverter.formatWeight(
        newRunningVol - exercise.previousSessionVolumeGramReps,
        weightUnit,
      );
      return 'New Volume High! +$delta total volume on ${exercise.exerciseName}';
    }

    if (exercise.previousCompletedSetCount > 0 &&
        prevCompletedCount <= exercise.previousCompletedSetCount &&
        newCompletedCount > exercise.previousCompletedSetCount) {
      return 'Extra Set Unlocked! Past last session\'s ${exercise.previousCompletedSetCount} sets on ${exercise.exerciseName}';
    }

    return null;
  }

  Future<void> startRestTimer({
    required String workoutId,
    required int durationSeconds,
    required String exerciseName,
    String? exerciseId,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final clamped = durationSeconds.clamp(5, 3600);
    await _repo.setRestTimer(
      workoutId: workoutId,
      startedAtMs: nowMs,
      durationSeconds: clamped,
      remainingSeconds: clamped,
      isPaused: false,
      exerciseId: exerciseId,
    );
    await _feedback.scheduleRestFinished(
      remainingSeconds: clamped,
      exerciseName: exerciseName,
    );
  }

  Future<void> togglePauseRestTimer(
    WorkoutEntity workout,
    String exerciseName,
  ) async {
    if (workout.activeTimerDurationSeconds == null) return;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (workout.activeTimerPaused) {
      final rem = workout.activeTimerRemainingSeconds ?? 0;
      if (rem <= 0) {
        await skipRestTimer(workout.id);
        return;
      }
      await _repo.setRestTimer(
        workoutId: workout.id,
        startedAtMs: nowMs,
        durationSeconds: rem,
        remainingSeconds: rem,
        isPaused: false,
        exerciseId: workout.activeTimerExerciseId,
      );
      await _feedback.scheduleRestFinished(
        remainingSeconds: rem,
        exerciseName: exerciseName,
      );
    } else {
      final rem = workout.computeRestRemainingSeconds(nowMs);
      await _repo.setRestTimer(
        workoutId: workout.id,
        startedAtMs: null,
        durationSeconds: workout.activeTimerDurationSeconds,
        remainingSeconds: rem,
        isPaused: true,
        exerciseId: workout.activeTimerExerciseId,
      );
      await _feedback.cancelRestTimerNotification();
    }
  }

  Future<void> adjustRestTimer({
    required WorkoutEntity workout,
    required int deltaSeconds,
    required String exerciseName,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final currentRem = workout.computeRestRemainingSeconds(nowMs);
    final nextRem = (currentRem + deltaSeconds).clamp(0, 3600);
    if (nextRem <= 0) {
      await skipRestTimer(workout.id);
      return;
    }
    await _repo.setRestTimer(
      workoutId: workout.id,
      startedAtMs: workout.activeTimerPaused ? null : nowMs,
      durationSeconds: nextRem,
      remainingSeconds: nextRem,
      isPaused: workout.activeTimerPaused,
      exerciseId: workout.activeTimerExerciseId,
    );
    if (!workout.activeTimerPaused) {
      await _feedback.scheduleRestFinished(
        remainingSeconds: nextRem,
        exerciseName: exerciseName,
      );
    }
  }

  Future<void> skipRestTimer(String workoutId) async {
    await _repo.setRestTimer(
      workoutId: workoutId,
      startedAtMs: null,
      durationSeconds: null,
      remainingSeconds: null,
      isPaused: false,
      exerciseId: null,
    );
    await _feedback.cancelRestTimerNotification();
  }
}

@immutable
class WorkoutInteractionBundle {
  const WorkoutInteractionBundle(this.coordinator);
  final WorkoutInteractionCoordinator coordinator;
}
