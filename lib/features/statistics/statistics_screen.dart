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
import 'package:ironlog/domain/enums/workout_enums.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  TimeFilterRange _range = TimeFilterRange.thirtyDays;
  DateTimeRange? _customRange;
  int _selectedReportYear = DateTime.now().year;
  int _selectedReportMonth = DateTime.now().month;

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: now,
      initialDateRange:
          _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() {
        _customRange = picked;
        _range = TimeFilterRange.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final weekStartDay = settings?.weekStartDay ?? 1;
    ref.watch(activeWorkoutProvider);
    ref.watch(completedWorkoutsProvider);
    ref.watch(recentPersonalRecordsProvider);
    final measurements =
        ref.watch(bodyMeasurementsProvider).asData?.value ?? const [];

    final analytics = ref.watch(analyticsServiceProvider);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Statistics & Reports'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Monthly'),
              Tab(text: 'Yearly'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            FutureBuilder<TrainingDashboardStats>(
              future: analytics.getDashboardStats(
                range: _range,
                customStartMs: _customRange?.start
                    .toUtc()
                    .millisecondsSinceEpoch,
                customEndMs: _customRange?.end
                    .add(
                      const Duration(
                        hours: 23,
                        minutes: 59,
                        seconds: 59,
                        milliseconds: 999,
                      ),
                    )
                    .toUtc()
                    .millisecondsSinceEpoch,
                weekStartDay: weekStartDay,
              ),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return snapshot.hasError
                      ? AppErrorView(message: snapshot.error.toString())
                      : const AppLoadingIndicator();
                }
                final stats = snapshot.data!;
                final weightPoints = measurements
                    .where((m) => m.bodyWeightGrams != null)
                    .toList()
                    .reversed
                    .toList();

                final maxMuscleSets = stats.muscleDistribution.isEmpty
                    ? 1
                    : stats.muscleDistribution
                          .map((e) => e.setCount)
                          .reduce((a, b) => a > b ? a : b);
                final bodyHeat = {
                  for (final m in stats.muscleDistribution)
                    if (m.muscleSlug.isNotEmpty)
                      m.muscleSlug: (m.setCount / maxMuscleSets).clamp(
                        0.15,
                        1.0,
                      ),
                };

                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    // Anatomical Body Heat Map matching Screenshot 2.1
                    AppCard(
                      child: Column(
                        children: [
                          AnatomicalBodyMap(
                            muscleIntensity: bodyHeat,
                            height: 185,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            stats.muscleDistribution.isEmpty
                                ? 'Complete workouts to light up your muscle distribution map'
                                : 'Muscle workload heat map (${_range.label})',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Advanced Statistics Navigation Card matching Screenshot 2.1
                    const AppSectionHeader(title: 'Advanced statistics'),
                    const SizedBox(height: AppSpacing.xs),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.insights,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Set count per muscle group'),
                            subtitle: const Text(
                              'Number of sets logged for each muscle group.',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push('/statistics/sets-per-muscle'),
                          ),
                          const Divider(),
                          ListTile(
                            leading: Icon(
                              Icons.pie_chart_outline,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Muscle distribution (Chart)'),
                            subtitle: const Text(
                              'Compare your current and previous muscle distributions.',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push('/statistics/muscle-chart'),
                          ),
                          const Divider(),
                          ListTile(
                            leading: Icon(
                              Icons.accessibility_new,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Muscle distribution (Body)'),
                            subtitle: const Text(
                              'Weekly heat map of muscles worked.',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push('/statistics/muscle-body'),
                          ),
                          const Divider(),
                          ListTile(
                            leading: Icon(
                              Icons.fitness_center,
                              color: theme.colorScheme.primary,
                            ),
                            title: const Text('Main exercises'),
                            subtitle: const Text(
                              'List of exercises you do most often.',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.push('/statistics/main-exercises'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: TimeFilterRange.values.map((r) {
                          return Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.xs,
                            ),
                            child: AppChip(
                              label: r.label,
                              selected: _range == r,
                              onTap: () {
                                if (r == TimeFilterRange.custom) {
                                  _pickCustomRange();
                                } else {
                                  setState(() => _range = r);
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: AppSpacing.xs,
                      crossAxisSpacing: AppSpacing.xs,
                      childAspectRatio: 1.7,
                      children: [
                        _StatTile(
                          label: 'Workouts',
                          value: '${stats.totalWorkouts}',
                        ),
                        _StatTile(
                          label: 'Total Volume',
                          value:
                              '${UnitConverter.gramsToWeight(stats.totalVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                        ),
                        _StatTile(
                          label: 'Completed Sets',
                          value: '${stats.totalCompletedSets}',
                        ),
                        _StatTile(
                          label: 'Avg Duration',
                          value: UnitConverter.formatDuration(
                            stats.averageWorkoutDurationSeconds,
                          ),
                        ),
                        _StatTile(
                          label: 'Current Streak',
                          value: '${stats.currentWeeklyStreak} weeks',
                        ),
                        _StatTile(
                          label: 'Longest Streak',
                          value: '${stats.longestWeeklyStreak} weeks',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _ChartCard(
                      title: 'Volume Over Time (${weightUnit.label})',
                      isEmpty: stats.volumeSeries.isEmpty,
                      emptyText: 'Complete weighted workouts to chart volume.',
                      chart: LineChart(
                        LineChartData(
                          minX: stats.volumeSeries.length == 1 ? -0.5 : 0,
                          maxX: stats.volumeSeries.length == 1
                              ? 0.5
                              : (stats.volumeSeries.length - 1).toDouble(),
                          gridData: const FlGridData(show: true),
                          borderData: FlBorderData(show: false),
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
                                reservedSize: 22,
                                getTitlesWidget: (x, _) {
                                  final idx = x.toInt();
                                  if (idx < 0 ||
                                      idx >= stats.volumeSeries.length ||
                                      x != idx.toDouble()) {
                                    return const SizedBox.shrink();
                                  }
                                  if (stats.volumeSeries.length > 5 &&
                                      idx != 0 &&
                                      idx != stats.volumeSeries.length - 1 &&
                                      idx != stats.volumeSeries.length ~/ 2) {
                                    return const SizedBox.shrink();
                                  }
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        stats.volumeSeries[idx].timestampMs,
                                        isUtc: true,
                                      ).toLocal();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      DateFormat.MMMd().format(dt),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: stats.volumeSeries.length > 2,
                              color: theme.colorScheme.primary,
                              barWidth: 3,
                              dotData: FlDotData(
                                show: stats.volumeSeries.length <= 12,
                              ),
                              spots: stats.volumeSeries
                                  .asMap()
                                  .entries
                                  .map(
                                    (e) => FlSpot(
                                      e.key.toDouble(),
                                      UnitConverter.gramsToWeight(
                                        e.value.value,
                                        weightUnit,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ChartCard(
                      title: 'Weekly Workout Frequency',
                      isEmpty: stats.frequencySeries.isEmpty,
                      emptyText:
                          'Log workouts across weeks to track frequency.',
                      chart: BarChart(
                        BarChartData(
                          gridData: const FlGridData(show: true),
                          borderData: FlBorderData(show: false),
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
                                reservedSize: 22,
                                getTitlesWidget: (x, _) {
                                  final idx = x.toInt();
                                  if (idx < 0 ||
                                      idx >= stats.frequencySeries.length) {
                                    return const SizedBox.shrink();
                                  }
                                  if (stats.frequencySeries.length > 5 &&
                                      idx != 0 &&
                                      idx != stats.frequencySeries.length - 1 &&
                                      idx !=
                                          stats.frequencySeries.length ~/ 2) {
                                    return const SizedBox.shrink();
                                  }
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        stats.frequencySeries[idx].timestampMs,
                                      );
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      DateFormat.MMMd().format(dt),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: stats.frequencySeries
                              .asMap()
                              .entries
                              .map(
                                (e) => BarChartGroupData(
                                  x: e.key,
                                  barRods: [
                                    BarChartRodData(
                                      toY: e.value.value.toDouble(),
                                      color: theme.colorScheme.primary,
                                      width: 14,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ChartCard(
                      title: 'Bodyweight Progression (${weightUnit.label})',
                      isEmpty: weightPoints.isEmpty,
                      emptyText: 'Add bodyweight measurements to view trend.',
                      chart: LineChart(
                        LineChartData(
                          minX: weightPoints.length == 1 ? -0.5 : 0,
                          maxX: weightPoints.length == 1
                              ? 0.5
                              : (weightPoints.length - 1).toDouble(),
                          gridData: const FlGridData(show: true),
                          borderData: FlBorderData(show: false),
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
                                reservedSize: 22,
                                getTitlesWidget: (x, _) {
                                  final idx = x.toInt();
                                  if (idx < 0 ||
                                      idx >= weightPoints.length ||
                                      x != idx.toDouble()) {
                                    return const SizedBox.shrink();
                                  }
                                  if (weightPoints.length > 5 &&
                                      idx != 0 &&
                                      idx != weightPoints.length - 1 &&
                                      idx != weightPoints.length ~/ 2) {
                                    return const SizedBox.shrink();
                                  }
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        weightPoints[idx].measuredAtMs,
                                        isUtc: true,
                                      ).toLocal();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      DateFormat.MMMd().format(dt),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: weightPoints.length > 2,
                              color: AppColors.success,
                              barWidth: 3,
                              dotData: FlDotData(
                                show: weightPoints.length <= 12,
                              ),
                              spots: weightPoints
                                  .asMap()
                                  .entries
                                  .map(
                                    (e) => FlSpot(
                                      e.key.toDouble(),
                                      UnitConverter.gramsToWeight(
                                        e.value.bodyWeightGrams!,
                                        weightUnit,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            // Monthly Report Tab
            FutureBuilder<MonthlyReportSummary>(
              future: analytics.getMonthlyReport(
                year: _selectedReportYear,
                month: _selectedReportMonth,
              ),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return snapshot.hasError
                      ? AppErrorView(message: snapshot.error.toString())
                      : const AppLoadingIndicator();
                }
                final report = snapshot.data!;
                final monthLabel = DateFormat.yMMMM().format(
                  DateTime(report.year, report.month),
                );
                final deltaWorkouts =
                    report.workoutsCompleted - report.previousMonthWorkouts;
                final volRounded = UnitConverter.gramsToWeight(
                  report.totalVolumeGramReps,
                  weightUnit,
                ).round();
                final prevVolRounded = UnitConverter.gramsToWeight(
                  report.previousMonthVolumeGramReps,
                  weightUnit,
                ).round();
                final deltaVol = volRounded - prevVolRounded;

                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => setState(() {
                            final prev = DateTime(
                              _selectedReportYear,
                              _selectedReportMonth - 1,
                            );
                            _selectedReportYear = prev.year;
                            _selectedReportMonth = prev.month;
                          }),
                        ),
                        Expanded(
                          child: Text(
                            monthLabel,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => setState(() {
                            final next = DateTime(
                              _selectedReportYear,
                              _selectedReportMonth + 1,
                            );
                            _selectedReportYear = next.year;
                            _selectedReportMonth = next.month;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: AppSpacing.xs,
                      crossAxisSpacing: AppSpacing.xs,
                      childAspectRatio: 1.7,
                      children: [
                        _StatTile(
                          label: 'Workouts',
                          value:
                              '${report.workoutsCompleted} (${deltaWorkouts >= 0 ? '+$deltaWorkouts' : '$deltaWorkouts'} vs prev)',
                        ),
                        _StatTile(
                          label: 'Duration',
                          value: UnitConverter.formatDuration(
                            report.totalDurationSeconds,
                          ),
                        ),
                        _StatTile(
                          label:
                              'Volume (${deltaVol >= 0 ? '+$deltaVol' : '$deltaVol'} vs prev)',
                          value: '$volRounded ${weightUnit.label}',
                        ),
                        _StatTile(
                          label: 'Completed Sets',
                          value: '${report.completedSets}',
                        ),
                        _StatTile(
                          label: 'Active Days',
                          value: '${report.activeDays.length}',
                        ),
                        _StatTile(
                          label: 'PRs Achieved',
                          value: '${report.prCount}',
                        ),
                      ],
                    ),
                    if (report.muscleDistribution.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const AppSectionHeader(title: 'Muscle Breakdown'),
                      const SizedBox(height: AppSpacing.xs),
                      ...report.muscleDistribution.take(5).map((m) {
                        final maxS = report.muscleDistribution.first.setCount
                            .clamp(1, 99999);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      m.muscleName,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${m.setCount} sets',
                                      style: AppTypography.metric(
                                        context,
                                        size: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: (m.setCount / maxS).clamp(0.0, 1.0),
                                    minHeight: 7,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    const AppSectionHeader(title: 'Top Exercises'),
                    const SizedBox(height: AppSpacing.xs),
                    if (report.topExercises.isEmpty)
                      AppCard(
                        child: Text(
                          'No exercises logged in $monthLabel.',
                          style: theme.textTheme.bodySmall,
                        ),
                      )
                    else
                      ...report.topExercises.map(
                        (ex) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            onTap: () =>
                                context.push('/exercises/${ex.exerciseId}'),
                            onLongPress: () =>
                                context.push('/exercises/${ex.exerciseId}'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text(ex.exerciseName)),
                                Text(
                                  '${ex.workoutCount} sessions • ${ex.setCount} sets',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            // Yearly Report Tab
            FutureBuilder<YearlyReportSummary>(
              future: analytics.getYearlyReport(
                _selectedReportYear,
                weekStartDay: weekStartDay,
              ),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return snapshot.hasError
                      ? AppErrorView(message: snapshot.error.toString())
                      : const AppLoadingIndicator();
                }
                final yearly = snapshot.data!;
                final topMonthName = yearly.mostProductiveMonth == null
                    ? '—'
                    : DateFormat.MMMM().format(
                        DateTime(yearly.year, yearly.mostProductiveMonth!),
                      );

                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () =>
                              setState(() => _selectedReportYear--),
                        ),
                        Expanded(
                          child: Text(
                            '${yearly.year} Annual Report',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () =>
                              setState(() => _selectedReportYear++),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: AppSpacing.xs,
                      crossAxisSpacing: AppSpacing.xs,
                      childAspectRatio: 1.7,
                      children: [
                        _StatTile(
                          label: 'Annual Workouts',
                          value: '${yearly.totalWorkouts}',
                        ),
                        _StatTile(
                          label: 'Total Volume',
                          value:
                              '${UnitConverter.gramsToWeight(yearly.totalVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                        ),
                        _StatTile(
                          label: 'Total Reps',
                          value: '${yearly.totalReps}',
                        ),
                        _StatTile(
                          label: 'Total Duration',
                          value: UnitConverter.formatDuration(
                            yearly.totalDurationSeconds,
                          ),
                        ),
                        _StatTile(label: 'Top Month', value: topMonthName),
                        _StatTile(
                          label: 'Longest Streak',
                          value: '${yearly.longestWeeklyStreak} weeks',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppCard(
                      child: Row(
                        children: [
                          const Icon(Icons.emoji_events, color: AppColors.gold),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Annual PRs Achieved: ${yearly.prCount}',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (yearly.muscleDistribution.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const AppSectionHeader(title: 'Muscle Distribution'),
                      const SizedBox(height: AppSpacing.xs),
                      ...yearly.muscleDistribution.take(5).map((m) {
                        final maxS = yearly.muscleDistribution.first.setCount
                            .clamp(1, 99999);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      m.muscleName,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      '${m.setCount} sets',
                                      style: AppTypography.metric(
                                        context,
                                        size: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: (m.setCount / maxS).clamp(0.0, 1.0),
                                    minHeight: 7,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                    if (yearly.topExercises.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      const AppSectionHeader(title: 'Top Annual Exercises'),
                      const SizedBox(height: AppSpacing.xs),
                      ...yearly.topExercises
                          .take(8)
                          .map(
                            (ex) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: AppCard(
                                onTap: () =>
                                    context.push('/exercises/${ex.exerciseId}'),
                                onLongPress: () =>
                                    context.push('/exercises/${ex.exerciseId}'),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: Text(ex.exerciseName)),
                                    Text(
                                      '${ex.workoutCount} sessions • ${ex.setCount} sets',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 15),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    required this.isEmpty,
    required this.emptyText,
    required this.chart,
  });

  final String title;
  final bool isEmpty;
  final String emptyText;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          if (isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Center(
                child: Text(
                  emptyText,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else
            SizedBox(height: 210, child: chart),
        ],
      ),
    );
  }
}
