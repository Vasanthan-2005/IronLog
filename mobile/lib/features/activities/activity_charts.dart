import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/analytics_line_chart.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// A round distance between axis lines that splits [range] into at most [parts].
double axisStep(double range, {bool isTime = false, int parts = 4}) {
  final least = max(range, isTime ? 5.0 : 0.01) / parts;
  if (isTime) {
    const seconds = [5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600, 7200, 10800, 14400, 21600, 36000];
    for (final s in seconds) {
      if (s >= least) return s.toDouble();
    }
    return (least / 36000).ceil() * 36000;
  }
  final power = pow(10, (log(least) / ln10).floor()).toDouble();
  for (final factor in const [1, 2, 5]) {
    if (factor * power >= least * (1 - 1e-9)) return factor * power;
  }
  return 10 * power;
}

/// "45 min", "2 h" or "1h 30m" on an axis.
String _axisTime(double seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes min';
  return minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60}h ${minutes % 60}m';
}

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

/// Gym, cardio and sports together, per week or month. The tapped column is told in
/// words above the chart, the current week or month to begin with.
class TrainingVolumeCard extends StatefulWidget {
  const TrainingVolumeCard({super.key, required this.workouts, required this.activities, required this.weekStartDay});

  final List<WorkoutEntity> workouts;
  final List<ActivityLogEntity> activities;
  final int weekStartDay;

  @override
  State<TrainingVolumeCard> createState() => _TrainingVolumeCardState();
}

class _TrainingVolumeCardState extends State<TrainingVolumeCard> {
  TrainingPeriod _period = TrainingPeriod.week;
  int _selected = _columnCount - 1;

  static String _sessions(int count) => count == 1 ? '1 session' : '$count sessions';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buckets = trainingBuckets(
      workouts: widget.workouts,
      activities: widget.activities,
      period: _period,
      count: _columnCount,
      now: DateTime.now(),
      weekStartDay: widget.weekStartDay,
    );
    TrainingTotals of(TrainingSummary s, TrainingKind kind) => switch (kind) {
      TrainingKind.gym => s.gym,
      TrainingKind.cardio => s.cardio,
      TrainingKind.sport => s.sport,
    };
    final kinds = [
      for (final kind in TrainingKind.values)
        if (kind == TrainingKind.gym || widget.activities.any((a) => TrainingKind.of(a.kind) == kind)) kind,
    ];
    final name = _periodName(_period, buckets[_selected].start, isCurrent: _selected == _columnCount - 1);
    final summary = buckets[_selected].summary;
    final top = buckets.map((b) => b.summary.seconds).reduce(max).toDouble();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('All Training', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          _PeriodChips(
            period: _period,
            onChanged: (period) => setState(() {
              _period = period;
              _selected = _columnCount - 1;
            }),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(formatTrainingTime(summary.seconds), style: AppTypography.metric(context)),
          Text(
            summary.sessions == 0
                ? '$name · nothing logged'
                : '$name · ${_sessions(summary.sessions)} on '
                      '${summary.activeDays == 1 ? '1 day' : '${summary.activeDays} days'}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final kind in kinds)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: kind.color, borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: kind.label,
                          style: theme.textTheme.titleSmall,
                          children: [
                            TextSpan(
                              text: '  ${_sessions(of(summary, kind).sessions)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(formatTrainingTime(of(summary, kind).seconds), style: AppTypography.metric(context, size: 14)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          _Columns(
            columns: [
              for (final b in buckets) [for (final kind in kinds) of(b.summary, kind).seconds.toDouble()],
            ],
            colors: [for (final kind in kinds) kind.color],
            labels: [for (final b in buckets) _axisDate(_period, b.start)],
            semantics: [
              for (final (i, b) in buckets.indexed)
                '${_periodName(_period, b.start, isCurrent: i == _columnCount - 1)}: '
                    '${formatTrainingTime(b.summary.seconds)}',
            ],
            height: 150,
            step: axisStep(top == 0 ? 3600 : top, isTime: true, parts: 3),
            selected: _selected,
            axisLabel: _axisTime,
            onSelected: (i) => setState(() => _selected = i),
          ),
        ],
      ),
    );
  }
}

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
          _Columns(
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
            axisLabel: showDistance ? _axisNumber : _axisTime,
            onSelected: (i) => setState(() => _selected = i),
          ),
        ],
      ),
    );
  }
}

/// Columns that can be tapped, each made up of one or more parts.
class _Columns extends StatelessWidget {
  const _Columns({
    required this.columns,
    required this.colors,
    required this.labels,
    required this.semantics,
    required this.step,
    required this.selected,
    required this.axisLabel,
    required this.onSelected,
    this.height = 180,
  });

  /// The parts of each column, from bottom to top.
  final List<List<double>> columns;

  /// One colour for each part.
  final List<Color> colors;
  final List<String> labels;

  /// What a screen reader says for each column.
  final List<String> semantics;
  final double step;
  final int selected;
  final String Function(double) axisLabel;
  final ValueChanged<int> onSelected;
  final double height;

  static const _labelHeight = 24.0;

  /// The parts on top of each other, with a small gap of [gap] between them.
  List<BarChartRodStackItem> _stack(List<double> parts, double gap, double alpha) {
    final items = <BarChartRodStackItem>[];
    var y = 0.0;
    for (final (i, value) in parts.indexed) {
      if (value <= 0) continue;
      final from = items.isEmpty ? y : y + min(gap, value / 2);
      y += value;
      items.add(BarChartRodStackItem(from, y, colors[i].withValues(alpha: alpha)));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: semantics.join(', '),
    child: ExcludeSemantics(
      // An axis has no room for very large text; the values are above it.
      child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Builder(builder: _chart)),
    ),
  );

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final values = [for (final parts in columns) parts.fold(0.0, (sum, v) => sum + v)];
    final style = theme.textTheme.labelSmall!.copyWith(
      fontSize: 10,
      letterSpacing: 0,
      fontFeatures: AppTypography.tabular,
    );
    double width(String text) => (TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout()).width;

    final top = max(1, (values.reduce(max) / step).ceil()) * step;
    final axisWidth = [for (var v = 0.0; v <= top; v += step) width(axisLabel(v))].reduce(max) + 8;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = (box.maxWidth - axisWidth) / values.length;
        // As many labels as fit side by side, always with the last one.
        final every = max(1, ((labels.map(width).reduce(max) + 8) / slot).ceil());
        final bar = min(24.0, slot * 0.62);
        return SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: top,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: theme.colorScheme.outline.withValues(alpha: 0.6), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: step,
                    reservedSize: axisWidth,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      space: 6,
                      child: Text(axisLabel(value), style: style),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _labelHeight,
                    getTitlesWidget: (x, meta) {
                      final i = x.toInt();
                      if ((labels.length - 1 - i) % every != 0) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        child: Text(labels[i], maxLines: 1, softWrap: false, style: style),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                handleBuiltInTouches: false,
                // The whole column can be tapped, also where nothing was done.
                allowTouchBarBackDraw: true,
                touchExtraThreshold: EdgeInsets.symmetric(horizontal: (slot - bar) / 2, vertical: 24),
                touchCallback: (event, response) {
                  final i = response?.spot?.touchedBarGroupIndex;
                  if (i != null && i != selected && event.isInterestedForInteractions) onSelected(i);
                },
              ),
              barGroups: [
                for (final (i, value) in values.indexed)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: value,
                        width: bar,
                        // Shows between the parts and through the paler columns.
                        color: value == 0 ? Colors.transparent : theme.colorScheme.surface,
                        rodStackItems: _stack(columns[i], 2 * top / (height - _labelHeight), i == selected ? 1 : 0.42),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: top,
                          color: i == selected
                              ? theme.colorScheme.onSurface.withValues(alpha: 0.05)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            duration: Duration.zero,
          ),
        );
      },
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
                      _Progress.duration when step >= 60 => _axisTime,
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
