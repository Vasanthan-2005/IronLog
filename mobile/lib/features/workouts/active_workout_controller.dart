import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/training_calculators.dart';

@immutable
class SetToggleResult {
  const SetToggleResult({
    this.scrollToExerciseId,
    this.encouragementMessage,
    this.prAchieved,
  });

  final String? scrollToExerciseId;
  final String? encouragementMessage;
  final PrCelebrationPayload? prAchieved;
}

/// Encapsulates intelligent rest timer transitions (Auto & Manual modes),
/// drop-set suppression, superset routing, wall-clock alarm sync, and live encouragement.
class WorkoutInteractionCoordinator {
  WorkoutInteractionCoordinator({
    required WorkoutRepository workoutRepository,
    required WorkoutFeedbackService feedbackService,
    PersonalRecordRepository? prRepository,
  }) : _repo = workoutRepository,
       _feedback = feedbackService,
       _prRepo = prRepository;

  final WorkoutRepository _repo;
  final WorkoutFeedbackService _feedback;
  final PersonalRecordRepository? _prRepo;

  /// Persists set completion/uncompletion, cancels active rest timers on untick,
  /// assigns research-backed rest when Auto mode is active, and returns superset/PR info.
  Future<SetToggleResult> toggleSetCompletion({
    required WorkoutDetailEntity detail,
    required WorkoutExerciseEntity exercise,
    required WorkoutSetEntity set,
    required bool smartSupersetScrolling,
    required bool hapticEnabled,
    required bool restTimerEnabled,
    required int defaultRestSeconds,
    int betweenExercisesRestSeconds = 150,
    RestTimerMode restTimerMode = RestTimerMode.auto,
    bool soundEnabled = true,
    bool notificationEnabled = true,
    String soundKey = 'cling',
    RestVibrationPattern vibrationPattern = RestVibrationPattern.pulse,
    int timerVolume = 85,
    bool prSoundEnabled = true,
    String prSoundKey = 'champion',
    int prSoundVolume = 85,
    WeightUnit weightUnit = WeightUnit.kg,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final nextCompleted = !set.isCompleted;
    final updated = set.copyWith(
      isCompleted: nextCompleted,
      completedAtMs: () => nextCompleted ? nowMs : null,
    );

    await _repo.updateSet(updated);

    // Unticking a completed set clears any running rest timer and pending alarm cleanly.
    if (!nextCompleted) {
      unawaited(_feedback.triggerLightHaptic(hapticEnabled));
      await skipRestTimer(detail.workout.id);
      return const SetToggleResult();
    }

    // Detect genuine new personal record (strictly exceeding prior all-time record & session sets).
    final prAchieved = await _detectGenuineLivePr(
      workoutId: detail.workout.id,
      exercise: exercise,
      completedSet: updated,
      weightUnit: weightUnit,
    );

    // Detect live volume / weight / set-count milestone against previous session.
    final milestone = prAchieved != null
        ? 'New PR on ${prAchieved.exerciseName}: ${prAchieved.valueLabel}!'
        : _detectMilestone(
            exercise: exercise,
            completedSet: updated,
            weightUnit: weightUnit,
          );
    if (prAchieved != null) {
      unawaited(
        _feedback.playPrAchievementChime(
          soundEnabled: prSoundEnabled,
          soundKey: prSoundKey,
          volumePercent: prSoundVolume,
          hapticEnabled: hapticEnabled,
        ),
      );
    } else if (milestone != null) {
      unawaited(_feedback.triggerMilestoneHaptic(hapticEnabled));
    } else {
      unawaited(_feedback.triggerSetCheckedHaptic(hapticEnabled));
    }

    // Drop-set rule: suppress rest between consecutive drop sets.
    final setIndex = exercise.sets.indexWhere((s) => s.id == set.id);
    if (set.setType == SetType.dropSet &&
        setIndex >= 0 &&
        setIndex + 1 < exercise.sets.length &&
        exercise.sets[setIndex + 1].setType == SetType.dropSet) {
      return SetToggleResult(
        encouragementMessage: milestone,
        prAchieved: prAchieved,
      );
    }

    // Superset progression: move straight to paired incomplete exercise within round.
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
              prAchieved: prAchieved,
            );
          }
        }
      }
    }

    // Start persisted wall-clock rest timer when enabled.
    if (restTimerEnabled) {
      final hasMoreSetsInExercise = exercise.sets.any(
        (s) => s.id != updated.id && !s.isCompleted,
      );
      WorkoutExerciseEntity? nextIncompleteExercise;
      for (final candidate in detail.exercises) {
        if (candidate.id != exercise.id &&
            candidate.sets.any((s) => !s.isCompleted)) {
          nextIncompleteExercise = candidate;
          break;
        }
      }
      final isTransition =
          !hasMoreSetsInExercise && nextIncompleteExercise != null;

      int recommendedRest({int? reps}) =>
          TrainingCalculators.recommendRestSeconds(
            exerciseName: exercise.exerciseName,
            equipment: exercise.equipment,
            exerciseType: exercise.exerciseType,
            primaryMuscleSlug: exercise.primaryMuscleSlug,
            reps: reps,
          );
      // The card starts with the recommendation; anything else on it is a rest
      // time the user chose for this exercise, which wins over the automatic one.
      final hasOwnRest =
          exercise.restSeconds > 0 && exercise.restSeconds != recommendedRest();
      final autoRecommendedSetRest = hasOwnRest
          ? exercise.restSeconds
          : recommendedRest(reps: updated.reps);

      final int restDur;
      if (isTransition) {
        restDur = restTimerMode == RestTimerMode.auto
            ? (autoRecommendedSetRest > betweenExercisesRestSeconds
                  ? autoRecommendedSetRest
                  : betweenExercisesRestSeconds)
            : betweenExercisesRestSeconds;
      } else if (restTimerMode == RestTimerMode.auto) {
        restDur = autoRecommendedSetRest;
      } else {
        restDur = exercise.restSeconds > 0
            ? exercise.restSeconds
            : defaultRestSeconds;
      }

      if (restDur > 0) {
        await startRestTimer(
          workoutId: detail.workout.id,
          durationSeconds: restDur,
          exerciseName: isTransition
              ? 'Next: ${nextIncompleteExercise.exerciseName}'
              : exercise.exerciseName,
          exerciseId: isTransition ? '__muscle_transition__' : exercise.id,
          soundEnabled: soundEnabled,
          hapticEnabled: hapticEnabled,
          notificationEnabled: notificationEnabled,
          soundKey: soundKey,
          vibrationPattern: vibrationPattern,
          timerVolume: timerVolume,
        );
      }
    }

    return SetToggleResult(
      encouragementMessage: milestone,
      prAchieved: prAchieved,
    );
  }

  Future<PrCelebrationPayload?> _detectGenuineLivePr({
    required String workoutId,
    required WorkoutExerciseEntity exercise,
    required WorkoutSetEntity completedSet,
    required WeightUnit weightUnit,
  }) async {
    if (completedSet.setType == SetType.warmup) return null;
    final prRepo = _prRepo;
    if (prRepo == null) return null;
    final priorRecords = await prRepo.getRecordsForExercise(exercise.exerciseId);
    if (priorRecords.isEmpty) return null;

    var priorBestWeight = 0;
    var priorBestReps = 0;
    var priorBestDuration = 0;
    for (final rec in priorRecords) {
      if (rec.workoutId == workoutId) continue;
      if (rec.recordType == PersonalRecordType.heaviestWeight &&
          rec.valuePrimary > priorBestWeight) {
        priorBestWeight = rec.valuePrimary;
      } else if (rec.recordType == PersonalRecordType.bestReps &&
          rec.valuePrimary > priorBestReps) {
        priorBestReps = rec.valuePrimary;
      } else if (rec.recordType == PersonalRecordType.longestDuration &&
          rec.valuePrimary > priorBestDuration) {
        priorBestDuration = rec.valuePrimary;
      }
    }

    // Records store the load of both dumbbells, so compare the same total.
    final pairMult = _pairMultiplier(exercise);
    var sessionOtherWeight = 0;
    var sessionOtherReps = 0;
    var sessionOtherDuration = 0;
    for (final s in exercise.sets) {
      if (s.id == completedSet.id || !s.isCompleted || s.setType == SetType.warmup) {
        continue;
      }
      if ((s.weightGrams ?? 0) * pairMult > sessionOtherWeight) {
        sessionOtherWeight = s.weightGrams! * pairMult;
      }
      if ((s.reps ?? 0) > sessionOtherReps) {
        sessionOtherReps = s.reps!;
      }
      if ((s.durationSeconds ?? 0) > sessionOtherDuration) {
        sessionOtherDuration = s.durationSeconds!;
      }
    }

    final exType = exercise.exerciseType;
    final wg = (completedSet.weightGrams ?? 0) * pairMult;
    final reps = completedSet.reps ?? 0;
    final dur = completedSet.durationSeconds ?? 0;

    if (exType == ExerciseType.duration &&
        priorBestDuration > 0 &&
        dur > priorBestDuration &&
        dur > sessionOtherDuration) {
      final key = '$workoutId:${exercise.exerciseId}:longest_duration:$dur';
      WorkoutFeedbackService.markPrCelebrated(key);
      return PrCelebrationPayload(
        exerciseName: exercise.exerciseName,
        recordTypeLabel: 'Duration PR',
        valueLabel: '${dur}s hold',
        dedupKey: key,
      );
    }

    if (exType.tracksWeight &&
        priorBestWeight > 0 &&
        wg > priorBestWeight &&
        wg > sessionOtherWeight) {
      final key = '$workoutId:${exercise.exerciseId}:heaviest_weight:$wg';
      WorkoutFeedbackService.markPrCelebrated(key);
      final repsSuffix = reps > 0 ? ' × $reps' : '';
      return PrCelebrationPayload(
        exerciseName: exercise.exerciseName,
        recordTypeLabel: 'Weight PR',
        valueLabel: '${UnitConverter.formatWeight(wg, weightUnit)}$repsSuffix',
        dedupKey: key,
      );
    }

    if (exType.isBodyweight &&
        priorBestReps > 0 &&
        reps > priorBestReps &&
        reps > sessionOtherReps) {
      final key = '$workoutId:${exercise.exerciseId}:best_reps:$reps';
      WorkoutFeedbackService.markPrCelebrated(key);
      return PrCelebrationPayload(
        exerciseName: exercise.exerciseName,
        recordTypeLabel: 'Reps PR',
        valueLabel: '$reps reps',
        dedupKey: key,
      );
    }

    return null;
  }

  /// 2 when the entered weight is per dumbbell and both hands lift.
  int _pairMultiplier(WorkoutExerciseEntity exercise) {
    final profile = exercise.calculationProfile;
    return exercise.loadInputMode == LoadInputMode.perHand &&
            profile.supportsPerHandPairInput &&
            !profile.isUnilateral
        ? 2
        : 1;
  }

  String? _detectMilestone({
    required WorkoutExerciseEntity exercise,
    required WorkoutSetEntity completedSet,
    required WeightUnit weightUnit,
  }) {
    if (completedSet.setType == SetType.warmup) return null;

    final pairMult = _pairMultiplier(exercise);

    var prevRunningVol = 0;
    var prevCompletedCount = 0;
    for (final s in exercise.sets) {
      if (s.id != completedSet.id && s.isCompleted) {
        prevCompletedCount++;
        prevRunningVol += (s.weightGrams ?? 0) * pairMult * (s.reps ?? 0);
      }
    }

    final effWeight = (completedSet.weightGrams ?? 0) * pairMult;
    final thisSetVol = effWeight * (completedSet.reps ?? 0);
    final newRunningVol = prevRunningVol + thisSetVol;
    final newCompletedCount = prevCompletedCount + 1;

    if (exercise.previousBestWeightGrams > 0 &&
        effWeight > exercise.previousBestWeightGrams) {
      final gain = UnitConverter.formatWeight(
        effWeight - exercise.previousBestWeightGrams,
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
    bool soundEnabled = true,
    bool hapticEnabled = true,
    bool notificationEnabled = true,
    String soundKey = 'cling',
    RestVibrationPattern vibrationPattern = RestVibrationPattern.pulse,
    int timerVolume = 85,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final clamped = durationSeconds.clamp(5, 3600);
    final targetAtMs = nowMs + clamped * 1000;
    await _repo.setRestTimer(
      workoutId: workoutId,
      startedAtMs: nowMs,
      targetAtMs: targetAtMs,
      durationSeconds: clamped,
      remainingSeconds: clamped,
      isPaused: false,
      exerciseId: exerciseId,
    );
    await _feedback.scheduleRestFinished(
      remainingSeconds: clamped,
      exerciseName: exerciseName,
      targetAtMs: targetAtMs,
      soundEnabled: soundEnabled,
      vibrateEnabled: hapticEnabled,
      notificationEnabled: notificationEnabled,
      soundKey: soundKey,
      vibratePattern: vibrationPattern.dbValue,
      volumePercent: timerVolume,
    );
  }

  Future<void> togglePauseRestTimer(
    WorkoutEntity workout,
    String exerciseName, {
    bool soundEnabled = true,
    bool hapticEnabled = true,
    bool notificationEnabled = true,
    String soundKey = 'cling',
    RestVibrationPattern vibrationPattern = RestVibrationPattern.pulse,
    int timerVolume = 85,
  }) async {
    if (workout.activeTimerDurationSeconds == null) return;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (workout.activeTimerPaused) {
      final rem = workout.activeTimerRemainingSeconds ?? 0;
      if (rem <= 0) {
        await skipRestTimer(workout.id);
        return;
      }
      final targetAtMs = nowMs + rem * 1000;
      await _repo.setRestTimer(
        workoutId: workout.id,
        startedAtMs: nowMs,
        targetAtMs: targetAtMs,
        durationSeconds: rem,
        remainingSeconds: rem,
        isPaused: false,
        exerciseId: workout.activeTimerExerciseId,
      );
      await _feedback.scheduleRestFinished(
        remainingSeconds: rem,
        exerciseName: exerciseName,
        targetAtMs: targetAtMs,
        soundEnabled: soundEnabled,
        vibrateEnabled: hapticEnabled,
        notificationEnabled: notificationEnabled,
        soundKey: soundKey,
        vibratePattern: vibrationPattern.dbValue,
        volumePercent: timerVolume,
      );
    } else {
      final rem = workout.computeRestRemainingSeconds(nowMs);
      await _repo.setRestTimer(
        workoutId: workout.id,
        startedAtMs: null,
        targetAtMs: null,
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
    bool soundEnabled = true,
    bool hapticEnabled = true,
    bool notificationEnabled = true,
    String soundKey = 'cling',
    RestVibrationPattern vibrationPattern = RestVibrationPattern.pulse,
    int timerVolume = 85,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final currentRem = workout.computeRestRemainingSeconds(nowMs);
    final nextRem = (currentRem + deltaSeconds).clamp(0, 3600);
    if (nextRem <= 0) {
      await skipRestTimer(workout.id);
      return;
    }
    final targetAtMs = workout.activeTimerPaused ? null : nowMs + nextRem * 1000;
    await _repo.setRestTimer(
      workoutId: workout.id,
      startedAtMs: workout.activeTimerPaused ? null : nowMs,
      targetAtMs: targetAtMs,
      durationSeconds: nextRem,
      remainingSeconds: nextRem,
      isPaused: workout.activeTimerPaused,
      exerciseId: workout.activeTimerExerciseId,
    );
    if (!workout.activeTimerPaused && targetAtMs != null) {
      await _feedback.scheduleRestFinished(
        remainingSeconds: nextRem,
        exerciseName: exerciseName,
        targetAtMs: targetAtMs,
        soundEnabled: soundEnabled,
        vibrateEnabled: hapticEnabled,
        notificationEnabled: notificationEnabled,
        soundKey: soundKey,
        vibratePattern: vibrationPattern.dbValue,
        volumePercent: timerVolume,
      );
    }
  }

  Future<void> skipRestTimer(String workoutId) async {
    await _repo.setRestTimer(
      workoutId: workoutId,
      startedAtMs: null,
      targetAtMs: null,
      durationSeconds: null,
      remainingSeconds: null,
      isPaused: false,
      exerciseId: null,
    );
    await _feedback.cancelRestTimerNotification();
  }
}
