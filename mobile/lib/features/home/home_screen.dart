import 'dart:async';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/start_workout.dart';
import 'package:ironlog/core/widgets/training_consistency_view.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

const _gap = SizedBox(height: AppSpacing.xl);

/// Where the day starts: train, see how the week goes, and what happened last. Every section
/// listens only to its own data.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: const _Greeting(),
        actions: [
          IconButton(
            tooltip: 'Gym Calendar',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => openGymCalendarPage(context),
          ),
          IconButton(
            tooltip: 'Nutrition',
            icon: const Icon(Icons.restaurant_menu_rounded),
            onPressed: () => context.push('/nutrition'),
          ),
          const SizedBox(width: AppSpacing.xxs),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
            return ListView(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl),
              children: const [
                _StartCard(),
                SizedBox(height: AppSpacing.md),
                _WeekCard(),
                _gap,
                _RoutinesSection(),
                _gap,
                _NutritionSection(),
                _RecordsSection(),
                _RecentSection(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final name = ref.watch(userProfileProvider.select((p) => p.value?.displayName.trim())) ?? '';
    final greeting = switch (DateTime.now().hour) {
      >= 4 && < 12 => 'Good morning',
      >= 12 && < 18 => 'Good afternoon',
      _ => 'Good evening',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DateFormat.MMMMEEEEd().format(ref.watch(todayProvider)), style: theme.textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(name.isEmpty ? greeting : '$greeting, $name', style: theme.textTheme.titleLarge),
      ],
    );
  }
}

/// The next workout with the button that starts it.
class _StartCard extends ConsumerWidget {
  const _StartCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final active = ref.watch(activeWorkoutProvider.select((a) => a.value?.workout.name));
    final next = ref.watch(splitRoutinesProvider).firstOrNull;
    final last = ref.watch(completedWorkoutsProvider.select((w) => w.value?.firstOrNull));
    final today = ref.watch(todayProvider);
    final lastText = last == null
        ? 'Log your first workout and watch your progress from here.'
        : 'Last workout: ${last.name}, ${_ago(dayOf(DateTime.fromMillisecondsSinceEpoch(last.startedAtMs)), today)}';
    final (title, details, button) = active != null
        ? (active, 'This workout is still in progress.', 'Continue Workout')
        : next != null
        ? (next.name, 'Next in your split. $lastText', 'Start Workout')
        : ('Ready to train?', lastText, 'Start Empty Workout');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 2),
          Text(details, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: button,
            icon: Icons.play_arrow_rounded,
            onPressed: () => startWorkout(context, ref, routineId: active == null ? next?.id : null),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: 'Log Cardio or Sport',
            icon: Icons.directions_run_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push('/activities/log'),
          ),
          if (active == null && next != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: TextButton(
                onPressed: () => startWorkout(context, ref),
                child: const Text('Start Empty Workout'),
              ),
            ),
          const RecentActivityChips(),
        ],
      ),
    );
  }

  static String _ago(DateTime day, DateTime today) => switch (daysBetween(day, today)) {
    <= 0 => 'today',
    1 => 'yesterday',
    final days when days < 7 => '$days days ago',
    _ => formatDay(day, now: today),
  };
}

/// The days of this week and how far the goal is.
class _WeekCard extends ConsumerWidget {
  const _WeekCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = ref.watch(todayProvider);
    final weekStartDay = ref.watch(userSettingsProvider.select((s) => s.value?.weekStartDay)) ?? DateTime.sunday;
    final unit = ref.watch(userSettingsProvider.select((s) => s.value?.weightUnit)) ?? WeightUnit.kg;
    final goal = ref.watch(userProfileProvider.select((p) => p.value?.weeklyWorkoutGoal)) ?? 4;
    final sessions = ref.watch(trainingSessionsProvider).value;
    final activities = ref.watch(activityLogsProvider).value ?? const <ActivityLogEntity>[];
    final days = trainingDays(sessions ?? const [], activities);
    final consistency = TrainingConsistency.of(days, now: today, weeklyGoal: goal, weekStartDay: weekStartDay);
    final first = startOfPeriod(TrainingPeriod.week, today, weekStartDay: weekStartDay);
    final week = [for (var i = 0; i < 7; i++) DateTime(first.year, first.month, first.day + i)];
    final trained = [for (final day in week) ?days[day]];
    final missing = consistency.weeklyGoal - consistency.sessionsThisWeek;
    int sum(int Function(TrainingDay) of) => trained.fold(0, (total, day) => total + of(day));
    return AppCard(
      onTap: () => context.go('/statistics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('This Week', style: theme.textTheme.titleMedium)),
              if (consistency.currentStreak > 0) ...[
                Icon(Icons.local_fire_department_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 4),
                Text('${countOf(consistency.currentStreak, 'week')} in a row', style: theme.textTheme.labelMedium),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              for (final day in week)
                Expanded(
                  child: Semantics(
                    label: [
                      DateFormat.MMMMEEEEd().format(day),
                      if (kindsOf(days[day]) case final kinds when kinds.isNotEmpty)
                        kinds.map((k) => k.label).join(', ')
                      else if (day.isBefore(today))
                        'Rest day',
                    ].join(', '),
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          Text(
                            DateFormat.E().format(day).substring(0, 1),
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 6),
                          SizedBox.square(
                            dimension: 34,
                            child: TrainingDayCircle(date: day, kinds: kindsOf(days[day]), today: today),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MeterBar(
            value: consistency.week,
            color: missing <= 0 ? AppColors.success : null,
          ),
          const SizedBox(height: 6),
          Text(
            missing <= 0
                ? '${consistency.sessionsThisWeek} of ${consistency.weeklyGoal} sessions. Weekly goal reached.'
                : '${consistency.sessionsThisWeek} of ${consistency.weeklyGoal} sessions, $missing to go',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, value) in [
                ('Time', formatTrainingTime(sum((d) => d.seconds))),
                ('Volume', formatVolume(sum((d) => d.volumeGramReps), unit)),
                (
                  'Sets',
                  formatCount([
                    for (final s in sessions ?? const <TrainingSession>[])
                      if (!s.day.isBefore(first)) ...s.exercises,
                  ].fold(0, (total, e) => total + e.completedSets)),
                ),
              ])
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 2),
                        Text(value, style: AppTypography.metric(context, size: 16)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoutinesSection extends ConsumerWidget {
  const _RoutinesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final split = ref.watch(activeSplitProvider);
    final ofSplit = ref.watch(splitRoutinesProvider);
    final loaded = ref.watch(routinesProvider);
    final all = loaded.value ?? const <RoutineEntity>[];
    final shown = [...ofSplit, ...all.where((r) => !ofSplit.contains(r) && !r.isArchived)].take(3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: 'Quick Start Routines',
          actionLabel: 'All Routines',
          onAction: () => context.go('/workouts'),
        ),
        const SizedBox(height: AppSpacing.xs),
        AppGroup(
          children: [
            for (final r in shown)
              AppRow(
                title: r.name,
                subtitle: '${countOf(r.exerciseCount, 'exercise')} · ${countOf(r.setCount, 'set')}',
                onTap: () => context.push('/routines/${r.id}'),
                trailing: FilledButton.tonal(
                  onPressed: () => startWorkout(context, ref, routineId: r.id),
                  child: const Text('Start'),
                ),
              ),
            if (shown.isEmpty && loaded.hasValue)
              AppRow(
                icon: Icons.add_rounded,
                iconColor: scheme.primary,
                title: 'Create a Routine',
                subtitle: 'Save exercises and sets, and start them with one tap.',
                onTap: () => context.push('/routines/create'),
              ),
            AppRow(
              icon: Icons.calendar_view_week_rounded,
              title: split?.name ?? 'Choose a Workout Split',
              subtitle: split == null
                  ? 'A plan for the training days of your week.'
                  : 'Your split · ${countOf(split.trainingDayCount, 'training day')}',
              onTap: () => context.push('/splits'),
            ),
          ],
        ),
      ],
    );
  }
}

class _NutritionSection extends ConsumerWidget {
  const _NutritionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final day = ref.watch(dailyNutritionSummaryProvider(nutritionDateKey(ref.watch(todayProvider)))).value;
    final targets = day?.targets;
    final calories = day?.totalCaloriesKcal.round() ?? 0;
    final goal = targets?.caloriesKcal ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(
            title: 'Nutrition Today',
            actionLabel: 'Open',
            onAction: () => context.push('/nutrition'),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            onTap: () => context.push('/nutrition'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    text: formatCount(calories),
                    style: AppTypography.metric(context, size: 20),
                    children: [
                      TextSpan(
                        text: goal > 0 ? ' of ${formatCount(goal)} kcal' : ' kcal',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                MeterBar(value: goal > 0 ? min(1, calories / goal) : 0),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    for (final (i, (label, grams, target)) in [
                      ('Protein', day?.totalProteinGrams, targets?.proteinGrams),
                      ('Carbs', day?.totalCarbsGrams, targets?.carbsGrams),
                      ('Fat', day?.totalFatGrams, targets?.fatGrams),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: MergeSemantics(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label, style: theme.textTheme.bodySmall),
                              const SizedBox(height: 2),
                              Text.rich(
                                TextSpan(
                                  text: '${(grams ?? 0).round()}',
                                  style: AppTypography.metric(context, size: 15),
                                  children: [
                                    TextSpan(text: ' / ${(target ?? 0).round()} g', style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordsSection extends ConsumerWidget {
  const _RecordsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(personalRecordsProvider).value ?? const [];
    if (records.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(
            title: 'Recent Personal Records',
            actionLabel: 'Statistics',
            onAction: () => context.go('/statistics'),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
            child: RecordRows(
              records: records.take(3).toList(),
              units: ref.watch(trainingUnitsProvider),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentSection extends ConsumerWidget {
  const _RecentSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workouts = ref.watch(completedWorkoutsProvider);
    final activities = ref.watch(activityLogsProvider).value ?? const <ActivityLogEntity>[];
    final distance = ref.watch(userSettingsProvider.select((s) => s.value?.distanceUnit));
    if (workouts.hasError && !workouts.hasValue) {
      return AppErrorView(
        message: 'Your workouts could not be read.',
        onRetry: () => ref.invalidate(completedWorkoutsProvider),
      );
    }
    final entries = latestFirst(workouts.value ?? const [], activities).take(4).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: 'Recent Activity',
          actionLabel: 'History',
          onAction: () => context.go('/history'),
        ),
        const SizedBox(height: AppSpacing.xs),
        AppGroup(
          children: [
            for (final entry in entries)
              switch (entry) {
                final WorkoutEntity w => AppRow(
                  leading: const _KindTile(TrainingKind.gym),
                  title: w.name,
                  subtitle: factLine([
                    'Gym',
                    DateFormat.MMMd().add_jm().format(DateTime.fromMillisecondsSinceEpoch(w.startedAtMs)),
                  ]),
                  value: UnitConverter.formatDuration(w.durationSeconds),
                  onTap: () => unawaited(context.push('/history/${w.id}')),
                ),
                final ActivityLogEntity a => AppRow(
                  leading: ActivityPicture(a.type, size: 40),
                  title: a.name,
                  subtitle: factLine([a.kind.label, a.whenText, ?a.distanceText(distance)]),
                  value: UnitConverter.formatDuration(a.durationSeconds),
                  onTap: () => unawaited(context.push('/activities/${a.id}')),
                ),
                _ => const SizedBox.shrink(),
              },
          ],
        ),
      ],
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile(this.kind);

  final TrainingKind kind;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: kind.color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Icon(kind.icon, color: kind.color, size: 20),
  );
}
