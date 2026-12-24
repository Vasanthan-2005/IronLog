import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_charts.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_progress_screen.dart';
import 'package:ironlog/features/activities/activity_tile.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// Above the strength statistics: gym, cardio and sports added up. Without cardio and
/// sports the strength statistics already say everything, so there is nothing here.
class AllTrainingSection extends ConsumerWidget {
  const AllTrainingSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(activityLogsProvider).asData?.value ?? const <ActivityLogEntity>[];
    final workouts = ref.watch(completedWorkoutsProvider).asData?.value ?? const <WorkoutEntity>[];
    final settings = ref.watch(userSettingsProvider).asData?.value;
    if (activities.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainingVolumeCard(
          workouts: workouts,
          activities: activities,
          weekStartDay: settings?.weekStartDay ?? DateTime.sunday,
        ),
        const SizedBox(height: AppSpacing.lg),
        const AppSectionHeader(title: 'Strength Training'),
        const SizedBox(height: AppSpacing.xs),
      ],
    );
  }
}

/// The statistics of cardio or sports: how much, how regularly, and the way to the
/// progress and records of every activity.
class ActivityStatisticsView extends ConsumerStatefulWidget {
  const ActivityStatisticsView({super.key});

  @override
  ConsumerState<ActivityStatisticsView> createState() => _ActivityStatisticsViewState();
}

class _ActivityStatisticsViewState extends ConsumerState<ActivityStatisticsView> with AutomaticKeepAliveClientMixin {
  ActivityKind? _chosen;

  @override
  bool get wantKeepAlive => true;

  void _log() => unawaited(context.push('/activities/log'));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    return ref
        .watch(activityLogsProvider)
        .when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(
            message: 'Your activities could not be loaded: $e',
            onRetry: () => ref.invalidate(activityLogsProvider),
          ),
          data: (all) => all.isEmpty
              ? AppEmptyState(
                  icon: Icons.directions_run_rounded,
                  title: 'No Cardio or Sports Yet',
                  message: 'Log a run, a ride or a match to see your time, distance, progress and records here.',
                  actionLabel: 'Log Cardio or Sport',
                  onAction: _log,
                )
              : _content(all, settings?.distanceUnit, settings?.weekStartDay ?? DateTime.sunday),
        );
  }

  Widget _content(List<ActivityLogEntity> all, DistanceUnit? setting, int weekStartDay) {
    final theme = Theme.of(context);
    final hasCardio = all.any((a) => a.kind == ActivityKind.cardio);
    final kind = _chosen ?? (hasCardio ? ActivityKind.cardio : ActivityKind.sport);
    final color = TrainingKind.of(kind).color;
    final entries = all.where((a) => a.kind == kind).toList();
    final subjects = activitySubjects(entries);
    const gap = SizedBox(height: AppSpacing.md);
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: EdgeInsets.symmetric(
          horizontal: max(AppSpacing.md, (box.maxWidth - 760) / 2),
          vertical: AppSpacing.md,
        ),
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final k in ActivityKind.values)
                AppChip(
                  label: k.label,
                  icon: TrainingKind.of(k).icon,
                  accentColor: TrainingKind.of(k).color,
                  selected: k == kind,
                  onTap: () => setState(() => _chosen = k),
                ),
            ],
          ),
          gap,
          if (entries.isEmpty)
            AppCard(
              child: AppEmptyState(
                icon: TrainingKind.of(kind).icon,
                title: 'No ${kind.label} Yet',
                message: 'Your time, distance and records appear here from the first entry on.',
                actionLabel: 'Log Cardio or Sport',
                onAction: _log,
              ),
            )
          else ...[
            ActivityMetricGrid(metrics: _metrics(entries, setting, weekStartDay)),
            gap,
            ActivityVolumeCard(
              key: ValueKey(kind),
              entries: entries,
              color: color,
              weekStartDay: weekStartDay,
              distanceUnit: roadUnit(setting),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Progress and Records'),
            const SizedBox(height: AppSpacing.xs),
            for (final (:subject, count: _) in subjects) ...[
              _SubjectTile(subject: subject, entries: entries.where(subject.includes), setting: setting),
              const SizedBox(height: AppSpacing.xs),
            ],
            for (final subject in _compared(subjects)) ...[
              const SizedBox(height: AppSpacing.xs),
              ActivityRecordsCard(
                title: 'Records: ${subject.label}',
                entries: entries.where(subject.includes).toList(),
                profile: subject.lead.profile,
                setting: setting,
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Everything here is worked out from the entries you logged. An average pace or speed is that of the '
              'whole entry.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  /// The most frequent ones to show records of: at least two entries, and a group
  /// instead of the activities in it.
  static List<ActivitySubject> _compared(List<({ActivitySubject subject, int count})> subjects) {
    final groups = {for (final s in subjects) ?s.subject.group};
    return [
      for (final (:subject, :count) in subjects)
        if (count > 1 && (subject.group != null || !groups.contains(subject.type!.group))) subject,
    ].take(3).toList();
  }

  static List<ActivityMetric> _metrics(List<ActivityLogEntity> entries, DistanceUnit? setting, int weekStartDay) {
    final now = DateTime.now();
    ({int now, int before}) seconds(TrainingPeriod period) {
      final last = activityBuckets(entries, period: period, count: 2, now: now, weekStartDay: weekStartDay);
      return (now: last[1].totals.durationSeconds, before: last[0].totals.durationSeconds);
    }

    final week = seconds(TrainingPeriod.week);
    final month = seconds(TrainingPeriod.month);
    final totals = ActivityTotals.of(entries);
    final withDistance = entries.where((a) => a.distanceMeters != null).length;
    final often = activityFrequency(entries, now: now, weekStartDay: weekStartDay);
    return [
      (
        icon: Icons.calendar_view_week_rounded,
        label: 'This week',
        value: formatTrainingTime(week.now),
        note: 'Last week ${formatTrainingTime(week.before)}',
      ),
      (
        icon: Icons.calendar_month_rounded,
        label: 'This month',
        value: formatTrainingTime(month.now),
        note: 'Last month ${formatTrainingTime(month.before)}',
      ),
      (
        icon: Icons.schedule_rounded,
        label: 'Total time',
        value: formatTrainingTime(totals.durationSeconds),
        note: totals.count == 1 ? '1 entry' : '${totals.count} entries',
      ),
      if (totals.distanceMeters > 0)
        (
          icon: Icons.place_outlined,
          label: 'Total distance',
          value: formatActivityDistance(totals.distanceMeters, setting),
          note: withDistance == 1 ? 'In 1 entry' : 'In $withDistance entries',
        ),
      (
        icon: Icons.repeat_rounded,
        label: 'Frequency',
        value: '${NumberFormat('0.#').format(often.perWeek)} a week',
        note: often.weeks == 1 ? 'This week' : 'Average of ${often.weeks} weeks',
      ),
      (
        icon: Icons.local_fire_department_outlined,
        label: 'Weeks in a row',
        value: '${often.currentStreak}',
        note: 'Best: ${often.longestStreak}',
      ),
    ];
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject, required this.entries, required this.setting});

  final ActivitySubject subject;
  final Iterable<ActivityLogEntity> entries;
  final DistanceUnit? setting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = ActivityTotals.of(entries);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      onTap: () => unawaited(openActivityProgress(context, subject)),
      child: Row(
        children: [
          ActivityPicture(subject.lead, size: 40),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subject.label, style: theme.textTheme.titleSmall),
                Text(
                  factLine([
                    totals.count == 1 ? 'Once' : '${totals.count} times',
                    formatTrainingTime(totals.durationSeconds),
                    if (totals.distanceMeters > 0)
                      formatLength(totals.distanceMeters, lengthUnitOf(subject.lead, setting)),
                  ]),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

/// Cardio and sports of a month or year in the reports, next to the one before.
class ActivityPeriodSection extends ConsumerWidget {
  ActivityPeriodSection.month(int year, int month, {super.key})
    : start = DateTime(year, month),
      end = DateTime(year, month + 1),
      before = DateTime(year, month - 1),
      name = DateFormat.yMMMM().format(DateTime(year, month)),
      nameBefore = DateFormat.MMM().format(DateTime(year, month - 1));

  ActivityPeriodSection.year(int year, {super.key})
    : start = DateTime(year),
      end = DateTime(year + 1),
      before = DateTime(year - 1),
      name = '$year',
      nameBefore = '${year - 1}';

  final DateTime start;

  /// The first day after it.
  final DateTime end;

  /// The start of the period before.
  final DateTime before;
  final String name;
  final String nameBefore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(activityLogsProvider).asData?.value ?? const <ActivityLogEntity>[];
    final setting = ref.watch(userSettingsProvider).asData?.value.distanceUnit;
    if (all.isEmpty) return const SizedBox.shrink();
    ActivityTotals totals(ActivityKind kind, DateTime from, DateTime to) =>
        ActivityTotals.of(all.where((a) => a.kind == kind && !a.day.isBefore(from) && a.day.isBefore(to)));
    String compared(int value, String text) => value == 0 ? 'None in $nameBefore' : '$nameBefore: $text';
    final metrics = <ActivityMetric>[
      for (final kind in ActivityKind.values)
        if ((now: totals(kind, start, end), before: totals(kind, before, start)) case final t
            when t.now.count + t.before.count > 0) ...[
          (
            icon: TrainingKind.of(kind).icon,
            label: '${kind.label}, ${t.now.count == 1 ? '1 entry' : '${t.now.count} entries'}',
            value: formatTrainingTime(t.now.durationSeconds),
            note: compared(t.before.durationSeconds, formatTrainingTime(t.before.durationSeconds)),
          ),
          if (t.now.distanceMeters + t.before.distanceMeters > 0)
            (
              icon: Icons.place_outlined,
              label: '${kind.label} distance',
              value: formatActivityDistance(t.now.distanceMeters, setting),
              note: compared(t.before.distanceMeters, formatActivityDistance(t.before.distanceMeters, setting)),
            ),
        ],
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Cardio & Sports'),
          const SizedBox(height: AppSpacing.xs),
          if (metrics.isEmpty)
            AppCard(child: Text('No cardio or sports in $name.', style: Theme.of(context).textTheme.bodySmall))
          else
            ActivityMetricGrid(metrics: metrics),
        ],
      ),
    );
  }
}
