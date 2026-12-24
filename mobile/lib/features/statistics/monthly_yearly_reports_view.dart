import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_statistics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

const _gap = SizedBox(height: AppSpacing.md);

/// Everything about the workouts of one month, next to the month before.
class MonthlyReportDashboardView extends StatelessWidget {
  const MonthlyReportDashboardView({
    super.key,
    required this.report,
    required this.weightUnit,
    required this.bodyModel,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onJumpToday,
    this.distanceUnit = DistanceUnit.km,
    this.weekStartDay = DateTime.sunday,
  });

  final MonthlyReportSummary report;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final String bodyModel;
  final int weekStartDay;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onJumpToday;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = DateTime(report.year, report.month);
    final isCurrent = month.year == now.year && month.month == now.month;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final passed = isCurrent ? now.day : days;
    final trained = report.activeDays.toSet();
    double? change(num value, num before) => changeInPercent(value, before);

    Map<int, int> perDay(List<AnalyticsTimePoint> series) {
      final result = <int, int>{};
      for (final p in series) {
        final day = DateTime.fromMillisecondsSinceEpoch(p.timestampMs, isUtc: true).toLocal().day;
        result[day] = (result[day] ?? 0) + p.value;
      }
      return result;
    }

    final volume = perDay(report.volumeSeries);
    final sets = perDay(report.setsSeries);
    final reps = perDay(report.repsSeries);
    return _ReportList(
      children: [
        _ReportHeader(
          title: DateFormat.yMMMM().format(month),
          note: 'Workouts on ${trained.length} of ${countOf(passed, 'day')}${isCurrent ? ' so far' : ''}',
          compared: report.previousMonthWorkouts == 0
              ? null
              : StatsPeriod.of(
                  StatsRange.month,
                  now: now,
                  back: (now.year - month.year) * 12 + now.month - month.month,
                ).before(now),
          onPrevious: onPrevMonth,
          onNext: isCurrent ? null : onNextMonth,
          onToday: isCurrent ? null : onJumpToday,
        ),
        const SizedBox(height: AppSpacing.xs),
        _TotalsCard(
          tiles: [
            StatTile(
              label: 'Workouts',
              value: formatCount(report.workoutsCompleted),
              change: change(report.workoutsCompleted, report.previousMonthWorkouts),
            ),
            StatTile(label: 'Total duration', value: formatTrainingTime(report.totalDurationSeconds)),
            StatTile(
              label: 'Volume',
              value: formatVolume(report.totalVolumeGramReps, weightUnit),
              change: change(report.totalVolumeGramReps, report.previousMonthVolumeGramReps),
            ),
            StatTile(
              label: 'Personal records',
              value: formatCount(report.prCount),
              change: change(report.prCount, report.previousMonthPrCount),
            ),
            StatTile(
              label: 'Completed sets',
              value: formatCount(report.completedSets),
              change: change(report.completedSets, report.previousMonthSets),
            ),
            StatTile(
              label: 'Repetitions',
              value: formatCount(report.totalReps),
              change: change(report.totalReps, report.previousMonthReps),
            ),
          ],
        ),
        _gap,
        ActivityPeriodSection.month(report.year, report.month),
        if (report.workoutsCompleted > 0) ...[
          _ReportChart(
            key: ValueKey((report.year, report.month)),
            title: 'per day',
            metrics: {
              if (report.totalVolumeGramReps > 0) _Metric.volume: [for (var d = 1; d <= days; d++) volume[d] ?? 0],
              _Metric.sets: [for (var d = 1; d <= days; d++) sets[d] ?? 0],
              if (report.totalReps > 0) _Metric.reps: [for (var d = 1; d <= days; d++) reps[d] ?? 0],
            },
            labels: [for (var d = 1; d <= days; d++) '$d'],
            names: [
              for (var d = 1; d <= days; d++) formatDay(DateTime(month.year, month.month, d), now: now),
            ],
            weightUnit: weightUnit,
          ),
          _gap,
        ],
        _CalendarCard(month: month, trained: trained, now: now, weekStartDay: weekStartDay),
        ..._details(
          bodyModel: bodyModel,
          muscles: report.muscleDistribution,
          anatomy: report.anatomyProfile,
          stats: (subKey, slug) => report.subMuscleStats[subKey] ?? report.parentMuscleStats[slug],
          records: report.recentRecords,
          exercises: report.topExercises,
          units: (weight: weightUnit, distance: distanceUnit),
        ),
      ],
    );
  }
}

/// Everything about the workouts of one year, next to the year before.
class YearlyReportDashboardView extends StatelessWidget {
  const YearlyReportDashboardView({
    super.key,
    required this.yearly,
    required this.weightUnit,
    required this.bodyModel,
    required this.onPrevYear,
    required this.onNextYear,
    this.distanceUnit = DistanceUnit.km,
  });

  final YearlyReportSummary yearly;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final String bodyModel;
  final VoidCallback onPrevYear;
  final VoidCallback onNextYear;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = yearly.monthlyBreakdown;
    final best = yearly.mostProductiveMonth;
    return _ReportList(
      children: [
        _ReportHeader(
          title: '${yearly.year}',
          note: [
            'Workouts on ${countOf(yearly.activeDaysCount, 'day')}',
            if (best != null) 'most in ${DateFormat.MMMM().format(DateTime(yearly.year, best))}',
          ].join(' · '),
          compared: yearly.previousYearWorkouts == 0
              ? null
              : StatsPeriod.of(StatsRange.year, now: now, back: now.year - yearly.year).before(now),
          onPrevious: onPrevYear,
          onNext: yearly.year >= now.year ? null : onNextYear,
        ),
        const SizedBox(height: AppSpacing.xs),
        _TotalsCard(
          tiles: [
            StatTile(
              label: 'Workouts',
              value: formatCount(yearly.totalWorkouts),
              change: changeInPercent(yearly.totalWorkouts, yearly.previousYearWorkouts),
            ),
            StatTile(label: 'Total duration', value: formatTrainingTime(yearly.totalDurationSeconds)),
            StatTile(
              label: 'Volume',
              value: formatVolume(yearly.totalVolumeGramReps, weightUnit),
              change: changeInPercent(yearly.totalVolumeGramReps, yearly.previousYearVolumeGramReps),
            ),
            StatTile(label: 'Personal records', value: formatCount(yearly.prCount)),
            StatTile(
              label: 'Completed sets',
              value: formatCount(yearly.totalCompletedSets),
              note: countOf(yearly.totalReps, 'rep'),
            ),
            StatTile(label: 'Longest streak', value: countOf(yearly.longestWeeklyStreak, 'week')),
          ],
        ),
        _gap,
        ActivityPeriodSection.year(yearly.year),
        if (yearly.totalWorkouts > 0)
          _ReportChart(
            key: ValueKey(yearly.year),
            title: 'per month',
            metrics: {
              if (yearly.totalVolumeGramReps > 0) _Metric.volume: [for (final m in months) m.volumeGramReps],
              _Metric.workouts: [for (final m in months) m.workouts],
              _Metric.sets: [for (final m in months) m.completedSets],
            },
            labels: [for (final m in months) DateFormat.MMM().format(DateTime(yearly.year, m.month))],
            names: [for (final m in months) DateFormat.MMMM().format(DateTime(yearly.year, m.month))],
            weightUnit: weightUnit,
          ),
        ..._details(
          bodyModel: bodyModel,
          muscles: yearly.muscleDistribution,
          anatomy: yearly.anatomyProfile,
          stats: (subKey, slug) => yearly.subMuscleStats[subKey] ?? yearly.parentMuscleStats[slug],
          records: yearly.recentRecords,
          exercises: yearly.topExercises,
          units: (weight: weightUnit, distance: distanceUnit),
        ),
      ],
    );
  }
}

/// Muscles, records and exercises, the same for a month and a year.
List<Widget> _details({
  required String bodyModel,
  required List<MuscleDistributionEntry> muscles,
  required WorkoutAnatomyProfile anatomy,
  required AnatomyMuscleStats? Function(String subKey, String parentSlug) stats,
  required List<RecentPersonalRecord> records,
  required List<TopExerciseStat> exercises,
  required TrainingUnits units,
}) => [
  if (muscles.isNotEmpty) ...[
    _gap,
    _MusclesCard(bodyModel: bodyModel, muscles: muscles, anatomy: anatomy, stats: stats, unit: units.weight),
  ],
  if (records.isNotEmpty) ...[
    _gap,
    AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Latest Records', icon: Icons.emoji_events_rounded, color: AppColors.gold),
          RecordRows(records: records.take(6).toList(), units: units),
        ],
      ),
    ),
  ],
  if (exercises.isNotEmpty) ...[
    _gap,
    AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Most Frequent Exercises'),
          for (final (i, e) in exercises.take(10).indexed) ...[
            if (i > 0) const Divider(),
            _ExerciseRow(exercise: e, units: units),
          ],
        ],
      ),
    ),
  ],
];

class _ReportList extends StatelessWidget {
  const _ReportList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
      return ListView(padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl), children: children);
    },
  );
}

class _ReportHeader extends StatelessWidget {
  const _ReportHeader({
    required this.title,
    required this.note,
    required this.compared,
    required this.onPrevious,
    required this.onNext,
    this.onToday,
  });

  final String title;
  final String note;

  /// What the changes are measured against.
  final StatsPeriod? compared;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(tooltip: 'Earlier', icon: const Icon(Icons.chevron_left_rounded), onPressed: onPrevious),
        Expanded(
          child: InkWell(
            onTap: onToday,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                  Text(note, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                  if (compared case final before?)
                    Text(
                      'Compared with ${formatDays(before.start, before.lastDay)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        ),
        IconButton(tooltip: 'Later', icon: const Icon(Icons.chevron_right_rounded), onPressed: onNext),
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.tiles});

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: StatGrid(columns: box.maxWidth >= 620 ? 3 : 2, tiles: tiles),
    ),
  );
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, {this.icon, this.color});

  final String title;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: AppSpacing.xs)],
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      ],
    ),
  );
}

enum _Metric {
  volume('Volume'),
  workouts('Workouts'),
  sets('Sets'),
  reps('Reps');

  const _Metric(this.label);

  final String label;
}

class _ReportChart extends StatefulWidget {
  const _ReportChart({
    super.key,
    required this.title,
    required this.metrics,
    required this.labels,
    required this.names,
    required this.weightUnit,
  });

  /// "per day" or "per month"
  final String title;
  final Map<_Metric, List<int>> metrics;
  final List<String> labels;

  /// What each column stands for.
  final List<String> names;
  final WeightUnit weightUnit;

  @override
  State<_ReportChart> createState() => _ReportChartState();
}

class _ReportChartState extends State<_ReportChart> {
  late _Metric _metric = widget.metrics.keys.first;
  int? _selected;

  String _text(int value) => switch (_metric) {
    _Metric.volume => formatVolume(value, widget.weightUnit),
    _Metric.workouts => countOf(value, 'workout'),
    _Metric.sets => countOf(value, 'set'),
    _Metric.reps => countOf(value, 'rep'),
  };

  @override
  Widget build(BuildContext context) {
    final metric = widget.metrics.containsKey(_metric) ? _metric : widget.metrics.keys.first;
    final values = widget.metrics[metric]!;
    final numbers = [
      for (final v in values)
        metric == _Metric.volume ? UnitConverter.gramsToWeight(v, widget.weightUnit) : v.toDouble(),
    ];
    final top = max(1.0, numbers.reduce(max));
    final step = metric == _Metric.volume ? axisStep(top) : max(1.0, axisStep(top));
    return StatsChartCard(
      title: '${metric.label} ${widget.title}',
      choice: AppSegments<_Metric>(
        height: 38,
        options: [for (final m in widget.metrics.keys) (m, m.label)],
        selected: metric,
        onChanged: (m) => setState(() => _metric = m),
      ),
      value: _text(_selected == null ? values.reduce((a, b) => a + b) : values[_selected!]),
      caption: _selected == null ? 'In total' : widget.names[_selected!],
      chart: ColumnChart(
        columns: [for (final v in numbers) [v]],
        colors: const [AppColors.gym],
        labels: widget.labels,
        semantics: [
          for (final (i, v) in values.indexed)
            if (v > 0) '${widget.names[i]}: ${_text(v)}',
        ],
        step: step,
        axisLabel: axisNumbers((top / step).ceil() * step),
        selected: _selected,
        onSelected: (i) => setState(() => _selected = i == _selected ? null : i),
      ),
    );
  }
}

/// The days of the month with a workout.
class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.trained,
    required this.now,
    required this.weekStartDay,
  });

  final DateTime month;
  final Set<int> trained;
  final DateTime now;
  final int weekStartDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final before = (month.weekday - weekStartDay + 7) % 7;
    final today = dayOf(now);
    Widget cell(int day) {
      final date = DateTime(month.year, month.month, day);
      final isTrained = trained.contains(day);
      return Semantics(
        label: '${DateFormat.MMMMd().format(date)}${isTrained ? ', workout' : ''}',
        child: ExcludeSemantics(
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isTrained ? AppColors.gym : null,
              borderRadius: BorderRadius.circular(AppRadius.xs),
              border: date == today ? Border.all(color: scheme.onSurfaceVariant) : null,
            ),
            child: Text(
              '$day',
              style: theme.textTheme.labelMedium!.copyWith(
                letterSpacing: 0,
                fontWeight: isTrained ? FontWeight.w800 : FontWeight.w500,
                color: isTrained
                    ? Colors.white
                    : date.isAfter(today)
                    ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
                    : scheme.onSurfaceVariant,
                fontFeatures: AppTypography.tabular,
              ),
            ),
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Workout Days'),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Column(
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: ExcludeSemantics(
                          child: Text(
                            // Any week will do; this one begins on a Monday.
                            DateFormat.E().format(DateTime(2024, 1, 1 + (weekStartDay - 1 + i) % 7)),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: theme.textTheme.labelSmall!.copyWith(letterSpacing: 0),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (var first = 1 - before; first <= days; first += 7)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SizedBox(
                      height: 34,
                      child: Row(
                        children: [
                          for (var day = first; day < first + 7; day++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: day < 1 || day > days ? null : cell(day),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MusclesCard extends StatelessWidget {
  const _MusclesCard({
    required this.bodyModel,
    required this.muscles,
    required this.anatomy,
    required this.stats,
    required this.unit,
  });

  final String bodyModel;
  final List<MuscleDistributionEntry> muscles;
  final WorkoutAnatomyProfile anatomy;
  final AnatomyMuscleStats? Function(String subKey, String parentSlug) stats;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final setCounts = {for (final m in muscles) m.muscleSlug: m.setCount};
    final byVolume = muscles.any((m) => m.volumeGramReps > 0);
    final sorted = muscles.toList()
      ..sort((a, b) => byVolume ? b.volumeGramReps.compareTo(a.volumeGramReps) : b.setCount.compareTo(a.setCount));
    int amount(MuscleDistributionEntry m) => byVolume ? m.volumeGramReps : m.setCount;
    final all = sorted.fold(0, (sum, m) => sum + amount(m));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Muscles'),
          AnatomicalBodyMap(
            bodyModel: bodyModel,
            profile: anatomy,
            weightUnit: unit,
            statsLookup: stats,
            height: 290,
            onOpen3DViewModal: (slug, preset) => showRotatable3DMuscleModal(
              context,
              bodyModel: bodyModel,
              anatomyProfile: anatomy,
              muscleIntensity: anatomy.parentScores,
              muscleSetCounts: setCounts,
              exercises: const [],
              weightUnit: unit,
              initialSelectedSlug: slug,
              initialViewPreset: preset,
              statsLookup: stats,
            ),
          ),
          _gap,
          for (final m in sorted.take(8))
            if (amount(m) > 0)
              MuscleShareRow(
                name: m.muscleName,
                amount: byVolume
                    ? '${formatVolume(m.volumeGramReps, unit)} · ${countOf(m.setCount, 'set')}'
                    : countOf(m.setCount, 'set'),
                share: amount(m) / all,
                most: amount(sorted.first) / all,
              ),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise, required this.units});

  final TopExerciseStat exercise;
  final TrainingUnits units;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = exercise;
    final best = e.exerciseType == ExerciseType.duration
        ? formatHold(e.bestDurationSeconds ?? e.totalDurationSeconds)
        : e.bestExternalLoadGrams > 0
        ? UnitConverter.formatWeight(e.bestExternalLoadGrams, units.weight)
        : null;
    return InkWell(
      onTap: () => unawaited(context.push('/exercises/${e.exerciseId}')),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.exerciseName, style: theme.textTheme.titleSmall),
                  Text(
                    [
                      countOf(e.workoutCount, 'workout'),
                      countOf(e.setCount, 'set'),
                      if (best != null) 'best $best',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              e.totalVolumeGramReps > 0 ? formatVolume(e.totalVolumeGramReps, units.weight) : countOf(e.totalReps, 'rep'),
              style: AppTypography.metric(context, size: 14),
            ),
          ],
        ),
      ),
    );
  }
}
