import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/history/make_routine_dialog.dart';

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
  TrainingKind? _kind;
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
        ref.watch(completedWorkoutsProvider).asData?.value ?? const [];
    final muscles = ref.watch(muscleGroupsProvider).asData?.value ?? const [];
    final weightUnit =
        ref.watch(userSettingsProvider).asData?.value.weightUnit ??
        WeightUnit.kg;
    final theme = Theme.of(context);

    final activitiesAsync = ref.watch(activityLogsProvider);
    final allActivities = activitiesAsync.asData?.value ?? const <ActivityLogEntity>[];
    final distanceUnit = ref.watch(userSettingsProvider).asData?.value.distanceUnit;
    final query = filter.query.trim().toLowerCase();
    // A muscle filter can only match gym sessions.
    final activities = filter.muscleGroupId != null || _kind == TrainingKind.gym
        ? const <ActivityLogEntity>[]
        : allActivities
              .where((a) =>
                  (_kind == null || TrainingKind.of(a.kind) == _kind) &&
                  (query.isEmpty || '${a.name} ${a.type.label}'.toLowerCase().contains(query)) &&
                  (filter.startDateMs == null || a.startedAtMs >= filter.startDateMs!) &&
                  (filter.endDateMs == null || a.startedAtMs <= filter.endDateMs!))
              .toList();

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
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final kind in TrainingKind.values)
                      AppChip(
                        label: kind.label,
                        icon: kind.icon,
                        accentColor: kind.color,
                        selected: _kind == kind,
                        onTap: () => setState(() => _kind = _kind == kind ? null : kind),
                      ),
                  ],
                ),
              ),
            ),
            if (_showCalendar) ...[
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: GymMonthlyCalendarView(
                  month: _visibleMonth,
                  selectedDay: _selectedDay,
                  dayKinds: trainingKindsByDateKey(allWorkouts, allActivities),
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
                data: (allMatching) {
                  if (activitiesAsync.hasError) return AppErrorView(message: '${activitiesAsync.error}');
                  final workouts = _kind == null || _kind == TrainingKind.gym
                      ? allMatching
                      : const <WorkoutEntity>[];
                  final entries = <Object>[...workouts, ...activities];
                  int at(Object e) => e is WorkoutEntity ? e.startedAtMs : (e as ActivityLogEntity).startedAtMs;
                  entries.sort((a, b) => at(b).compareTo(at(a)));
                  if (entries.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.history,
                      title: 'Nothing Here Yet',
                      message: 'Completed workouts, cardio and sports will appear here.',
                    );
                  }
                  return FutureBuilder<Map<String, WorkoutHistoryMetrics>>(
                    future: ref
                        .read(workoutRepositoryProvider)
                        .getCompletedWorkoutHistoryMetrics(
                          workouts.map((w) => w.id).toList(),
                        ),
                    builder: (context, metricsSnap) {
                      final metricsById = metricsSnap.data ?? const {};
                      return ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          if (entry is ActivityLogEntity) {
                            return ActivityTile(
                              activity: entry,
                              distanceUnit: distanceUnit,
                              onTap: () => context.push('/activities/${entry.id}'),
                            );
                          }
                          final w = entry as WorkoutEntity;
                          final metrics = metricsById[w.id];
                          final local = DateTime.fromMillisecondsSinceEpoch(
                            w.startedAtMs,
                            isUtc: true,
                          ).toLocal();
                          final volRounded = metrics != null
                              ? UnitConverter.gramsToWeight(
                                  metrics.totalVolumeGramReps,
                                  weightUnit,
                                ).round()
                              : 0;
                          final subParts = <String>[
                            DateFormat.jm().format(local),
                            if (metrics != null && metrics.completedSetCount > 0)
                              '${metrics.completedSetCount} sets',
                            if (volRounded > 0) '$volRounded ${weightUnit.label}',
                            if (metrics != null &&
                                metrics.durationExerciseSeconds > 0)
                              '${UnitConverter.formatDuration(metrics.durationExerciseSeconds)} hold',
                          ];
                          return AppCard(
                            onTap: () => context.push('/history/${w.id}'),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.gym.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.sm,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            DateFormat.MMM()
                                                .format(local)
                                                .toUpperCase(),
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color: AppColors.gym,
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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            w.name,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          Text(
                                            subParts.join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.xs,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme
                                            .colorScheme
                                            .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.sm,
                                        ),
                                      ),
                                      child: Text(
                                        UnitConverter.formatDuration(
                                          w.durationSeconds,
                                        ),
                                        style: AppTypography.metric(
                                          context,
                                          size: 13,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Divider(
                                  height: 1,
                                  color: theme.colorScheme.outline
                                      .withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                    onTap: () => showMakeRoutineFromWorkoutDialog(
                                      context,
                                      ref,
                                      workoutId: w.id,
                                      defaultName: w.name,
                                      workoutNotes: w.notes,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        border: Border.all(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.playlist_add_rounded,
                                            size: 15,
                                            color: theme.colorScheme.primary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Make Routine',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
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
