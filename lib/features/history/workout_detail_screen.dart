import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

final workoutDetailProvider =
    FutureProvider.family<WorkoutDetailEntity, String>((ref, id) {
      return ref.watch(workoutRepositoryProvider).getWorkoutDetail(id);
    });

class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(workoutDetailProvider(workoutId));
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;
    final theme = Theme.of(context);

    return detailAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(message: e.toString()),
      ),
      data: (detail) {
        final w = detail.workout;
        final localDt = DateTime.fromMillisecondsSinceEpoch(
          w.startedAtMs,
          isUtc: true,
        ).toLocal();
        final vol = UnitConverter.gramsToWeight(
          detail.totalVolumeGramReps,
          weightUnit,
        ).round();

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
            title: Text(w.name),
            actions: [
              IconButton(
                tooltip: 'Edit Workout',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  await context.push('/history/$workoutId/edit');
                  ref.invalidate(workoutDetailProvider(workoutId));
                },
              ),
              PopupMenuButton<String>(
                onSelected: (action) async {
                  final repo = ref.read(workoutRepositoryProvider);
                  switch (action) {
                    case 'start_again':
                      if (activeWorkout != null) {
                        unawaited(context.push('/workout/active'));
                        return;
                      }
                      await repo.startFromPreviousWorkout(workoutId);
                      if (!context.mounted) return;
                      unawaited(context.push('/workout/active'));
                    case 'duplicate':
                      final dup = await repo.duplicateCompletedWorkout(
                        workoutId,
                      );
                      if (!context.mounted) return;
                      await context.push('/history/${dup.id}');
                    case 'delete':
                      final ok = await AppDialog.confirm(
                        context: context,
                        title: 'Delete Workout?',
                        message: 'This deletes the workout and recalculates affected personal records.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (ok) {
                        await repo.deleteCompletedWorkout(workoutId);
                        if (context.mounted) Navigator.of(context).pop();
                      }
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'start_again',
                    child: Text('Start Workout From This'),
                  ),
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Text('Duplicate in History'),
                  ),
                  PopupMenuItem(value: 'delete', child: Text('Delete Workout')),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat.yMMMMEEEEd().add_jm().format(localDt),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _Metric(
                              label: 'Duration',
                              value: UnitConverter.formatDuration(
                                w.durationSeconds,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: 'Completed Sets',
                              value: '${detail.completedSetCount}',
                            ),
                          ),
                          Expanded(
                            child: _Metric(
                              label: 'Volume',
                              value: '$vol ${weightUnit.label}',
                            ),
                          ),
                        ],
                      ),
                      if (w.notes.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(w.notes, style: theme.textTheme.bodyMedium),
                      ],
                    ],
                  ),
                ),
                if (detail.personalRecords.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    borderColor: AppColors.gold,
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events, color: AppColors.gold),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            '${detail.personalRecords.length} Personal Record(s) achieved in this session',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                ...detail.exercises.map((ex) {
                  final ssIdx = ex.supersetGroupId == null
                      ? null
                      : supersetOrder[ex.supersetGroupId!];
                  final ssColor = ssIdx == null
                      ? null
                      : AppColors.supersetColors[ssIdx %
                            AppColors.supersetColors.length];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      borderColor: ssColor,
                      onTap: () => context.push('/exercises/${ex.exerciseId}'),
                      onLongPress: () =>
                          context.push('/exercises/${ex.exerciseId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => context.push(
                                    '/exercises/${ex.exerciseId}',
                                  ),
                                  child: Text(
                                    ex.exerciseName,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: theme.colorScheme.primary,
                                        ),
                                  ),
                                ),
                              ),
                              if (ssColor != null)
                                AppChip(
                                  label: 'Superset ${ssIdx! + 1}',
                                  selected: true,
                                  accentColor: ssColor,
                                ),
                            ],
                          ),
                          if (ex.notes.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(ex.notes, style: theme.textTheme.bodySmall),
                          ],
                          const SizedBox(height: AppSpacing.xs),
                          ...ex.sets.asMap().entries.map((entry) {
                            final idx = entry.key + 1;
                            final s = entry.value;
                            final parts = <String>[];
                            if (s.weightGrams != null) {
                              parts.add(
                                UnitConverter.formatWeight(
                                  s.weightGrams!,
                                  weightUnit,
                                ),
                              );
                            }
                            if (s.reps != null) parts.add('${s.reps} reps');
                            if (s.durationSeconds != null) {
                              parts.add(
                                UnitConverter.formatDuration(
                                  s.durationSeconds!,
                                ),
                              );
                            }
                            if (s.distanceMm != null) {
                              parts.add(
                                UnitConverter.formatDistance(
                                  s.distanceMm!,
                                  distanceUnit,
                                ),
                              );
                            }
                            if (s.rpeTenths != null) {
                              parts.add(
                                'RPE ${(s.rpeTenths! / 10).toStringAsFixed(1)}',
                              );
                            }
                            final badge = s.setType.shortBadge.isNotEmpty
                                ? ' (${s.setType.shortBadge})'
                                : '';
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Icon(
                                    s.isCompleted
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    size: 16,
                                    color: s.isCompleted
                                        ? AppColors.success
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Set $idx$badge: ${parts.join(' × ')}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFeatures: AppTypography.tabular,
                                    ),
                                  ),
                                ],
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

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value, style: AppTypography.metric(context, size: 15)),
      ],
    );
  }
}
