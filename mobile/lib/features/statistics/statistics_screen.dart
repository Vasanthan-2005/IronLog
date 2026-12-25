import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_statistics.dart';
import 'package:ironlog/features/statistics/statistics_dashboard.dart';
import 'package:ironlog/features/statistics/statistics_exercises.dart';
import 'package:ironlog/features/statistics/statistics_period.dart';
import 'package:ironlog/features/statistics/statistics_reports.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  StatisticsScope _scope = const StatisticsScope(range: StatsRange.week);

  void _setScope(StatisticsScope scope) => setState(() => _scope = scope);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Statistics')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xxs),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: AppSegments(
              options: [
                for (final range in const [StatsRange.today, StatsRange.week, StatsRange.month]) (range, range.label),
              ],
              selected: _scope.range,
              onChanged: (range) => _setScope(StatisticsScope(range: range)),
            ),
          ),
        ),
        Expanded(
          child: StatisticsDashboard(scope: _scope, onChanged: _setScope),
        ),
      ],
    ),
  );
}

/// The progress of single exercises, over any time and for any muscle or equipment.
class ExerciseStatisticsScreen extends ConsumerStatefulWidget {
  const ExerciseStatisticsScreen({super.key});

  @override
  ConsumerState<ExerciseStatisticsScreen> createState() => _ExerciseStatisticsScreenState();
}

class _ExerciseStatisticsScreenState extends ConsumerState<ExerciseStatisticsScreen> {
  StatisticsScope _scope = const StatisticsScope();
  String? _exerciseId;

  void _setScope(StatisticsScope scope) => setState(() => _scope = scope);

  Future<void> _filter() async {
    final sessions = ref.read(trainingSessionsProvider).value ?? const <TrainingSession>[];
    final chosen = await pickStatisticsFilter(
      context,
      _scope,
      muscles: ref.read(muscleGroupsProvider).value ?? const [],
      equipment: {
        for (final s in sessions)
          for (final e in s.exercises) e.equipment,
      },
    );
    if (chosen != null && mounted) _setScope(chosen);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exercises')),
    body: SafeArea(
      child: Column(
        children: [
          StatisticsPeriodBar(
            scope: _scope,
            onChanged: _setScope,
            trailing: IconButton(
              tooltip: 'Filter',
              onPressed: _filter,
              icon: Badge(isLabelVisible: _scope.hasFilter, child: const Icon(Icons.tune_rounded)),
            ),
          ),
          Expanded(
            child: StatisticsExercises(
              scope: _scope,
              onChanged: _setScope,
              exerciseId: _exerciseId,
              onSelected: (id) => setState(() => _exerciseId = id),
            ),
          ),
        ],
      ),
    ),
  );
}

class ActivityStatisticsScreen extends StatelessWidget {
  const ActivityStatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cardio and Sports')),
    body: const SafeArea(child: ActivityStatisticsView()),
  );
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reports')),
    body: const SafeArea(child: StatisticsReports()),
  );
}
