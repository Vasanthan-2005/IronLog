import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/activities/activity_statistics.dart';

class MonthlyReportDashboardView extends StatefulWidget {
  const MonthlyReportDashboardView({
    super.key,
    required this.report,
    required this.weightUnit,
    required this.bodyModel,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onJumpToday,
  });

  final MonthlyReportSummary report;
  final WeightUnit weightUnit;
  final String bodyModel;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onJumpToday;

  @override
  State<MonthlyReportDashboardView> createState() =>
      _MonthlyReportDashboardViewState();
}

enum _MonthChartMetric { volume, sets, reps }

class _MonthlyReportDashboardViewState
    extends State<MonthlyReportDashboardView> {
  _MonthChartMetric _metric = _MonthChartMetric.volume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = widget.report;
    final wu = widget.weightUnit;
    final monthLabel = DateFormat.yMMMM().format(
      DateTime(report.year, report.month),
    );
    final now = DateTime.now();
    final isCurrentMonth = report.year == now.year && report.month == now.month;
    final daysInMonth = DateUtils.getDaysInMonth(report.year, report.month);
    final firstWeekdayOffset =
        DateTime(report.year, report.month, 1).weekday % 7;
    final activeDaySet = report.activeDays.toSet();
    final consistencyPct = daysInMonth > 0
        ? ((activeDaySet.length / daysInMonth) * 100).round()
        : 0;

    final volRounded = UnitConverter.gramsToWeight(
      report.totalVolumeGramReps,
      wu,
    ).round();
    final prevVolRounded = UnitConverter.gramsToWeight(
      report.previousMonthVolumeGramReps,
      wu,
    ).round();

    final rawSeries = switch (_metric) {
      _MonthChartMetric.volume => report.volumeSeries,
      _MonthChartMetric.sets => report.setsSeries,
      _MonthChartMetric.reps => report.repsSeries,
    };

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Month Switcher Header
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: widget.onPrevMonth,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${activeDaySet.length}/$daysInMonth active days ($consistencyPct% consistency)',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isCurrentMonth)
                TextButton(
                  onPressed: widget.onJumpToday,
                  child: const Text('Today'),
                ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: isCurrentMonth ? null : widget.onNextMonth,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // KPI Grid with Previous Month Comparisons
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: _DeltaReportCard.aspectRatio(context),
          children: [
            _DeltaReportCard(
              icon: Icons.fitness_center_rounded,
              label: 'Workouts Completed',
              value: '${report.workoutsCompleted}',
              delta: report.workoutsCompleted - report.previousMonthWorkouts,
              unitSuffix: 'vs prev',
              accent: scheme.primary,
            ),
            _DeltaReportCard(
              icon: Icons.monitor_weight_outlined,
              label: 'Training Volume',
              value: '$volRounded ${wu.label}',
              delta: volRounded - prevVolRounded,
              unitSuffix: wu.label,
              accent: AppColors.ember,
            ),
            _DeltaReportCard(
              icon: Icons.layers_outlined,
              label: 'Completed Sets',
              value: '${report.completedSets}',
              delta: report.completedSets - report.previousMonthSets,
              unitSuffix: 'sets',
              accent: scheme.secondary,
            ),
            _DeltaReportCard(
              icon: Icons.repeat_rounded,
              label: 'Total Reps',
              value: '${report.totalReps}',
              delta: report.totalReps - report.previousMonthReps,
              unitSuffix: 'reps',
              accent: AppColors.success,
            ),
            _DeltaReportCard(
              icon: Icons.emoji_events_outlined,
              label: 'Personal Records',
              value: '${report.prCount}',
              delta: report.prCount - report.previousMonthPrCount,
              unitSuffix: 'PRs',
              accent: AppColors.gold,
            ),
            _DeltaReportCard(
              icon: Icons.schedule_rounded,
              label: 'Training Duration',
              value: UnitConverter.formatDuration(report.totalDurationSeconds),
              accent: scheme.tertiary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ActivityPeriodSection.month(report.year, report.month),

        // Interactive Progression Chart
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Monthly Progression',
                      style: theme.textTheme.titleMedium,
                    ),
                    SegmentedButton<_MonthChartMetric>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: _MonthChartMetric.volume,
                          label: Text('Vol'),
                        ),
                        ButtonSegment(
                          value: _MonthChartMetric.sets,
                          label: Text('Sets'),
                        ),
                        ButtonSegment(
                          value: _MonthChartMetric.reps,
                          label: Text('Reps'),
                        ),
                      ],
                      selected: {_metric},
                      onSelectionChanged: (sel) =>
                          setState(() => _metric = sel.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (rawSeries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(
                    child: Text(
                      'No workouts logged in $monthLabel yet.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 200,
                  child: LineChart(
                    LineChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: scheme.outline.withValues(alpha: 0.4),
                          strokeWidth: 1,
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
                            reservedSize: 42,
                            getTitlesWidget: (v, _) => Text(
                              v.round().toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            getTitlesWidget: (v, _) {
                              final idx = v.toInt();
                              if (idx < 0 || idx >= rawSeries.length) {
                                return const SizedBox.shrink();
                              }
                              if (rawSeries.length > 7 &&
                                  idx != 0 &&
                                  idx != rawSeries.length - 1 &&
                                  idx % (rawSeries.length ~/ 4).clamp(1, 9) !=
                                      0) {
                                return const SizedBox.shrink();
                              }
                              final d = DateTime.fromMillisecondsSinceEpoch(
                                rawSeries[idx].timestampMs,
                                isUtc: true,
                              ).toLocal();
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  DateFormat.Md().format(d),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => scheme.surfaceContainerHighest,
                          getTooltipItems: (spots) => spots.map((s) {
                            final pt = rawSeries[s.x.toInt()];
                            final d = DateTime.fromMillisecondsSinceEpoch(
                              pt.timestampMs,
                              isUtc: true,
                            ).toLocal();
                            final valStr = _metric == _MonthChartMetric.volume
                                ? '${s.y.round()} ${wu.label}'
                                : '${s.y.round()}';
                            return LineTooltipItem(
                              '${DateFormat.MMMd().format(d)}\n$valStr',
                              TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var i = 0; i < rawSeries.length; i++)
                              FlSpot(
                                i.toDouble(),
                                _metric == _MonthChartMetric.volume
                                    ? UnitConverter.gramsToWeight(
                                        rawSeries[i].value,
                                        wu,
                                      )
                                    : rawSeries[i].value.toDouble(),
                              ),
                          ],
                          isCurved: true,
                          color: scheme.primary,
                          barWidth: 3,
                          dotData: FlDotData(show: rawSeries.length <= 16),
                          belowBarData: BarAreaData(
                            show: true,
                            color: scheme.primary.withValues(alpha: 0.16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Consistency Heatmap Grid for Month
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Monthly Consistency',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${activeDaySet.length} Workout Days',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.25,
                ),
                itemCount: firstWeekdayOffset + daysInMonth,
                itemBuilder: (_, idx) {
                  if (idx < firstWeekdayOffset) return const SizedBox.shrink();
                  final day = idx - firstWeekdayOffset + 1;
                  final trained = activeDaySet.contains(day);
                  return Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: trained
                          ? AppColors.success.withValues(alpha: 0.24)
                          : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      border: Border.all(
                        color: trained
                            ? AppColors.success
                            : scheme.outline.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      '$day',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: trained ? FontWeight.w800 : FontWeight.w500,
                        color: trained
                            ? AppColors.success
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        // 3D Muscle Heat Map & Muscle Volume Bar Distribution
        if (report.muscleDistribution.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(title: 'Muscle Group Training & Activation'),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Column(
              children: [
                AnatomicalBodyMap(
                  bodyModel: widget.bodyModel,
                  profile: report.anatomyProfile,
                  weightUnit: wu,
                  statsLookup: (subKey, slug) =>
                      report.subMuscleStats[subKey] ??
                      report.parentMuscleStats[slug],
                  height: 290,
                  onOpen3DViewModal: (slug, preset) => showRotatable3DMuscleModal(
                    context,
                    bodyModel: widget.bodyModel,
                    anatomyProfile: report.anatomyProfile,
                    muscleIntensity: report.anatomyProfile.parentScores,
                    muscleSetCounts: {
                      for (final m in report.muscleDistribution)
                        m.muscleSlug: m.setCount,
                    },
                    exercises: const [],
                    weightUnit: wu,
                    initialSelectedSlug: slug,
                    initialViewPreset: preset,
                    statsLookup: (subKey, pSlug) =>
                        report.subMuscleStats[subKey] ??
                        report.parentMuscleStats[pSlug],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _MuscleVolumeBarList(
                  muscles: report.muscleDistribution,
                  weightUnit: wu,
                ),
              ],
            ),
          ),
        ],

        // Personal Records Timeline
        if (report.recentRecords.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(title: 'Personal Records Achieved'),
          const SizedBox(height: AppSpacing.xs),
          _PrRecordsCard(records: report.recentRecords, weightUnit: wu),
        ],

        // Exercise Breakdown & Performance Progression
        const SizedBox(height: AppSpacing.md),
        const AppSectionHeader(title: 'Exercise Performance Breakdown'),
        const SizedBox(height: AppSpacing.xs),
        if (report.topExercises.isEmpty)
          AppCard(
            child: Text(
              'No exercises logged in $monthLabel.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          _ExerciseBreakdownList(
            exercises: report.topExercises,
            weightUnit: wu,
          ),
      ],
    );
  }
}

class YearlyReportDashboardView extends StatefulWidget {
  const YearlyReportDashboardView({
    super.key,
    required this.yearly,
    required this.weightUnit,
    required this.bodyModel,
    required this.onPrevYear,
    required this.onNextYear,
  });

  final YearlyReportSummary yearly;
  final WeightUnit weightUnit;
  final String bodyModel;
  final VoidCallback onPrevYear;
  final VoidCallback onNextYear;

  @override
  State<YearlyReportDashboardView> createState() =>
      _YearlyReportDashboardViewState();
}

enum _YearChartMetric { volume, workouts, sets }

class _YearlyReportDashboardViewState
    extends State<YearlyReportDashboardView> {
  _YearChartMetric _metric = _YearChartMetric.volume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final yearly = widget.yearly;
    final wu = widget.weightUnit;
    final currentYear = DateTime.now().year;

    final topMonthName = yearly.mostProductiveMonth == null
        ? '—'
        : DateFormat.MMMM().format(
            DateTime(yearly.year, yearly.mostProductiveMonth!),
          );
    final volRounded = UnitConverter.gramsToWeight(
      yearly.totalVolumeGramReps,
      wu,
    ).round();
    final prevYearVol = UnitConverter.gramsToWeight(
      yearly.previousYearVolumeGramReps,
      wu,
    ).round();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Year Selector Card
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: widget.onPrevYear,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${yearly.year} Annual Report',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Peak month: $topMonthName · ${yearly.activeDaysCount} active training days',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: yearly.year >= currentYear ? null : widget.onNextYear,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Annual KPI Summary Cards
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: _DeltaReportCard.aspectRatio(context),
          children: [
            _DeltaReportCard(
              icon: Icons.fitness_center_rounded,
              label: 'Annual Workouts',
              value: '${yearly.totalWorkouts}',
              delta: yearly.totalWorkouts - yearly.previousYearWorkouts,
              unitSuffix: 'vs ${yearly.year - 1}',
              accent: scheme.primary,
            ),
            _DeltaReportCard(
              icon: Icons.monitor_weight_outlined,
              label: 'Total Volume',
              value: '$volRounded ${wu.label}',
              delta: volRounded - prevYearVol,
              unitSuffix: wu.label,
              accent: AppColors.ember,
            ),
            _DeltaReportCard(
              icon: Icons.layers_outlined,
              label: 'Sets & Reps',
              value: '${yearly.totalCompletedSets}s · ${yearly.totalReps}r',
              accent: scheme.secondary,
            ),
            _DeltaReportCard(
              icon: Icons.local_fire_department_rounded,
              label: 'Longest Streak',
              value: '${yearly.longestWeeklyStreak} wks',
              accent: AppColors.warning,
            ),
            _DeltaReportCard(
              icon: Icons.emoji_events_outlined,
              label: 'PRs Achieved',
              value: '${yearly.prCount}',
              accent: AppColors.gold,
            ),
            _DeltaReportCard(
              icon: Icons.timer_outlined,
              label: 'Total Duration',
              value: UnitConverter.formatDuration(yearly.totalDurationSeconds),
              accent: scheme.tertiary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ActivityPeriodSection.year(yearly.year),

        // 12-Month Trend Bar Chart
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Monthly Trends (Jan–Dec)',
                      style: theme.textTheme.titleMedium,
                    ),
                    SegmentedButton<_YearChartMetric>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: _YearChartMetric.volume,
                          label: Text('Vol'),
                        ),
                        ButtonSegment(
                          value: _YearChartMetric.workouts,
                          label: Text('Sessions'),
                        ),
                        ButtonSegment(
                          value: _YearChartMetric.sets,
                          label: Text('Sets'),
                        ),
                      ],
                      selected: {_metric},
                      onSelectionChanged: (sel) =>
                          setState(() => _metric = sel.first),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (yearly.totalWorkouts == 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(
                    child: Text(
                      'No workouts logged in ${yearly.year}.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 215,
                  child: BarChart(
                    BarChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: scheme.outline.withValues(alpha: 0.35),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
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
                            reservedSize: 40,
                            getTitlesWidget: (v, _) => Text(
                              v.round().toString(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) {
                              final mIdx = v.toInt() + 1;
                              if (mIdx < 1 || mIdx > 12) {
                                return const SizedBox.shrink();
                              }
                              const letters = [
                                'J', 'F', 'M', 'A', 'M', 'J',
                                'J', 'A', 'S', 'O', 'N', 'D',
                              ];
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  letters[mIdx - 1],
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: mIdx == yearly.mostProductiveMonth
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    color: mIdx == yearly.mostProductiveMonth
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => scheme.surfaceContainerHighest,
                          getTooltipItem: (group, _, rod, _) {
                            final pt = yearly.monthlyBreakdown[group.x];
                            final mName = DateFormat.MMM().format(
                              DateTime(yearly.year, pt.month),
                            );
                            return BarTooltipItem(
                              '$mName: ${rod.toY.round()} (${pt.workouts}w · ${pt.prCount} PR)',
                              TextStyle(
                                color: scheme.onSurface,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                          },
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < yearly.monthlyBreakdown.length; i++)
                          () {
                            final pt = yearly.monthlyBreakdown[i];
                            final val = switch (_metric) {
                              _YearChartMetric.volume => UnitConverter.gramsToWeight(
                                pt.volumeGramReps,
                                wu,
                              ),
                              _YearChartMetric.workouts => pt.workouts.toDouble(),
                              _YearChartMetric.sets => pt.completedSets.toDouble(),
                            };
                            final isPeak = pt.month == yearly.mostProductiveMonth;
                            return BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: val,
                                  width: 15,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(5),
                                  ),
                                  color: isPeak
                                      ? AppColors.ember
                                      : scheme.primary,
                                ),
                              ],
                            );
                          }(),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // 3D Muscle Heat Map & Distribution
        if (yearly.muscleDistribution.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(title: 'Annual Muscle Activation & Volume'),
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Column(
              children: [
                AnatomicalBodyMap(
                  bodyModel: widget.bodyModel,
                  profile: yearly.anatomyProfile,
                  weightUnit: wu,
                  statsLookup: (subKey, slug) =>
                      yearly.subMuscleStats[subKey] ??
                      yearly.parentMuscleStats[slug],
                  height: 290,
                  onOpen3DViewModal: (slug, preset) => showRotatable3DMuscleModal(
                    context,
                    bodyModel: widget.bodyModel,
                    anatomyProfile: yearly.anatomyProfile,
                    muscleIntensity: yearly.anatomyProfile.parentScores,
                    muscleSetCounts: {
                      for (final m in yearly.muscleDistribution)
                        m.muscleSlug: m.setCount,
                    },
                    exercises: const [],
                    weightUnit: wu,
                    initialSelectedSlug: slug,
                    initialViewPreset: preset,
                    statsLookup: (subKey, pSlug) =>
                        yearly.subMuscleStats[subKey] ??
                        yearly.parentMuscleStats[pSlug],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _MuscleVolumeBarList(
                  muscles: yearly.muscleDistribution,
                  weightUnit: wu,
                ),
              ],
            ),
          ),
        ],

        if (yearly.recentRecords.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(title: 'Annual Personal Records'),
          const SizedBox(height: AppSpacing.xs),
          _PrRecordsCard(records: yearly.recentRecords, weightUnit: wu),
        ],

        if (yearly.topExercises.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const AppSectionHeader(title: 'Top Exercises & Performance'),
          const SizedBox(height: AppSpacing.xs),
          _ExerciseBreakdownList(
            exercises: yearly.topExercises.take(10).toList(),
            weightUnit: wu,
          ),
        ],
      ],
    );
  }
}

class _DeltaReportCard extends StatelessWidget {
  const _DeltaReportCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.delta,
    this.unitSuffix = '',
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final int? delta;
  final String unitSuffix;

  /// Larger text needs higher tiles.
  static double aspectRatio(BuildContext context) =>
      1.55 / (0.5 + 0.5 * max(1, MediaQuery.textScalerOf(context).scale(16) / 16));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasDelta = delta != null && delta != 0;
    final isPos = (delta ?? 0) > 0;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 18),
          ),
          if (delta != null) ...[
            const SizedBox(height: 2),
            Text(
              hasDelta
                  ? '${isPos ? '+' : ''}$delta $unitSuffix'
                  : 'Same $unitSuffix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: !hasDelta
                    ? scheme.onSurfaceVariant
                    : (isPos ? AppColors.success : scheme.error),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MuscleVolumeBarList extends StatelessWidget {
  const _MuscleVolumeBarList({
    required this.muscles,
    required this.weightUnit,
  });

  final List<MuscleDistributionEntry> muscles;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final top = muscles.take(8).toList();
    final maxVol = top.fold<int>(
      1,
      (prev, m) => m.volumeGramReps > prev ? m.volumeGramReps : prev,
    );
    return Column(
      children: top.map((m) {
        final vol = UnitConverter.gramsToWeight(m.volumeGramReps, weightUnit).round();
        final ratio = maxVol > 0
            ? (m.volumeGramReps / maxVol).clamp(0.06, 1.0)
            : (m.setCount > 0 ? 0.4 : 0.0);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m.muscleName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    vol > 0
                        ? '$vol ${weightUnit.label} · ${m.setCount} sets'
                        : '${m.setCount} sets',
                    style: AppTypography.metric(context, size: 12),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _PrRecordsCard extends StatelessWidget {
  const _PrRecordsCard({
    required this.records,
    required this.weightUnit,
  });

  final List<RecentPersonalRecord> records;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        children: records.take(6).map((pr) {
          final val = switch (pr.recordType) {
            PersonalRecordType.heaviestWeight ||
            PersonalRecordType.estimated1Rm => UnitConverter.formatWeight(
              pr.valuePrimary,
              weightUnit,
            ),
            PersonalRecordType.bestReps => '${pr.valuePrimary} reps',
            PersonalRecordType.longestDuration => '${pr.valuePrimary}s',
            PersonalRecordType.bestSetVolume ||
            PersonalRecordType.bestWorkoutVolume =>
              '${UnitConverter.gramsToWeight(pr.valuePrimary, weightUnit).round()} ${weightUnit.label}',
            PersonalRecordType.greatestDistance => '${pr.valuePrimary}m',
          };
          return ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.emoji_events_rounded, color: AppColors.gold),
            title: Text(pr.exerciseName, style: theme.textTheme.titleSmall),
            subtitle: Text(pr.recordType.label, style: theme.textTheme.bodySmall),
            trailing: Text(
              val,
              style: AppTypography.metric(context, size: 14).copyWith(
                color: AppColors.gold,
              ),
            ),
            onTap: () => context.push('/exercises/${pr.exerciseId}'),
          );
        }).toList(),
      ),
    );
  }
}

class _ExerciseBreakdownList extends StatelessWidget {
  const _ExerciseBreakdownList({
    required this.exercises,
    required this.weightUnit,
  });

  final List<TopExerciseStat> exercises;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: exercises.map((ex) {
        final vol = UnitConverter.gramsToWeight(
          ex.totalVolumeGramReps,
          weightUnit,
        ).round();
        final sub = ex.exerciseType == ExerciseType.duration
            ? '${ex.workoutCount} sessions · ${ex.setCount} sets · Best: ${ex.bestDurationSeconds ?? ex.totalDurationSeconds}s'
            : '${ex.workoutCount} sessions · ${ex.setCount} sets · Best: ${ex.bestExternalLoadGrams > 0 ? UnitConverter.formatWeight(ex.bestExternalLoadGrams, weightUnit) : '${ex.totalReps} reps'}';
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: AppCard(
            onTap: () => context.push('/exercises/${ex.exerciseId}'),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ex.exerciseName, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (vol > 0)
                  Text(
                    '$vol ${weightUnit.label}',
                    style: AppTypography.metric(context, size: 13.5).copyWith(
                      color: scheme.primary,
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
