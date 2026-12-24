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
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/domain/entities/workout_models.dart';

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

/// Computes current consecutive gym-day streak (up to today or yesterday).
int computeCurrentGymStreakDays(Set<String> activeDateKeys, [DateTime? now]) {
  if (activeDateKeys.isEmpty) return 0;
  final ref = now ?? DateTime.now();
  var cursor = DateTime(ref.year, ref.month, ref.day);
  if (!activeDateKeys.contains(gymCalendarDateKey(cursor))) {
    final yesterday = cursor.subtract(const Duration(days: 1));
    if (!activeDateKeys.contains(gymCalendarDateKey(yesterday))) return 0;
    cursor = yesterday;
  }
  var streak = 0;
  while (activeDateKeys.contains(gymCalendarDateKey(cursor))) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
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

/// Opens the full-page futuristic Gym Attendance Calendar screen.
Future<void> openGymCalendarPage(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    return router.push('/calendar');
  }
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const GymCalendarScreen()),
  );
}

/// Monthly calendar: gym days blue, cardio green, sports orange, past rest days
/// grey. A day with several kinds shows all of their colours.
class GymMonthlyCalendarView extends StatelessWidget {
  const GymMonthlyCalendarView({
    super.key,
    required this.month,
    required this.dayKinds,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onSelectDay,
    this.selectedDay,
    this.futuristic = false,
  });

  final DateTime month;
  final DateTime? selectedDay;
  final Map<String, Set<TrainingKind>> dayKinds;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onSelectDay;
  final bool futuristic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final todayKey = gymCalendarDateKey(now);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final firstWeekdayOffset = DateTime(month.year, month.month, 1).weekday % 7;

    final counts = {
      for (final kind in TrainingKind.values)
        kind: [
          for (var day = 1; day <= daysInMonth; day++)
            if (dayKinds['${month.year}-${month.month}-$day']?.contains(kind) ?? false) day,
        ].length,
    };
    final today = DateTime(now.year, now.month, now.day);

    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            color: futuristic
                ? theme.colorScheme.surface.withValues(alpha: 0.92)
                : theme.colorScheme.surface,
            gradient: futuristic
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      theme.colorScheme.surface,
                      theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.55,
                      ),
                    ],
                  )
                : null,
            border: Border.all(
              color: futuristic
                  ? AppColors.cyan.withValues(alpha: 0.28)
                  : theme.colorScheme.outline,
            ),
            boxShadow: futuristic
                ? [
                    BoxShadow(
                      color: AppColors.gym.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _NavCircleButton(
                    tooltip: 'Previous month',
                    icon: Icons.chevron_left_rounded,
                    onTap: onPrevMonth,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          DateFormat.yMMMM().format(month),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final MapEntry(key: kind, value: count) in counts.entries)
                              if (kind == TrainingKind.gym || count > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: kind.color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                    border: Border.all(color: kind.color.withValues(alpha: 0.42)),
                                  ),
                                  child: Text(
                                    '$count ${kind == TrainingKind.sport ? 'sport' : kind.label.toLowerCase()} ${count == 1 ? 'day' : 'days'}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: kind.color,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _NavCircleButton(
                    tooltip: 'Next month',
                    icon: Icons.chevron_right_rounded,
                    onTap: onNextMonth,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Row(
                children: [
                  Expanded(child: _WeekdayLabel('S')),
                  Expanded(child: _WeekdayLabel('M')),
                  Expanded(child: _WeekdayLabel('T')),
                  Expanded(child: _WeekdayLabel('W')),
                  Expanded(child: _WeekdayLabel('T')),
                  Expanded(child: _WeekdayLabel('F')),
                  Expanded(child: _WeekdayLabel('S')),
                ],
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.0,
                ),
                itemCount: firstWeekdayOffset + daysInMonth,
                itemBuilder: (ctx, i) {
                  if (i < firstWeekdayOffset) return const SizedBox.shrink();
                  final day = i - firstWeekdayOffset + 1;
                  final date = DateTime(month.year, month.month, day);
                  final key = gymCalendarDateKey(date);
                  final kinds = TrainingKind.values
                      .where((k) => dayKinds[key]?.contains(k) ?? false)
                      .toList();
                  final hasActivity = kinds.isNotEmpty;
                  final isRestDay = !hasActivity && date.isBefore(today);
                  final isToday = key == todayKey;
                  final isSelected =
                      selectedDay != null &&
                      selectedDay!.year == date.year &&
                      selectedDay!.month == date.month &&
                      selectedDay!.day == date.day;

                  Color bgColor;
                  Color textColor;
                  BoxBorder? border;
                  List<BoxShadow>? shadows;

                  Gradient? gradient;

                  if (hasActivity) {
                    bgColor = kinds.first.color;
                    textColor = Colors.white;
                    border = Border.all(
                      color: isSelected ? theme.colorScheme.onSurface : Colors.white.withValues(alpha: 0.35),
                      width: isSelected ? 2.2 : 1.2,
                    );
                    shadows = [
                      BoxShadow(
                        color: kinds.first.color.withValues(alpha: isSelected ? 0.55 : 0.34),
                        blurRadius: isSelected ? 12 : 8,
                        spreadRadius: 0.5,
                      ),
                    ];
                    if (kinds.length > 1) {
                      // Equal bands with hard edges, one per kind.
                      gradient = LinearGradient(
                        colors: [for (final k in kinds) ...[k.color, k.color]],
                        stops: [
                          for (var b = 0; b < kinds.length; b++) ...[b / kinds.length, (b + 1) / kinds.length],
                        ],
                      );
                    }
                  } else if (isSelected) {
                    bgColor = AppColors.cyan.withValues(alpha: 0.16);
                    textColor = AppColors.cyan;
                    border = Border.all(color: AppColors.cyan, width: 1.8);
                  } else if (isToday) {
                    bgColor = theme.colorScheme.primary.withValues(alpha: 0.10);
                    textColor = theme.colorScheme.primary;
                    border = Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.72),
                      width: 1.4,
                    );
                  } else {
                    bgColor = isRestDay ? AppColors.rest.withValues(alpha: 0.18) : Colors.transparent;
                    textColor = theme.colorScheme.onSurface;
                    border = Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.25),
                      width: 0.8,
                    );
                  }

                  return Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: ValueKey(
                        'gym_cal_day_${date.year}_${date.month}_$day',
                      ),
                      customBorder: const CircleBorder(),
                      onTap: () => onSelectDay(date),
                      child: Semantics(
                        label: [
                          DateFormat.yMMMd().format(date),
                          if (hasActivity) kinds.map((k) => k.label).join(', ') else if (isRestDay) 'Rest day',
                        ].join(', '),
                        button: true,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: gradient == null ? bgColor : null,
                            gradient: gradient,
                            border: border,
                            boxShadow: shadows,
                          ),
                          alignment: Alignment.center,
                          // Large text has to fit into the circle.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$day',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: textColor,
                                    fontWeight: hasActivity || isSelected || isToday
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                                if (hasActivity)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 1),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (final _ in kinds)
                                          Container(
                                            width: 4,
                                            height: 4,
                                            margin: const EdgeInsets.symmetric(horizontal: 1),
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: 4,
                children: [
                  for (final kind in TrainingKind.values)
                    _LegendItem(color: kind.color, label: kind.label),
                  const _LegendItem(color: AppColors.rest, label: 'Rest'),
                  const _LegendItem(
                    color: AppColors.cyan,
                    outlined: true,
                    label: 'Selected',
                  ),
                  _LegendItem(
                    color: theme.colorScheme.primary,
                    outlined: true,
                    label: 'Today',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavCircleButton extends StatelessWidget {
  const _NavCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 22),
        onPressed: onTap,
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.outlined = false,
  });

  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : color,
            shape: BoxShape.circle,
            border: outlined ? Border.all(color: color, width: 1.6) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Calendar of everything the user logged, with the entries of the selected day;
/// tapping one opens its details.
class GymAttendanceCalendarSection extends ConsumerStatefulWidget {
  const GymAttendanceCalendarSection({
    super.key,
    this.initialMonth,
    this.onOpenWorkout,
    this.showDayWorkouts = true,
    this.futuristic = false,
  });

  final DateTime? initialMonth;
  final ValueChanged<WorkoutEntity>? onOpenWorkout;
  final bool showDayWorkouts;
  final bool futuristic;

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
          futuristic: widget.futuristic,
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
          AppErrorView(message: 'Your history could not be loaded: $error'),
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
      padding: const EdgeInsets.all(AppSpacing.sm),
      borderColor: entries.isEmpty ? null : entries.first.kind.color.withValues(alpha: 0.55),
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

/// Dedicated full-page futuristic Gym Attendance Calendar screen.
class GymCalendarScreen extends ConsumerWidget {
  const GymCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final workouts =
        ref.watch(completedWorkoutsProvider).asData?.value ??
        const <WorkoutEntity>[];
    final activities = ref.watch(activityLogsProvider).asData?.value ?? const <ActivityLogEntity>[];
    final profile = ref.watch(userProfileProvider).asData?.value;
    final grouped = groupWorkoutsByDateKey(workouts);
    final activeKeys = grouped.keys.toSet();
    final totalDays = activeKeys.length;
    final streak = computeCurrentGymStreakDays(activeKeys);

    final now = DateTime.now();
    var monthDays = 0;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    for (var d = 1; d <= daysInMonth; d++) {
      if (activeKeys.contains('${now.year}-${now.month}-$d')) monthDays++;
    }
    final weeklyGoal = profile?.weeklyWorkoutGoal ?? 4;
    final monthlyTarget = (weeklyGoal * 4).clamp(4, 28);
    final monthProgress = (monthDays / monthlyTarget).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gym Calendar'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Futuristic attendance telemetry header
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.gym.withValues(alpha: 0.22),
                    AppColors.cyan.withValues(alpha: 0.14),
                    theme.colorScheme.surface,
                  ],
                ),
                border: Border.all(
                  color: AppColors.gym.withValues(alpha: 0.45),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.gym.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.gym.withValues(alpha: 0.20),
                          border: Border.all(
                            color: AppColors.gym.withValues(alpha: 0.60),
                          ),
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          color: AppColors.gym,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ATTENDANCE MATRIX',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.cyan,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Training Consistency',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _TelemetryStatPill(
                          label: 'STREAK',
                          value: '${streak}d',
                          accent: AppColors.gym,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _TelemetryStatPill(
                          label: 'THIS MONTH',
                          value: '$monthDays',
                          accent: AppColors.cyan,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: _TelemetryStatPill(
                          label: 'GYM DAYS',
                          value: '$totalDays',
                          accent: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      for (final (i, kind) in ActivityKind.values.indexed) ...[
                        if (i > 0) const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: _TelemetryStatPill(
                            label: '${kind.label.toUpperCase()} THIS MONTH',
                            value: '${activities.where((a) => a.kind == kind && a.startedLocal.year == now.year && a.startedLocal.month == now.month).length}',
                            accent: TrainingKind.of(kind).color,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Monthly Target',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$monthDays / $monthlyTarget sessions',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.gym,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: monthProgress,
                      minHeight: 7,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.gym,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const GymAttendanceCalendarSection(futuristic: true),
          ],
        ),
      ),
    );
  }
}

class _TelemetryStatPill extends StatelessWidget {
  const _TelemetryStatPill({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        color: theme.colorScheme.surface.withValues(alpha: 0.78),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 0.9,
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
