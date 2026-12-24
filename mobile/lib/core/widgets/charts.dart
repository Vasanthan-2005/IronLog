import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

// The charts of the app. They all work the same way: the tapped column, point or day is told in
// words above or below the chart by the widget around it, so nothing hides under the finger.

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
String axisTime(double seconds) {
  final minutes = (seconds / 60).round();
  if (minutes < 60) return '$minutes min';
  return minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60}h ${minutes % 60}m';
}

final _plain = NumberFormat('#,##0.##');
final _compact = NumberFormat.compact();

/// Numbers on an axis that goes up to [top]: in full, and short from ten thousand on.
String Function(double value) axisNumbers(double top) =>
    top < 10000 ? _plain.format : (value) => value == 0 ? '0' : _compact.format(value);

/// A dashed line across a chart, with its name.
typedef ChartReference = ({double value, String label});

/// Text on an axis has no room to grow far; the values are also told in words.
Widget _onAxis({required String semantics, required WidgetBuilder builder}) => Semantics(
  container: true,
  label: semantics,
  child: ExcludeSemantics(
    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Builder(builder: builder)),
  ),
);

TextStyle _axisStyle(BuildContext context) => Theme.of(context).textTheme.labelSmall!.copyWith(
  fontSize: 10,
  letterSpacing: 0,
  fontFeatures: AppTypography.tabular,
);

double _widthOf(BuildContext context, String text, TextStyle style) => (TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: Directionality.of(context),
  textScaler: MediaQuery.textScalerOf(context),
)..layout()).width;

FlLine _gridLine(BuildContext context) =>
    FlLine(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.6), strokeWidth: 1);

ExtraLinesData _references(BuildContext context, ChartReference? reference, TextStyle style) => ExtraLinesData(
  horizontalLines: [
    if (reference != null)
      HorizontalLine(
        y: reference.value,
        strokeWidth: 1.5,
        dashArray: const [6, 4],
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        label: HorizontalLineLabel(
          show: true,
          alignment: Alignment.topRight,
          padding: const EdgeInsets.only(right: 2, bottom: 2),
          style: style.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          labelResolver: (_) => reference.label,
        ),
      ),
  ],
);

/// Columns that can be tapped, each made up of one or more parts.
class ColumnChart extends StatelessWidget {
  const ColumnChart({
    super.key,
    required this.columns,
    required this.colors,
    required this.labels,
    required this.semantics,
    required this.step,
    required this.axisLabel,
    required this.selected,
    required this.onSelected,
    this.reference,
    this.height = 180,
  });

  /// The parts of each column, from bottom to top.
  final List<List<double>> columns;

  /// One colour for each part.
  final List<Color> colors;
  final List<String> labels;

  /// What a screen reader says for each column.
  final List<String> semantics;

  /// Distance between the lines of the axis.
  final double step;
  final String Function(double) axisLabel;

  /// The column that stands out; all of them when there is none.
  final int? selected;
  final ValueChanged<int> onSelected;
  final ChartReference? reference;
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
  Widget build(BuildContext context) => _onAxis(semantics: semantics.join(', '), builder: _chart);

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final values = [for (final parts in columns) parts.fold(0.0, (sum, v) => sum + v)];
    final style = _axisStyle(context);
    double width(String text) => _widthOf(context, text, style);

    final highest = max(values.fold(0.0, max), reference?.value ?? 0);
    final top = max(1, (highest / step - 1e-9).ceil()) * step;
    final axisWidth = [for (var v = 0.0; v <= top; v += step) width(axisLabel(v))].reduce(max) + 8;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = (box.maxWidth - axisWidth) / max(1, values.length);
        // As many labels as fit side by side, always with the last one.
        final every = max(1, ((labels.map(width).fold(0.0, max) + 8) / slot).ceil());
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
                getDrawingHorizontalLine: (_) => _gridLine(context),
              ),
              extraLinesData: _references(context, reference, style),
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
                      if (i >= labels.length || (labels.length - 1 - i) % every != 0) {
                        return const SizedBox.shrink();
                      }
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
                        rodStackItems: _stack(
                          columns[i],
                          2 * top / (height - _labelHeight),
                          selected == null || i == selected ? 1 : 0.42,
                        ),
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

typedef TrendPoint = ({DateTime date, double value});

/// A line through values over time. The axis is real time, so a break shows as a break. It need
/// not begin at zero, or small progress could not be seen; the numbers beside it say where.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.points,
    required this.color,
    required this.semantics,
    required this.selected,
    required this.onSelected,
    this.isTime = false,
    this.axisLabel,
    this.reference,
    this.height = 190,
  });

  /// From the oldest to the latest, at least one.
  final List<TrendPoint> points;
  final Color color;
  final List<String> semantics;

  /// The point that stands out; the latest one when there is none.
  final int? selected;
  final ValueChanged<int> onSelected;

  /// The values are seconds.
  final bool isTime;
  final String Function(double)? axisLabel;
  final ChartReference? reference;
  final double height;

  /// More points than this are a line without dots.
  static const _mostDots = 24;

  @override
  Widget build(BuildContext context) => _onAxis(semantics: semantics.join(', '), builder: _chart);

  Widget _chart(BuildContext context) {
    final theme = Theme.of(context);
    final style = _axisStyle(context);
    final values = [for (final p in points) p.value, ?reference?.value];
    final lowest = values.reduce(min);
    final highest = values.reduce(max);
    final span = highest - lowest;
    // Equal values still need a scale, and tiny changes should not look like leaps.
    final range = max(span * 1.3, max(highest.abs() * 0.08, isTime ? 20.0 : 0.5));
    final step = axisStep(range, isTime: isTime);
    final minY = max(0.0, ((lowest - (range - span) / 2) / step).floorToDouble() * step);
    final maxY = max(minY + step, ((highest + (range - span) / 2) / step).ceilToDouble() * step);
    final format = axisLabel ?? (isTime ? axisTime : axisNumbers(maxY));
    final axisWidth =
        [for (var v = minY; v <= maxY + step / 2; v += step) _widthOf(context, format(v), style)].reduce(max) + 8;

    final first = points.first.date;
    double xOf(DateTime date) => date.difference(first).inMinutes / (24 * 60);
    final last = xOf(points.last.date);
    final minX = last == 0 ? -1.0 : 0.0;
    final maxX = last == 0 ? 1.0 : last;
    final shown = selected ?? points.length - 1;
    final dateFormat = last > 330
        ? DateFormat.yMMM()
        : last < 1
        ? DateFormat.Hm()
        : DateFormat.MMMd();

    return LayoutBuilder(
      builder: (context, box) {
        final labelWidth = _widthOf(context, dateFormat.format(DateTime(2026, 12, 28, 20, 40)), style) + 14;
        // Not more dates than days, and only as many as fit side by side.
        final parts = min(4, ((box.maxWidth - axisWidth) / labelWidth).floor() - 1).clamp(1, max(1, last.floor()));
        return SizedBox(
          height: height,
          child: LineChart(
            LineChartData(
              minX: minX,
              maxX: maxX,
              minY: minY,
              maxY: maxY,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => _gridLine(context),
              ),
              extraLinesData: _references(context, reference, style),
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
                      child: Text(format(value), style: style),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: last == 0 ? 1 : last / parts,
                    reservedSize: 24,
                    getTitlesWidget: (x, meta) {
                      if (last == 0 && x != 0) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                        child: Text(
                          dateFormat.format(first.add(Duration(minutes: (x * 24 * 60).round()))),
                          maxLines: 1,
                          softWrap: false,
                          style: style,
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                handleBuiltInTouches: false,
                // The nearest point, wherever the finger is.
                touchSpotThreshold: double.infinity,
                getTouchedSpotIndicator: (_, indexes) => [
                  for (final _ in indexes)
                    TouchedSpotIndicatorData(
                      FlLine(color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6), strokeWidth: 1),
                      FlDotData(getDotPainter: (_, _, _, _) => _dot(theme, 5.5)),
                    ),
                ],
                touchCallback: (event, response) {
                  final i = response?.lineBarSpots?.firstOrNull?.spotIndex;
                  if (i != null && i != selected && event.isInterestedForInteractions) onSelected(i);
                },
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [for (final p in points) FlSpot(xOf(p.date), p.value)],
                  color: color,
                  barWidth: 2,
                  isStrokeCapRound: true,
                  isStrokeJoinRound: true,
                  showingIndicators: [if (shown < points.length) shown],
                  dotData: FlDotData(
                    show: points.length <= _mostDots,
                    getDotPainter: (_, _, _, _) => _dot(theme, 4),
                  ),
                ),
              ],
            ),
            duration: Duration.zero,
          ),
        );
      },
    );
  }

  FlDotPainter _dot(ThemeData theme, double radius) => FlDotCirclePainter(
    radius: radius,
    color: color,
    strokeWidth: 2,
    strokeColor: theme.colorScheme.surface,
  );
}

/// The days of the last weeks, one column for each week. The more minutes of training, the
/// stronger the colour.
class TrainingHeatmap extends StatelessWidget {
  const TrainingHeatmap({
    super.key,
    required this.days,
    required this.today,
    required this.lastDay,
    required this.weeks,
    required this.weekStartDay,
    required this.selected,
    required this.onSelected,
    this.color,
  });

  final Map<DateTime, TrainingDay> days;
  final DateTime today;

  /// A day in the last column.
  final DateTime lastDay;
  final int weeks;
  final int weekStartDay;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;
  final Color? color;

  /// 0 for no training, then 1 to 4. A workout without a duration is still a workout.
  static int levelOf(TrainingDay? day) {
    if (day == null || day.sessions == 0) return 0;
    return switch (day.seconds) {
      >= 90 * 60 => 4,
      >= 60 * 60 => 3,
      >= 30 * 60 => 2,
      _ => 1,
    };
  }

  static Color colorOf(int level, ColorScheme scheme, [Color? color]) => level == 0
      ? scheme.surfaceContainerHighest.withValues(alpha: 0.7)
      : Color.lerp(scheme.surface, color ?? scheme.primary, const [0.0, 0.34, 0.56, 0.78, 1.0][level])!;

  static const _monthRow = 18.0;
  static const _dayColumn = 30.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = addPeriods(
      TrainingPeriod.week,
      startOfPeriod(TrainingPeriod.week, lastDay, weekStartDay: weekStartDay),
      1 - weeks,
    );
    final labels = theme.textTheme.labelSmall!.copyWith(fontSize: 10, letterSpacing: 0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxWidth - _dayColumn;
          final pitch = (room / weeks).clamp(18.0, 26.0);
          final size = Size(pitch * weeks, _monthRow + pitch * 7);
          DateTime? dayAt(Offset at) {
            final week = (at.dx / pitch).floor();
            final row = ((at.dy - _monthRow) / pitch).floor();
            if (week < 0 || week >= weeks || row < 0 || row > 6) return null;
            final day = DateTime(first.year, first.month, first.day + week * 7 + row);
            return day.isAfter(today) ? null : day;
          }

          return SizedBox(
            height: size.height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: _dayColumn,
                    child: Stack(
                      children: [
                        for (final row in const [1, 3, 5])
                          Positioned(
                            top: _monthRow + pitch * row,
                            height: pitch,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                DateFormat.E().format(DateTime(first.year, first.month, first.day + row)),
                                style: labels,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    // Begins at the latest week.
                    reverse: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        if (dayAt(details.localPosition) case final day?) onSelected(day);
                      },
                      child: CustomPaint(
                        size: size,
                        painter: _HeatmapPainter(
                          days: days,
                          first: first,
                          today: today,
                          weeks: weeks,
                          pitch: pitch,
                          top: _monthRow,
                          selected: selected,
                          colors: [for (var level = 0; level <= 4; level++) colorOf(level, theme.colorScheme, color)],
                          ink: theme.colorScheme.onSurface,
                          labels: labels,
                          textScaler: MediaQuery.textScalerOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  _HeatmapPainter({
    required this.days,
    required this.first,
    required this.today,
    required this.weeks,
    required this.pitch,
    required this.top,
    required this.selected,
    required this.colors,
    required this.ink,
    required this.labels,
    required this.textScaler,
  });

  final Map<DateTime, TrainingDay> days;
  final DateTime first;
  final DateTime today;
  final int weeks;
  final double pitch;
  final double top;
  final DateTime? selected;
  final List<Color> colors;
  final Color ink;
  final TextStyle labels;
  final TextScaler textScaler;

  Iterable<(DateTime day, Rect cell)> get _cells sync* {
    for (var i = 0; i < weeks * 7; i++) {
      final day = DateTime(first.year, first.month, first.day + i);
      if (day.isAfter(today)) return;
      yield (day, Rect.fromLTWH((i ~/ 7) * pitch, top + (i % 7) * pitch, pitch - 3, pitch - 3));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    for (final (day, cell) in _cells) {
      fill.color = colors[TrainingHeatmap.levelOf(days[day])];
      canvas.drawRRect(RRect.fromRectAndRadius(cell, const Radius.circular(4)), fill);
      if (day == selected || day == today) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(cell.deflate(0.75), const Radius.circular(3.4)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = day == selected ? ink : ink.withValues(alpha: 0.4),
        );
      }
    }
    // The name of a month above the week with its first day.
    var free = 0.0;
    for (var week = 0; week < weeks; week++) {
      final start = DateTime(first.year, first.month, first.day + week * 7);
      final end = DateTime(first.year, first.month, first.day + week * 7 + 6);
      if (week > 0 && end.day > 7) continue;
      final x = week * pitch;
      final name = TextPainter(
        text: TextSpan(text: DateFormat.MMM().format(week == 0 ? start : end), style: labels),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      // The month the first column is still in gives way to the next one.
      if (week == 0 && start.day > 14) continue;
      if (x < free || x + name.width > size.width) continue;
      name.paint(canvas, Offset(x, 0));
      free = x + name.width + 6;
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (_) => [
    for (final (day, cell) in _cells)
      if (days[day] case final training?)
        CustomPainterSemantics(
          rect: cell,
          properties: SemanticsProperties(
            label:
                '${DateFormat.MMMMd().format(day)}: ${training.sessions} '
                '${training.sessions == 1 ? 'session' : 'sessions'}, ${axisTime(training.seconds.toDouble())}',
            textDirection: TextDirection.ltr,
          ),
        ),
  ];

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.days != days ||
      old.first != first ||
      old.today != today ||
      old.weeks != weeks ||
      old.pitch != pitch ||
      old.selected != selected ||
      old.ink != ink ||
      old.colors.last != colors.last;

  @override
  bool shouldRebuildSemantics(_HeatmapPainter old) => shouldRepaint(old);
}

/// How far something is, from 0 to 1.
class MeterBar extends StatelessWidget {
  const MeterBar({super.key, required this.value, this.color, this.height = 8});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? Theme.of(context).colorScheme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: fill.withValues(alpha: 0.16),
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: value.clamp(0, 1),
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A number with its name and, where there is something to compare with, how it changed.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.change, this.note, this.isNeutral = false});

  final String label;
  final String value;

  /// In percent.
  final double? change;

  /// Instead of a change, or behind it.
  final String? note;

  /// More is neither better nor worse.
  final bool isNeutral;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall!;
    final percent = change?.round();
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: small, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, maxLines: 1, style: AppTypography.metric(context, size: 20)),
          ),
          if (percent != null || note != null) ...[
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: [
                  if (percent != null && percent != 0)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        percent > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                        size: 13,
                        color: percent > 0 && !isNeutral ? AppColors.success : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (percent != null)
                    TextSpan(
                      text: percent == 0 ? 'No change' : ' ${percent.abs()}%',
                      semanticsLabel: switch (percent) {
                        0 => 'no change',
                        > 0 => '$percent percent more',
                        _ => '${-percent} percent less',
                      },
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  if (percent != null && note != null) const TextSpan(text: '  '),
                  if (note != null) TextSpan(text: note),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: small,
            ),
          ],
        ],
      ),
    );
  }
}

/// Tiles in rows, separated by fine lines instead of a frame around each.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.tiles, this.columns = 2});

  final List<Widget> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = 0; row < tiles.length; row += columns) ...[
        if (row > 0) const Divider(),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = row; i < row + columns; i++) ...[
                if (i > row) const VerticalDivider(),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      i == row ? 0 : AppSpacing.md,
                      AppSpacing.sm,
                      i == row + columns - 1 ? 0 : AppSpacing.xs,
                      AppSpacing.sm,
                    ),
                    child: i < tiles.length ? tiles[i] : const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}
