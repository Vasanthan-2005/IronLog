import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/training_consistency_view.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

// The charts of the statistics. A tapped column or point is told in words above its chart.

/// Remembers the tapped column until the period changes.
mixin _ColumnSelection<W extends StatefulWidget> on State<W> {
  late int? selected = startOf(widget);

  TrainingReport reportOf(W widget);

  /// The column that is told in words at first; none for the whole period.
  int? startOf(W widget);

  TrainingReport get report => reportOf(widget);
  StatsColumn? get column => selected == null ? null : report.columns[selected!];
  String get perStep => 'per ${report.period.step.name}';

  @override
  void didUpdateWidget(W old) {
    super.didUpdateWidget(old);
    if (reportOf(old).period != report.period || startOf(old) != startOf(widget)) selected = startOf(widget);
  }

  /// A second tap shows the whole period again.
  void select(int i) => setState(() => selected = i == selected ? null : i);

  List<String> get labels => [
    for (final c in report.columns)
      columnLabel(report.period.step, c.start, isWeek: report.period.range == StatsRange.week),
  ];

  String nameOf(StatsColumn c, DateTime now) => columnTitle(report.period.step, c.start, c.end, now);
}

/// How much weight was moved.
class VolumeCard extends StatefulWidget {
  const VolumeCard({super.key, required this.report, required this.now, required this.unit, this.start});

  final TrainingReport report;
  final DateTime now;
  final WeightUnit unit;

  /// The column to begin with.
  final int? start;

  @override
  State<VolumeCard> createState() => _VolumeCardState();
}

class _VolumeCardState extends State<VolumeCard> with _ColumnSelection {
  @override
  TrainingReport reportOf(VolumeCard widget) => widget.report;

  @override
  int? startOf(VolumeCard widget) => widget.start;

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
        if (column case final c?) nameOf(c, widget.now) else periodTitle(report.period, widget.now),
        countOf(totals.completedSets, 'set'),
        if (totals.workouts > 0) '${formatVolume(totals.volumeGramReps ~/ totals.workouts, widget.unit)} a workout',
      ].join(' · '),
      chart: ColumnChart(
        columns: [
          for (final v in values) [v],
        ],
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

/// How often, or how long: gym, cardio and sports.
class FrequencyCard extends StatefulWidget {
  const FrequencyCard({super.key, required this.report, required this.now, this.start});

  final TrainingReport report;
  final DateTime now;

  /// The column to begin with.
  final int? start;

  @override
  State<FrequencyCard> createState() => _FrequencyCardState();
}

class _FrequencyCardState extends State<FrequencyCard> with _ColumnSelection {
  bool _byTime = false;

  @override
  TrainingReport reportOf(FrequencyCard widget) => widget.report;

  @override
  int? startOf(FrequencyCard widget) => widget.start;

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
        if (column case final c?) nameOf(c, widget.now) else periodTitle(report.period, widget.now),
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

/// Which muscles got how much of the training, compared with the period before.
class MuscleDistributionCard extends StatefulWidget {
  const MuscleDistributionCard({
    super.key,
    required this.sessions,
    required this.before,
    required this.muscles,
    required this.unit,
  });

  final List<TrainingSession> sessions;

  /// Of the period before; empty when there is nothing to compare with.
  final List<TrainingSession> before;
  final List<MuscleGroupEntity> muscles;
  final WeightUnit unit;

  @override
  State<MuscleDistributionCard> createState() => _MuscleDistributionCardState();
}

class _MuscleDistributionCardState extends State<MuscleDistributionCard> {
  static const _few = 6;
  bool _byVolume = false;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasVolume = widget.sessions.any((s) => s.volumeGramReps > 0);
    final bySets = !_byVolume || !hasVolume;
    final shares = [
      for (final m in muscleShares(widget.sessions, bySets: bySets))
        if (bySets ? m.sets > 0 : m.volumeGramReps > 0) m,
    ];
    double share(MuscleShare m) => bySets ? m.setShare : m.volumeShare;
    final names = {for (final m in widget.muscles) m.id: m.name};
    final earlier = {for (final m in muscleShares(widget.before, bySets: bySets)) m.muscleId: share(m)};
    final hasEarlier = earlier.values.any((value) => value > 0);
    final most = [
      0.0,
      for (final m in shares) ...[share(m), if (hasEarlier) ?earlier[m.muscleId]],
    ].reduce(max);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Muscle groups', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (hasVolume) ...[
            AppSegments(
              options: const [(false, 'Sets'), (true, 'Volume')],
              selected: !bySets,
              height: 38,
              onChanged: (value) => setState(() => _byVolume = value),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (hasEarlier) ...[const MuscleShareLegend(), const SizedBox(height: AppSpacing.sm)],
          for (final m in _showAll ? shares : shares.take(_few))
            MuscleShareRow(
              before: hasEarlier ? earlier[m.muscleId] ?? 0 : null,
              name: names[m.muscleId] ?? 'Other',
              amount: bySets
                  ? '${NumberFormat('#,##0.#').format(m.sets)} sets'
                  : formatVolume(m.volumeGramReps, widget.unit),
              share: share(m),
              most: most,
            ),
          if (shares.length > _few)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(_showAll ? 'Show fewer' : 'Show all ${shares.length}'),
              ),
            ),
          Text(
            bySets
                ? 'A set counts fully for the main muscle and in part for the ones that help. Warm-up sets do not count.'
                : 'The volume of an exercise counts for its main muscle.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// How the strength in one exercise develops over [weeks]. A week or a day is too short to see it.
class StrengthCard extends StatefulWidget {
  const StrengthCard({
    super.key,
    required this.sessions,
    required this.until,
    required this.weeks,
    required this.now,
    required this.unit,
    required this.onOpenAll,
  });

  final List<TrainingSession> sessions;

  /// The first day that does not count any more.
  final DateTime until;
  final int weeks;
  final DateTime now;
  final WeightUnit unit;
  final VoidCallback onOpenAll;

  @override
  State<StrengthCard> createState() => _StrengthCardState();
}

typedef _Lift = ({String id, String name, bool isLoad, List<TrendPoint> points});

class _StrengthCardState extends State<StrengthCard> {
  static const _most = 6;
  String? _exerciseId;
  int? _point;

  @override
  void didUpdateWidget(StrengthCard old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until || old.weeks != widget.weeks) _point = null;
  }

  /// The exercises done most often, with their best set of each workout.
  List<_Lift> get _lifts {
    final from = DateTime(widget.until.year, widget.until.month, widget.until.day - widget.weeks * 7);
    final within = widget.sessions.where((s) => !s.day.isBefore(from) && s.day.isBefore(widget.until)).toList();
    final result = <_Lift>[];
    for (final e in exerciseTotals(within)) {
      if (e.workouts < 2) break; // The most frequent come first.
      final loads = <TrendPoint>[], reps = <TrendPoint>[];
      for (final s in within) {
        for (final done in s.exercises.where((x) => x.exerciseId == e.exerciseId && x.workingSets > 0)) {
          if (done.bestOneRepMaxGrams case final grams? when grams > 0) {
            loads.add((date: s.day, value: UnitConverter.gramsToWeight(grams, widget.unit)));
          } else if (done.reps > 0) {
            reps.add((date: s.day, value: done.reps / done.completedSets));
          }
        }
      }
      final isLoad = loads.length >= reps.length;
      final points = isLoad ? loads : reps;
      if (points.length >= 2) result.add((id: e.exerciseId, name: e.name, isLoad: isLoad, points: points));
      if (result.length == _most) break;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lifts = _lifts;
    final allExercises = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(onPressed: widget.onOpenAll, child: const Text('All exercises')),
    );
    if (lifts.isEmpty) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Strength', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Do an exercise in at least two workouts to see here how your strength develops.',
              style: theme.textTheme.bodyMedium,
            ),
            allExercises,
          ],
        ),
      );
    }
    final lift = lifts.where((l) => l.id == _exerciseId).firstOrNull ?? lifts.first;
    final selected = _point != null && _point! < lift.points.length ? _point : null;
    final shown = lift.points[selected ?? lift.points.length - 1];
    final change = lift.points.last.value - lift.points.first.value;
    final number = NumberFormat('#,##0.#');
    String text(double value) =>
        lift.isLoad ? '${number.format(value)} ${widget.unit.label}' : '${number.format(value)} reps';
    return StatsChartCard(
      title: 'Strength',
      choice: lifts.length < 2
          ? null
          : SingleChildScrollView(
              // Without a key of its own it would begin where the page was scrolled to.
              key: const PageStorageKey('strength-exercises'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final l in lifts) ...[
                    if (l != lifts.first) const SizedBox(width: AppSpacing.xs),
                    AppChip(
                      label: l.name,
                      selected: l.id == lift.id,
                      onTap: () => setState(() {
                        _exerciseId = l.id;
                        _point = null;
                      }),
                    ),
                  ],
                ],
              ),
            ),
      value: text(shown.value),
      caption: [
        if (lifts.length < 2) lift.name,
        lift.isLoad ? 'estimated best single lift' : 'on average in a set',
        if (selected != null)
          formatDay(shown.date, now: widget.now)
        else if (number.format(change.abs()) == '0')
          'no change since ${formatDay(lift.points.first.date, now: widget.now)}'
        else
          '${change > 0 ? '+' : '−'}${text(change.abs())} since ${formatDay(lift.points.first.date, now: widget.now)}',
      ].join(' · '),
      chart: TrendChart(
        color: AppColors.gym,
        points: lift.points,
        semantics: [for (final p in lift.points) '${formatDay(p.date, now: widget.now)}: ${text(p.value)}'],
        selected: selected,
        onSelected: (i) => setState(() => _point = i == _point ? null : i),
      ),
      footer: allExercises,
    );
  }
}

/// The sessions of every week against the goal.
class WeeklyConsistencyCard extends StatefulWidget {
  const WeeklyConsistencyCard({super.key, required this.weeks, required this.consistency, required this.now});

  final List<({DateTime start, int sessions})> weeks;
  final TrainingConsistency consistency;
  final DateTime now;

  @override
  State<WeeklyConsistencyCard> createState() => _WeeklyConsistencyCardState();
}

class _WeeklyConsistencyCardState extends State<WeeklyConsistencyCard> {
  /// Still open: the goal can be reached.
  static const _running = Color(0x7317A567); // the green of the gym, paler
  int? _selected;

  @override
  void didUpdateWidget(WeeklyConsistencyCard old) {
    super.didUpdateWidget(old);
    if (old.weeks.length != widget.weeks.length || old.weeks.first.start != widget.weeks.first.start) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks;
    final goal = widget.consistency.weeklyGoal;
    // The running week is not held against anyone before it is over.
    final today = dayOf(widget.now);
    bool isOpen(({DateTime start, int sessions}) w) =>
        w.sessions < goal && !today.isBefore(w.start) && daysBetween(w.start, today) < 7;
    final reached = weeks.where((w) => w.sessions >= goal).length;
    final judged = weeks.where((w) => !isOpen(w)).length;
    final selected = _selected == null ? null : weeks[_selected!];
    String nameOf(DateTime start) =>
        columnTitle(StatsStep.week, start, DateTime(start.year, start.month, start.day + 7), widget.now);
    final top = max(goal, weeks.map((w) => w.sessions).reduce(max)).toDouble();
    return StatsChartCard(
      title: 'Weekly consistency',
      value: selected == null
          ? '$reached of ${countOf(judged, 'week')}'
          : '${selected.sessions} of ${countOf(goal, 'session')}',
      caption: selected == null
          ? 'reached your goal of ${countOf(goal, 'session')}, gym, cardio and sports together'
          : nameOf(selected.start),
      legend: [
        StatsLegendItem(color: AppColors.gym, label: 'Goal reached', value: '$reached'),
        StatsLegendItem(color: AppColors.rest, label: 'Below the goal', value: '${judged - reached}'),
        if (judged < weeks.length)
          StatsLegendItem(color: _running, label: 'This week', value: '${weeks.last.sessions}'),
      ],
      chart: ColumnChart(
        columns: [
          for (final w in weeks)
            [
              w.sessions >= goal ? w.sessions.toDouble() : 0,
              w.sessions >= goal || isOpen(w) ? 0 : w.sessions.toDouble(),
              isOpen(w) ? w.sessions.toDouble() : 0,
            ],
        ],
        colors: const [AppColors.gym, AppColors.rest, _running],
        labels: [for (final w in weeks) columnLabel(StatsStep.week, w.start)],
        semantics: [for (final w in weeks) '${nameOf(w.start)}: ${countOf(w.sessions, 'session')}'],
        step: max(1, axisStep(top)),
        axisLabel: axisNumbers(top),
        reference: (value: goal.toDouble(), label: 'Goal'),
        selected: _selected,
        onSelected: (i) => setState(() => _selected = i == _selected ? null : i),
        height: 160,
      ),
      footer: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: StreakLine(consistency: widget.consistency),
      ),
    );
  }
}

/// Nothing while there are fewer than two weights in these [weeks].
class BodyWeightCard extends ConsumerStatefulWidget {
  const BodyWeightCard({
    super.key,
    required this.until,
    required this.weeks,
    required this.now,
    required this.unit,
    this.padding = EdgeInsets.zero,
  });

  /// The first day that does not count any more.
  final DateTime until;
  final int weeks;
  final DateTime now;
  final WeightUnit unit;

  /// Around the card when there is one.
  final EdgeInsets padding;

  @override
  ConsumerState<BodyWeightCard> createState() => _BodyWeightCardState();
}

class _BodyWeightCardState extends ConsumerState<BodyWeightCard> {
  int? _selected;

  @override
  void didUpdateWidget(BodyWeightCard old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until || old.weeks != widget.weeks) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final from = DateTime(widget.until.year, widget.until.month, widget.until.day - widget.weeks * 7);
    final measurements = ref.watch(bodyMeasurementsProvider).value ?? const <BodyMeasurementEntity>[];
    final points =
        [
            for (final m in measurements)
              if (m.bodyWeightGrams case final grams? when grams > 0)
                (date: DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal(), grams: grams),
          ].where((p) => !p.date.isBefore(from) && p.date.isBefore(widget.until)).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    if (points.length < 2) return const SizedBox.shrink();
    final selected = _selected != null && _selected! < points.length ? _selected : null;
    final shown = points[selected ?? points.length - 1];
    final change = points.last.grams - points.first.grams;
    String text(int grams) => UnitConverter.formatWeight(grams, widget.unit);
    return Padding(
      padding: widget.padding,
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
          color: AppColors.body,
          points: [for (final p in points) (date: p.date, value: UnitConverter.gramsToWeight(p.grams, widget.unit))],
          semantics: [for (final p in points) '${formatDay(dayOf(p.date))}: ${text(p.grams)}'],
          selected: selected,
          onSelected: (i) => setState(() => _selected = i == _selected ? null : i),
        ),
      ),
    );
  }
}
