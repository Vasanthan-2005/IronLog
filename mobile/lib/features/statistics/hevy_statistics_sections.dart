import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

enum ProgressGraphMetric {
  volume('Volume'),
  effectiveVolume('Est. Effective'),
  sets('Sets'),
  reps('Reps'),
  duration('Duration'),
  isometricHold('Hold Time');

  const ProgressGraphMetric(this.label);
  final String label;
}

/// Interactive Hevy-inspired progress chart card with selectable metrics
/// (Volume, Sets, Reps, Duration) and square-grid progression line rendering.
class StatisticsProgressGraphsCard extends StatefulWidget {
  const StatisticsProgressGraphsCard({
    super.key,
    required this.stats,
    required this.weightUnit,
    required this.range,
  });

  final TrainingDashboardStats stats;
  final WeightUnit weightUnit;
  final TimeFilterRange range;

  @override
  State<StatisticsProgressGraphsCard> createState() =>
      _StatisticsProgressGraphsCardState();
}

class _StatisticsProgressGraphsCardState
    extends State<StatisticsProgressGraphsCard> {
  ProgressGraphMetric _metric = ProgressGraphMetric.volume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stats = widget.stats;
    final wu = widget.weightUnit;

    final rawSeries = switch (_metric) {
      ProgressGraphMetric.volume => stats.volumeSeries,
      ProgressGraphMetric.effectiveVolume => stats.estimatedEffectiveVolumeSeries,
      ProgressGraphMetric.sets => stats.setsSeries,
      ProgressGraphMetric.reps => stats.repsSeries,
      ProgressGraphMetric.duration => stats.durationSeries,
      ProgressGraphMetric.isometricHold => stats.isometricDurationSeries,
    };

    // Keep positive entries for weighted volume / isometric duration unless user only logged bodyweight sets.
    final filtered = (_metric == ProgressGraphMetric.volume ||
            _metric == ProgressGraphMetric.effectiveVolume ||
            _metric == ProgressGraphMetric.isometricHold)
        ? rawSeries.where((p) => p.value > 0).toList()
        : rawSeries;

    final points = filtered.map((p) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        p.timestampMs,
        isUtc: true,
      ).toLocal();
      late final double val;
      late final String formatted;
      switch (_metric) {
        case ProgressGraphMetric.volume:
        case ProgressGraphMetric.effectiveVolume:
          val = UnitConverter.gramsToWeight(p.value, wu);
          formatted = '${val.round()} ${wu.label}';
        case ProgressGraphMetric.sets:
          val = p.value.toDouble();
          formatted = '${p.value} sets';
        case ProgressGraphMetric.reps:
          val = p.value.toDouble();
          formatted = '${p.value} reps';
        case ProgressGraphMetric.duration:
          val = (p.value / 60.0);
          formatted = UnitConverter.formatDuration(p.value);
        case ProgressGraphMetric.isometricHold:
          val = p.value.toDouble();
          formatted = UnitConverter.formatDuration(p.value);
      }
      return AnalyticsChartPoint(
        date: dt,
        value: val,
        formattedValue: formatted,
        tooltipTitle: p.label,
      );
    }).toList();

    final summaryValue = switch (_metric) {
      ProgressGraphMetric.volume =>
        '${UnitConverter.gramsToWeight(stats.totalVolumeGramReps, wu).round()} ${wu.label}',
      ProgressGraphMetric.effectiveVolume =>
        '${UnitConverter.gramsToWeight(stats.estimatedEffectiveVolumeGramReps, wu).round()} ${wu.label}',
      ProgressGraphMetric.sets => '${stats.totalCompletedSets} sets',
      ProgressGraphMetric.reps => '${stats.totalReps} reps',
      ProgressGraphMetric.duration =>
        UnitConverter.formatDuration(stats.averageWorkoutDurationSeconds),
      ProgressGraphMetric.isometricHold =>
        UnitConverter.formatDuration(
          stats.totalDurationVolumeSeconds > stats.isometricDurationSeconds
              ? stats.totalDurationVolumeSeconds
              : stats.isometricDurationSeconds,
        ),
    };

    final deltaLabel = _computePeriodDeltaLabel(stats, _metric, widget.range);

    return AnalyticsChartCard(
      title: 'Workout Progress',
      subtitle: '${widget.range.label} · ${_metric.label} per session',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
        ),
        child: Text(
          summaryValue,
          style: AppTypography.metric(context, size: 13).copyWith(
            color: scheme.primary,
          ),
        ),
      ),
      headerSlot: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ProgressGraphMetric.values.map((m) {
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: AppChip(
                    label: m.label,
                    selected: _metric == m,
                    onTap: () => setState(() => _metric = m),
                  ),
                );
              }).toList(),
            ),
          ),
          if (deltaLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (deltaLabel.positive ? AppColors.success : AppColors.warning)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                deltaLabel.text,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: deltaLabel.positive
                      ? AppColors.success
                      : AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
      isEmpty: points.isEmpty,
      emptyText: 'Complete workouts in ${widget.range.label} to chart ${_metric.label.toLowerCase()}.',
      chart: AnalyticsGridLineChart(
        height: 220,
        points: points,
        yUnitLabel: (_metric == ProgressGraphMetric.volume ||
                _metric == ProgressGraphMetric.effectiveVolume)
            ? wu.label
            : (_metric == ProgressGraphMetric.isometricHold ? 's' : ''),
      ),
    );
  }

  ({String text, bool positive})? _computePeriodDeltaLabel(
    TrainingDashboardStats stats,
    ProgressGraphMetric metric,
    TimeFilterRange range,
  ) {
    if (range == TimeFilterRange.allTime || range == TimeFilterRange.custom) {
      return null;
    }
    final (int cur, int prev, String noun) = switch (metric) {
      ProgressGraphMetric.volume => (
        stats.totalVolumeGramReps,
        stats.previousPeriodVolumeGramReps,
        'volume',
      ),
      ProgressGraphMetric.effectiveVolume => (
        stats.estimatedEffectiveVolumeGramReps,
        stats.previousPeriodVolumeGramReps,
        'eff. volume',
      ),
      ProgressGraphMetric.sets => (
        stats.totalCompletedSets,
        stats.previousPeriodSets,
        'sets',
      ),
      ProgressGraphMetric.reps => (
        stats.totalReps,
        stats.previousPeriodReps,
        'reps',
      ),
      ProgressGraphMetric.duration => (
        stats.totalWorkouts,
        stats.previousPeriodWorkouts,
        'workouts',
      ),
      ProgressGraphMetric.isometricHold => (
        stats.totalDurationVolumeSeconds > stats.isometricDurationSeconds
            ? stats.totalDurationVolumeSeconds
            : stats.isometricDurationSeconds,
        0,
        'hold sec',
      ),
    };
    if (prev <= 0 && cur <= 0) return null;
    if (prev <= 0) {
      return (text: 'New $noun baseline vs prior ${range.label}', positive: true);
    }
    final pct = (((cur - prev) / prev) * 100).round();
    final sign = pct >= 0 ? '+' : '';
    return (
      text: '$sign$pct% $noun vs prior ${range.label}',
      positive: pct >= 0,
    );
  }
}

/// Personal Records count + latest PR highlights banner for Statistics.
class StatisticsPersonalRecordsSection extends StatelessWidget {
  const StatisticsPersonalRecordsSection({
    super.key,
    required this.stats,
    required this.weightUnit,
    required this.range,
  });

  final TrainingDashboardStats stats;
  final WeightUnit weightUnit;
  final TimeFilterRange range;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Personal Records (PRs)',
          subtitle: '${stats.prCountInRange} achieved in ${range.label}',
        ),
        const SizedBox(height: AppSpacing.xs),
        AppCard(
          child: stats.recentRecords.isEmpty
              ? Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.goldSoft,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: const Icon(
                        Icons.emoji_events_outlined,
                        color: AppColors.gold,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Log heavy top sets or new rep peaks to unlock Personal Records here.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.goldSoft,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: const Icon(
                            Icons.emoji_events_rounded,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${stats.prCountInRange} Personal Record${stats.prCountInRange == 1 ? '' : 's'}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Latest verified milestones (${range.label})',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _PrTimelineMiniChart(records: stats.recentRecords),
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(),
                    const SizedBox(height: AppSpacing.xs),
                    ...stats.recentRecords.take(4).map((pr) {
                      final dt = DateTime.fromMillisecondsSinceEpoch(
                        pr.achievedAtMs,
                        isUtc: true,
                      ).toLocal();
                      final valLabel = _formatPrValue(pr, weightUnit);
                      return InkWell(
                        onTap: () => context.push('/exercises/${pr.exerciseId}'),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.military_tech_rounded,
                                size: 18,
                                color: AppColors.gold,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pr.exerciseName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${pr.recordType.label} · ${DateFormat.MMMd().format(dt)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Text(
                                valLabel,
                                style: AppTypography.metric(context, size: 13)
                                    .copyWith(color: scheme.primary),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
        ),
      ],
    );
  }

  static String _formatPrValue(RecentPersonalRecord pr, WeightUnit wu) {
    return switch (pr.recordType) {
      PersonalRecordType.heaviestWeight ||
      PersonalRecordType.estimated1Rm =>
        UnitConverter.formatWeight(pr.valuePrimary, wu),
      PersonalRecordType.bestSetVolume ||
      PersonalRecordType.bestWorkoutVolume =>
        '${UnitConverter.gramsToWeight(pr.valuePrimary, wu).round()} ${wu.label}',
      PersonalRecordType.bestReps => '${pr.valuePrimary} reps',
      PersonalRecordType.longestDuration =>
        UnitConverter.formatDuration(pr.valuePrimary),
      PersonalRecordType.greatestDistance =>
        '${(pr.valuePrimary / 1000).toStringAsFixed(0)} m',
    };
  }
}

/// Muscle Group Analytics section: weekly volume per muscle, distribution shares,
/// and Frequently Trained vs Undertrained muscle group diagnostics.
class StatisticsMuscleAnalyticsSection extends StatelessWidget {
  const StatisticsMuscleAnalyticsSection({
    super.key,
    required this.stats,
    required this.weightUnit,
  });

  final TrainingDashboardStats stats;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final weeklyList = stats.weeklyMuscleStats
        .where((m) => m.weeklySetCount > 0 || m.setCount > 0)
        .toList();
    final maxWeeklySets = weeklyList.isEmpty
        ? 1
        : weeklyList
              .map((e) => e.weeklySetCount > 0 ? e.weeklySetCount : e.setCount)
              .reduce((a, b) => a > b ? a : b)
              .clamp(1, 99999);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Muscle Group Analytics',
          subtitle: 'Weekly training volume, balance & distribution',
          actionLabel: 'Breakdown',
          onAction: () => context.push('/statistics/sets-per-muscle'),
        ),
        const SizedBox(height: AppSpacing.xs),

        // Frequently trained vs Undertrained comparison cards
        if (stats.totalWorkouts > 0) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  borderColor: AppColors.success.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 16,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Most Trained',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (stats.frequentlyTrainedMuscles.isEmpty)
                        Text('No active groups', style: theme.textTheme.bodySmall)
                      else
                        ...stats.frequentlyTrainedMuscles.take(3).map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    m.muscleName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${m.setCount} sets',
                                  style: AppTypography.metric(context, size: 11)
                                      .copyWith(color: AppColors.success),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  borderColor: AppColors.warning.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.balance_rounded,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Undertrained (7d)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (stats.undertrainedMuscles.isEmpty)
                        Text(
                          'Balanced weekly load',
                          style: theme.textTheme.bodySmall,
                        )
                      else
                        ...stats.undertrainedMuscles.take(3).map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    m.muscleName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${m.weeklySetCount} sets',
                                  style: AppTypography.metric(context, size: 11)
                                      .copyWith(color: AppColors.warning),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Weekly Volume per Muscle Group Card
        AppCard(
          child: weeklyList.isEmpty
              ? Text(
                  'Complete workouts to track weekly training volume and set distribution per muscle group.',
                  style: theme.textTheme.bodySmall,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Weekly Volume by Muscle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '7d / Period',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...weeklyList.take(6).map((m) {
                      final wkVol = UnitConverter.gramsToWeight(
                        m.weeklyVolumeGramReps,
                        weightUnit,
                      ).round();
                      final periodVol = UnitConverter.gramsToWeight(
                        m.volumeGramReps,
                        weightUnit,
                      ).round();
                      final barRatio =
                          ((m.weeklySetCount > 0 ? m.weeklySetCount : m.setCount) /
                                  maxWeeklySets)
                              .clamp(0.0, 1.0);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    m.muscleName,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${m.weeklySetCount} sets · $wkVol ${weightUnit.label}/wk',
                                  style: AppTypography.metric(context, size: 12)
                                      .copyWith(color: scheme.primary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                    child: LinearProgressIndicator(
                                      value: barRatio,
                                      minHeight: 7,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  '$periodVol ${weightUnit.label}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                  ),
                                ),
                              ],
                            ),
                            if (m.weeklyIndirectSets > 0 ||
                                m.stabilizerExposures > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Direct: ${m.weeklyDirectSets.toStringAsFixed(1)} · Indirect: ${m.weeklyIndirectSets.toStringAsFixed(1)}${m.stabilizerExposures > 0 ? ' · Stabilizer: ${m.stabilizerExposures} sets' : ''}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
        ),
        // Muscle Group Volume Bar Chart
        if (weeklyList.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Muscle Volume Comparison (${weightUnit.label})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Volume distribution across trained muscles in selected window',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 195,
                  child: BarChart(
                    BarChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: scheme.outline.withValues(alpha: 0.35),
                          strokeWidth: 0.8,
                        ),
                      ),
                      borderData: FlBorderData(
                        show: true,
                        border: Border.all(
                          color: scheme.outline.withValues(alpha: 0.45),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (group, _, rod, _) {
                            final entry = weeklyList[group.x];
                            return BarTooltipItem(
                              '${entry.muscleName}\n${rod.toY.round()} ${weightUnit.label} · ${entry.setCount} sets',
                              TextStyle(
                                color: scheme.onInverseSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (x, _) {
                              final idx = x.toInt();
                              final visible = weeklyList.take(7).toList();
                              if (idx < 0 || idx >= visible.length) {
                                return const SizedBox.shrink();
                              }
                              final shortName = visible[idx].muscleName.length > 6
                                  ? visible[idx].muscleName.substring(0, 6)
                                  : visible[idx].muscleName;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  shortName,
                                  style: theme.textTheme.labelSmall,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: weeklyList.take(7).toList().asMap().entries.map((e) {
                        final vol = UnitConverter.gramsToWeight(
                          e.value.volumeGramReps,
                          weightUnit,
                        );
                        final barVal = vol > 0 ? vol : e.value.setCount.toDouble();
                        return BarChartGroupData(
                          x: e.key,
                          barRods: [
                            BarChartRodData(
                              toY: barVal,
                              width: 16,
                              borderRadius: BorderRadius.circular(5),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  scheme.primary.withValues(alpha: 0.65),
                                  scheme.primary,
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _PrTimelineMiniChart extends StatelessWidget {
  const _PrTimelineMiniChart({required this.records});

  final List<RecentPersonalRecord> records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (records.isEmpty) return const SizedBox.shrink();

    final byDay = <String, int>{};
    for (final r in records) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.achievedAtMs,
        isUtc: true,
      ).toLocal();
      final dk = DateFormat('MM/dd').format(dt);
      byDay[dk] = (byDay[dk] ?? 0) + 1;
    }
    final entries = byDay.entries.toList().reversed.take(10).toList();
    if (entries.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 110,
      child: BarChart(
        BarChartData(
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 20,
                getTitlesWidget: (x, _) {
                  final i = x.toInt();
                  if (i < 0 || i >= entries.length) return const SizedBox.shrink();
                  if (entries.length > 5 && i != 0 && i != entries.length - 1 && i != entries.length ~/ 2) {
                    return const SizedBox.shrink();
                  }
                  return Text(entries[i].key, style: theme.textTheme.labelSmall);
                },
              ),
            ),
          ),
          barGroups: entries.asMap().entries.map((e) {
            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: e.value.value.toDouble(),
                  width: 14,
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

/// Interactive 84-day (12-week) workout consistency heatmap powered by real SQLite workouts.
class StatisticsConsistencyHeatmapCard extends ConsumerStatefulWidget {
  const StatisticsConsistencyHeatmapCard({super.key});

  @override
  ConsumerState<StatisticsConsistencyHeatmapCard> createState() =>
      _StatisticsConsistencyHeatmapCardState();
}

class _StatisticsConsistencyHeatmapCardState
    extends ConsumerState<StatisticsConsistencyHeatmapCard> {
  String? _selectedDayInfo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final workouts =
        ref.watch(completedWorkoutsProvider).asData?.value ?? const <WorkoutEntity>[];

    final countsByDay = <DateTime, int>{};
    for (final w in workouts) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        w.startedAtMs,
        isUtc: true,
      ).toLocal();
      final day = DateTime(dt.year, dt.month, dt.day);
      countsByDay[day] = (countsByDay[day] ?? 0) + 1;
    }

    final todayLocal = DateTime.now();
    final todayDay = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    final days = List<DateTime>.generate(
      84,
      (idx) => todayDay.subtract(Duration(days: 83 - idx)),
    );
    var activeDaysIn84 = 0;
    for (final d in days) {
      if ((countsByDay[d] ?? 0) > 0) activeDaysIn84++;
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Workout Consistency Heatmap (12W)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '$activeDaysIn84 active days',
                style: AppTypography.metric(context, size: 12)
                    .copyWith(color: scheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (workouts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Complete workouts to light up your daily attendance calendar heatmap.',
                style: theme.textTheme.bodySmall,
              ),
            )
          else ...[
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: days.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 14,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemBuilder: (_, idx) {
                final d = days[idx];
                final cnt = countsByDay[d] ?? 0;
                final cellColor = switch (cnt) {
                  0 => scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  1 => scheme.primary.withValues(alpha: 0.45),
                  2 => scheme.primary.withValues(alpha: 0.78),
                  _ => scheme.primary,
                };
                return InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () => setState(() {
                    _selectedDayInfo = cnt > 0
                        ? '${DateFormat.MMMd().format(d)} · $cnt completed workout${cnt == 1 ? '' : 's'}'
                        : '${DateFormat.MMMd().format(d)} · Rest day';
                  }),
                  child: Container(
                    decoration: BoxDecoration(
                      color: cellColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _selectedDayInfo ?? 'Tap tile for day info',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Rest', style: theme.textTheme.labelSmall),
                    const SizedBox(width: 4),
                    for (final alpha in [0.18, 0.45, 0.78, 1.0])
                      Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsets.only(left: 3),
                        decoration: BoxDecoration(
                          color: alpha < 0.25
                              ? scheme.surfaceContainerHighest
                              : scheme.primary.withValues(alpha: alpha),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Side-by-side Current vs Previous Period volume & workload comparison card.
class StatisticsVolumeComparisonCard extends StatelessWidget {
  const StatisticsVolumeComparisonCard({
    super.key,
    required this.stats,
    required this.weightUnit,
    required this.range,
  });

  final TrainingDashboardStats stats;
  final WeightUnit weightUnit;
  final TimeFilterRange range;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currVol = UnitConverter.gramsToWeight(
      stats.totalVolumeGramReps,
      weightUnit,
    ).round();
    final prevVol = UnitConverter.gramsToWeight(
      stats.previousPeriodVolumeGramReps,
      weightUnit,
    ).round();
    final deltaVol = currVol - prevVol;
    final deltaWorkouts = stats.totalWorkouts - stats.previousPeriodWorkouts;
    final hasAny = currVol > 0 || prevVol > 0 || stats.totalWorkouts > 0 || stats.previousPeriodWorkouts > 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Period Comparison (${range.label})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '${deltaVol >= 0 ? '+' : ''}$deltaVol ${weightUnit.label}',
                style: AppTypography.metric(context, size: 13).copyWith(
                  color: deltaVol >= 0 ? AppColors.success : AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!hasAny)
            Text(
              'Complete workouts across periods to compare training volume and session frequency.',
              style: theme.textTheme.bodySmall,
            )
          else ...[
            SizedBox(
              height: 145,
              child: BarChart(
                BarChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: scheme.outline.withValues(alpha: 0.35),
                      strokeWidth: 0.8,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (x, _) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            x.toInt() == 0 ? 'Previous' : 'Current',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: prevVol.toDouble(),
                          width: 34,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
                    ),
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: currVol.toDouble(),
                          width: 34,
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Workouts: ${stats.totalWorkouts} vs ${stats.previousPeriodWorkouts} prev (${deltaWorkouts >= 0 ? '+$deltaWorkouts' : '$deltaWorkouts'}) · Sets: ${stats.totalCompletedSets} vs ${stats.previousPeriodSets} prev',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum ExerciseStatsChartType {
  weight('Weight'),
  volume('Volume'),
  reps('Reps'),
  oneRm('Est. 1RM'),
  longestDuration('Best Hold'),
  totalDuration('Total Time');

  const ExerciseStatsChartType(this.label);
  final String label;
}

/// Embedded Exercise-Level Analytics right inside Statistics: selectable exercise,
/// Weight/Volume/Reps/1RM progression graphs, Best Weight, PRs & historical sessions.
class StatisticsExerciseAnalyticsSection extends ConsumerStatefulWidget {
  const StatisticsExerciseAnalyticsSection({
    super.key,
    required this.exercises,
    required this.weightUnit,
    required this.distanceUnit,
    required this.range,
  });

  final List<TopExerciseStat> exercises;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final TimeFilterRange range;

  @override
  ConsumerState<StatisticsExerciseAnalyticsSection> createState() =>
      _StatisticsExerciseAnalyticsSectionState();
}

class _StatisticsExerciseAnalyticsSectionState
    extends ConsumerState<StatisticsExerciseAnalyticsSection> {
  String? _selectedExerciseId;
  ExerciseStatsChartType _chartType = ExerciseStatsChartType.weight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (widget.exercises.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppSectionHeader(title: 'Exercise Analytics'),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Text(
              'Complete sessions with logged sets to unlock exercise weight, volume, and rep progression graphs here.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      );
    }

    final validIds = widget.exercises.map((e) => e.exerciseId).toSet();
    final selectedId =
        (_selectedExerciseId != null && validIds.contains(_selectedExerciseId))
            ? _selectedExerciseId!
            : widget.exercises.first.exerciseId;
    final selectedStat = widget.exercises.firstWhere(
      (e) => e.exerciseId == selectedId,
    );
    final allowedChartTypes = switch (selectedStat.exerciseType) {
      ExerciseType.duration => const [
        ExerciseStatsChartType.longestDuration,
        ExerciseStatsChartType.totalDuration,
      ],
      ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
        ExerciseStatsChartType.reps,
        ExerciseStatsChartType.volume,
      ],
      ExerciseType.distance || ExerciseType.cardio => const [
        ExerciseStatsChartType.totalDuration,
      ],
      ExerciseType.weightedReps => const [
        ExerciseStatsChartType.weight,
        ExerciseStatsChartType.volume,
        ExerciseStatsChartType.reps,
        ExerciseStatsChartType.oneRm,
      ],
    };
    final activeChartType = allowedChartTypes.contains(_chartType)
        ? _chartType
        : allowedChartTypes.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Exercise Analytics',
          subtitle: 'Weight, volume & rep progression per movement',
          actionLabel: 'Details',
          onAction: () => context.push('/exercises/$selectedId'),
        ),
        const SizedBox(height: AppSpacing.xs),

        // Horizontal exercise selector
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.exercises.take(12).length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, idx) {
              final ex = widget.exercises[idx];
              return AppChip(
                label: ex.exerciseName,
                selected: ex.exerciseId == selectedId,
                onTap: () => setState(() => _selectedExerciseId = ex.exerciseId),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        FutureBuilder<(ExerciseDetailEntity, List<RecentPersonalRecord>)>(
          future: Future.wait([
            ref.read(exerciseRepositoryProvider).getExerciseDetail(selectedId),
            ref
                .read(analyticsServiceProvider)
                .getExercisePersonalRecords(selectedId),
          ]).then(
            (r) => (
              r[0] as ExerciseDetailEntity,
              r[1] as List<RecentPersonalRecord>,
            ),
          ),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return AppCard(
                child: snapshot.hasError
                    ? Text(
                        'Unable to load exercise analytics.',
                        style: theme.textTheme.bodySmall,
                      )
                    : const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                        child: Center(child: AppLoadingIndicator()),
                      ),
              );
            }

            final detail = snapshot.data!.$1;
            final prs = snapshot.data!.$2;
            final now = DateTime.now();
            final cutoff = widget.range.days == null
                ? null
                : now.subtract(Duration(days: widget.range.days!));

            final historyAsc = detail.history.reversed.where((h) {
              if (cutoff == null) return true;
              final dt = DateTime.fromMillisecondsSinceEpoch(
                h.performedAtMs,
                isUtc: true,
              ).toLocal();
              return !dt.isBefore(cutoff);
            }).toList();

            final pts = <AnalyticsChartPoint>[];
            for (final entry in historyAsc) {
              final dt = DateTime.fromMillisecondsSinceEpoch(
                entry.performedAtMs,
                isUtc: true,
              ).toLocal();
              final working = entry.sets
                  .where((s) => s.setType != SetType.warmup)
                  .toList();
              final sets = working.isNotEmpty ? working : entry.sets;
              double? val;
              var formatted = '—';

              switch (activeChartType) {
                case ExerciseStatsChartType.weight:
                  final maxW = sets
                      .map((s) => s.weightGrams ?? 0)
                      .fold<int>(0, (a, b) => a > b ? a : b);
                  if (maxW > 0) {
                    val = UnitConverter.gramsToWeight(maxW, widget.weightUnit);
                    formatted = UnitConverter.formatWeight(
                      maxW,
                      widget.weightUnit,
                    );
                  }
                case ExerciseStatsChartType.volume:
                  if (entry.totalVolumeGramReps > 0) {
                    val = UnitConverter.gramsToWeight(
                      entry.totalVolumeGramReps,
                      widget.weightUnit,
                    );
                    formatted = UnitConverter.formatWeight(
                      entry.totalVolumeGramReps,
                      widget.weightUnit,
                    );
                  }
                case ExerciseStatsChartType.reps:
                  final totReps = sets.fold<int>(
                    0,
                    (s, e) => s + (e.reps ?? 0),
                  );
                  if (totReps > 0) {
                    val = totReps.toDouble();
                    formatted = '$totReps reps';
                  }
                case ExerciseStatsChartType.oneRm:
                  var best = 0;
                  for (final s in sets) {
                    final est = UnitConverter.calculateEstimated1RmGrams(
                      exerciseType: detail.exercise.exerciseType,
                      weightGrams: s.weightGrams,
                      reps: s.reps,
                    );
                    if (est != null && est > best) best = est;
                  }
                  if (best > 0) {
                    val = UnitConverter.gramsToWeight(best, widget.weightUnit);
                    formatted = UnitConverter.formatWeight(
                      best,
                      widget.weightUnit,
                    );
                  }
                case ExerciseStatsChartType.longestDuration:
                  final maxD = sets
                      .map((s) => s.durationSeconds ?? 0)
                      .fold<int>(0, (a, b) => a > b ? a : b);
                  if (maxD > 0) {
                    val = maxD.toDouble();
                    formatted = UnitConverter.formatDuration(maxD);
                  }
                case ExerciseStatsChartType.totalDuration:
                  final totD = sets.fold<int>(
                    0,
                    (s, e) => s + (e.durationSeconds ?? 0),
                  );
                  if (totD > 0) {
                    val = totD.toDouble();
                    formatted = UnitConverter.formatDuration(totD);
                  }
              }

              if (val != null) {
                pts.add(
                  AnalyticsChartPoint(
                    date: dt,
                    value: val,
                    formattedValue: formatted,
                    tooltipTitle: entry.workoutName,
                  ),
                );
              }
            }

            final bestWeight = detail.heaviestWeightGrams != null
                ? UnitConverter.formatWeight(
                    detail.heaviestWeightGrams!,
                    widget.weightUnit,
                  )
                : '—';
            final best1Rm = detail.bestEstimated1RmGrams != null
                ? UnitConverter.formatWeight(
                    detail.bestEstimated1RmGrams!,
                    widget.weightUnit,
                  )
                : '—';

            return AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          detail.exercise.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      AppChip(
                        label: '${detail.history.length} sessions',
                        selected: false,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: allowedChartTypes.map((t) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: AppChip(
                            label: t.label,
                            selected: activeChartType == t,
                            onTap: () => setState(() => _chartType = t),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (pts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.lg,
                      ),
                      child: Center(
                        child: Text(
                          'No ${activeChartType.label.toLowerCase()} records in ${widget.range.label}.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    )
                  else
                    AnalyticsGridLineChart(height: 195, points: pts),
                  const SizedBox(height: AppSpacing.sm),
                  if (detail.exercise.calculationProfile.isDurationBased)
                    Row(
                      children: [
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Best Hold (PR)',
                            value: detail.bestDurationSeconds != null
                                ? UnitConverter.formatDuration(
                                    detail.bestDurationSeconds!,
                                  )
                                : '—',
                            accent: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Total Hold Vol.',
                            value: detail.totalDurationSeconds > 0
                                ? UnitConverter.formatDuration(
                                    detail.totalDurationSeconds,
                                  )
                                : '—',
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'PRs',
                            value: '${prs.length}',
                            accent: AppColors.gold,
                          ),
                        ),
                      ],
                    )
                  else if (detail.exercise.exerciseType ==
                          ExerciseType.bodyweightReps ||
                      detail.exercise.exerciseType ==
                          ExerciseType.assistedBodyweight)
                    Row(
                      children: [
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Total Reps',
                            value: '${detail.totalReps}',
                            accent: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Total Vol.',
                            value:
                                '${UnitConverter.gramsToWeight(detail.totalVolumeGramReps, widget.weightUnit).round()} ${widget.weightUnit.label}',
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'PRs',
                            value: '${prs.length}',
                            accent: AppColors.gold,
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Best Weight',
                            value: bestWeight,
                            accent: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'Est. 1RM',
                            value: best1Rm,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _MiniMetricBox(
                            label: 'PRs',
                            value: '${prs.length}',
                            accent: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  if (detail.history.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Recent Historical Performances',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    ...detail.history.take(3).map((h) {
                      final dt = DateTime.fromMillisecondsSinceEpoch(
                        h.performedAtMs,
                        isUtc: true,
                      ).toLocal();
                      final working = h.sets
                          .where((s) => s.setType != SetType.warmup)
                          .toList();
                      final sets = working.isNotEmpty ? working : h.sets;
                      final topW = sets
                          .map((s) => s.weightGrams ?? 0)
                          .fold<int>(0, (a, b) => a > b ? a : b);
                      final totR = sets.fold<int>(
                        0,
                        (s, e) => s + (e.reps ?? 0),
                      );
                      final totDur = sets.fold<int>(
                        0,
                        (s, e) => s + (e.durationSeconds ?? 0),
                      );
                      final bestDur = sets
                          .map((s) => s.durationSeconds ?? 0)
                          .fold<int>(0, (a, b) => a > b ? a : b);
                      final topLabel =
                          detail.exercise.calculationProfile.isDurationBased
                          ? '${UnitConverter.formatDuration(totDur)} (best ${UnitConverter.formatDuration(bestDur)})'
                          : topW > 0
                          ? '${UnitConverter.formatWeight(topW, widget.weightUnit)} · $totR reps'
                          : '$totR reps';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${DateFormat.MMMd().format(dt)} · ${h.workoutName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                            Text(
                              topLabel,
                              style: AppTypography.metric(context, size: 12),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _MiniMetricBox extends StatelessWidget {
  const _MiniMetricBox({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 13).copyWith(
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
