import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/start_workout.dart';
import 'package:ironlog/core/widgets/superset_mark.dart';
import 'package:ironlog/domain/entities/routine_models.dart';

final routineDetailProvider = StreamProvider.autoDispose.family<RoutineDetailEntity?, String>(
  (ref, id) => ref.watch(routineRepositoryProvider).watchRoutineDetail(id),
);

/// What a routine asks for, and the button that starts it.
class RoutineDetailScreen extends ConsumerWidget {
  const RoutineDetailScreen({super.key, required this.routineId});

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routineDetailProvider(routineId));
    final routine = detail.value;
    void edit() => unawaited(context.push('/routines/$routineId/edit'));

    return Scaffold(
      appBar: AppBar(
        title: Text(routine?.routine.name ?? 'Routine'),
        actions: [
          if (routine != null)
            IconButton(tooltip: 'Edit Routine', icon: const Icon(Icons.edit_outlined), onPressed: edit),
        ],
      ),
      bottomNavigationBar: routine == null || routine.exercises.isEmpty ? null : _StartBar(routineId),
      body: SafeArea(
        child: routine != null
            ? routine.exercises.isEmpty
                  ? AppEmptyState(
                      icon: Icons.fitness_center_rounded,
                      title: 'No Exercises Yet',
                      message: 'Add exercises with their sets and rest times, and start them all with one tap.',
                      actionLabel: 'Add Exercises',
                      onAction: edit,
                    )
                  : _Exercises(routine)
            : detail.hasValue
            ? const AppEmptyState(
                icon: Icons.search_off_rounded,
                title: 'This Routine Is Gone',
                message: 'It was deleted. The workouts you did with it are still in your history.',
              )
            : detail.hasError
            ? AppErrorView(
                message: 'The routine could not be loaded.',
                onRetry: () => ref.invalidate(routineDetailProvider(routineId)),
              )
            : const AppLoadingIndicator(),
      ),
    );
  }
}

class _StartBar extends ConsumerWidget {
  const _StartBar(this.routineId);

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasActiveWorkout = ref.watch(activeWorkoutProvider.select((active) => active.value != null));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
        child: AppButton(
          label: hasActiveWorkout ? 'Continue Workout' : 'Start Workout',
          icon: Icons.play_arrow_rounded,
          onPressed: () => startWorkout(context, ref, routineId: routineId),
        ),
      ),
    );
  }
}

class _Exercises extends ConsumerWidget {
  const _Exercises(this.detail);

  final RoutineDetailEntity detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final units = ref.watch(trainingUnitsProvider);
    final supersets = supersetNumbers(detail.exercises.map((e) => e.supersetGroupId));
    final setCount = detail.exercises.fold(0, (sum, e) => sum + e.sets.length);

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
      children: [
        Text(
          '${countOf(detail.exercises.length, 'exercise')} · ${countOf(setCount, 'set')}',
          style: theme.textTheme.titleSmall,
        ),
        if (detail.routine.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            detail.routine.notes,
            style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        AppGroup(
          indent: 76,
          children: [
            for (final exercise in detail.exercises)
              _ExerciseRow(exercise, units: units, superset: supersets[exercise.supersetGroupId]),
          ],
        ),
      ],
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow(this.item, {required this.units, required this.superset});

  final RoutineExerciseEntity item;
  final TrainingUnits units;
  final int? superset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercise = item.exercise;
    return InkWell(
      onTap: () => context.push('/exercises/${item.exerciseId}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExerciseIllustration(
              equipment: exercise.equipment,
              exerciseType: exercise.exerciseType,
              muscleSlug: exercise.primaryMuscleSlug,
              exerciseId: item.exerciseId,
              exerciseName: exercise.name,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (superset case final number?) ...[
                    SupersetMark(number),
                    const SizedBox(height: 2),
                  ],
                  Text(exercise.name, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  for (final line in targetLines(item.sets, units)) Text(line, style: theme.textTheme.bodyMedium),
                  if (item.restSeconds > 0)
                    Text('${formatHold(item.restSeconds)} rest', style: theme.textTheme.bodySmall),
                  if (item.notes.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(item.notes, style: theme.textTheme.bodySmall!.copyWith(fontStyle: FontStyle.italic)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
