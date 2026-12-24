import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';

/// Single plotted telemetry sample rendered on [AnalyticsGridLineChart].
@immutable
class AnalyticsChartPoint {
  const AnalyticsChartPoint({
    required this.date,
    required this.value,
    required this.formattedValue,
    this.tooltipTitle,
    this.isHighlighted = false,
  });

  final DateTime date;
  final double value;
  final String formattedValue;
  final String? tooltipTitle;
  final bool isHighlighted;
}

/// Clean Hevy-inspired progression line chart with crisp visible square grid
/// background, prominent line with shadow glow, data points, and touch tooltip.
class AnalyticsGridLineChart extends StatelessWidget {
  const AnalyticsGridLineChart({
    super.key,
    required this.points,
    this.lineColor,
    this.highlightColor = AppColors.gold,
    this.height = 215,
    this.curved = false,
    this.yUnitLabel = '',
    this.axisStep,
    this.axisLabel,
    this.lowerIsBetter = false,
  });

  final List<AnalyticsChartPoint> points;
  final Color? lineColor;
  final Color highlightColor;
  final double height;
  final bool curved;
  final String yUnitLabel;

  /// Distance between the horizontal lines, for round numbers on the axis.
  final double? axisStep;
  final String Function(double value)? axisLabel;

  /// Draws small values at the top, so that a faster pace goes up.
  final bool lowerIsBetter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = lineColor ?? scheme.primary;
    final gridColor = scheme.outline.withValues(alpha: isDark ? 0.52 : 0.42);
    final borderColor = scheme.outline.withValues(alpha: isDark ? 0.72 : 0.62);

    var minYVal = points.first.value;
    var maxYVal = points.first.value;
    for (final pt in points) {
      if (pt.value < minYVal) minYVal = pt.value;
      if (pt.value > maxYVal) maxYVal = pt.value;
    }

    final span = (maxYVal - minYVal).abs();
    final pad = span < 1e-6 ? math.max(maxYVal.abs() * 0.25, 1.0) : span * 0.16;
    var chartMinY = math.max(0.0, minYVal - pad * 0.5);
    var chartMaxY = maxYVal + pad;
    final yRange = math.max(chartMaxY - chartMinY, 1.0);
    final yInterval = axisStep ?? math.max(yRange / 4.0, 0.25);
    if (axisStep != null) {
      chartMinY = (chartMinY / yInterval).floorToDouble() * yInterval;
      chartMaxY = (chartMaxY / yInterval).ceilToDouble() * yInterval;
    }
    // Upside down, a value is drawn as its negative.
    final sign = lowerIsBetter ? -1.0 : 1.0;
    if (lowerIsBetter) (chartMinY, chartMaxY) = (-chartMaxY, -chartMinY);

    final count = points.length;
    // Room for the whole first and last dot.
    final edge = count == 1 ? 0.5 : (count - 1) * 0.025;
    final minX = -edge;
    final maxX = count - 1 + edge;
    final xInterval = count <= 1 ? 0.25 : math.max((count - 1) / 4.0, 1.0);

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: chartMinY,
          maxY: chartMaxY,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: true,
            drawHorizontalLine: true,
            drawVerticalLine: true,
            horizontalInterval: yInterval,
            verticalInterval: xInterval,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: gridColor, strokeWidth: 0.9),
            getDrawingVerticalLine: (_) =>
                FlLine(color: gridColor, strokeWidth: 0.9),
          ),
          borderData: FlBorderData(
            show: true,
            border: Border.all(color: borderColor, width: 1.0),
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            getTouchedSpotIndicator: (barData, spotIndexes) {
              return spotIndexes.map((idx) {
                return TouchedSpotIndicatorData(
                  FlLine(
                    color: accent.withValues(alpha: 0.65),
                    strokeWidth: 1.5,
                    dashArray: const [4, 3],
                  ),
                  FlDotData(
                    show: true,
                    getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                      radius: 6,
                      color: accent,
                      strokeWidth: 2.2,
                      strokeColor: scheme.surface,
                    ),
                  ),
                );
              }).toList();
            },
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => isDark
                  ? scheme.surfaceContainerHighest
                  : scheme.onSurface,
              tooltipBorder: BorderSide(color: accent.withValues(alpha: 0.5)),
              getTooltipItems: (spots) => spots.map((spot) {
                final i = spot.spotIndex;
                if (i < 0 || i >= points.length) return null;
                final pt = points[i];
                final titlePart = pt.tooltipTitle != null && pt.tooltipTitle!.isNotEmpty
                    ? '${pt.tooltipTitle} • '
                    : '';
                return LineTooltipItem(
                  '${pt.formattedValue}\n$titlePart${DateFormat.MMMd().format(pt.date)}',
                  TextStyle(
                    color: isDark ? scheme.onSurface : scheme.surface,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    fontFeatures: AppTypography.tabular,
                  ),
                );
              }).toList(),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: yInterval,
                getTitlesWidget: (value, meta) {
                  if (value == meta.min || value == meta.max) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      axisLabel?.call(value * sign) ?? _compactAxisLabel(value * sign, yUnitLabel),
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: AppTypography.tabular,
                        fontSize: 10,
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 1,
                getTitlesWidget: (x, _) {
                  final idx = x.toInt();
                  if (idx < 0 || idx >= points.length || x != idx.toDouble()) {
                    return const SizedBox.shrink();
                  }
                  if (points.length > 4 &&
                      idx != 0 &&
                      idx != points.length - 1 &&
                      idx != points.length ~/ 2) {
                    return const SizedBox.shrink();
                  }
                  final pt = points[idx];
                  return Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      pt.isHighlighted
                          ? 'Now'
                          : DateFormat.MMMd().format(pt.date),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: pt.isHighlighted ? highlightColor : null,
                        fontWeight: pt.isHighlighted ? FontWeight.w700 : null,
                        fontSize: 10,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              isCurved: curved && points.length > 2,
              preventCurveOverShooting: true,
              color: accent,
              barWidth: 3.0,
              isStrokeCapRound: true,
              isStrokeJoinRound: true,
              shadow: Shadow(
                color: accent.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    accent.withValues(alpha: 0.22),
                    accent.withValues(alpha: 0.01),
                  ],
                ),
              ),
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, _, _, idx) {
                  final pt = idx >= 0 && idx < points.length ? points[idx] : null;
                  final highlighted = pt?.isHighlighted ?? false;
                  final baseRadius = highlighted
                      ? 5.0
                      : (points.length > 22 ? 2.6 : 4.0);
                  return FlDotCirclePainter(
                    radius: baseRadius,
                    color: highlighted ? highlightColor : accent,
                    strokeWidth: 1.8,
                    strokeColor: scheme.surface,
                  );
                },
              ),
              spots: points
                  .asMap()
                  .entries
                  .map((e) => FlSpot(e.key.toDouble(), e.value.value * sign))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  static String _compactAxisLabel(double value, String unit) {
    final absV = value.abs();
    String numText;
    if (absV >= 10000) {
      numText = '${(value / 1000).toStringAsFixed(0)}k';
    } else if (absV >= 1000) {
      numText = '${(value / 1000).toStringAsFixed(1)}k';
    } else if ((value - value.roundToDouble()).abs() < 0.05) {
      numText = value.round().toString();
    } else {
      numText = value.toStringAsFixed(1);
    }
    return unit.isEmpty ? numText : numText;
  }
}

/// Framed analytics chart card with title, subtitle/badge, metric header, and
/// empty placeholder.
class AnalyticsChartCard extends StatelessWidget {
  const AnalyticsChartCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.headerSlot,
    required this.isEmpty,
    required this.emptyText,
    required this.chart,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? headerSlot;
  final bool isEmpty;
  final String emptyText;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (headerSlot != null) ...[
            const SizedBox(height: AppSpacing.sm),
            headerSlot!,
          ],
          const SizedBox(height: AppSpacing.md),
          if (isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Center(
                child: Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            chart,
        ],
      ),
    );
  }
}
