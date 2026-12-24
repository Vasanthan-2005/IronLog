import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_tile.dart';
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

/// Sets, volume and hold time of the workouts in the list.
final _historyMetricsProvider = FutureProvider<Map<String, WorkoutHistoryMetrics>>((ref) async {
  final workouts = await ref.watch(filteredHistoryWorkoutsProvider.future);
  return ref.watch(workoutRepositoryProvider).getCompletedWorkoutHistoryMetrics([for (final w in workouts) w.id]);
});

/// Which days are listed. [day] is the one tapped in the calendar.
enum _Period { any, week, month, year, dates, day }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const _maxWidth = 900.0;

  bool _showCalendar = false;

  /// Null shows gym, cardio and sports together.
  TrainingKind? _kind;

  /// One activity of the chosen kind.
  ActivitySubject? _subject;
  _Period _period = _Period.any;

  /// First and last day listed; null for any time.
  DateTimeRange? _days;
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  final _searchCtrl = TextEditingController();
  final _calendar = GlobalKey();

  HistoryFilterNotifier get _filter => ref.read(historyFilterProvider.notifier);
  DateTime? get _selectedDay => _period == _Period.day ? _days!.start : null;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showDays(_Period period, [DateTimeRange? days]) {
    setState(() {
      _period = period;
      _days = days;
    });
    final end = days?.end;
    _filter.setDateRange(
      days?.start.millisecondsSinceEpoch,
      end == null ? null : DateTime(end.year, end.month, end.day + 1).millisecondsSinceEpoch - 1,
    );
  }

  void _tapDay(DateTime day) {
    if (day == _selectedDay) return _showDays(_Period.any);
    _showDays(_Period.day, DateTimeRange(start: day, end: day));
    // Moves the calendar up, so that the entries of the day can be seen below it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final calendar = _calendar.currentContext;
      if (calendar == null) return;
      unawaited(Scrollable.ensureVisible(calendar, duration: const Duration(milliseconds: 250)));
    });
  }

  /// All days of "This week", "This month" or "This year"; null for the other periods.
  DateTimeRange? _currentDays(_Period period) {
    final now = DateTime.now();
    switch (period) {
      case _Period.week:
        final weekStartDay = ref.read(userSettingsProvider).value?.weekStartDay ?? DateTime.sunday;
        final start = startOfPeriod(TrainingPeriod.week, now, weekStartDay: weekStartDay);
        return DateTimeRange(start: start, end: DateTime(start.year, start.month, start.day + 6));
      case _Period.month:
        return DateTimeRange(start: DateTime(now.year, now.month), end: DateTime(now.year, now.month + 1, 0));
      case _Period.year:
        return DateTimeRange(start: DateTime(now.year), end: DateTime(now.year, 12, 31));
      case _Period.any || _Period.dates || _Period.day:
        return null;
    }
  }

  Future<void> _choosePeriod(_Period period) async {
    if (period != _Period.dates) return _showDays(period, _currentDays(period));
    final first = DateTime(2000);
    final today = DateUtils.dateOnly(DateTime.now());
    final days = _days;
    final range = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      // A day tapped in the calendar can lie outside.
      initialDateRange: days == null || days.start.isBefore(first) || days.start.isAfter(today)
          ? null
          : DateTimeRange(start: days.start, end: days.end.isAfter(today) ? today : days.end),
    );
    if (range != null && mounted) _showDays(period, range);
  }

  String get _periodText => switch (_period) {
    _Period.any => 'Any time',
    _Period.week => 'This week',
    _Period.month => 'This month',
    _Period.year => 'This year',
    _Period.day => formatActivityDay(_days!.start),
    _Period.dates => '${formatActivityDay(_days!.start)} – ${formatActivityDay(_days!.end)}',
  };

  void _chooseKind(TrainingKind? kind) {
    setState(() {
      _kind = kind;
      _subject = null;
    });
    // A muscle can only be trained in the gym.
    if (kind != TrainingKind.gym) _filter.setMuscleGroup(null);
  }

  void _chooseMuscle(String? id) {
    if (id != null) setState(() => _kind = TrainingKind.gym);
    _filter.setMuscleGroup(id);
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _kind = null;
      _subject = null;
      _period = _Period.any;
      _days = null;
    });
    _filter.clear();
  }

  Future<void> _logActivity() => context.push<void>(
    _selectedDay == null ? '/activities/log' : '/activities/log?date=${nutritionDateKey(_selectedDay!)}',
  );

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(historyFilterProvider);
    final workoutsAsync = ref.watch(filteredHistoryWorkoutsProvider);
    final activitiesAsync = ref.watch(activityLogsProvider);
    final allWorkouts = ref.watch(completedWorkoutsProvider).value ?? const <WorkoutEntity>[];
    final allActivities = activitiesAsync.value ?? const <ActivityLogEntity>[];
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final metrics = ref.watch(_historyMetricsProvider).value ?? const <String, WorkoutHistoryMetrics>{};

    // The app can stay open until "This week" is another one.
    final current = _currentDays(_period);
    if (current != null && current != _days) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showDays(_period, current);
      });
    }

    final query = filter.query.trim().toLowerCase();
    final showGym = _kind == null || _kind == TrainingKind.gym;
    final workouts = showGym ? workoutsAsync.value ?? const <WorkoutEntity>[] : const <WorkoutEntity>[];
    final ofKind = [
      for (final a in allActivities)
        if (_kind == null || TrainingKind.of(a.kind) == _kind) a,
    ];
    final activities = [
      for (final a in ofKind)
        if ((_subject?.includes(a) ?? true) &&
            (query.isEmpty || '${a.name} ${a.type.label}'.toLowerCase().contains(query)) &&
            (_days == null || (!a.day.isBefore(_days!.start) && !a.day.isAfter(_days!.end))))
          a,
    ];
    final entries = latestFirst(workouts, activities);

    final error = workoutsAsync.error ?? activitiesAsync.error;
    final isLoading = !workoutsAsync.hasValue || !activitiesAsync.hasValue;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout History'),
        actions: [
          IconButton(
            tooltip: 'Log cardio or sport',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => unawaited(_logActivity()),
          ),
          IconButton(
            tooltip: _showCalendar ? 'List View' : 'Calendar View',
            icon: Icon(_showCalendar ? Icons.view_list : Icons.calendar_month),
            onPressed: () => setState(() => _showCalendar = !_showCalendar),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final side = max(AppSpacing.md, (box.maxWidth - _maxWidth) / 2);
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                // Comes back as soon as the list is scrolled up a little.
                SliverFloatingHeader(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: _filters(
                      side,
                      filter,
                      ofKind,
                      error != null || isLoading
                          ? ''
                          : _summary(entries.length, workouts, activities, settings?.distanceUnit),
                    ),
                  ),
                ),
                if (_showCalendar)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, 0),
                    sliver: SliverToBoxAdapter(
                      child: GymMonthlyCalendarView(
                        key: _calendar,
                        month: _visibleMonth,
                        selectedDay: _selectedDay,
                        dayKinds: trainingKindsByDateKey(showGym ? allWorkouts : const [], ofKind),
                        onPrevMonth: () =>
                            setState(() => _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1)),
                        onNextMonth: () =>
                            setState(() => _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1)),
                        onSelectDay: _tapDay,
                      ),
                    ),
                  ),
                if (error != null || isLoading || entries.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: error != null
                        ? AppErrorView(
                            message: 'Your history could not be loaded: $error',
                            onRetry: () => ref
                              ..invalidate(filteredHistoryWorkoutsProvider)
                              ..invalidate(activityLogsProvider),
                          )
                        : isLoading
                        ? const AppLoadingIndicator()
                        : _nothing(
                            filter,
                            hasAny: allWorkouts.isNotEmpty || allActivities.isNotEmpty,
                            hasKind: showGym || ofKind.isNotEmpty,
                          ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.md),
                    sliver: SliverList.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) => switch (entries[index]) {
                        final ActivityLogEntity a => ActivityTile(
                          activity: a,
                          distanceUnit: settings?.distanceUnit,
                          onTap: () => context.push('/activities/${a.id}'),
                        ),
                        final entry => _WorkoutCard(
                          workout: entry as WorkoutEntity,
                          metrics: metrics[entry.id],
                          weightUnit: settings?.weightUnit ?? WeightUnit.kg,
                        ),
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// "14 entries · 9h 5m", with the distance once only cardio or sports are listed.
  String _summary(int count, List<WorkoutEntity> workouts, List<ActivityLogEntity> activities, DistanceUnit? setting) {
    final totals = ActivityTotals.of(activities);
    final seconds = workouts.fold(totals.durationSeconds, (sum, w) => sum + w.durationSeconds);
    final unit = _subject == null ? roadUnit(setting) : lengthUnitOf(_subject!.lead, setting);
    return factLine([
      count == 0 ? 'No entries' : (count == 1 ? '1 entry' : '$count entries'),
      if (seconds > 0) formatTrainingTime(seconds),
      if (_kind != null && totals.distanceMeters > 0) formatLength(totals.distanceMeters, unit),
    ]);
  }

  Widget _filters(double side, WorkoutHistoryFilter filter, List<ActivityLogEntity> ofKind, String summary) {
    final muscles = ref.watch(muscleGroupsProvider).asData?.value ?? const [];
    final kind = _kind;
    final subjects = kind == null || kind == TrainingKind.gym ? const <ActivitySubject>[] : [
      for (final s in activitySubjects(ofKind)) s.subject,
    ];
    Widget row(List<Widget> chips) => Padding(
      padding: EdgeInsets.symmetric(horizontal: side - AppSpacing.md),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            for (final (i, chip) in chips.indexed) ...[if (i > 0) const SizedBox(width: AppSpacing.xs), chip],
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.sm),
          child: AppTextField(
            controller: _searchCtrl,
            hint: 'Search workouts, cardio, sports',
            prefixIcon: Icons.search,
            textInputAction: TextInputAction.search,
            onChanged: _filter.setQuery,
            suffixIcon: filter.query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchCtrl.clear();
                      _filter.setQuery('');
                    },
                  ),
          ),
        ),
        row([
          AppChip(label: 'All', selected: kind == null, onTap: () => _chooseKind(null)),
          for (final k in TrainingKind.values)
            AppChip(
              label: k.label,
              icon: k.icon,
              accentColor: k.color,
              selected: kind == k,
              onTap: () => _chooseKind(kind == k ? null : k),
            ),
        ]),
        const SizedBox(height: AppSpacing.xs),
        if (kind == null || kind == TrainingKind.gym)
          row([
            AppChip(label: 'All Muscles', selected: filter.muscleGroupId == null, onTap: () => _chooseMuscle(null)),
            for (final m in muscles)
              AppChip(
                label: m.name,
                selected: filter.muscleGroupId == m.id,
                onTap: () => _chooseMuscle(filter.muscleGroupId == m.id ? null : m.id),
              ),
          ])
        else if (subjects.length > 1)
          row([
            AppChip(
              label: 'All ${kind.label}',
              accentColor: kind.color,
              selected: _subject == null,
              onTap: () => setState(() => _subject = null),
            ),
            for (final s in subjects)
              AppChip(
                label: s.label,
                accentColor: kind.color,
                selected: _subject == s,
                onTap: () => setState(() => _subject = _subject == s ? null : s),
              ),
          ]),
        Padding(
          padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xs),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: 4,
            children: [
              Text(summary, style: Theme.of(context).textTheme.bodySmall),
              PopupMenuButton<_Period>(
                key: const ValueKey('history-period'),
                tooltip: 'Choose a period',
                initialValue: _period,
                onSelected: (period) => unawaited(_choosePeriod(period)),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Period.any, child: Text('Any time')),
                  PopupMenuItem(value: _Period.week, child: Text('This week')),
                  PopupMenuItem(value: _Period.month, child: Text('This month')),
                  PopupMenuItem(value: _Period.year, child: Text('This year')),
                  PopupMenuItem(value: _Period.dates, child: Text('Choose dates')),
                ],
                child: AppChip(label: _periodText, icon: Icons.date_range_rounded, selected: _period != _Period.any),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _nothing(WorkoutHistoryFilter filter, {required bool hasAny, required bool hasKind}) {
    final day = _selectedDay;
    final isFiltered =
        _kind != null || _period != _Period.any || filter.query.trim().isNotEmpty || filter.muscleGroupId != null;
    if (!hasAny || !isFiltered) {
      return AppEmptyState(
        icon: Icons.history,
        title: 'Nothing Here Yet',
        message: 'Completed workouts, cardio and sports will appear here.',
        actionLabel: 'Log Cardio or Sport',
        onAction: () => unawaited(_logActivity()),
      );
    }
    if (!hasKind) {
      return AppEmptyState(
        icon: _kind!.icon,
        title: 'No ${_kind!.label} Yet',
        message: 'What you log appears here, with its time and distance.',
        actionLabel: 'Log Cardio or Sport',
        onAction: () => unawaited(_logActivity()),
      );
    }
    if (day != null && !day.isAfter(DateTime.now()) && _kind != TrainingKind.gym) {
      return AppEmptyState(
        icon: Icons.event_available_rounded,
        title: 'Nothing on ${formatActivityDay(day)}',
        message: 'Did you do something that day? You can still log it.',
        actionLabel: 'Log Cardio or Sport',
        onAction: () => unawaited(_logActivity()),
      );
    }
    return AppEmptyState(
      icon: Icons.filter_alt_off_outlined,
      title: 'Nothing Found',
      message: 'No entry matches these filters.',
      actionLabel: 'Clear Filters',
      onAction: _clearFilters,
    );
  }
}

class _WorkoutCard extends ConsumerWidget {
  const _WorkoutCard({required this.workout, required this.metrics, required this.weightUnit});

  final WorkoutEntity workout;
  final WorkoutHistoryMetrics? metrics;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final w = workout;
    final metrics = this.metrics;
    final local = DateTime.fromMillisecondsSinceEpoch(w.startedAtMs);
    final volume = metrics == null ? 0 : UnitConverter.gramsToWeight(metrics.totalVolumeGramReps, weightUnit).round();
    final duration = UnitConverter.formatDuration(w.durationSeconds);
    // With large text the name needs the whole width.
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;
    final parts = [
      if (local.year != DateTime.now().year) '${local.year}',
      DateFormat.jm().format(local),
      if (large) duration,
      if (metrics != null && metrics.completedSetCount > 0)
        metrics.completedSetCount == 1 ? '1 set' : '${metrics.completedSetCount} sets',
      if (volume > 0) '$volume ${weightUnit.label}',
      if (metrics != null && metrics.durationExerciseSeconds > 0)
        '${UnitConverter.formatDuration(metrics.durationExerciseSeconds)} hold',
    ];
    return AppCard(
      onTap: () => context.push('/history/${w.id}'),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                decoration: BoxDecoration(
                  color: AppColors.gym.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat.MMM().format(local).toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(color: AppColors.gym, fontSize: 10),
                    ),
                    Text('${local.day}', style: theme.textTheme.titleSmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.name, style: theme.textTheme.titleMedium),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: TrainingKind.gym.label,
                            style: const TextStyle(color: AppColors.gym, fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: ' · ${parts.join(' · ')}'),
                        ],
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!large) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(duration, style: AppTypography.metric(context, size: 13)),
                ),
              ],
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Divider(height: 1, color: theme.colorScheme.outline.withValues(alpha: 0.45)),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () => showMakeRoutineFromWorkoutDialog(
                context,
                ref,
                workoutId: w.id,
                defaultName: w.name,
                workoutNotes: w.notes,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.playlist_add_rounded, size: 15, color: theme.colorScheme.primary),
                    const SizedBox(width: 5),
                    Text(
                      'Make Routine',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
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
  }
}
