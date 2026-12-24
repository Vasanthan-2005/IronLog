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
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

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
    final todayNutritionAsync = ref.watch(
      dailyNutritionSummaryProvider(nutritionDateKey(DateTime.now())),
    );
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;
    final activities = ref.watch(activityLogsProvider).asData?.value ?? const <ActivityLogEntity>[];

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
            tooltip: 'Gym Calendar',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => openGymCalendarPage(context),
          ),
          IconButton(
            tooltip: 'Nutrition & Macros',
            icon: const Icon(Icons.restaurant_menu_rounded),
            onPressed: () => context.push('/nutrition'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (activeWorkout != null) ...[
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary.withValues(alpha: 0.20),
                      theme.colorScheme.surface,
                    ],
                  ),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.55),
                  ),
                ),
                child: InkWell(
                  onTap: () => context.push('/workout/active'),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.20,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: theme.colorScheme.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LIVE WORKOUT IN PROGRESS',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                activeWorkout.workout.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.primary.withValues(alpha: 0.14),
                      theme.colorScheme.surface,
                    ],
                  ),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.38),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Icon(
                            Icons.bolt_rounded,
                            color: theme.colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ready to train?',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                'Track weighted, bodyweight & timed exercises',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Start Empty Workout',
                      icon: Icons.bolt_rounded,
                      onPressed: () => _startQuickWorkout(context, ref),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppButton(
                      label: 'Log Cardio or Sport',
                      icon: Icons.directions_run_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => context.push('/activities/log'),
                    ),
                    const RecentActivityChips(),
                  ],
                ),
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
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        color: theme.colorScheme.surface,
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 50,
                                height: 50,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CircularProgressIndicator(
                                      value: weekProgress,
                                      strokeWidth: 5.5,
                                      backgroundColor: theme
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      strokeCap: StrokeCap.round,
                                    ),
                                    Text(
                                      '${stats.weeklyWorkoutCount}/$weeklyGoal',
                                      style: AppTypography.metric(
                                        context,
                                        size: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'This Week',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    Text(
                                      stats.weeklyWorkoutCount >= weeklyGoal
                                          ? 'Weekly goal achieved!'
                                          : '${weeklyGoal - stats.weeklyWorkoutCount} more workout(s) to hit goal',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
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
                          const SizedBox(height: AppSpacing.md),
                          const Divider(),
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
                          if (activities.isNotEmpty)
                            _WeekActivities(activities: activities, settings: settings),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                );
              },
            ),

            AppSectionHeader(
              title: 'Workout Splits',
              actionLabel: 'Manage Splits',
              onAction: () => context.push('/splits'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Builder(
              builder: (context) {
                final settings = ref.watch(userSettingsProvider).asData?.value;
                final splits =
                    ref.watch(workoutSplitsProvider).asData?.value ?? const [];
                WorkoutSplitEntity? activeSplit;
                if (settings?.activeSplitId != null) {
                  for (final s in splits) {
                    if (s.id == settings!.activeSplitId) {
                      activeSplit = s;
                      break;
                    }
                  }
                }
                return AppCard(
                  onTap: () => context.push('/splits'),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.14,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Icon(
                          Icons.calendar_view_week_rounded,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeSplit != null
                                  ? 'Active: ${activeSplit.name}'
                                  : 'Choose a Workout Split',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activeSplit != null
                                  ? '${activeSplit.trainingDayCount} training days · ${activeSplit.goal}'
                                  : 'Choose a structured multi-day workout split',
                              style: theme.textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),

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
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: Icon(
                                Icons.fitness_center_rounded,
                                color: theme.colorScheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${r.exerciseCount} exercises • ${r.setCount} sets',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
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
              title: 'Daily Nutrition & Macros',
              actionLabel: 'Open Tracker',
              onAction: () => context.push('/nutrition'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Builder(
              builder: (context) {
                final nut = todayNutritionAsync.asData?.value;
                final kcal = nut?.totalCaloriesKcal.round() ?? 0;
                final targetKcal = nut?.targets.caloriesKcal ?? 2200;
                final prot = nut?.totalProteinGrams.round() ?? 0;
                final carbs = nut?.totalCarbsGrams.round() ?? 0;
                final fat = nut?.totalFatGrams.round() ?? 0;
                final pct = targetKcal <= 0
                    ? 0.0
                    : (kcal / targetKcal).clamp(0.0, 1.0);
                return AppCard(
                  onTap: () => context.push('/nutrition'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Icon(
                              Icons.restaurant_menu_rounded,
                              color: theme.colorScheme.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$kcal / $targetKcal kcal today',
                                  style: AppTypography.metric(
                                    context,
                                    size: 16,
                                  ),
                                ),
                                Text(
                                  'P ${prot}g · C ${carbs}g · F ${fat}g · Indian & custom DB',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 5,
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                        ),
                      ),
                    ],
                  ),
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
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: const Icon(
                                Icons.emoji_events,
                                color: AppColors.gold,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pr.exerciseName ?? 'Exercise',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
              title: 'Recent Activity',
              actionLabel: 'History',
              onAction: () => context.go('/history'),
            ),
            const SizedBox(height: AppSpacing.sm),
            recentWorkoutsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, _) => AppErrorView(message: e.toString()),
              data: (workouts) {
                if (workouts.isEmpty && activities.isEmpty) {
                  return AppCard(
                    child: Text(
                      'Your completed sessions will appear here.',
                      style: theme.textTheme.bodySmall,
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final entry in latestFirst(workouts, activities).take(4))
                      if (entry is ActivityLogEntity)
                        _RecentTile.activity(entry, settings?.distanceUnit)
                      else
                        _RecentTile.workout(entry as WorkoutEntity),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Cardio and sports of this week, below the gym numbers.
class _WeekActivities extends StatelessWidget {
  const _WeekActivities({required this.activities, required this.settings});

  final List<ActivityLogEntity> activities;
  final UserSettingsEntity? settings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final start = startOfPeriod(
      TrainingPeriod.week,
      DateTime.now(),
      weekStartDay: settings?.weekStartDay ?? DateTime.sunday,
    );
    final week = activities.where((a) => !a.day.isBefore(start));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sm),
        const Divider(),
        const SizedBox(height: 4),
        if (week.isEmpty) Text('No cardio or sports yet this week', style: theme.textTheme.bodySmall),
        for (final kind in ActivityKind.values)
          if (ActivityTotals.of(week.where((a) => a.kind == kind)) case final totals when totals.count > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                children: [
                  Icon(TrainingKind.of(kind).icon, size: 18, color: TrainingKind.of(kind).color),
                  const SizedBox(width: AppSpacing.xs),
                  Text(kind.label, style: theme.textTheme.titleSmall),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      factLine([
                        totals.count == 1 ? '1 time' : '${totals.count} times',
                        formatTrainingTime(totals.durationSeconds),
                        if (totals.distanceMeters > 0)
                          formatActivityDistance(totals.distanceMeters, settings?.distanceUnit),
                      ]),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(fontFeatures: AppTypography.tabular),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// A finished workout or activity.
class _RecentTile extends StatelessWidget {
  _RecentTile.workout(WorkoutEntity w)
    : path = '/history/${w.id}',
      type = null,
      name = w.name,
      details = factLine([DateFormat.yMMMd().add_jm().format(DateTime.fromMillisecondsSinceEpoch(w.startedAtMs))]),
      seconds = w.durationSeconds;

  _RecentTile.activity(ActivityLogEntity a, DistanceUnit? distanceUnit)
    : path = '/activities/${a.id}',
      type = a.type,
      name = a.name,
      details = factLine([a.whenText, ?a.distanceText(distanceUnit)]),
      seconds = a.durationSeconds;

  final String path;

  /// Null for a gym workout.
  final ActivityType? type;
  final String name;
  final String details;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = type == null ? TrainingKind.gym : TrainingKind.of(type!.kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: AppCard(
        onTap: () => context.push(path),
        child: Row(
          children: [
            if (type != null)
              ActivityPicture(type!, size: 38)
            else
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: kind.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(kind.icon, color: kind.color, size: 20),
              ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: kind.label,
                          style: TextStyle(color: kind.color, fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: ' · $details'),
                      ],
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                UnitConverter.formatDuration(seconds),
                style: theme.textTheme.labelMedium?.copyWith(fontFeatures: AppTypography.tabular),
              ),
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
