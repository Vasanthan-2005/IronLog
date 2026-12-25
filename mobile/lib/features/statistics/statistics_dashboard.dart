import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/muscle_activation_panel.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/energy_estimate.dart';
import 'package:ironlog/domain/services/training_insights.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/statistics/statistics_charts.dart';
import 'package:ironlog/features/statistics/statistics_period.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

const _gap = SizedBox(height: AppSpacing.md);

/// The training of a day, a week or a month: the muscles first, then the numbers, the charts and
/// what they mean.
class StatisticsDashboard extends ConsumerWidget {
  const StatisticsDashboard({super.key, required this.scope, required this.onChanged});

  final StatisticsScope scope;
  final ValueChanged<StatisticsScope> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(trainingSessionsProvider);
    final sessions = loaded.value;
    if (sessions == null) {
      return loaded.hasError
          ? AppErrorView(
              message: 'Your statistics could not be worked out.',
              onRetry: () => ref.invalidate(trainingSessionsProvider),
            )
          : const AppLoadingIndicator();
    }
    final activities = ref.watch(activityLogsProvider).value ?? const <ActivityLogEntity>[];
    if (sessions.isEmpty && activities.isEmpty) {
      return AppEmptyState(
        icon: Icons.insights_rounded,
        title: 'No Training Yet',
        message: 'Finish a workout or log cardio. Your muscles, your progress and your records appear here.',
        actionLabel: 'Start a Workout',
        onAction: () => context.go('/workouts'),
      );
    }

    final settings = ref.watch(userSettingsProvider).value;
    final units = ref.watch(trainingUnitsProvider);
    final weeklyGoal = ref.watch(userProfileProvider.select((p) => p.value?.weeklyWorkoutGoal)) ?? 4;
    final muscles = ref.watch(muscleGroupsProvider).value ?? const <MuscleGroupEntity>[];
    final weekStartDay = settings?.weekStartDay ?? DateTime.sunday;
    final now = ref.watch(todayProvider);
    final period = scope.period(now: now, weekStartDay: weekStartDay);
    final isDay = scope.range == StatsRange.today;
    final isMonth = scope.range == StatsRange.month;

    TrainingReport reportOf(StatsPeriod period) => TrainingReport.of(
      sessions: sessions,
      activities: activities,
      period: period,
      now: now,
      weeklyGoal: weeklyGoal,
    );
    final report = reportOf(period);
    final within = sessions.where((s) => period.contains(s.day)).toList();
    final days = trainingDays(sessions, activities);
    // A single day is no chart: it is shown among the days of its week.
    final week = StatsPeriod.of(StatsRange.week, now: period.start, weekStartDay: weekStartDay);
    final charted = isDay ? reportOf(week) : report;
    // Nothing was done today yet: then the week is told in words instead of zeros.
    final start = isDay && report.sessions > 0 ? daysBetween(week.start, period.start) : null;
    final until = period.elapsedEnd(now);
    final longer = isMonth ? 26 : 12;
    final before = isDay ? null : period.before(now, since: days.keys.reduce((a, b) => a.isBefore(b) ? a : b));
    final weeks = sessionsPerWeek(
      days,
      last: DateTime(until.year, until.month, until.day - 1),
      count: isMonth ? 12 : 8,
      weekStartDay: weekStartDay,
    );

    return LayoutBuilder(
      builder: (context, box) {
        final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
        return ListView(
          key: PageStorageKey('statistics-${scope.range.name}'),
          padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xl),
          children: [
            StatisticsPeriodHeader(
              scope: scope,
              period: period,
              now: now,
              onChanged: onChanged,
              compared: !isDay && report.before != null && report.before!.workouts > 0,
            ),
            const SizedBox(height: AppSpacing.xs),
            _MusclesCard(sessions: within, period: period, now: now, first: sessions.firstOrNull?.day),
            _gap,
            if (report.sessions == 0)
              _NothingHere(period: period, now: now)
            else
              _NumbersCard(
                report: report,
                activities: activities.where((a) => period.contains(a.day)).toList(),
                sessions: within,
                goal: goalOf(period, days, now: now, weeklyGoal: weeklyGoal),
                now: now,
                unit: units.weight,
                wide: box.maxWidth >= 700,
              ),
            if (charted.totals.volumeGramReps > 0) ...[
              _gap,
              VolumeCard(
                report: charted,
                now: now,
                unit: units.weight,
                start: report.totals.volumeGramReps > 0 ? start : null,
              ),
            ],
            if (charted.sessions > 0) ...[
              _gap,
              FrequencyCard(
                // How often is a matter of weeks in a month, and of days in a week.
                report: isMonth ? reportOf(period.by(StatsStep.week)) : charted,
                now: now,
                start: start,
              ),
            ],
            if (within.any((s) => s.exercises.isNotEmpty)) ...[
              _gap,
              MuscleDistributionCard(
                sessions: within,
                before: before == null ? const [] : sessions.where((s) => before.contains(s.day)).toList(),
                muscles: muscles,
                unit: units.weight,
              ),
            ],
            if (sessions.isNotEmpty) ...[
              _gap,
              StrengthCard(
                sessions: sessions,
                until: until,
                weeks: longer,
                now: now,
                unit: units.weight,
                onOpenAll: () => unawaited(context.push('/statistics/exercises')),
              ),
            ],
            if (weeks.isNotEmpty) ...[
              _gap,
              WeeklyConsistencyCard(
                weeks: weeks,
                now: now,
                consistency: TrainingConsistency.of(
                  days,
                  now: now,
                  weeklyGoal: weeklyGoal,
                  weekStartDay: weekStartDay,
                ),
              ),
            ],
            BodyWeightCard(
              until: until,
              weeks: longer,
              now: now,
              unit: units.weight,
              padding: const EdgeInsets.only(top: AppSpacing.md),
            ),
            if (sessions.isNotEmpty) ...[
              _gap,
              _InsightsCard(
                insights: TrainingInsights.of(sessions, days: days, until: until),
                shares: exerciseShares(within),
                period: period,
                now: now,
              ),
              _gap,
              RecordsCard(period: period, units: units),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              title: 'More statistics',
              indent: 50,
              children: [
                AppRow(
                  icon: Icons.fitness_center_rounded,
                  title: 'All Exercises',
                  subtitle: 'Progress and best sets of every exercise',
                  onTap: () => context.push('/statistics/exercises'),
                ),
                AppRow(
                  icon: Icons.directions_run_rounded,
                  title: 'Cardio and Sports',
                  subtitle: 'Time, distance and pace',
                  onTap: () => context.push('/statistics/activities'),
                ),
                AppRow(
                  icon: Icons.calendar_month_rounded,
                  title: 'Monthly and Yearly Reports',
                  subtitle: 'Your training of a month or a year at a glance',
                  onTap: () => context.push('/statistics/reports'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The body from the front and from the back with the muscles that were trained. A tap on a
/// muscle tells what trained it.
class _MusclesCard extends ConsumerStatefulWidget {
  const _MusclesCard({required this.sessions, required this.period, required this.now, required this.first});

  final List<TrainingSession> sessions;
  final StatsPeriod period;
  final DateTime now;

  /// The first workout ever.
  final DateTime? first;

  @override
  ConsumerState<_MusclesCard> createState() => _MusclesCardState();
}

class _MusclesCardState extends ConsumerState<_MusclesCard> {
  /// Kept when the period changes, to compare a muscle over time.
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final _MusclesCard(:period, :now, :first) = widget;
    final from = first != null && first.isAfter(period.start) ? first : period.start;
    final profile = muscleActivation(
      widget.sessions,
      weeks: period.range == StatsRange.today ? null : max(1, daysBetween(from, period.elapsedEnd(now)) / 7),
    );
    final bodyModel =
        ref.watch(userProfileProvider.select((p) => p.value?.gender.dbValue)) ??
        ref.watch(userSettingsProvider.select((s) => s.value?.bodyModel.dbValue)) ??
        'male';
    final weightUnit = ref.watch(trainingUnitsProvider).weight;
    final selected = _selected;
    final map = AnatomicalBodyMap(
      bodyModel: bodyModel,
      profile: profile,
      weightUnit: weightUnit,
      periodLabel: periodTitle(period, now),
      height: 420,
      showMostTrained: true,
      selectedSubKey: selected,
      onSubMuscleSelected: (muscle) => setState(() => _selected = muscle == selected ? null : muscle),
    );
    final details = AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: selected == null
          ? const SizedBox(width: double.infinity)
          : MuscleActivationPanel(
              subKey: selected,
              score: profile.subMuscleScores[selected] ?? 0,
              profile: profile,
              periodLabel: periodTitle(period, now),
              weightUnit: weightUnit,
              isOnMap: true,
              onClose: () => setState(() => _selected = null),
            ),
    );
    const legend = MuscleLevelLegend(isOnMap: true);
    final note = Text(muscleEstimateNote, textAlign: TextAlign.center, style: theme.textTheme.bodySmall);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Muscle activation', style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            profile.isEmpty ? 'No muscles trained in this time.' : 'Tap a muscle to see what trained it.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 640
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: map),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            legend,
                            const SizedBox(height: AppSpacing.sm),
                            if (selected == null) note else details,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      map,
                      legend,
                      const SizedBox(height: AppSpacing.sm),
                      details,
                      if (selected == null) note,
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _NothingHere extends StatelessWidget {
  const _NothingHere({required this.period, required this.now});

  final StatsPeriod period;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final isNow = period.contains(dayOf(now));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isNow ? 'Nothing logged ${periodTitle(period, now).toLowerCase()} yet' : 'Nothing logged in these days',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (isNow) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(label: 'Start a Workout', onPressed: () => context.go('/workouts')),
          ],
        ],
      ),
    );
  }
}

class _NumbersCard extends ConsumerWidget {
  const _NumbersCard({
    required this.report,
    required this.sessions,
    required this.activities,
    required this.goal,
    required this.now,
    required this.unit,
    required this.wide,
  });

  final TrainingReport report;
  final List<TrainingSession> sessions;
  final List<ActivityLogEntity> activities;
  final ({int done, int goal}) goal;
  final DateTime now;
  final WeightUnit unit;
  final bool wide;

  /// The last weight before a day, or the first one after it.
  static int? _weightOn(DateTime day, List<({DateTime day, int grams})> weights, int? fallback) {
    int? result;
    for (final w in weights) {
      if (w.day.isAfter(day) && result != null) break;
      result = w.grams;
    }
    return result ?? fallback;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = report.totals;
    // Yesterday says nothing about today.
    final before = report.period.range == StatsRange.today ? null : report.before;
    double? change(num Function(StrengthTotals t) of) =>
        before == null || before.workouts == 0 ? null : changeInPercent(of(totals), of(before));
    final others = TrainingAmount.of(activities);
    final profileWeight = ref.watch(userProfileProvider.select((p) => p.value?.currentWeightGrams));
    final weights = [
      for (final m in ref.watch(bodyMeasurementsProvider).value ?? const <BodyMeasurementEntity>[])
        if (m.bodyWeightGrams case final grams? when grams > 0)
          (day: dayOf(DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal()), grams: grams),
    ]..sort((a, b) => a.day.compareTo(b.day));
    final kcal = EnergyEstimate.total(
      sessions: sessions,
      activities: activities,
      bodyWeightOn: (day) => _weightOn(day, weights, profileWeight),
    );
    final records = [
      for (final r in ref.watch(personalRecordsProvider).value ?? const [])
        if (report.period.contains(RecordRows.dayOfRecord(r))) r,
    ];
    final recordExercises = {for (final r in records) r.exerciseId}.length;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: StatGrid(
        columns: wide ? 4 : 2,
        tiles: [
          StatTile(
            label: 'Workouts',
            value: formatCount(totals.workouts),
            change: change((t) => t.workouts),
            note: others.sessions == 0 ? null : 'and ${others.sessions} cardio or sports',
          ),
          StatTile(
            label: 'Duration',
            value: formatTrainingTime(totals.seconds),
            change: change((t) => t.seconds),
            note: others.seconds == 0 ? null : 'and ${formatTrainingTime(others.seconds)} cardio or sports',
          ),
          StatTile(label: 'Sets', value: formatCount(totals.completedSets), change: change((t) => t.completedSets)),
          StatTile(label: 'Reps', value: formatCount(totals.reps), change: change((t) => t.reps)),
          StatTile(
            label: 'Volume',
            value: formatVolume(totals.volumeGramReps, unit),
            change: change((t) => t.volumeGramReps),
          ),
          StatTile(
            label: 'Calories burned',
            value: kcal == null ? '–' : 'about ${formatCount(kcal)}',
            note: kcal == null ? 'add your weight in the profile' : 'estimated from time and weight',
          ),
          StatTile(
            label: 'Consistency',
            value: '${min(100, (goal.done / goal.goal * 100).round())}%',
            note: [
              '${goal.done} of ${countOf(goal.goal, 'session')}',
              if (report.period.range == StatsRange.today)
                'this week'
              else if (report.period.range == StatsRange.month && report.period.isRunning(now))
                'by today',
            ].join(' '),
          ),
          StatTile(
            label: 'Personal records',
            value: formatCount(records.length),
            note: records.isEmpty ? null : 'in ${countOf(recordExercises, 'exercise')}',
          ),
        ],
      ),
    );
  }
}

/// The numbers in words.
class _InsightsCard extends StatelessWidget {
  const _InsightsCard({required this.insights, required this.shares, required this.period, required this.now});

  final TrainingInsights insights;

  /// Of the chosen period.
  final List<ExerciseShare> shares;
  final StatsPeriod period;
  final DateTime now;

  static String _percent(double change) {
    final percent = (change * 100).round();
    return percent == 0 ? '±0%' : '${percent > 0 ? '+' : '−'}${percent.abs()}%';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final up = insights.up.toList(), down = insights.down.toList(), all = insights.trends.length;
    final number = NumberFormat('0.#');
    final before = insights.sessionsPerWeekBefore;
    final more = before == null ? 0.0 : insights.sessionsPerWeek - before;
    final sessions = '${number.format(insights.sessionsPerWeek)} sessions a week';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your progress', style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            'The last ${TrainingInsights.weeks} weeks compared with the ${TrainingInsights.weeks} before.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          _Insight(
            icon: up.length * 2 >= all && all > 0 ? _Sign.up : (up.isEmpty && all > 0 ? _Sign.attention : _Sign.even),
            title: all == 0
                ? 'Progressive overload'
                : up.length * 2 >= all
                ? 'Progressive overload: on track'
                : up.isEmpty
                ? 'Progressive overload: not right now'
                : 'Progressive overload: in some exercises',
            text: all == 0
                ? 'Repeat your exercises for a few weeks to see whether you lift more.'
                : [
                    '${up.length} of ${countOf(all, 'exercise')} got stronger.',
                    if (up.isNotEmpty) 'Most of all ${up.first.name} (${_percent(up.first.change)}).',
                    if (down.isNotEmpty) 'Weaker: ${down.last.name} (${_percent(down.last.change)}).',
                  ].join(' '),
          ),
          if (all > 0)
            _Insight(
              icon: insights.improving.isEmpty ? _Sign.even : _Sign.up,
              title: 'Improving muscles',
              text: insights.improving.isEmpty
                  ? 'No muscle group got clearly stronger in this time.'
                  : insights.improving.take(4).map((m) => '${m.name} ${_percent(m.change)}').join(', '),
            ),
          if (insights.hasHabit)
            _Insight(
              icon: insights.neglected.isEmpty ? _Sign.up : _Sign.attention,
              title: insights.neglected.isEmpty ? 'No neglected muscles' : 'Neglected muscles',
              text: insights.neglected.isEmpty
                  ? 'Every muscle group got at least ${number.format(TrainingInsights.fewSets)} hard sets a week.'
                  : [
                      insights.neglected
                          .take(4)
                          .map(
                            (m) => m.hardSetsPerWeek < 0.25
                                ? '${m.name}: hardly trained'
                                : '${m.name}: ${number.format(m.hardSetsPerWeek)} hard sets a week',
                          )
                          .join(', '),
                      if (insights.neglected.length > 4) 'and ${insights.neglected.length - 4} more',
                    ].join(' '),
            ),
          _Insight(
            icon: more >= 0.25 ? _Sign.up : (more <= -0.25 ? _Sign.attention : _Sign.even),
            title: before == null
                ? 'Consistency'
                : more >= 0.25
                ? 'More consistent'
                : more <= -0.25
                ? 'Less consistent'
                : 'Just as consistent',
            text: before == null ? '$sessions so far.' : '$sessions, ${number.format(before)} before.',
          ),
          if (shares.isNotEmpty)
            _Insight(
              icon: _Sign.most,
              title: 'What you trained most',
              text:
                  '${shares.take(3).map((s) => '${s.name} ${(s.share * 100).round()}%').join(', ')} '
                  'of your hard sets (${periodTitle(period, now)}).',
            ),
        ],
      ),
    );
  }
}

enum _Sign {
  up(Icons.trending_up_rounded),
  even(Icons.trending_flat_rounded),
  attention(Icons.priority_high_rounded),
  most(Icons.star_outline_rounded);

  const _Sign(this.icon);
  final IconData icon;

  Color? get color => switch (this) {
    up => AppColors.success,
    attention => AppColors.warning,
    _ => null,
  };
}

class _Insight extends StatelessWidget {
  const _Insight({required this.icon, required this.title, required this.text});

  final _Sign icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = icon.color ?? theme.colorScheme.onSurfaceVariant;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(icon.icon, size: 18, color: color),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 1),
                  Text(text, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RecordsCard extends ConsumerStatefulWidget {
  const RecordsCard({super.key, required this.period, required this.units});

  final StatsPeriod period;
  final TrainingUnits units;

  @override
  ConsumerState<RecordsCard> createState() => _RecordsCardState();
}

class _RecordsCardState extends ConsumerState<RecordsCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loaded = ref.watch(personalRecordsProvider).value;
    if (loaded == null) return const SizedBox.shrink();
    final records = [
      for (final r in loaded)
        if (widget.period.contains(RecordRows.dayOfRecord(r))) r,
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.gold),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text('New personal records', style: theme.textTheme.titleMedium)),
              if (records.isNotEmpty) Text('${records.length}', style: AppTypography.metric(context, size: 18)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (records.isEmpty)
            Text('No new records in this time.', style: theme.textTheme.bodySmall),
          RecordRows(records: _showAll ? records : records.take(3).toList(), units: widget.units),
          if (records.length > 3)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(_showAll ? 'Show fewer' : 'Show all ${records.length}'),
              ),
            ),
        ],
      ),
    );
  }
}
