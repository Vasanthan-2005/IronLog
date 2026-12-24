import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_form_screen.dart';
import 'package:ironlog/features/activities/activity_progress_screen.dart';
import 'package:ironlog/features/activities/activity_tile.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

class ActivityDetailScreen extends ConsumerWidget {
  const ActivityDetailScreen({super.key, required this.activityId});

  final String activityId;

  Future<void> _delete(BuildContext context, WidgetRef ref, ActivityLogEntity a) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete ${a.name}?',
      message: 'This removes the activity from your history and from the cloud.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(activityRepositoryProvider).deleteActivity(a.id);
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text('${a.name} deleted.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not delete the activity: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(activityLogsProvider);
    final setting = ref.watch(userSettingsProvider).asData?.value.distanceUnit;
    final a = logs.asData?.value.where((a) => a.id == activityId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        actions: [
          if (a != null) ...[
            IconButton(
              tooltip: 'Edit activity',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => ActivityFormScreen.edit(a)),
              ),
            ),
            IconButton(
              tooltip: 'Delete activity',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => unawaited(_delete(context, ref, a)),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: logs.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(
            message: 'Your activities could not be loaded: $e',
            onRetry: () => ref.invalidate(activityLogsProvider),
          ),
          data: (all) => a == null
              ? const AppEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Activity Not Found',
                  message: 'It may have been deleted on another device.',
                )
              : _Details(activity: a, all: all, setting: setting),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.activity, required this.all, required this.setting});

  final ActivityLogEntity activity;
  final List<ActivityLogEntity> all;
  final DistanceUnit? setting;

  List<ActivityMetric> get _metrics {
    final a = activity;
    final count = NumberFormat.decimalPattern();
    ActivityMetric metric(IconData icon, String label, String value) =>
        (icon: icon, label: label, value: value, note: null);
    return [
      metric(Icons.schedule_rounded, 'Duration', UnitConverter.formatClockDuration(a.durationSeconds)),
      if (a.distanceText(setting) case final value?) metric(Icons.place_outlined, 'Distance', value),
      for (final rate in a.type.profile.rates)
        if (a.rateText(rate, setting) case final value?)
          metric(rate == ActivityRate.speed ? Icons.speed_rounded : Icons.timer_outlined, rateName(rate), value),
      if (a.poolLengthMm case final mm?) metric(Icons.straighten_rounded, 'Pool length', formatPoolLength(mm)),
      if (a.laps case final laps?) metric(Icons.repeat_rounded, 'Laps', count.format(laps)),
      if (a.elevationGainMm case final mm?)
        metric(Icons.terrain_rounded, 'Elevation gain', formatElevation(mm, setting)),
      if (a.steps case final steps?) metric(Icons.directions_walk_rounded, 'Steps', count.format(steps)),
      if (a.cadencePerMinute case final cadence?)
        metric(Icons.sync_rounded, 'Average cadence', '$cadence ${a.type.profile.cadenceUnit}'),
      if (a.avgHeartRateBpm case final bpm?)
        metric(Icons.favorite_border_rounded, 'Average heart rate', '$bpm bpm'),
      if (a.maxHeartRateBpm case final bpm?) metric(Icons.favorite_rounded, 'Maximum heart rate', '$bpm bpm'),
      if (a.caloriesKcal case final kcal?)
        metric(Icons.local_fire_department_outlined, 'Calories burned', '${count.format(kcal)} kcal'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = activity;
    final kind = TrainingKind.of(a.kind);
    final records = recordsHeldBy(a, all);
    final rates = {for (final rate in a.type.profile.rates) rateName(rate)};
    const gap = SizedBox(height: AppSpacing.md);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                borderColor: kind.color,
                child: Row(
                  children: [
                    ActivityPicture(a.type, size: 72),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.name, style: theme.textTheme.headlineSmall),
                          Text(
                            a.name == a.type.label ? kind.label : '${kind.label} · ${a.type.label}',
                            style: theme.textTheme.labelLarge?.copyWith(color: kind.color),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              DateFormat.yMMMMEEEEd().format(a.day),
                              if (a.hasStartTime) DateFormat.jm().format(a.startedLocal),
                            ].join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              gap,
              ActivityMetricGrid(metrics: _metrics),
              if (a.metersPerSecond != null && rates.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    rates.length > 1
                        ? 'Average pace and speed are calculated from distance and duration.'
                        : '${rates.single} is calculated from distance and duration.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (records.isNotEmpty) ...[
                gap,
                AppCard(
                  borderColor: AppColors.gold.withValues(alpha: 0.6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 20),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              records.length == 1 ? 'Personal record' : 'Personal records',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      for (final r in records)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(recordLabel(r, a.type.profile), style: theme.textTheme.bodyMedium),
                        ),
                    ],
                  ),
                ),
              ],
              if (a.notes.isNotEmpty) ...[
                gap,
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Notes', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(a.notes, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
              gap,
              AppButton(
                label: 'Progress and Records',
                icon: Icons.show_chart_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(openActivityProgress(context, ActivitySubject.of(a))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
