import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/start_workout.dart';
import 'package:ironlog/core/widgets/superset_mark.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/features/history/make_routine_dialog.dart';
import 'package:ironlog/features/workouts/workout_parts.dart';
import 'package:ironlog/features/workouts/workout_phase_section.dart';

// Read again on every visit: sync, and edits of other workouts, change records.
final workoutDetailProvider = FutureProvider.autoDispose.family<WorkoutDetailEntity, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(workoutRepositoryProvider).getWorkoutDetail(id);
});

final workoutDetailSummaryProvider = FutureProvider.autoDispose.family<WorkoutSummaryResult, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(workoutRepositoryProvider).getWorkoutSummary(id);
});

/// A finished workout: its numbers, records, muscles and every set.
class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final String workoutId;

  void _reload(WidgetRef ref) => ref
    ..invalidate(workoutDetailProvider(workoutId))
    ..invalidate(workoutDetailSummaryProvider(workoutId));

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    await context.push('/history/$workoutId/edit');
    if (context.mounted) _reload(ref);
  }

  Future<void> _duplicate(BuildContext context, WidgetRef ref) async {
    final copy = await ref.read(workoutRepositoryProvider).duplicateCompletedWorkout(workoutId);
    if (context.mounted) await context.push('/history/${copy.id}');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete Workout?',
      message: 'Its sets are removed for good, and your records and statistics are calculated again.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final navigator = Navigator.of(context);
    await ref.read(workoutRepositoryProvider).deleteCompletedWorkout(workoutId);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(workoutDetailProvider(workoutId));
    final summary = ref.watch(workoutDetailSummaryProvider(workoutId));
    final detail = loaded.value;
    final workout = detail?.workout;
    return Scaffold(
      appBar: AppBar(
        title: Text(workout?.name ?? 'Workout'),
        actions: [
          if (workout != null) ...[
            IconButton(
              tooltip: 'Share Workout',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => context.push('/history/$workoutId/share'),
            ),
            IconButton(
              tooltip: 'Edit Workout',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context, ref),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Workout menu',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => unawaited(startWorkoutAgain(context, ref, workoutId)),
                  child: const Text('Do It Again'),
                ),
                PopupMenuItem(
                  value: () => unawaited(
                    showMakeRoutineFromWorkoutDialog(
                      context,
                      ref,
                      workoutId: workoutId,
                      defaultName: workout.name,
                      workoutNotes: workout.notes,
                    ),
                  ),
                  child: const Text('Save as Routine'),
                ),
                PopupMenuItem(value: () => unawaited(_duplicate(context, ref)), child: const Text('Duplicate')),
                PopupMenuItem(
                  value: () => unawaited(_delete(context, ref)),
                  child: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              ],
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: AsyncContent(
          value: summary,
          errorMessage: 'This workout could not be loaded. It may have been deleted.',
          onRetry: () => _reload(ref),
          builder: (context, summary) => detail == null ? const AppLoadingIndicator() : _Content(detail, summary),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content(this.detail, this.summary);

  final WorkoutDetailEntity detail;
  final WorkoutSummaryResult summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final workout = detail.workout;
    final start = DateTime.fromMillisecondsSinceEpoch(workout.startedAtMs);
    final end = DateTime.fromMillisecondsSinceEpoch(
      workout.endedAtMs ?? workout.startedAtMs + workout.durationSeconds * 1000,
    );
    final supersets = supersetNumbers(detail.exercises.map((e) => e.supersetGroupId));
    final recordSets = {for (final record in detail.personalRecords) ?record.workoutSetId};
    // The same exercise can be there twice.
    final lines = <String, List<ExerciseSummaryLine>>{};
    for (final line in summary.exercises) {
      lines.putIfAbsent(line.exerciseId, () => []).add(line);
    }
    ExerciseSummaryLine? lineOf(String exerciseId) {
      final left = lines[exerciseId];
      return left == null || left.isEmpty ? null : left.removeAt(0);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
      children: [
        Text(DateFormat.yMMMMEEEEd().format(start), style: theme.textTheme.titleSmall),
        Text(
          '${DateFormat.jm().format(start)} – ${DateFormat.jm().format(end)}',
          style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (workout.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(workout.notes, style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: AppSpacing.md),
        WorkoutFacts(summary),
        if (detail.personalRecords.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          WorkoutRecords(detail.personalRecords),
        ],
        if (detail.warmupActivities.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          WorkoutPhaseMinutes(phase: WorkoutPhase.warmup, activities: detail.warmupActivities),
        ],
        if (detail.exercises.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('Exercises', style: theme.textTheme.titleLarge),
          for (final exercise in detail.exercises) ...[
            const SizedBox(height: AppSpacing.sm),
            _Exercise(
              exercise,
              line: lineOf(exercise.exerciseId),
              superset: supersets[exercise.supersetGroupId],
              recordSets: recordSets,
            ),
          ],
        ],
        if (detail.cooldownActivities.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          WorkoutPhaseMinutes(phase: WorkoutPhase.cooldown, activities: detail.cooldownActivities),
        ],
        if (!summary.anatomyProfile.isEmpty) ...[const SizedBox(height: AppSpacing.lg), WorkoutMuscles(summary)],
      ],
    );
  }
}

class _Exercise extends ConsumerWidget {
  const _Exercise(this.item, {required this.line, required this.superset, required this.recordSets});

  final WorkoutExerciseEntity item;
  final ExerciseSummaryLine? line;
  final int? superset;
  final Set<String> recordSets;

  /// "3 sets · 2,400 kg · 120 kg more than last time"
  String _facts(TrainingUnits units) {
    final line = this.line;
    if (line == null) return 'No finished sets';
    final volume = item.calculationProfile.isDurationBased ? 0 : line.totalVolumeGramReps;
    final before = line.previousVolumeGramReps ?? 0;
    final difference = volume > 0 && before > 0 ? volume - before : 0;
    return [
      countOf(line.completedSets, 'set'),
      if (volume > 0) formatVolume(volume, units.weight),
      if (difference != 0)
        '${formatVolume(difference.abs(), units.weight)} ${difference > 0 ? 'more' : 'less'} than last time',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final units = ref.watch(trainingUnitsProvider);
    var number = 0;
    return AppCard(
      onTap: () => context.push('/exercises/${item.exerciseId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExerciseIllustration(
                equipment: item.equipment,
                exerciseType: item.exerciseType,
                muscleSlug: item.primaryMuscleSlug,
                exerciseId: item.exerciseId,
                exerciseName: item.exerciseName,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (superset case final superset?) SupersetMark(superset),
                    Text(item.exerciseName, style: theme.textTheme.titleMedium),
                    Text(_facts(units), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (item.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(item.notes, style: theme.textTheme.bodySmall!.copyWith(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: AppSpacing.xs),
          for (final set in item.sets)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      set.setType.shortBadge.isEmpty ? '${++number}' : set.setType.shortBadge,
                      semanticsLabel: set.setType.shortBadge.isEmpty ? 'Set $number' : set.setType.label,
                      style: theme.textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      [
                        liftText(
                          units,
                          weightGrams: set.weightGrams,
                          reps: set.reps,
                          distanceMm: set.distanceMm,
                          durationSeconds: set.durationSeconds,
                        ),
                        if (!set.isCompleted) 'not done',
                      ].where((text) => text.isNotEmpty).join(' · '),
                      style: theme.textTheme.bodyMedium!.copyWith(
                        fontFeatures: AppTypography.tabular,
                        color: set.isCompleted ? null : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (recordSets.contains(set.id))
                    const Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.gold, semanticLabel: 'Record'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
