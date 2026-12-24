import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_feedback.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/core/widgets/training_consistency_view.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// Canonical date key `YYYY-M-D` for local calendar lookup.
String gymCalendarDateKey(DateTime date) =>
    '${date.year}-${date.month}-${date.day}';

/// Groups completed workouts by local calendar date key `YYYY-M-D`.
Map<String, List<WorkoutEntity>> groupWorkoutsByDateKey(
  List<WorkoutEntity> workouts,
) {
  final map = <String, List<WorkoutEntity>>{};
  for (final w in workouts) {
    final dt = DateTime.fromMillisecondsSinceEpoch(w.startedAtMs);
    final key = gymCalendarDateKey(dt);
    map.putIfAbsent(key, () => []).add(w);
  }
  return map;
}

/// What was done on each day. A day that is not listed was a rest day.
Map<String, Set<TrainingKind>> trainingKindsByDateKey(
  List<WorkoutEntity> workouts,
  List<ActivityLogEntity> activities,
) {
  final days = <String, Set<TrainingKind>>{};
  for (final w in workouts) {
    (days[gymCalendarDateKey(DateTime.fromMillisecondsSinceEpoch(w.startedAtMs))] ??= {}).add(TrainingKind.gym);
  }
  for (final a in activities) {
    (days[gymCalendarDateKey(a.startedLocal)] ??= {}).add(TrainingKind.of(a.kind));
  }
  return days;
}

/// Opens the calendar on a page of its own.
Future<void> openGymCalendarPage(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    return router.push('/calendar');
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const GymCalendarScreen()),
  );
}

/// A month: gym days green, cardio blue, sports orange, past days without training grey. A day
/// with several kinds shows all of their colours.
class GymMonthlyCalendarView extends StatelessWidget {
  const GymMonthlyCalendarView({
    super.key,
    required this.month,
    required this.dayKinds,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDay,
    this.selectedDay,
    this.weekStartDay = DateTime.sunday,
  });

  final DateTime month;
  final DateTime? selectedDay;
  final Map<String, Set<TrainingKind>> dayKinds;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDay;

  /// The first column, as in [DateTime.weekday].
  final int weekStartDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final before = (DateTime(month.year, month.month).weekday - weekStartDay + 7) % 7;
    final days = [
      for (var day = 1; day <= daysInMonth; day++)
        (
          date: DateTime(month.year, month.month, day),
          kinds: [
            for (final kind in TrainingKind.values)
              if (dayKinds['${month.year}-${month.month}-$day']?.contains(kind) ?? false) kind,
          ],
        ),
    ];
    final restDays = days.where((d) => d.kinds.isEmpty && d.date.isBefore(today)).length;
    String counted(int count, String what) => '$count $what ${count == 1 ? 'day' : 'days'}';

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: onPrevMonth,
                  ),
                  Expanded(
                    child: Text(
                      DateFormat.yMMMM().format(month),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: onNextMonth,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          // Any week will do; this one begins on a Monday.
                          DateFormat.E().format(DateTime(2024, 1, 1 + (weekStartDay - 1 + i) % 7)).substring(0, 1),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                children: [
                  for (var i = 0; i < before; i++) const SizedBox.shrink(),
                  for (final d in days)
                    InkWell(
                      key: ValueKey('gym_cal_day_${d.date.year}_${d.date.month}_${d.date.day}'),
                      customBorder: const CircleBorder(),
                      onTap: () => onSelectDay(d.date),
                      child: Semantics(
                        button: true,
                        selected: d.date == selectedDay,
                        label: [
                          DateFormat.yMMMd().format(d.date),
                          if (d.kinds.isNotEmpty)
                            d.kinds.map((k) => k.label).join(', ')
                          else if (d.date.isBefore(today))
                            'Rest day',
                        ].join(', '),
                        child: ExcludeSemantics(
                          child: TrainingDayCircle(
                            date: d.date,
                            kinds: d.kinds,
                            today: today,
                            isSelected: d.date == selectedDay,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: 6,
                children: [
                  for (final kind in TrainingKind.values)
                    if (days.where((d) => d.kinds.contains(kind)).length case final count
                        when count > 0 || kind == TrainingKind.gym)
                      _LegendItem(
                        color: kind.color,
                        label: counted(count, kind == TrainingKind.sport ? 'sport' : kind.label.toLowerCase()),
                      ),
                  if (restDays > 0) _LegendItem(color: AppColors.rest, label: counted(restDays, 'rest')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// Calendar of everything the user logged, with the entries of the selected day;
/// tapping one opens its details.
class GymAttendanceCalendarSection extends ConsumerStatefulWidget {
  const GymAttendanceCalendarSection({
    super.key,
    this.initialMonth,
    this.onOpenWorkout,
    this.showDayWorkouts = true,
  });

  final DateTime? initialMonth;
  final ValueChanged<WorkoutEntity>? onOpenWorkout;
  final bool showDayWorkouts;

  @override
  ConsumerState<GymAttendanceCalendarSection> createState() =>
      _GymAttendanceCalendarSectionState();
}

class _GymAttendanceCalendarSectionState
    extends ConsumerState<GymAttendanceCalendarSection> {
  late DateTime _visibleMonth;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    final workoutsAsync = ref.watch(completedWorkoutsProvider);
    final activitiesAsync = ref.watch(activityLogsProvider);
    final workouts = workoutsAsync.asData?.value ?? const <WorkoutEntity>[];
    final activities = activitiesAsync.asData?.value ?? const <ActivityLogEntity>[];
    final error = workoutsAsync.error ?? activitiesAsync.error;
    final selectedKey = _selectedDay == null ? null : gymCalendarDateKey(_selectedDay!);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GymMonthlyCalendarView(
          month: _visibleMonth,
          selectedDay: _selectedDay,
          dayKinds: trainingKindsByDateKey(workouts, activities),
          weekStartDay: ref.watch(userSettingsProvider.select((s) => s.value?.weekStartDay)) ?? DateTime.sunday,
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
          onSelectDay: (d) => setState(() {
            if (_selectedDay != null &&
                _selectedDay!.year == d.year &&
                _selectedDay!.month == d.month &&
                _selectedDay!.day == d.day) {
              _selectedDay = null;
            } else {
              _selectedDay = d;
            }
          }),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          const AppErrorView(message: 'Your history could not be read.'),
        ] else if (widget.showDayWorkouts && _selectedDay != null) ...[
          const SizedBox(height: AppSpacing.sm),
          TrainingDayCard(
            day: _selectedDay!,
            workouts: groupWorkoutsByDateKey(workouts)[selectedKey] ?? const [],
            activities: activities.where((a) => gymCalendarDateKey(a.startedLocal) == selectedKey).toList(),
            distanceUnit: ref.watch(userSettingsProvider).asData?.value.distanceUnit,
            onOpenWorkout: widget.onOpenWorkout,
          ),
        ],
      ],
    );
  }
}

/// Everything logged on one day, in the order it happened. Activities without a start
/// time come last.
class TrainingDayCard extends StatelessWidget {
  const TrainingDayCard({
    super.key,
    required this.day,
    required this.workouts,
    required this.activities,
    this.distanceUnit,
    this.onOpenWorkout,
  });

  final DateTime day;
  final List<WorkoutEntity> workouts;
  final List<ActivityLogEntity> activities;
  final DistanceUnit? distanceUnit;
  final ValueChanged<WorkoutEntity>? onOpenWorkout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = [
      for (final w in workouts)
        (
          kind: TrainingKind.gym,
          icon: TrainingKind.gym.icon,
          name: w.name,
          start: DateTime.fromMillisecondsSinceEpoch(w.startedAtMs),
          seconds: w.durationSeconds,
          distance: null,
          open: () => onOpenWorkout != null ? onOpenWorkout!(w) : context.push('/history/${w.id}'),
        ),
      for (final a in activities)
        (
          kind: TrainingKind.of(a.kind),
          icon: activityIcon(a.type),
          name: a.name,
          start: a.hasStartTime ? a.startedLocal : null,
          seconds: a.durationSeconds,
          distance: a.distanceText(distanceUnit),
          open: () => context.push('/activities/${a.id}'),
        ),
    ];
    entries.sort((a, b) => switch ((a.start, b.start)) {
      (final x?, final y?) => x.compareTo(y),
      (null, null) => 0,
      (null, _) => 1,
      _ => -1,
    });
    final isFuture = day.isAfter(DateTime.now());

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(DateFormat.MMMEd().format(day), style: theme.textTheme.titleSmall)),
              Text(
                entries.isEmpty
                    ? (isFuture ? 'Nothing logged' : 'Rest day')
                    : '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          for (final e in entries)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: e.open,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(e.icon, size: 20, color: e.kind.color),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            factLine([
                              e.kind.label,
                              if (e.start case final start?) DateFormat.jm().format(start),
                              UnitConverter.formatDuration(e.seconds),
                              ?e.distance,
                            ]),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          if (!isFuture)
            TextButton.icon(
              onPressed: () => context.push('/activities/log?date=${nutritionDateKey(day)}'),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Log Cardio or Sport'),
            ),
        ],
      ),
    );
  }
}

/// The calendar on a page of its own, below how far the goals are.
class GymCalendarScreen extends ConsumerWidget {
  const GymCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final sessions = ref.watch(trainingSessionsProvider).value;
    final activities = ref.watch(activityLogsProvider).value ?? const <ActivityLogEntity>[];
    final days = trainingDays(sessions ?? const [], activities);
    return Scaffold(
      appBar: AppBar(title: const Text('Gym Calendar')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AppCard(
                  child: ConsistencySummary(
                    now: today,
                    consistency: TrainingConsistency.of(
                      days,
                      now: today,
                      weeklyGoal: ref.watch(userProfileProvider.select((p) => p.value?.weeklyWorkoutGoal)) ?? 4,
                      weekStartDay:
                          ref.watch(userSettingsProvider.select((s) => s.value?.weekStartDay)) ?? DateTime.sunday,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const GymAttendanceCalendarSection(),
          ],
        ),
      ),
    );
  }
}
