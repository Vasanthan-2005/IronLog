import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// 1. Set count per muscle group screen.
class SetCountMuscleScreen extends ConsumerStatefulWidget {
  const SetCountMuscleScreen({super.key});

  @override
  ConsumerState<SetCountMuscleScreen> createState() =>
      _SetCountMuscleScreenState();
}

class _SetCountMuscleScreenState extends ConsumerState<SetCountMuscleScreen> {
  TimeFilterRange _range = TimeFilterRange.thirtyDays;

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsServiceProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    ref.watch(completedWorkoutsProvider);
    ref.watch(activeWorkoutProvider);
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;

    return Scaffold(
      appBar: AppBar(title: const Text('Set Count Per Muscle')),
      body: SafeArea(
        child: FutureBuilder<TrainingDashboardStats>(
          future: analytics.getDashboardStats(
            range: _range,
            weekStartDay: settings?.weekStartDay ?? 7,
          ),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return snapshot.hasError
                  ? AppErrorView(message: snapshot.error.toString())
                  : const AppLoadingIndicator();
            }
            final items = snapshot.data!.muscleDistribution;
            final maxSets = items.isEmpty
                ? 1
                : items.map((e) => e.setCount).reduce((a, b) => a > b ? a : b);

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _RangeFilterBar(
                  selected: _range,
                  onSelected: (r) => setState(() => _range = r),
                ),
                const SizedBox(height: AppSpacing.md),
                if (items.isEmpty)
                  const AppEmptyState(
                    icon: Icons.bar_chart,
                    title: 'No Sets Logged',
                    message: 'Complete workouts to view logged sets per muscle group.',
                  )
                else
                  ...items.map((m) {
                    final vol = UnitConverter.gramsToWeight(
                      m.volumeGramReps,
                      weightUnit,
                    ).round();
                    final wkVol = UnitConverter.gramsToWeight(
                      m.weeklyVolumeGramReps,
                      weightUnit,
                    ).round();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    m.muscleName,
                                    style: Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                Text(
                                  '${m.setCount} sets • $vol ${weightUnit.label}',
                                  style: AppTypography.metric(
                                    context,
                                    size: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Weekly (7d): ${m.weeklySetCount} sets • $wkVol ${weightUnit.label}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              child: LinearProgressIndicator(
                                value: (m.setCount / maxSets).clamp(0.0, 1.0),
                                minHeight: 8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 2. Muscle distribution (Chart) comparing current vs previous period.
class MuscleDistributionChartScreen extends ConsumerStatefulWidget {
  const MuscleDistributionChartScreen({super.key});

  @override
  ConsumerState<MuscleDistributionChartScreen> createState() =>
      _MuscleDistributionChartScreenState();
}

class _MuscleDistributionChartScreenState
    extends ConsumerState<MuscleDistributionChartScreen> {
  TimeFilterRange _range = TimeFilterRange.thirtyDays;

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsServiceProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    ref.watch(completedWorkoutsProvider);
    ref.watch(activeWorkoutProvider);
    final theme = Theme.of(context);
    final days = _range.days ?? 30;
    final now = DateTime.now();
    final curStart = now
        .subtract(Duration(days: days))
        .toUtc()
        .millisecondsSinceEpoch;
    final curEnd = now.toUtc().millisecondsSinceEpoch;
    final prevStart = now
        .subtract(Duration(days: days * 2))
        .toUtc()
        .millisecondsSinceEpoch;
    final prevEnd = curStart - 1;

    return Scaffold(
      appBar: AppBar(title: const Text('Muscle Distribution (Chart)')),
      body: SafeArea(
        child: FutureBuilder<(TrainingDashboardStats, TrainingDashboardStats)>(
          future: Future.wait([
            analytics.getDashboardStats(
              range: TimeFilterRange.custom,
              customStartMs: curStart,
              customEndMs: curEnd,
              weekStartDay: settings?.weekStartDay ?? 7,
            ),
            analytics.getDashboardStats(
              range: TimeFilterRange.custom,
              customStartMs: prevStart,
              customEndMs: prevEnd,
              weekStartDay: settings?.weekStartDay ?? 7,
            ),
          ]).then((list) => (list[0], list[1])),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return snapshot.hasError
                  ? AppErrorView(message: snapshot.error.toString())
                  : const AppLoadingIndicator();
            }
            final currentList = snapshot.data!.$1.muscleDistribution;
            final prevList = snapshot.data!.$2.muscleDistribution;
            final currentMap = {for (final m in currentList) m.muscleId: m};
            final previousMap = {for (final m in prevList) m.muscleId: m};

            final mergedIds = <String>{
              ...currentMap.keys,
              ...previousMap.keys,
            }.toList();
            mergedIds.sort((a, b) {
              final ca = currentMap[a]?.setCount ?? 0;
              final pa = previousMap[a]?.setCount ?? 0;
              final cb = currentMap[b]?.setCount ?? 0;
              final pb = previousMap[b]?.setCount ?? 0;
              final cmp = (cb > pb ? cb : pb).compareTo(ca > pa ? ca : pa);
              if (cmp != 0) return cmp;
              return cb.compareTo(ca);
            });
            final compared = mergedIds.take(6).map((id) {
              final c = currentMap[id];
              final p = previousMap[id];
              return (
                name: c?.muscleName ?? p!.muscleName,
                curSets: c?.setCount ?? 0,
                prevSets: p?.setCount ?? 0,
              );
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _RangeFilterBar(
                  selected: _range,
                  onSelected: (r) => setState(() => _range = r),
                  excludeAllCustom: true,
                ),
                const SizedBox(height: AppSpacing.md),
                if (compared.isEmpty)
                  const AppEmptyState(
                    icon: Icons.pie_chart_outline,
                    title: 'No Distribution Data',
                    message: 'Log sets in the selected timeframe to compare against your previous period.',
                  )
                else ...[
                  AppCard(
                    child: SizedBox(
                      height: 240,
                      child: BarChart(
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
                                getTitlesWidget: (val, _) {
                                  final i = val.toInt();
                                  if (i < 0 || i >= compared.length) {
                                    return const SizedBox.shrink();
                                  }
                                  final name = compared[i].name;
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      name.length > 5
                                          ? name.substring(0, 5)
                                          : name,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: compared.asMap().entries.map((e) {
                            return BarChartGroupData(
                              x: e.key,
                              barRods: [
                                BarChartRodData(
                                  toY: e.value.curSets.toDouble(),
                                  color: theme.colorScheme.primary,
                                  width: 10,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                BarChartRodData(
                                  toY: e.value.prevSets.toDouble(),
                                  color: theme.colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.45),
                                  width: 10,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.square,
                        size: 12,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text('Current', style: theme.textTheme.bodySmall),
                      const SizedBox(width: 16),
                      Icon(
                        Icons.square,
                        size: 12,
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.45,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text('Previous', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 3. Muscle distribution (Body) heat map screen with period switcher.
class MuscleDistributionBodyScreen extends ConsumerStatefulWidget {
  const MuscleDistributionBodyScreen({super.key});

  @override
  ConsumerState<MuscleDistributionBodyScreen> createState() =>
      _MuscleDistributionBodyScreenState();
}

class _MuscleDistributionBodyScreenState
    extends ConsumerState<MuscleDistributionBodyScreen> {
  TimeFilterRange _range = TimeFilterRange.sevenDays;
  int _weekOffset = 0;

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsServiceProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    ref.watch(completedWorkoutsProvider);
    ref.watch(activeWorkoutProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Muscle Distribution (Body)')),
      body: SafeArea(
        child: FutureBuilder<TrainingDashboardStats>(
          future: analytics.getDashboardStats(
            range: _range,
            weekStartDay: settings?.weekStartDay ?? 7,
            weekOffset: _weekOffset,
          ),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return snapshot.hasError
                  ? AppErrorView(message: snapshot.error.toString())
                  : const AppLoadingIndicator();
            }
            final stats = snapshot.data!;
            final dist = stats.muscleDistribution;
            final setCounts = {
              for (final m in dist)
                if (m.muscleSlug.isNotEmpty) m.muscleSlug: m.setCount,
            };

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _RangeFilterBar(
                  selected: _range,
                  onSelected: (r) => setState(() {
                    _range = r;
                    _weekOffset = 0;
                  }),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    children: [
                      if (_range == TimeFilterRange.sevenDays)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'Previous week',
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: () => setState(() => _weekOffset--),
                            ),
                            Text(
                              _weekOffset == 0
                                  ? 'Current Week Muscle Heat Map'
                                  : 'Week $_weekOffset Muscle Heat Map',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            IconButton(
                              tooltip: 'Next week',
                              icon: const Icon(Icons.chevron_right_rounded),
                              onPressed: _weekOffset >= 0
                                  ? null
                                  : () => setState(() => _weekOffset++),
                            ),
                          ],
                        )
                      else
                        Text(
                          '${_range.label} Muscle Heat Map',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      const SizedBox(height: AppSpacing.md),
                      AnatomicalBodyMap(
                        bodyModel:
                            ref
                                .watch(userProfileProvider)
                                .asData
                                ?.value
                                ?.gender
                                .dbValue ??
                            ref
                                .watch(userSettingsProvider)
                                .asData
                                ?.value
                                .bodyModel
                                .dbValue ??
                            'male',
                        profile: stats.anatomyProfile,
                        muscleSetCounts: setCounts,
                        weightUnit:
                            ref
                                .watch(userSettingsProvider)
                                .asData
                                ?.value
                                .weightUnit ??
                            WeightUnit.kg,
                        statsLookup: (subKey, parentSlug) =>
                            stats.subMuscleStats[subKey] ??
                            stats.parentMuscleStats[parentSlug],
                        height: 330,
                      ),
                      if (dist.isEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Complete workouts in this range to light up your muscle distribution.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ...dist.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: AppCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(m.muscleName),
                          Text(
                            '${m.setCount} sets',
                            style: AppTypography.metric(context, size: 14),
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
      ),
    );
  }
}

/// 4. Main exercises list matching Hevy's "Main exercises" screen (Screenshots 2.2 & 2.3).
class MainExercisesScreen extends ConsumerStatefulWidget {
  const MainExercisesScreen({super.key});

  @override
  ConsumerState<MainExercisesScreen> createState() =>
      _MainExercisesScreenState();
}

class _MainExercisesScreenState extends ConsumerState<MainExercisesScreen> {
  TimeFilterRange _range = TimeFilterRange.thirtyDays;

  String _rangeTitle(TimeFilterRange r) => switch (r) {
    TimeFilterRange.sevenDays => 'Last 7 days',
    TimeFilterRange.thirtyDays => 'Last 30 days',
    TimeFilterRange.ninetyDays => 'Last 90 days',
    TimeFilterRange.sixMonths => 'Last 6 months',
    TimeFilterRange.oneYear => 'Year',
    TimeFilterRange.allTime => 'All time',
    TimeFilterRange.custom => 'Custom',
  };

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsServiceProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    ref.watch(completedWorkoutsProvider);
    ref.watch(activeWorkoutProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Main exercises')),
      body: SafeArea(
        child: FutureBuilder<TrainingDashboardStats>(
          future: analytics.getDashboardStats(
            range: _range,
            weekStartDay: settings?.weekStartDay ?? 7,
          ),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return snapshot.hasError
                  ? AppErrorView(message: snapshot.error.toString())
                  : const AppLoadingIndicator();
            }
            final exercises = snapshot.data!.topExercises;

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 4,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<TimeFilterRange>(
                      isExpanded: true,
                      value: _range,
                      items:
                          const [
                                TimeFilterRange.sevenDays,
                                TimeFilterRange.thirtyDays,
                                TimeFilterRange.ninetyDays,
                                TimeFilterRange.oneYear,
                                TimeFilterRange.allTime,
                              ]
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(_rangeTitle(r)),
                                ),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _range = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (exercises.isEmpty)
                  const AppEmptyState(
                    icon: Icons.fitness_center,
                    title: 'No Exercises Logged',
                    message: 'Complete workouts to see your most frequently performed exercises ranked here.',
                  )
                else
                  ...exercises.map((ex) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        onTap: () =>
                            context.push('/exercises/${ex.exerciseId}'),
                        onLongPress: () =>
                            context.push('/exercises/${ex.exerciseId}'),
                        child: Row(
                          children: [
                            ExerciseIllustration(
                              equipment: ex.equipment,
                              exerciseType: ex.exerciseType,
                              muscleSlug: ex.muscleSlug,
                              exerciseId: ex.exerciseId,
                              exerciseName: ex.exerciseName,
                              size: 52,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ex.exerciseName,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    ex.exerciseType == ExerciseType.duration
                                        ? '${ex.workoutCount} ${ex.workoutCount == 1 ? 'time' : 'times'} · ${UnitConverter.formatDuration(ex.totalDurationSeconds > 0 ? ex.totalDurationSeconds : ex.isometricDurationSeconds)}${ex.bestDurationSeconds != null ? ' (best ${UnitConverter.formatDuration(ex.bestDurationSeconds!)})' : ''}'
                                        : '${ex.workoutCount} ${ex.workoutCount == 1 ? 'time' : 'times'} · ${ex.totalVolumeGramReps > 0 ? '${UnitConverter.gramsToWeight(ex.totalVolumeGramReps, settings?.weightUnit ?? WeightUnit.kg).round()} ${(settings?.weightUnit ?? WeightUnit.kg).label}' : '${ex.totalReps} reps'}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RangeFilterBar extends StatelessWidget {
  const _RangeFilterBar({
    required this.selected,
    required this.onSelected,
    this.excludeAllCustom = false,
  });

  final TimeFilterRange selected;
  final ValueChanged<TimeFilterRange> onSelected;
  final bool excludeAllCustom;

  @override
  Widget build(BuildContext context) {
    final ranges = excludeAllCustom
        ? const [
            TimeFilterRange.sevenDays,
            TimeFilterRange.thirtyDays,
            TimeFilterRange.ninetyDays,
            TimeFilterRange.sixMonths,
            TimeFilterRange.oneYear,
          ]
        : const [
            TimeFilterRange.sevenDays,
            TimeFilterRange.thirtyDays,
            TimeFilterRange.ninetyDays,
            TimeFilterRange.sixMonths,
            TimeFilterRange.oneYear,
            TimeFilterRange.allTime,
          ];
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: ranges
            .map(
              (r) => Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: AppChip(
                  label: r.label,
                  selected: selected == r,
                  onTap: () => onSelected(r),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
