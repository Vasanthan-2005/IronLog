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
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/training_consistency_view.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/statistics/statistics_period.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

const _gap = SizedBox(height: AppSpacing.md);

/// The training of a period: how much, how regularly, which muscles and which records.
class StatisticsOverview extends ConsumerWidget {
  const StatisticsOverview({super.key, required this.scope, required this.onChanged});

  final StatisticsScope scope;
  final ValueChanged<StatisticsScope> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(trainingSessionsProvider);
    final activities = ref.watch(activityLogsProvider).value;
    final settings = ref.watch(userSettingsProvider).value;
    final weeklyGoal = ref.watch(userProfileProvider.select((p) => p.value?.weeklyWorkoutGoal)) ?? 4;
    final muscles = ref.watch(muscleGroupsProvider).value ?? const <MuscleGroupEntity>[];
    final all = loaded.value;
    if (all == null) {
      return loaded.hasError
          ? AppErrorView(
              message: 'Your statistics could not be worked out.',
              onRetry: () => ref.invalidate(trainingSessionsProvider),
            )
          : const AppLoadingIndicator();
    }
    final others = activities ?? const <ActivityLogEntity>[];
    if (all.isEmpty && others.isEmpty) {
      return AppEmptyState(
        icon: Icons.insights_rounded,
        title: 'No Training Yet',
        message: 'Finish a workout or log cardio. Your progress, your records and how regularly you train appear here.',
        actionLabel: 'Start a Workout',
        onAction: () => context.go('/workouts'),
      );
    }

    final now = ref.watch(todayProvider);
    final weekStartDay = settings?.weekStartDay ?? DateTime.sunday;
    final unit = settings?.weightUnit ?? WeightUnit.kg;
    final first = [
      if (all.isNotEmpty) all.first.day,
      for (final a in others) a.day,
    ].reduce((a, b) => a.isBefore(b) ? a : b);
    final period = scope.period(now: now, weekStartDay: weekStartDay, first: first);
    final sessions = scope.apply(all);
    final report = TrainingReport.of(
      sessions: sessions,
      // Cardio and sports have neither muscles nor equipment.
      activities: scope.hasFilter ? const [] : others,
      period: period,
      now: now,
      weeklyGoal: weeklyGoal,
    );
    final within = sessions.where((s) => period.contains(s.day)).toList();
    final days = trainingDays(all, others);
    final hasBefore = report.before != null && report.before!.workouts > 0;

    return LayoutBuilder(
      builder: (context, box) {
        final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
        return ListView(
          key: const PageStorageKey('statistics-overview'),
          padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl),
          children: [
            StatisticsPeriodHeader(
              scope: scope,
              period: period,
              now: now,
              onChanged: onChanged,
              compared: hasBefore,
            ),
            if (scope.hasFilter) _ActiveFilter(scope: scope, muscles: muscles, onChanged: onChanged),
            const SizedBox(height: AppSpacing.xs),
            if (report.sessions == 0)
              _NothingHere(scope: scope, onChanged: onChanged)
            else
              _TotalsCard(report: report, muscles: muscles, unit: unit, wide: box.maxWidth >= 700),
            _gap,
            _ConsistencyCard(
              consistency: TrainingConsistency.of(
                days,
                now: now,
                weeklyGoal: weeklyGoal,
                weekStartDay: weekStartDay,
              ),
              report: report,
              days: days,
              sessions: all,
              now: now,
              unit: unit,
            ),
            if (report.sessions > 0) ...[
              _gap,
              _FrequencyCard(report: report, now: now),
              if (report.totals.volumeGramReps > 0) ...[
                _gap,
                _VolumeCard(report: report, now: now, unit: unit),
              ],
              if (report.totals.averageSeconds != null) ...[_gap, _DurationCard(report: report, now: now)],
              if (within.any((s) => s.exercises.isNotEmpty)) ...[
                _gap,
                _MusclesCard(
                  sessions: within,
                  before: [
                    if (hasBefore)
                      for (final s in sessions)
                        if (period.before(now)!.contains(s.day)) s,
                  ],
                  muscles: muscles,
                  period: period,
                  scope: scope,
                  unit: unit,
                ),
              ],
              _gap,
              _RecordsCard(
                period: period,
                units: (weight: unit, distance: settings?.distanceUnit ?? DistanceUnit.km),
                exerciseIds: scope.hasFilter ? {for (final s in within) for (final e in s.exercises) e.exerciseId} : null,
              ),
            ],
            _BodyWeightCard(period: period, now: now, unit: unit),
          ],
        );
      },
    );
  }
}

class _ActiveFilter extends StatelessWidget {
  const _ActiveFilter({required this.scope, required this.muscles, required this.onChanged});

  final StatisticsScope scope;
  final List<MuscleGroupEntity> muscles;
  final ValueChanged<StatisticsScope> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.center,
          children: [
            if (scope.muscleId case final id?)
              AppChip(
                label: muscles.where((m) => m.id == id).firstOrNull?.name ?? 'Muscle',
                icon: Icons.close_rounded,
                selected: true,
                onTap: () => onChanged(scope.withFilter(equipment: scope.equipment)),
              ),
            if (scope.equipment case final equipment?)
              AppChip(
                label: equipment.label,
                icon: Icons.close_rounded,
                selected: true,
                onTap: () => onChanged(scope.withFilter(muscleId: scope.muscleId)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Only these exercises count. Durations are those of the whole workouts.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _NothingHere extends StatelessWidget {
  const _NothingHere({required this.scope, required this.onChanged});

  final StatisticsScope scope;
  final ValueChanged<StatisticsScope> onChanged;

  @override
  Widget build(BuildContext context) => AppCard(
    child: AppEmptyState(
      icon: Icons.event_busy_outlined,
      title: 'No Training in This Time',
      message: scope.hasFilter
          ? 'Nothing you logged in these days matches the filter.'
          : 'Nothing was logged in these days. Choose others to see your statistics.',
      actionLabel: scope.hasFilter ? 'Remove the Filter' : 'Show All Time',
      onAction: () => onChanged(scope.hasFilter ? scope.withFilter() : scope.withRange(StatsRange.all)),
    ),
  );
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.report, required this.muscles, required this.unit, required this.wide});

  final TrainingReport report;
  final List<MuscleGroupEntity> muscles;
  final WeightUnit unit;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final now = report.totals;
    final before = report.before;
    double? change(num Function(StrengthTotals t) of) => before == null ? null : changeInPercent(of(now), of(before));
    final others = report.sessions - now.workouts;
    final average = now.averageSeconds;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: StatGrid(
        columns: wide ? 4 : 2,
        tiles: [
          StatTile(
            label: 'Workouts',
            value: formatCount(now.workouts),
            change: change((t) => t.workouts),
            note: others == 0 ? null : 'and $others cardio or sports',
          ),
          StatTile(
            label: 'Workouts per week',
            value: NumberFormat('0.0').format(report.workoutsPerWeek),
            note: 'on average',
          ),
          StatTile(
            label: 'Total duration',
            value: formatTrainingTime(now.seconds),
            change: change((t) => t.seconds),
          ),
          StatTile(
            label: 'Average duration',
            value: average == null ? '–' : formatTrainingTime(average),
            change: average == null ? null : change((t) => t.averageSeconds ?? 0),
            isNeutral: true,
          ),
          StatTile(
            label: 'Volume',
            value: formatVolume(now.volumeGramReps, unit),
            change: change((t) => t.volumeGramReps),
          ),
          StatTile(
            label: 'Completed sets',
            value: formatCount(now.completedSets),
            change: change((t) => t.completedSets),
            note: countOf(now.reps, 'rep'),
          ),
          StatTile(
            label: 'Exercises completed',
            value: formatCount(now.exercises),
            change: change((t) => t.exercises),
            note: '${now.exerciseIds.length} different',
          ),
          StatTile(
            label: 'Muscle groups trained',
            value: '${now.muscleIds.length}',
            note: muscles.isEmpty ? null : 'of ${muscles.length}',
          ),
        ],
      ),
    );
  }
}

// ---- Regularity

class _ConsistencyCard extends StatefulWidget {
  const _ConsistencyCard({
    required this.consistency,
    required this.report,
    required this.days,
    required this.sessions,
    required this.now,
    required this.unit,
  });

  final TrainingConsistency consistency;
  final TrainingReport report;
  final Map<DateTime, TrainingDay> days;
  final List<TrainingSession> sessions;
  final DateTime now;
  final WeightUnit unit;

  @override
  State<_ConsistencyCard> createState() => _ConsistencyCardState();
}

class _ConsistencyCardState extends State<_ConsistencyCard> {
  DateTime? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = widget.report;
    final today = dayOf(widget.now);
    final period = report.period;
    final lastDay = period.lastDay.isAfter(today) ? today : period.lastDay;
    // The weeks of the period, and enough of them to see a habit; a year is as far as it goes.
    final weeks = ((daysBetween(period.start, lastDay) + 7) / 7).ceil().clamp(13, 53);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Consistency', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          ConsistencySummary(consistency: widget.consistency, now: widget.now),
          if (report.weeks > 1) ...[
            const SizedBox(height: 4),
            Text(
              'Trained in ${report.weeksTrained} of ${report.weeks} weeks of this period, and reached the goal in '
              '${report.weeksWithGoal}.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TrainingHeatmap(
            days: widget.days,
            today: today,
            lastDay: lastDay,
            weeks: weeks,
            weekStartDay: period.weekStartDay,
            selected: _selected,
            onSelected: (day) => setState(() => _selected = day == _selected ? null : day),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  _selected == null ? 'Tap a day to see what you did.' : _describe(_selected!),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ExcludeSemantics(child: Text('Less', style: theme.textTheme.labelSmall)),
              const SizedBox(width: 4),
              for (var level = 0; level <= 4; level++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: TrainingHeatmap.colorOf(level, theme.colorScheme),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ExcludeSemantics(child: Text('More', style: theme.textTheme.labelSmall)),
            ],
          ),
        ],
      ),
    );
  }

  String _describe(DateTime day) {
    final date = '${DateFormat.E().format(day)}, ${formatDay(day, now: widget.now)}';
    final training = widget.days[day];
    if (training == null) return '$date: no training';
    return '$date: ${[
      for (final s in widget.sessions)
        if (s.day == day) s.name,
      if (training.cardio > 0) training.cardio == 1 ? 'cardio' : '${training.cardio} times cardio',
      if (training.sport > 0) training.sport == 1 ? 'sports' : '${training.sport} times sports',
      if (training.seconds > 0) formatTrainingTime(training.seconds),
      if (training.volumeGramReps > 0) formatVolume(training.volumeGramReps, widget.unit),
    ].join(' · ')}';
  }
}

// ---- Charts

/// Remembers the tapped column until the period changes.
mixin _ColumnSelection<W extends StatefulWidget> on State<W> {
  int? selected;

  TrainingReport reportOf(W widget);

  TrainingReport get report => reportOf(widget);
  StatsColumn? get column => selected == null ? null : report.columns[selected!];
  String get perStep => 'per ${report.period.step.name}';

  @override
  void didUpdateWidget(W old) {
    super.didUpdateWidget(old);
    if (reportOf(old).period != report.period) selected = null;
  }

  /// A second tap shows the whole period again.
  void select(int i) => setState(() => selected = i == selected ? null : i);

  List<String> get labels => [
    for (final c in report.columns)
      columnLabel(report.period.step, c.start, isWeek: report.period.range == StatsRange.week),
  ];

  String nameOf(StatsColumn c, DateTime now) => columnTitle(report.period.step, c.start, c.end, now);
}

/// How often, or how long: gym, cardio and sports.
class _FrequencyCard extends StatefulWidget {
  const _FrequencyCard({required this.report, required this.now});

  final TrainingReport report;
  final DateTime now;

  @override
  State<_FrequencyCard> createState() => _FrequencyCardState();
}

class _FrequencyCardState extends State<_FrequencyCard> with _ColumnSelection {
  bool _byTime = false;

  @override
  TrainingReport reportOf(_FrequencyCard widget) => widget.report;

  static TrainingAmount _of(StatsColumn c, TrainingKind kind) => switch (kind) {
    TrainingKind.gym => TrainingAmount(sessions: c.strength.workouts, seconds: c.strength.seconds),
    TrainingKind.cardio => c.cardio,
    TrainingKind.sport => c.sport,
  };

  @override
  Widget build(BuildContext context) {
    final columns = report.columns;
    final kinds = [
      for (final kind in TrainingKind.values)
        if (columns.any((c) => _of(c, kind).sessions > 0)) kind,
    ];
    final onlyGym = kinds.length == 1 && kinds.single == TrainingKind.gym;
    final shown = column == null ? columns : [column!];
    TrainingAmount total(TrainingKind kind) => TrainingAmount(
      sessions: shown.fold(0, (sum, c) => sum + _of(c, kind).sessions),
      seconds: shown.fold(0, (sum, c) => sum + _of(c, kind).seconds),
    );
    final sessions = kinds.fold(0, (sum, kind) => sum + total(kind).sessions);
    final seconds = kinds.fold(0, (sum, kind) => sum + total(kind).seconds);
    final word = onlyGym ? 'workout' : 'session';
    String sessionsText(int count) => countOf(count, word);
    final top = columns.map((c) => _byTime ? c.seconds : c.sessions).reduce(max).toDouble();
    return StatsChartCard(
      title: _byTime ? 'Training time $perStep' : '${onlyGym ? 'Workouts' : 'Sessions'} $perStep',
      choice: AppSegments(
        options: [(false, onlyGym ? 'Workouts' : 'Sessions'), const (true, 'Time')],
        selected: _byTime,
        height: 38,
        onChanged: (byTime) => setState(() => _byTime = byTime),
      ),
      value: _byTime ? formatTrainingTime(seconds) : sessionsText(sessions),
      caption: [
        if (column case final c?) nameOf(c, widget.now) else 'In this period',
        if (_byTime) sessionsText(sessions) else formatTrainingTime(seconds),
      ].join(' · '),
      legend: onlyGym
          ? const []
          : [
              for (final kind in kinds)
                StatsLegendItem(
                  color: kind.color,
                  label: kind.label,
                  value: _byTime ? formatTrainingTime(total(kind).seconds) : '${total(kind).sessions}',
                ),
            ],
      chart: ColumnChart(
        columns: [
          for (final c in columns)
            [for (final kind in kinds) (_byTime ? _of(c, kind).seconds : _of(c, kind).sessions).toDouble()],
        ],
        colors: [for (final kind in kinds) kind.color],
        labels: labels,
        semantics: [
          for (final c in columns)
            '${nameOf(c, widget.now)}: ${_byTime ? formatTrainingTime(c.seconds) : sessionsText(c.sessions)}',
        ],
        // Sessions are counted in whole numbers.
        step: _byTime ? axisStep(max(top, 60), isTime: true, parts: 3) : max(1, axisStep(top)),
        axisLabel: _byTime ? axisTime : axisNumbers(top),
        selected: selected,
        onSelected: select,
      ),
    );
  }
}

class _VolumeCard extends StatefulWidget {
  const _VolumeCard({required this.report, required this.now, required this.unit});

  final TrainingReport report;
  final DateTime now;
  final WeightUnit unit;

  @override
  State<_VolumeCard> createState() => _VolumeCardState();
}

class _VolumeCardState extends State<_VolumeCard> with _ColumnSelection {
  @override
  TrainingReport reportOf(_VolumeCard widget) => widget.report;

  @override
  Widget build(BuildContext context) {
    final values = [
      for (final c in report.columns) UnitConverter.gramsToWeight(c.strength.volumeGramReps, widget.unit),
    ];
    final top = values.reduce(max);
    final totals = column?.strength ?? report.totals;
    final step = axisStep(max(top, 1));
    return StatsChartCard(
      title: 'Volume $perStep',
      value: formatVolume(totals.volumeGramReps, widget.unit),
      caption: [
        if (column case final c?) nameOf(c, widget.now) else 'In this period',
        countOf(totals.completedSets, 'set'),
        if (totals.workouts > 0) '${formatVolume(totals.volumeGramReps ~/ totals.workouts, widget.unit)} a workout',
      ].join(' · '),
      chart: ColumnChart(
        columns: [for (final v in values) [v]],
        colors: const [AppColors.gym],
        labels: labels,
        semantics: [
          for (final c in report.columns)
            '${nameOf(c, widget.now)}: ${formatVolume(c.strength.volumeGramReps, widget.unit)}',
        ],
        step: step,
        axisLabel: axisNumbers((top / step).ceil() * step),
        selected: selected,
        onSelected: select,
      ),
      footnote: 'Weight times repetitions of all completed sets, warm-ups included.',
    );
  }
}

class _DurationCard extends StatefulWidget {
  const _DurationCard({required this.report, required this.now});

  final TrainingReport report;
  final DateTime now;

  @override
  State<_DurationCard> createState() => _DurationCardState();
}

class _DurationCardState extends State<_DurationCard> with _ColumnSelection {
  @override
  TrainingReport reportOf(_DurationCard widget) => widget.report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Without a workout there is no average, and not one of zero.
    final timed = [
      for (final (i, c) in report.columns.indexed)
        if (c.strength.averageSeconds != null) (index: i, column: c),
    ];
    final average = report.totals.averageSeconds!;
    final totals = column?.strength ?? report.totals;
    final before = report.before?.averageSeconds;
    final difference = before == null ? 0 : ((average - before) / 60).round();
    final point = timed.indexWhere((t) => t.index == selected);
    return StatsChartCard(
      title: 'Average workout duration',
      value: formatTrainingTime(totals.averageSeconds ?? average),
      caption: [
        if (column case final c?) nameOf(c, widget.now) else 'In this period',
        countOf(totals.timedWorkouts, 'workout'),
        if (column == null && before != null)
          difference == 0 ? 'as long as before' : '${difference.abs()} min ${difference > 0 ? 'longer' : 'shorter'} than before',
      ].join(' · '),
      chart: timed.length < 2
          ? Text(
              'The trend appears as soon as there are workouts in two ${report.period.step.name}s.',
              style: theme.textTheme.bodySmall,
            )
          : TrendChart(
              color: AppColors.gym,
              isTime: true,
              points: [
                for (final t in timed)
                  (date: t.column.start, value: t.column.strength.averageSeconds!.toDouble()),
              ],
              semantics: [
                for (final t in timed)
                  '${nameOf(t.column, widget.now)}: ${formatTrainingTime(t.column.strength.averageSeconds!)}',
              ],
              selected: point < 0 ? null : point,
              onSelected: (i) => select(timed[i].index),
            ),
    );
  }
}

// ---- Muscles

class _MusclesCard extends StatefulWidget {
  const _MusclesCard({
    required this.sessions,
    required this.before,
    required this.muscles,
    required this.period,
    required this.scope,
    required this.unit,
  });

  final List<TrainingSession> sessions;

  /// Of the period before, to compare with.
  final List<TrainingSession> before;
  final List<MuscleGroupEntity> muscles;
  final StatsPeriod period;
  final StatisticsScope scope;
  final WeightUnit unit;

  @override
  State<_MusclesCard> createState() => _MusclesCardState();
}

class _MusclesCardState extends State<_MusclesCard> {
  bool _bySets = false;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasVolume = widget.sessions.any((s) => s.volumeGramReps > 0);
    final bySets = _bySets || !hasVolume;
    final shares = [
      for (final m in muscleShares(widget.sessions, bySets: bySets))
        if (bySets ? m.sets > 0 : m.volumeGramReps > 0) m,
    ];
    double share(MuscleShare m) => bySets ? m.setShare : m.volumeShare;
    final names = {for (final m in widget.muscles) m.id: m.name};
    final earlier = {for (final m in muscleShares(widget.before, bySets: bySets)) m.muscleId: share(m)};
    final hasEarlier = earlier.values.any((value) => value > 0);
    final most = [0.0, for (final m in shares) share(m), if (hasEarlier) for (final m in shares) ?earlier[m.muscleId]].reduce(max);
    final shown = _showAll ? shares : shares.take(6).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Muscles', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (hasVolume) ...[
            AppSegments(
              options: const [(false, 'Volume'), (true, 'Sets')],
              selected: bySets,
              height: 38,
              onChanged: (value) => setState(() => _bySets = value),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _PeriodBodyMap(period: widget.period, scope: widget.scope, unit: widget.unit),
          const SizedBox(height: AppSpacing.md),
          if (hasEarlier) ...[const MuscleShareLegend(), const SizedBox(height: AppSpacing.sm)],
          for (final m in shown)
            MuscleShareRow(
              before: hasEarlier ? earlier[m.muscleId] ?? 0 : null,
              name: names[m.muscleId] ?? 'Other',
              amount: bySets
                  ? '${NumberFormat('#,##0.#').format(m.sets)} sets'
                  : formatVolume(m.volumeGramReps, widget.unit),
              share: share(m),
              most: most,
            ),
          if (shares.length > 6)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(_showAll ? 'Show fewer' : 'Show all ${shares.length}'),
              ),
            ),
          Text(
            bySets
                ? 'Working sets. A set counts fully for the main muscle and in part for the ones that help.'
                : 'The volume of an exercise counts for its main muscle.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// The muscles of the period on the body.
class _PeriodBodyMap extends ConsumerWidget {
  const _PeriodBodyMap({required this.period, required this.scope, required this.unit});

  final StatsPeriod period;
  final StatisticsScope scope;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAll = period.range == StatsRange.all;
    final query = (
      range: isAll ? TimeFilterRange.allTime : TimeFilterRange.custom,
      startMs: isAll ? null : period.start.millisecondsSinceEpoch,
      endMs: isAll ? null : period.end.millisecondsSinceEpoch - 1,
      muscleGroupId: scope.muscleId,
      equipment: scope.equipment,
    );
    final bodyModel =
        ref.watch(userProfileProvider.select((p) => p.value?.gender.dbValue)) ??
        ref.watch(userSettingsProvider.select((s) => s.value?.bodyModel.dbValue)) ??
        'male';
    const height = 300.0;
    return AsyncContent<TrainingDashboardStats>(
      value: ref.watch(trainingDashboardProvider(query)),
      onRetry: () => ref.invalidate(trainingDashboardProvider(query)),
      loading: const SizedBox(height: height, child: AppLoadingIndicator()),
      builder: (context, stats) => AnatomicalBodyMap(
        bodyModel: bodyModel,
        profile: stats.anatomyProfile,
        muscleSetCounts: {
          for (final m in stats.muscleDistribution)
            if (m.muscleSlug.isNotEmpty) m.muscleSlug: m.setCount,
        },
        weightUnit: unit,
        statsLookup: (subKey, parentSlug) => stats.subMuscleStats[subKey] ?? stats.parentMuscleStats[parentSlug],
        height: height,
      ),
    );
  }
}

// ---- Records and body weight

class _RecordsCard extends ConsumerStatefulWidget {
  const _RecordsCard({required this.period, required this.units, this.exerciseIds});

  final StatsPeriod period;
  final TrainingUnits units;

  /// Only records of these exercises.
  final Set<String>? exerciseIds;

  @override
  ConsumerState<_RecordsCard> createState() => _RecordsCardState();
}

class _RecordsCardState extends ConsumerState<_RecordsCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loaded = ref.watch(personalRecordsProvider).value;
    if (loaded == null) return const SizedBox.shrink();
    final records = [
      for (final r in loaded)
        if (widget.period.contains(RecordRows.dayOfRecord(r)) && (widget.exerciseIds?.contains(r.exerciseId) ?? true)) r,
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.gold),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text('Personal Records', style: theme.textTheme.titleMedium)),
              if (records.isNotEmpty) Text('${records.length}', style: AppTypography.metric(context, size: 18)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (records.isEmpty)
            Text('No new records in this time.', style: theme.textTheme.bodySmall),
          RecordRows(records: _showAll ? records : records.take(5).toList(), units: widget.units),
          if (records.length > 5)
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

class _BodyWeightCard extends ConsumerStatefulWidget {
  const _BodyWeightCard({required this.period, required this.now, required this.unit});

  final StatsPeriod period;
  final DateTime now;
  final WeightUnit unit;

  @override
  ConsumerState<_BodyWeightCard> createState() => _BodyWeightCardState();
}

class _BodyWeightCardState extends ConsumerState<_BodyWeightCard> {
  int? _selected;

  @override
  void didUpdateWidget(_BodyWeightCard old) {
    super.didUpdateWidget(old);
    if (old.period != widget.period) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final measurements = ref.watch(bodyMeasurementsProvider).value ?? const <BodyMeasurementEntity>[];
    final points = [
      for (final m in measurements)
        if (m.bodyWeightGrams case final grams? when grams > 0)
          (date: DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal(), grams: grams),
    ].where((p) => widget.period.contains(dayOf(p.date))).toList()..sort((a, b) => a.date.compareTo(b.date));
    // Only something to look at once there are two; before that the measurements are the place.
    if (points.length < 2) return const SizedBox.shrink();
    final selected = _selected != null && _selected! < points.length ? _selected : null;
    final shown = points[selected ?? points.length - 1];
    final change = points.last.grams - points.first.grams;
    String text(int grams) => UnitConverter.formatWeight(grams, widget.unit);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: StatsChartCard(
        title: 'Body weight',
        value: text(shown.grams),
        caption: [
          formatDay(dayOf(shown.date), now: widget.now),
          if (selected == null && change != 0)
            '${text(change.abs())} ${change > 0 ? 'more' : 'less'} than on '
                '${formatDay(dayOf(points.first.date), now: widget.now)}',
        ].join(' · '),
        chart: TrendChart(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          points: [
            for (final p in points) (date: p.date, value: UnitConverter.gramsToWeight(p.grams, widget.unit)),
          ],
          semantics: [for (final p in points) '${formatDay(dayOf(p.date))}: ${text(p.grams)}'],
          selected: selected,
          onSelected: (i) => setState(() => _selected = i == _selected ? null : i),
        ),
      ),
    );
  }
}
