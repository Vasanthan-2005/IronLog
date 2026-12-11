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
import 'package:ironlog/features/statistics/hevy_statistics_sections.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  TimeFilterRange _range = TimeFilterRange.sevenDays;
  int _weekOffset = 0;
  bool _todayOnly = false;
  DateTimeRange? _customRange;
  String? _filterMuscleGroupId;
  EquipmentType? _filterEquipment;
  String? _filterExerciseId;
  String? _filterExerciseName;
  int _selectedReportYear = DateTime.now().year;
  int _selectedReportMonth = DateTime.now().month;

  Future<void> _pickMuscleFilter() async {
    final muscles = ref.read(muscleGroupsProvider).asData?.value ?? const [];
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All Muscle Groups'),
              trailing: _filterMuscleGroupId == null
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.of(ctx).pop('__ALL__'),
            ),
            ...muscles.map(
              (m) => ListTile(
                title: Text(m.name),
                trailing: _filterMuscleGroupId == m.id
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.of(ctx).pop(m.id),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    setState(
      () => _filterMuscleGroupId = chosen == '__ALL__' ? null : chosen,
    );
  }

  Future<void> _pickEquipmentFilter() async {
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All Equipment'),
              trailing:
                  _filterEquipment == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop('__ALL__'),
            ),
            ...EquipmentType.values.map(
              (eq) => ListTile(
                title: Text(eq.label),
                trailing: _filterEquipment == eq
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.of(ctx).pop(eq.dbValue),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    setState(
      () => _filterEquipment = chosen == '__ALL__'
          ? null
          : EquipmentType.fromDb(chosen),
    );
  }

  Future<void> _pickExerciseFilter() async {
    final allExercises = await ref
        .read(exerciseRepositoryProvider)
        .watchExercises(const ExerciseFilter())
        .first;
    if (!mounted) return;
    final chosen = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          children: [
            ListTile(
              title: const Text('All Exercises'),
              trailing:
                  _filterExerciseId == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop('__ALL__'),
            ),
            ...allExercises.map(
              (ex) => ListTile(
                title: Text(ex.name),
                subtitle: Text(ex.equipment.label),
                trailing: _filterExerciseId == ex.id
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.of(ctx).pop('${ex.id}::${ex.name}'),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    setState(() {
      if (chosen == '__ALL__') {
        _filterExerciseId = null;
        _filterExerciseName = null;
      } else {
        final idx = chosen.indexOf('::');
        _filterExerciseId = chosen.substring(0, idx);
        _filterExerciseName = chosen.substring(idx + 2);
      }
    });
  }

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
        _todayOnly = false;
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
    final bodyModel = settings?.bodyModel.dbValue ?? 'male';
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
                todayOnly: _todayOnly,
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
                weekOffset: _weekOffset,
                exerciseId: _filterExerciseId,
                muscleGroupId: _filterMuscleGroupId,
                equipment: _filterEquipment,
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

                final bodySetCounts = {
                  for (final m in stats.muscleDistribution)
                    if (m.muscleSlug.isNotEmpty) m.muscleSlug: m.setCount,
                };
                final nowLocal = DateTime.now();
                final baseWeek = DateTime(
                  nowLocal.year,
                  nowLocal.month,
                  nowLocal.day,
                ).subtract(
                  Duration(days: (nowLocal.weekday - weekStartDay + 7) % 7),
                );
                final selWeekStart = baseWeek.add(
                  Duration(days: _weekOffset * 7),
                );
                final selWeekEnd = selWeekStart.add(const Duration(days: 6));
                final weekLabel = _weekOffset == 0
                    ? 'Current Week (${DateFormat('MMM d').format(selWeekStart)} – ${DateFormat('MMM d').format(selWeekEnd)})'
                    : '${DateFormat('MMM d').format(selWeekStart)} – ${DateFormat('MMM d').format(selWeekEnd)}';

                return ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    // Anatomical 3D Muscle Distribution Map
                    AppCard(
                      child: Column(
                        children: [
                          if (_range == TimeFilterRange.sevenDays &&
                              !_todayOnly) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  tooltip: 'Previous week',
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  onPressed: () =>
                                      setState(() => _weekOffset--),
                                ),
                                Flexible(
                                  child: Text(
                                    weekLabel,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Next week',
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  onPressed: _weekOffset >= 0
                                      ? null
                                      : () => setState(() => _weekOffset++),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                          ],
                          AnatomicalBodyMap(
                            bodyModel: bodyModel,
                            profile: stats.anatomyProfile,
                            muscleSetCounts: bodySetCounts,
                            weightUnit: weightUnit,
                            statsLookup: (subKey, parentSlug) =>
                                stats.subMuscleStats[subKey] ??
                                stats.parentMuscleStats[parentSlug],
                            height: 350,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            stats.muscleDistribution.isEmpty
                                ? 'No muscles trained yet in ${_range == TimeFilterRange.sevenDays ? weekLabel : _range.label}'
                                : 'Front & Back heat map for ${_range == TimeFilterRange.sevenDays ? (_weekOffset == 0 ? 'Current Week' : weekLabel) : _range.label} • Tap to explore 360° 3D',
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
                              selected: !_todayOnly && _range == r,
                              onTap: () {
                                if (r == TimeFilterRange.custom) {
                                  _pickCustomRange();
                                } else {
                                  setState(() {
                                    _todayOnly = false;
                                    _range = r;
                                    _weekOffset = 0;
                                  });
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    if (_range == TimeFilterRange.custom &&
                        _customRange != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Icon(
                            Icons.date_range_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${DateFormat.yMMMd().format(_customRange!.start)} – ${DateFormat.yMMMd().format(_customRange!.end)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _pickCustomRange,
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Builder(
                      builder: (context) {
                        final muscles =
                            ref.watch(muscleGroupsProvider).asData?.value ??
                            const [];
                        final muscleLabel = _filterMuscleGroupId == null
                            ? 'Muscle'
                            : muscles
                                  .where((m) => m.id == _filterMuscleGroupId)
                                  .map((m) => m.name)
                                  .firstOrNull ??
                              'Muscle';
                        final hasAnyEntityFilter =
                            _filterMuscleGroupId != null ||
                            _filterEquipment != null ||
                            _filterExerciseId != null;
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              AppChip(
                                label: 'Day',
                                selected: _todayOnly,
                                onTap: () => setState(
                                  () => _todayOnly = !_todayOnly,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              AppChip(
                                label: muscleLabel,
                                selected: _filterMuscleGroupId != null,
                                onTap: _pickMuscleFilter,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              AppChip(
                                label:
                                    _filterEquipment?.label ?? 'Equipment',
                                selected: _filterEquipment != null,
                                onTap: _pickEquipmentFilter,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              AppChip(
                                label: _filterExerciseName ?? 'Exercise',
                                selected: _filterExerciseId != null,
                                onTap: _pickExerciseFilter,
                              ),
                              if (hasAnyEntityFilter) ...[
                                const SizedBox(width: AppSpacing.xs),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _filterMuscleGroupId = null;
                                    _filterEquipment = null;
                                    _filterExerciseId = null;
                                    _filterExerciseName = null;
                                  }),
                                  child: const Text('Clear'),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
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
                    if (stats.estimatedEffectiveVolumeGramReps > 0 ||
                        stats.bodyweightVolumeGramReps > 0 ||
                        stats.totalDurationVolumeSeconds > 0 ||
                        stats.isometricDurationSeconds > 0 ||
                        stats.hasUnresolvedBodyweightWorkouts) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.layers_outlined, size: 15),
                              label: Text(
                                'External Working: ${UnitConverter.gramsToWeight(stats.externalWorkingVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                              ),
                            ),
                            if (stats.estimatedEffectiveVolumeGramReps > 0)
                              Chip(
                                avatar: const Icon(Icons.bolt_rounded, size: 15),
                                label: Text(
                                  'Est. Effective: ${UnitConverter.gramsToWeight(stats.estimatedEffectiveVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                                ),
                              ),
                            if (stats.bodyweightVolumeGramReps > 0)
                              Chip(
                                avatar: const Icon(
                                  Icons.accessibility_new_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  'Bodyweight Vol: ${UnitConverter.gramsToWeight(stats.bodyweightVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                                ),
                              ),
                            if (stats.totalDurationVolumeSeconds > 0 ||
                                stats.isometricDurationSeconds > 0)
                              Chip(
                                avatar: const Icon(
                                  Icons.hourglass_bottom_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  'Duration Holds: ${UnitConverter.formatDuration(stats.totalDurationVolumeSeconds > stats.isometricDurationSeconds ? stats.totalDurationVolumeSeconds : stats.isometricDurationSeconds)} (${stats.durationExerciseSetCount > stats.isometricSetCount ? stats.durationExerciseSetCount : stats.isometricSetCount} sets)',
                                ),
                              ),
                            if (stats.hasUnresolvedBodyweightWorkouts)
                              const Chip(
                                avatar: Icon(Icons.info_outline_rounded, size: 15),
                                label: Text(
                                  'Some BW sessions lacked profile weight',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    StatisticsPersonalRecordsSection(
                      stats: stats,
                      weightUnit: weightUnit,
                      range: _range,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    StatisticsProgressGraphsCard(
                      stats: stats,
                      weightUnit: weightUnit,
                      range: _range,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    StatisticsVolumeComparisonCard(
                      stats: stats,
                      weightUnit: weightUnit,
                      range: _range,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const StatisticsConsistencyHeatmapCard(),
                    const SizedBox(height: AppSpacing.md),
                    StatisticsMuscleAnalyticsSection(
                      stats: stats,
                      weightUnit: weightUnit,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    StatisticsExerciseAnalyticsSection(
                      exercises: stats.topExercises,
                      weightUnit: weightUnit,
                      distanceUnit:
                          ref
                              .watch(userSettingsProvider)
                              .asData
                              ?.value
                              .distanceUnit ??
                          DistanceUnit.km,
                      range: _range,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _ChartCard(
                      title: 'Weekly Workout Frequency',
                      isEmpty: stats.frequencySeries.isEmpty,
                      emptyText:
                          'Log workouts across weeks to track frequency.',
                      chart: BarChart(
                        BarChartData(
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: true,
                            drawHorizontalLine: true,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.48,
                              ),
                              strokeWidth: 0.9,
                            ),
                            getDrawingVerticalLine: (_) => FlLine(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.35,
                              ),
                              strokeWidth: 0.8,
                            ),
                          ),
                          borderData: FlBorderData(
                            show: true,
                            border: Border.all(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.55,
                              ),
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
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: true,
                            drawHorizontalLine: true,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.48,
                              ),
                              strokeWidth: 0.9,
                            ),
                            getDrawingVerticalLine: (_) => FlLine(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.48,
                              ),
                              strokeWidth: 0.9,
                            ),
                          ),
                          borderData: FlBorderData(
                            show: true,
                            border: Border.all(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.6,
                              ),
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
                                  ex.exerciseType == ExerciseType.duration
                                      ? '${ex.workoutCount} sessions • ${ex.setCount} sets · ${UnitConverter.formatDuration(ex.totalDurationSeconds > 0 ? ex.totalDurationSeconds : ex.isometricDurationSeconds)}'
                                      : '${ex.workoutCount} sessions • ${ex.setCount} sets',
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
                                      ex.exerciseType == ExerciseType.duration
                                          ? '${ex.workoutCount} sessions • ${ex.setCount} sets · ${UnitConverter.formatDuration(ex.totalDurationSeconds > 0 ? ex.totalDurationSeconds : ex.isometricDurationSeconds)}'
                                          : '${ex.workoutCount} sessions • ${ex.setCount} sets',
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
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs + 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 16),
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
