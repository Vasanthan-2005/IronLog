import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/analytics_line_chart.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/core/widgets/charts.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

String _axisNumber(double value) => NumberFormat('#,##0.##').format(value);

/// "This week", "Dec 13 – 19", "This month" or "November 2026".
String _periodName(TrainingPeriod period, DateTime start, {required bool isCurrent}) {
  if (isCurrent) return period == TrainingPeriod.week ? 'This week' : 'This month';
  if (period == TrainingPeriod.month) return DateFormat.yMMMM().format(start);
  final last = DateTime(start.year, start.month, start.day + 6);
  return '${DateFormat.MMMd().format(start)} – '
      '${(last.month == start.month ? DateFormat.d() : DateFormat.MMMd()).format(last)}';
}

String _axisDate(TrainingPeriod period, DateTime start) =>
    (period == TrainingPeriod.week ? DateFormat.MMMd() : DateFormat.MMM()).format(start);

/// How many weeks or months the column charts go back.
const _columnCount = 12;

class _PeriodChips extends StatelessWidget {
  const _PeriodChips({required this.period, required this.onChanged, this.more = const []});

  final TrainingPeriod period;
  final ValueChanged<TrainingPeriod> onChanged;
  final List<Widget> more;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.xs,
    runSpacing: AppSpacing.xs,
    children: [
      for (final (label, p) in const [('Weeks', TrainingPeriod.week), ('Months', TrainingPeriod.month)])
        AppChip(label: label, selected: period == p, onTap: () => onChanged(p)),
      ...more,
    ],
  );
}

/// Time or distance per week or month. A tapped column is told in words above the
/// chart, the current week or month to begin with.
class ActivityVolumeCard extends StatefulWidget {
  const ActivityVolumeCard({
    super.key,
    required this.entries,
    required this.color,
    required this.weekStartDay,
    this.distanceUnit = LengthUnit.km,
  });

  final List<ActivityLogEntity> entries;
  final Color color;
  final int weekStartDay;
  final LengthUnit distanceUnit;

  @override
  State<ActivityVolumeCard> createState() => _ActivityVolumeCardState();
}

class _ActivityVolumeCardState extends State<ActivityVolumeCard> {
  TrainingPeriod _period = TrainingPeriod.week;
  bool _showDistance = false;
  int _selected = _columnCount - 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDistance = widget.entries.any((a) => a.distanceMeters != null);
    final showDistance = _showDistance && hasDistance;
    final buckets = activityBuckets(
      widget.entries,
      period: _period,
      count: _columnCount,
      now: DateTime.now(),
      weekStartDay: widget.weekStartDay,
    );
    double value(ActivityBucket b) =>
        showDistance ? b.totals.distanceMeters / widget.distanceUnit.meters : b.totals.durationSeconds.toDouble();
    String text(ActivityBucket b) => showDistance
        ? formatLength(b.totals.distanceMeters, widget.distanceUnit)
        : formatTrainingTime(b.totals.durationSeconds);
    String count(ActivityBucket b) => b.totals.count == 1 ? '1 activity' : '${b.totals.count} activities';

    final selected = buckets[_selected];
    final top = buckets.map(value).reduce(max);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${showDistance ? 'Distance' : 'Time'} per ${_period == TrainingPeriod.week ? 'week' : 'month'}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          _PeriodChips(
            period: _period,
            onChanged: (period) => setState(() {
              _period = period;
              _selected = _columnCount - 1;
            }),
            more: [
              if (hasDistance)
                for (final (label, distance) in const [('Time', false), ('Distance', true)])
                  AppChip(
                    label: label,
                    selected: showDistance == distance,
                    onTap: () => setState(() => _showDistance = distance),
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(text(selected), style: AppTypography.metric(context)),
          Text(
            '${_periodName(_period, selected.start, isCurrent: _selected == _columnCount - 1)} · ${count(selected)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          ColumnChart(
            columns: [
              for (final b in buckets) [value(b)],
            ],
            colors: [widget.color],
            labels: [for (final b in buckets) _axisDate(_period, b.start)],
            semantics: [
              for (final (i, b) in buckets.indexed)
                '${_periodName(_period, b.start, isCurrent: i == _columnCount - 1)}: ${text(b)}',
            ],
            step: axisStep(top == 0 ? (showDistance ? 4 : 3600) : top, isTime: !showDistance),
            selected: _selected,
            axisLabel: showDistance ? _axisNumber : axisTime,
            onSelected: (i) => setState(() => _selected = i),
          ),
        ],
      ),
    );
  }
}

enum _Progress { rate, distance, duration, elevation }

/// How the entries of one activity changed over time, one point for each entry.
class ActivityProgressCard extends StatefulWidget {
  const ActivityProgressCard({
    super.key,
    required this.entries,
    required this.type,
    required this.color,
    required this.setting,
  });

  final List<ActivityLogEntity> entries;

  /// Decides which values there can be.
  final ActivityType type;
  final Color color;
  final DistanceUnit? setting;

  @override
  State<ActivityProgressCard> createState() => _ActivityProgressCardState();
}

class _ActivityProgressCardState extends State<ActivityProgressCard> {
  _Progress? _chosen;
  int? _days;

  ActivityRate? get _rate => widget.type.profile.rates.firstOrNull;
  LengthUnit get _unit => lengthUnitOf(widget.type, widget.setting);
  LengthUnit get _rateUnit => rateUnitOf(_rate!, _unit, widget.setting);

  /// The value as it is drawn: seconds, or the number in its unit.
  double? _value(_Progress progress, ActivityLogEntity a) => switch (progress) {
    _Progress.duration => a.durationSeconds.toDouble(),
    _Progress.distance => a.distanceMeters == null ? null : a.distanceMeters! / _unit.meters,
    _Progress.elevation =>
      a.elevationGainMm == null ? null : a.elevationGainMm! / (usesMiles(widget.setting) ? 304.8 : 1000),
    _Progress.rate when _rate == null || a.metersPerSecond == null => null,
    _Progress.rate when _rate == ActivityRate.speed => a.metersPerSecond! * 3600 / _rateUnit.meters,
    _Progress.rate => rateMeters(_rate!, _rateUnit) / a.metersPerSecond!,
  };

  String _text(_Progress progress, ActivityLogEntity a) => switch (progress) {
    _Progress.duration => UnitConverter.formatClockDuration(a.durationSeconds),
    _Progress.distance => formatLength(a.distanceMeters!, _unit),
    _Progress.elevation => formatElevation(a.elevationGainMm!, widget.setting),
    _Progress.rate => formatRate(_rate!, a.metersPerSecond!, _rateUnit),
  };

  @override
  Widget build(BuildContext context) {
    final isPace = _rate != null && _rate != ActivityRate.speed;
    final offered = [
      for (final p in _Progress.values)
        if (widget.entries.any((a) => _value(p, a) != null)) p,
    ];
    final progress = offered.contains(_chosen) ? _chosen! : offered.first;
    final oldestFirst = widget.entries.where((a) => _value(progress, a) != null).toList()
      ..sort((a, b) => a.startedLocal.compareTo(b.startedLocal));
    final now = DateTime.now();
    List<ActivityLogEntity> within(int? days) => [
      for (final a in oldestFirst)
        if (days == null || !a.day.isBefore(DateTime(now.year, now.month, now.day - days))) a,
    ];
    // Three months are enough for someone who is active; otherwise everything.
    final days = _days ?? (within(90).length >= 2 ? 90 : 0);
    final shown = within(days == 0 ? null : days);

    final isTime = progress == _Progress.duration || (progress == _Progress.rate && isPace);
    final values = [for (final a in shown) _value(progress, a)!];
    final highest = values.fold(0.0, max);
    final span = highest - values.fold(highest, min);
    // The chart leaves some room around the values; equal ones still need a scale.
    final step = axisStep(span < 1e-6 ? highest * 0.38 : max(span * 1.24, highest * 0.04), isTime: isTime);
    return AnalyticsChartCard(
      title: 'Progress',
      subtitle: switch (progress) {
        _Progress.rate => isPace ? 'Average pace of each entry, faster is higher' : 'Average speed of each entry',
        _Progress.distance => 'Distance of each entry in ${_unit.label}',
        _Progress.duration => 'Duration of each entry',
        _Progress.elevation => 'Elevation gain of each entry in ${usesMiles(widget.setting) ? 'ft' : 'm'}',
      },
      headerSlot: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final p in offered)
                AppChip(
                  label: switch (p) {
                    _Progress.rate => isPace ? 'Pace' : 'Speed',
                    _Progress.distance => 'Distance',
                    _Progress.duration => 'Duration',
                    _Progress.elevation => 'Elevation',
                  },
                  selected: p == progress,
                  onTap: () => setState(() => _chosen = p),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final (label, d) in const [('3 months', 90), ('1 year', 365), ('All time', 0)])
                AppChip(label: label, selected: d == days, onTap: () => setState(() => _days = d)),
            ],
          ),
        ],
      ),
      isEmpty: shown.length < 2,
      emptyText: oldestFirst.length < 2
          ? 'Your progress appears here from the second entry on.'
          : 'Fewer than two entries in this time. Choose a longer one.',
      chart: shown.isEmpty
          ? const SizedBox.shrink()
          : Semantics(
              label: [for (final a in shown) '${formatActivityDay(a.day)}: ${_text(progress, a)}'].join(', '),
              child: ExcludeSemantics(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: AnalyticsGridLineChart(
                    lineColor: widget.color,
                    lowerIsBetter: progress == _Progress.rate && isPace,
                    axisStep: step,
                    axisLabel: switch (progress) {
                      _Progress.duration when step >= 60 => axisTime,
                      _ when isTime => formatMinutes,
                      _ => _axisNumber,
                    },
                    points: [
                      for (final (i, a) in shown.indexed)
                        AnalyticsChartPoint(
                          date: a.day,
                          value: values[i],
                          formattedValue: _text(progress, a),
                          tooltipTitle: a.name,
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
