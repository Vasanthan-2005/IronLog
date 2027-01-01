import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/achievements/achievements_screen.dart';
import 'package:ironlog/features/workouts/workout_parts.dart';

class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({super.key, required this.summary});

  final WorkoutSummaryResult summary;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen> {
  bool _routineUpdated = false;
  PrCelebrationPayload? _prCelebration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTriggerPrCelebration());
  }

  void _maybeTriggerPrCelebration() {
    if (!mounted || widget.summary.newRecords.isEmpty) return;
    final settings = ref.read(userSettingsProvider).asData?.value;
    if (!(settings?.prNotifications ?? true)) return;
    final workoutId = widget.summary.workout.id;
    PersonalRecordEntity? uncelebrated;
    for (final pr in widget.summary.newRecords) {
      final k = '$workoutId:${pr.exerciseId}:${pr.recordType.dbValue}:${pr.valuePrimary}';
      if (!WorkoutFeedbackService.consumePrCelebratedFlag(k)) {
        uncelebrated = pr;
        WorkoutFeedbackService.markPrCelebrated(k);
        break;
      }
    }
    if (uncelebrated == null) return;
    setState(() {
      _prCelebration = PrCelebrationPayload(
        exerciseName: uncelebrated!.exerciseName ?? 'Lift',
        recordTypeLabel: uncelebrated.recordType.label,
        valueLabel: recordText(uncelebrated.recordType, uncelebrated.valuePrimary, ref.read(trainingUnitsProvider)),
        dedupKey: '${uncelebrated.id}_summary',
      );
    });
    ref
        .read(feedbackServiceProvider)
        .playPrAchievementChime(
          soundEnabled: settings?.prSoundEnabled ?? true,
          soundKey: settings?.prSoundKey ?? 'champion',
          volumePercent: settings?.prSoundVolume ?? 85,
          hapticEnabled: settings?.hapticFeedback ?? true,
        );
  }

  Future<void> _updateOriginalRoutine() async {
    final routineId = widget.summary.sourceRoutineId;
    if (routineId == null) return;

    final confirm = await AppDialog.confirm(
      context: context,
      title: 'Update Routine?',
      message: 'The routine gets the exercises, sets and weights of this workout.',
      confirmLabel: 'Update',
    );
    if (!confirm) return;

    await ref
        .read(workoutRepositoryProvider)
        .updateRoutineFromWorkout(routineId: routineId, workoutId: widget.summary.workout.id);
    if (!mounted) return;
    setState(() => _routineUpdated = true);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The routine is updated.')));
  }

  /// What was good about this workout.
  List<String> _highlights(WorkoutSummaryResult summary, WeightUnit unit) {
    final volume = summary.totalVolumeGramReps;
    final best = summary.bestPriorVolumeGramReps ?? 0;
    final last = summary.previousSessionVolumeGramReps ?? 0;
    return [
      summary.totalSessionsCompleted == 1
          ? 'Your first workout is done. A great start!'
          : 'This was workout number ${formatCount(summary.totalSessionsCompleted)}.',
      if (volume > best && best > 0)
        'Your highest volume so far, ${formatVolume(volume - best, unit)} more than before.'
      else if (volume > last && last > 0)
        '${formatVolume(volume - last, unit)} more volume than in your last workout.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = widget.summary;
    final workout = summary.workout;
    final units = ref.watch(trainingUnitsProvider);
    final hasRecords = summary.newRecords.isNotEmpty;
    final start = DateTime.fromMillisecondsSinceEpoch(workout.startedAtMs);
    final celebration = _prCelebration;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(title: const Text('Workout Complete'), automaticallyImplyLeading: false),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Share',
                      icon: Icons.share_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => context.push('/history/${workout.id}/share'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(label: 'Done', onPressed: () => context.go('/home')),
                  ),
                ],
              ),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
              children: [
                Row(
                  children: [
                    Icon(
                      hasRecords ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
                      size: 44,
                      color: hasRecords ? AppColors.gold : AppColors.success,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(workout.name, style: theme.textTheme.headlineSmall),
                          Text(
                            '${DateFormat.MMMEd().format(start)}, ${DateFormat.jm().format(start)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final text in _highlights(summary, units.weight)) Text(text, style: theme.textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.md),
                WorkoutFacts(summary),
                if (hasRecords) ...[const SizedBox(height: AppSpacing.lg), WorkoutRecords(summary.newRecords)],
                NewAchievements(workoutStart: start),
                if (summary.exercises.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  AppGroup(
                    title: 'Exercises',
                    children: [
                      for (final exercise in summary.exercises)
                        AppRow(
                          title: exercise.exerciseName,
                          subtitle: _exerciseText(exercise, units),
                          onTap: () => context.push('/exercises/${exercise.exerciseId}'),
                        ),
                    ],
                  ),
                ],
                if (!summary.anatomyProfile.isEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  WorkoutMuscles(summary),
                ],
                const SizedBox(height: AppSpacing.lg),
                AppGroup(
                  children: [
                    AppRow(
                      icon: Icons.list_alt_rounded,
                      title: 'All Sets',
                      onTap: () => context.pushReplacement('/history/${workout.id}'),
                    ),
                    if (summary.sourceRoutineId != null && !_routineUpdated)
                      AppRow(
                        icon: Icons.sync_rounded,
                        title: 'Update the Routine',
                        subtitle: 'Use the exercises, sets and weights of today next time',
                        onTap: _updateOriginalRoutine,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (celebration != null)
          PrCelebrationOverlay(
            key: ValueKey('pr-sum-${celebration.dedupKey}'),
            payload: celebration,
            onDismissed: () {
              if (mounted) setState(() => _prCelebration = null);
            },
          ),
      ],
    );
  }

  /// "3 sets · Best 100 kg × 5"
  static String _exerciseText(ExerciseSummaryLine exercise, TrainingUnits units) {
    final isTimed =
        exercise.exerciseType == ExerciseType.duration ||
        exercise.resistanceMode == ResistanceCalculationMode.isometricDuration;
    final best = isTimed
        ? liftText(units, durationSeconds: exercise.bestDurationSeconds)
        : liftText(units, weightGrams: exercise.bestWeightGrams, reps: exercise.bestSetReps);
    return [
      countOf(exercise.completedSets, 'set'),
      if (best.isNotEmpty) 'Best $best',
      if (!isTimed && exercise.totalVolumeGramReps > 0) formatVolume(exercise.totalVolumeGramReps, units.weight),
    ].join(' · ');
  }
}
