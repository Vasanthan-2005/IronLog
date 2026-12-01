import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';

class HistoryFilterNotifier extends Notifier<WorkoutHistoryFilter> {
  @override
  WorkoutHistoryFilter build() => const WorkoutHistoryFilter();

  void setQuery(String q) => state = WorkoutHistoryFilter(
    query: q,
    exerciseId: state.exerciseId,
    routineId: state.routineId,
    muscleGroupId: state.muscleGroupId,
    startDateMs: state.startDateMs,
    endDateMs: state.endDateMs,
  );

  void setMuscleGroup(String? mgId) => state = WorkoutHistoryFilter(
    query: state.query,
    exerciseId: state.exerciseId,
    routineId: state.routineId,
    muscleGroupId: mgId,
    startDateMs: state.startDateMs,
    endDateMs: state.endDateMs,
  );

  void setDateRange(int? startMs, int? endMs) => state = WorkoutHistoryFilter(
    query: state.query,
    exerciseId: state.exerciseId,
    routineId: state.routineId,
    muscleGroupId: state.muscleGroupId,
    startDateMs: startMs,
    endDateMs: endMs,
  );

  void clear() => state = const WorkoutHistoryFilter();
}

final historyFilterProvider =
    NotifierProvider<HistoryFilterNotifier, WorkoutHistoryFilter>(
      HistoryFilterNotifier.new,
    );

final filteredHistoryWorkoutsProvider = StreamProvider<List<WorkoutEntity>>((
  ref,
) {
  final filter = ref.watch(historyFilterProvider);
  return ref.watch(workoutRepositoryProvider).watchCompletedWorkouts(filter);
});

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _showCalendar = false;
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDay;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectDay(DateTime? day) {
    setState(() => _selectedDay = day);
    if (day == null) {
      ref.read(historyFilterProvider.notifier).setDateRange(null, null);
      return;
    }
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);
    ref
        .read(historyFilterProvider.notifier)
        .setDateRange(
          start.toUtc().millisecondsSinceEpoch,
          end.toUtc().millisecondsSinceEpoch,
        );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(historyFilterProvider);
    final workoutsAsync = ref.watch(filteredHistoryWorkoutsProvider);
    final allWorkouts =
        ref
            .watch(
              StreamProvider<List<WorkoutEntity>>(
                (r) => r
                    .watch(workoutRepositoryProvider)
                    .watchCompletedWorkouts(const WorkoutHistoryFilter()),
              ),
            )
            .asData
            ?.value ??
        const [];
    final muscles = ref.watch(muscleGroupsProvider).asData?.value ?? const [];
    final theme = Theme.of(context);

    final activeDateKeys = <String>{};
    for (final w in allWorkouts) {
      final local = DateTime.fromMillisecondsSinceEpoch(
        w.startedAtMs,
        isUtc: true,
      ).toLocal();
      activeDateKeys.add('${local.year}-${local.month}-${local.day}');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout History'),
        actions: [
          IconButton(
            tooltip: _showCalendar ? 'List View' : 'Calendar View',
            icon: Icon(_showCalendar ? Icons.view_list : Icons.calendar_month),
            onPressed: () => setState(() => _showCalendar = !_showCalendar),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: AppTextField(
                controller: _searchCtrl,
                hint: 'Filter workouts by name...',
                prefixIcon: Icons.search,
                onChanged: ref.read(historyFilterProvider.notifier).setQuery,
                suffixIcon: filter.query.isNotEmpty || _selectedDay != null
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _selectedDay = null);
                          ref.read(historyFilterProvider.notifier).clear();
                        },
                      )
                    : null,
              ),
            ),
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                children: [
                  AppChip(
                    label: 'All Muscles',
                    selected: filter.muscleGroupId == null,
                    onTap: () => ref
                        .read(historyFilterProvider.notifier)
                        .setMuscleGroup(null),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ...muscles.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: AppChip(
                        label: m.name,
                        selected: filter.muscleGroupId == m.id,
                        onTap: () => ref
                            .read(historyFilterProvider.notifier)
                            .setMuscleGroup(
                              filter.muscleGroupId == m.id ? null : m.id,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_showCalendar) ...[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: _MonthlyWorkoutCalendar(
                  month: _visibleMonth,
                  selectedDay: _selectedDay,
                  activeDateKeys: activeDateKeys,
                  onPrevMonth: () => setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month - 1,
                    );
                  }),
                  onNextMonth: () => setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month + 1,
                    );
                  }),
                  onSelectDay: (d) {
                    if (_selectedDay != null &&
                        _selectedDay!.year == d.year &&
                        _selectedDay!.month == d.month &&
                        _selectedDay!.day == d.day) {
                      _selectDay(null);
                    } else {
                      _selectDay(d);
                    }
                  },
                ),
              ),
            ],
            Expanded(
              child: workoutsAsync.when(
                loading: () => const AppLoadingIndicator(),
                error: (e, _) => AppErrorView(message: e.toString()),
                data: (workouts) {
                  if (workouts.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.history,
                      title: 'No Completed Workouts',
                      message: 'Completed workouts will appear here with full set telemetry and PR history.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: workouts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final w = workouts[index];
                      final local = DateTime.fromMillisecondsSinceEpoch(
                        w.startedAtMs,
                        isUtc: true,
                      ).toLocal();
                      return AppCard(
                        onTap: () => context.push('/history/${w.id}'),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    DateFormat.MMM()
                                        .format(local)
                                        .toUpperCase(),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontSize: 10,
                                    ),
                                  ),
                                  Text(
                                    '${local.day}',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    w.name,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    DateFormat.jm().format(local),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              UnitConverter.formatDuration(w.durationSeconds),
                              style: AppTypography.metric(context, size: 14),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyWorkoutCalendar extends StatelessWidget {
  const _MonthlyWorkoutCalendar({
    required this.month,
    required this.selectedDay,
    required this.activeDateKeys,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDay,
  });

  final DateTime month;
  final DateTime? selectedDay;
  final Set<String> activeDateKeys;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final firstWeekdayOffset =
        (DateTime(month.year, month.month, 1).weekday - 1) % 7;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: onPrevMonth,
              ),
              Text(
                DateFormat.yMMMM().format(month),
                style: theme.textTheme.titleMedium,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: onNextMonth,
              ),
            ],
          ),
          const Row(
            children: [
              Expanded(child: Center(child: Text('M'))),
              Expanded(child: Center(child: Text('T'))),
              Expanded(child: Center(child: Text('W'))),
              Expanded(child: Center(child: Text('T'))),
              Expanded(child: Center(child: Text('F'))),
              Expanded(child: Center(child: Text('S'))),
              Expanded(child: Center(child: Text('S'))),
            ],
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: firstWeekdayOffset + daysInMonth,
            itemBuilder: (ctx, i) {
              if (i < firstWeekdayOffset) return const SizedBox.shrink();
              final day = i - firstWeekdayOffset + 1;
              final date = DateTime(month.year, month.month, day);
              final key = '${date.year}-${date.month}-${date.day}';
              final hasWorkout = activeDateKeys.contains(key);
              final isSelected =
                  selectedDay != null &&
                  selectedDay!.year == date.year &&
                  selectedDay!.month == date.month &&
                  selectedDay!.day == date.day;

              return InkWell(
                onTap: () => onSelectDay(date),
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? theme.colorScheme.primary
                        : hasWorkout
                        ? theme.colorScheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: isSelected ? Colors.white : null,
                        ),
                      ),
                      if (hasWorkout)
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.only(top: 2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white
                                : theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
