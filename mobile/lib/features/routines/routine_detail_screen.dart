import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

final routineDetailProvider =
    StreamProvider.family<RoutineDetailEntity?, String>((ref, id) {
      return ref.watch(routineRepositoryProvider).watchRoutineDetail(id);
    });

class RoutineDetailScreen extends ConsumerWidget {
  const RoutineDetailScreen({super.key, required this.routineId});

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(routineDetailProvider(routineId));
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;
    final theme = Theme.of(context);

    return detailAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(message: e.toString()),
      ),
      data: (detail) {
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const AppErrorView(message: 'Routine not found.'),
          );
        }

        // Stable superset color index lookup.
        final supersetOrder = <String, int>{};
        for (final ex in detail.exercises) {
          if (ex.supersetGroupId != null) {
            supersetOrder.putIfAbsent(
              ex.supersetGroupId!,
              () => supersetOrder.length,
            );
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(detail.routine.name),
            actions: [
              IconButton(
                tooltip: 'Edit Routine',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push('/routines/$routineId/edit'),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: AppButton(
                label: activeWorkout != null
                    ? 'Resume Active Workout'
                    : 'Start Workout',
                icon: Icons.play_arrow,
                onPressed: () async {
                  if (activeWorkout != null) {
                    unawaited(context.push('/workout/active'));
                    return;
                  }
                  await ref
                      .read(workoutRepositoryProvider)
                      .startRoutineWorkout(routineId);
                  if (!context.mounted) return;
                  unawaited(context.push('/workout/active'));
                },
              ),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (detail.routine.notes.isNotEmpty) ...[
                  AppCard(
                    child: Text(
                      detail.routine.notes,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (detail.exercises.isEmpty)
                  AppEmptyState(
                    icon: Icons.fitness_center,
                    title: 'Empty Routine',
                    message: 'Add exercises, sets, and rest targets to this routine.',
                    actionLabel: 'Edit Routine',
                    onAction: () => context.push('/routines/$routineId/edit'),
                  )
                else
                  ...detail.exercises.map((ex) {
                    final ssIndex = ex.supersetGroupId == null
                        ? null
                        : supersetOrder[ex.supersetGroupId!];
                    final ssColor = ssIndex == null
                        ? null
                        : AppColors.supersetColors[ssIndex %
                              AppColors.supersetColors.length];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        borderColor: ssColor,
                        onTap: () =>
                            context.push('/exercises/${ex.exerciseId}'),
                        onLongPress: () =>
                            context.push('/exercises/${ex.exerciseId}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ExerciseIllustration(
                                  equipment: ex.exercise.equipment,
                                  exerciseType: ex.exercise.exerciseType,
                                  muscleSlug: ex.exercise.primaryMuscleSlug,
                                  exerciseId: ex.exerciseId,
                                  exerciseName: ex.exercise.name,
                                  size: 52,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ex.exercise.name,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      Text(
                                        'Rest ${ex.restSeconds}s • ${ex.sets.length} sets',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                if (ssColor != null)
                                  AppChip(
                                    label: 'Superset ${ssIndex! + 1}',
                                    selected: true,
                                    accentColor: ssColor,
                                  ),
                              ],
                            ),
                            if (ex.notes.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(ex.notes, style: theme.textTheme.bodySmall),
                            ],
                            const SizedBox(height: AppSpacing.xs),
                            ...ex.sets.asMap().entries.map((entry) {
                              final idx = entry.key + 1;
                              final s = entry.value;
                              final repText =
                                  s.minReps != null && s.maxReps != null
                                  ? '${s.minReps}-${s.maxReps} reps'
                                  : s.targetReps != null
                                  ? '${s.targetReps} reps'
                                  : s.targetDurationSeconds != null
                                  ? UnitConverter.formatDuration(
                                      s.targetDurationSeconds!,
                                    )
                                  : '—';
                              final wtText = s.targetWeightGrams != null
                                  ? '${UnitConverter.formatWeight(s.targetWeightGrams!, weightUnit)} × '
                                  : '';
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Text(
                                  'Set $idx${s.setType.shortBadge.isNotEmpty ? ' (${s.setType.shortBadge})' : ''}: $wtText$repText',
                                  style: theme.textTheme.bodySmall,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}
