import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_charts.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/activities/activity_tile.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

Future<void> openActivityProgress(BuildContext context, ActivitySubject subject) => context.push<void>(
  Uri(
    path: '/activities/progress',
    queryParameters: {
      if (subject.group != null) 'group': subject.group!.name else 'type': subject.type!.dbValue,
      if (subject.name.isNotEmpty) 'name': subject.name,
    },
  ).toString(),
);

/// Totals, records, progress and entries of one activity.
class ActivityProgressScreen extends ConsumerStatefulWidget {
  const ActivityProgressScreen({super.key, required this.subject});

  /// Reads what [openActivityProgress] wrote.
  factory ActivityProgressScreen.fromQuery(Map<String, String> query) {
    final group = ActivityGroup.values.where((g) => g.name == query['group']).firstOrNull;
    return ActivityProgressScreen(
      subject: group != null
          ? ActivitySubject.group(group)
          : ActivitySubject.type(ActivityType.byId(query['type'] ?? '') ?? ActivityType.running, query['name'] ?? ''),
    );
  }

  final ActivitySubject subject;

  @override
  ConsumerState<ActivityProgressScreen> createState() => _ActivityProgressScreenState();
}

class _ActivityProgressScreenState extends ConsumerState<ActivityProgressScreen> {
  late ActivitySubject _subject = widget.subject;

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(activityLogsProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(title: Text(_subject.label)),
      body: SafeArea(
        child: logs.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(
            message: 'Your activities could not be loaded: $e',
            onRetry: () => ref.invalidate(activityLogsProvider),
          ),
          data: (all) => _content(context, all, settings?.distanceUnit, settings?.weekStartDay ?? 7),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, List<ActivityLogEntity> all, DistanceUnit? setting, int weekStartDay) {
    final theme = Theme.of(context);
    final entries = all.where(_subject.includes).toList();
    final type = _subject.lead;
    // The activities whose distances can be compared with this one.
    final related = [
      for (final s in activitySubjects(all))
        if (type.group.isComparable && (s.subject.group ?? s.subject.type!.group) == type.group) s.subject,
    ];
    if (entries.isEmpty) {
      return AppEmptyState(
        icon: activityIcon(type),
        title: 'Nothing Logged Yet',
        message: 'Your progress and records for ${_subject.label} appear here.',
        actionLabel: 'Log ${_subject.group == null ? _subject.label : type.label}',
        onAction: () => unawaited(logActivity(context, _subject.group == null ? _subject : ActivitySubject.type(type))),
      );
    }
    final color = TrainingKind.of(type.kind).color;
    final totals = ActivityTotals.of(entries);
    final unit = lengthUnitOf(type, setting);
    const gap = SizedBox(height: AppSpacing.md);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverList.list(
                children: [
                  if (related.length > 1) ...[
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final s in related)
                          AppChip(
                            label: s.label,
                            selected: s == _subject,
                            accentColor: color,
                            onTap: () => setState(() => _subject = s),
                          ),
                      ],
                    ),
                    gap,
                  ],
                  ActivityMetricGrid(
                    metrics: [
                      (
                        icon: Icons.event_available_rounded,
                        label: 'Logged',
                        value: totals.count == 1 ? 'Once' : '${totals.count} times',
                        note: null,
                      ),
                      (
                        icon: Icons.schedule_rounded,
                        label: 'Total time',
                        value: formatTrainingTime(totals.durationSeconds),
                        note: null,
                      ),
                      if (totals.distanceMeters > 0)
                        (
                          icon: Icons.place_outlined,
                          label: 'Total distance',
                          value: formatLength(totals.distanceMeters, unit),
                          note: null,
                        ),
                    ],
                  ),
                  gap,
                  ActivityRecordsCard(entries: entries, profile: type.profile, setting: setting),
                  gap,
                  ActivityProgressCard(
                    key: ValueKey(_subject),
                    entries: entries,
                    type: type,
                    color: color,
                    setting: setting,
                  ),
                  gap,
                  ActivityVolumeCard(entries: entries, color: color, weekStartDay: weekStartDay, distanceUnit: unit),
                  const SizedBox(height: AppSpacing.lg),
                  Text('All entries', style: theme.textTheme.titleLarge),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
              sliver: SliverList.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (_, i) => ActivityTile(
                  activity: entries[i],
                  distanceUnit: setting,
                  onTap: () => context.push('/activities/${entries[i].id}'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The best entries; tapping one opens it.
class ActivityRecordsCard extends StatelessWidget {
  const ActivityRecordsCard({
    super.key,
    required this.entries,
    required this.profile,
    required this.setting,
    this.title,
  });

  final List<ActivityLogEntity> entries;
  final ActivityProfile profile;
  final DistanceUnit? setting;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 20),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text(title ?? 'Personal records', style: theme.textTheme.titleMedium)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (final record in activityRecords(entries, profile))
            InkWell(
              onTap: () => context.push('/activities/${record.entry.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(recordLabel(record, profile), style: theme.textTheme.bodyMedium),
                          Text(formatActivityDay(record.entry.day), style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 2,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          recordValue(record, profile, setting),
                          style: AppTypography.metric(context, size: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 20, color: theme.colorScheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
