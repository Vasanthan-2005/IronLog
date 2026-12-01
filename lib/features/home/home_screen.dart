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
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

final homeDashboardStatsProvider = FutureProvider<TrainingDashboardStats>((
  ref,
) async {
  // Re-compute whenever active workout finishes or settings change.
  ref.watch(activeWorkoutProvider);
  final settings = await ref.watch(userSettingsProvider.future);
  return ref
      .watch(analyticsServiceProvider)
      .getDashboardStats(
        range: TimeFilterRange.thirtyDays,
        weekStartDay: settings.weekStartDay,
      );
});

final homeRecentWorkoutsProvider = StreamProvider<List<WorkoutEntity>>((ref) {
  return ref
      .watch(workoutRepositoryProvider)
      .watchCompletedWorkouts(const WorkoutHistoryFilter());
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _startQuickWorkout(BuildContext context, WidgetRef ref) async {
    final active = ref.read(activeWorkoutProvider).asData?.value;
    if (active != null) {
      unawaited(context.push('/workout/active'));
      return;
    }
    await ref.read(workoutRepositoryProvider).startEmptyWorkout();
    if (!context.mounted) return;
    unawaited(context.push('/workout/active'));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final statsAsync = ref.watch(homeDashboardStatsProvider);
    final routinesAsync = ref.watch(routinesProvider);
    final recentWorkoutsAsync = ref.watch(homeRecentWorkoutsProvider);
    final recentPrsAsync = ref.watch(recentPersonalRecordsProvider);
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;

    final theme = Theme.of(context);
    final weeklyGoal = profile?.weeklyWorkoutGoal ?? 4;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'IRONLOG',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                letterSpacing: 1.4,
              ),
            ),
            Text(
              'Welcome, ${profile?.displayName ?? 'Athlete'}',
              style: theme.textTheme.titleLarge,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Exercise Library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/exercises'),
          ),
          IconButton(
            tooltip: 'Plate Calculator',
            icon: const Icon(Icons.calculate_outlined),
            onPressed: () => context.push('/utilities/plates'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (activeWorkout != null) ...[
              AppCard(
                borderColor: theme.colorScheme.primary,
                onTap: () => context.push('/workout/active'),
                child: Row(
                  children: [
                    Icon(
                      Icons.play_circle_filled,
                      color: theme.colorScheme.primary,
                      size: 36,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Workout in Progress',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Text(
                            activeWorkout.workout.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ] else ...[
              AppButton(
                label: 'Start Empty Workout',
                icon: Icons.add_circle_outline,
                onPressed: () => _startQuickWorkout(context, ref),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            statsAsync.when(
              loading: () => const AppLoadingIndicator(),
              error: (err, _) => AppErrorView(message: err.toString()),
              data: (stats) {
                final weekProgress = (stats.weeklyWorkoutCount / weeklyGoal)
                    .clamp(0.0, 1.0);
                final weeklyVolKg = UnitConverter.gramsToWeight(
                  stats.weeklyVolumeGramReps,
                  weightUnit,
                ).round();

                return Column(
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'This Week',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              AppChip(
                                label: '${stats.currentWeeklyStreak}w streak',
                                selected: stats.currentWeeklyStreak > 0,
                                icon: Icons.local_fire_department,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: LinearProgressIndicator(
                              value: weekProgress,
                              minHeight: 8,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: _MetricTile(
                                  label: 'Workouts',
                                  value:
                                      '${stats.weeklyWorkoutCount} / $weeklyGoal',
                                ),
                              ),
                              Expanded(
                                child: _MetricTile(
                                  label: 'Duration',
                                  value: UnitConverter.formatDuration(
                                    stats.weeklyDurationSeconds,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: _MetricTile(
                                  label: 'Volume',
                                  value: '$weeklyVolKg ${weightUnit.label}',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                );
              },
            ),

            AppSectionHeader(
              title: 'Quick Start Routines',
              actionLabel: 'All Routines',
              onAction: () => context.go('/workouts'),
            ),
            const SizedBox(height: AppSpacing.sm),
            routinesAsync.when(
              loading: () => const AppLoadingIndicator(),
              error: (e, _) => AppErrorView(message: e.toString()),
              data: (routines) {
                if (routines.isEmpty) {
                  return AppCard(
                    child: Column(
                      children: [
                        Text(
                          'No routines created yet. Build a reusable template to start workouts in one tap.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: 'Create Routine',
                          variant: AppButtonVariant.secondary,
                          compact: true,
                          onPressed: () => context.push('/routines/create'),
                        ),
                      ],
                    ),
                  );
                }
                return Column(
                  children: routines.take(3).map((r) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        onTap: () => context.push('/routines/${r.id}'),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${r.exerciseCount} exercises • ${r.setCount} sets',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              onPressed: () async {
                                if (activeWorkout != null) {
                                  unawaited(context.push('/workout/active'));
                                  return;
                                }
                                await ref
                                    .read(workoutRepositoryProvider)
                                    .startRoutineWorkout(r.id);
                                if (!context.mounted) return;
                                unawaited(context.push('/workout/active'));
                              },
                              child: const Text('Start'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: AppSpacing.lg),
            AppSectionHeader(
              title: 'Recent Personal Records',
              actionLabel: 'Statistics',
              onAction: () => context.go('/statistics'),
            ),
            const SizedBox(height: AppSpacing.sm),
            recentPrsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => AppErrorView(message: e.toString()),
              data: (prs) {
                if (prs.isEmpty) {
                  return AppCard(
                    child: Text(
                      'Complete weighted sets to automatically track your 1RM, heaviest weight, and volume records.',
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                return Column(
                  children: prs.take(3).map((pr) {
                    final formattedVal = switch (pr.recordType) {
                      PersonalRecordType.heaviestWeight ||
                      PersonalRecordType.estimated1Rm =>
                        UnitConverter.formatWeight(pr.valuePrimary, weightUnit),
                      PersonalRecordType.bestReps => '${pr.valuePrimary} reps',
                      PersonalRecordType.bestSetVolume ||
                      PersonalRecordType.bestWorkoutVolume =>
                        '${UnitConverter.gramsToWeight(pr.valuePrimary, weightUnit).round()} ${weightUnit.label} vol',
                      PersonalRecordType.longestDuration =>
                        UnitConverter.formatDuration(pr.valuePrimary),
                      PersonalRecordType.greatestDistance =>
                        UnitConverter.formatDistance(
                          pr.valuePrimary,
                          settings?.distanceUnit ?? DistanceUnit.km,
                        ),
                    };
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        onTap: () =>
                            context.push('/exercises/${pr.exerciseId}'),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.emoji_events,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pr.exerciseName ?? 'Exercise',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    pr.recordType.label,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formattedVal,
                              style: AppTypography.metric(
                                context,
                                size: 15,
                              ).copyWith(color: AppColors.gold),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: AppSpacing.lg),
            AppSectionHeader(
              title: 'Recent Workouts',
              actionLabel: 'History',
              onAction: () => context.go('/history'),
            ),
            const SizedBox(height: AppSpacing.sm),
            recentWorkoutsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => AppErrorView(message: e.toString()),
              data: (workouts) {
                if (workouts.isEmpty) {
                  return AppCard(
                    child: Text(
                      'Your completed sessions will appear here.',
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                return Column(
                  children: workouts.take(4).map((w) {
                    final localDt = DateTime.fromMillisecondsSinceEpoch(
                      w.startedAtMs,
                      isUtc: true,
                    ).toLocal();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        onTap: () => context.push('/history/${w.id}'),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    w.name,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    DateFormat.yMMMd().add_jm().format(localDt),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              UnitConverter.formatDuration(w.durationSeconds),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontFeatures: AppTypography.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(value, style: AppTypography.metric(context, size: 16)),
      ],
    );
  }
}
