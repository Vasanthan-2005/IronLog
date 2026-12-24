import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_statistics.dart';
import 'package:ironlog/features/statistics/statistics_exercises.dart';
import 'package:ironlog/features/statistics/statistics_overview.dart';
import 'package:ironlog/features/statistics/statistics_period.dart';
import 'package:ironlog/features/statistics/statistics_reports.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  /// The same for the overview and the exercises.
  StatisticsScope _scope = const StatisticsScope();
  String? _exerciseId;

  void _setScope(StatisticsScope scope) => setState(() => _scope = scope);

  Future<void> _filter() async {
    final sessions = ref.read(trainingSessionsProvider).value ?? const <TrainingSession>[];
    final chosen = await pickStatisticsFilter(
      context,
      _scope,
      muscles: ref.read(muscleGroupsProvider).value ?? const [],
      equipment: {for (final s in sessions) for (final e in s.exercises) e.equipment},
    );
    if (chosen != null && mounted) _setScope(chosen);
  }

  Widget _withPeriod(Widget child) => Column(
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
      Expanded(child: child),
    ],
  );

  @override
  Widget build(BuildContext context) {
    // Large text would not fit into four equal parts of a phone.
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 11;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Statistics'),
          bottom: TabBar(
            isScrollable: isLarge,
            tabAlignment: isLarge ? TabAlignment.start : TabAlignment.fill,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'Exercises'),
              Tab(text: 'Cardio'),
              Tab(text: 'Reports'),
            ],
          ),
        ),
        body: TabBarView(
          // A finger moves sideways along the charts and the calendar, not to another tab.
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _withPeriod(StatisticsOverview(scope: _scope, onChanged: _setScope)),
            _withPeriod(
              StatisticsExercises(
                scope: _scope,
                onChanged: _setScope,
                exerciseId: _exerciseId,
                onSelected: (id) => setState(() => _exerciseId = id),
              ),
            ),
            const ActivityStatisticsView(),
            const StatisticsReports(),
          ],
        ),
      ),
    );
  }
}
