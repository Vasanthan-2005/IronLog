import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_form_screen.dart';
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
    await ref.read(activityRepositoryProvider).deleteActivity(a.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(activityLogsProvider);
    final unit = ref.watch(userSettingsProvider).asData?.value.distanceUnit;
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
                MaterialPageRoute(builder: (_) => ActivityFormScreen(existing: a)),
              ),
            ),
            IconButton(
              tooltip: 'Delete activity',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, ref, a),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: logs.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: '$e'),
          data: (_) => a == null
              ? const AppEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Activity Not Found',
                  message: 'It may have been deleted on another device.',
                )
              : _details(context, a, [
                  ('Duration', UnitConverter.formatDuration(a.durationSeconds)),
                  if (a.distanceMeters != null) ('Distance', formatActivityDistance(a.distanceMeters!, unit)),
                  if (a.type.fields.contains(ActivityField.pace) && formatPace(a, unit) != null)
                    ('Average pace', formatPace(a, unit)!),
                  if (a.type.fields.contains(ActivityField.speed) && formatSpeed(a, unit) != null)
                    ('Average speed', formatSpeed(a, unit)!),
                  if (a.steps != null) ('Steps', NumberFormat.decimalPattern().format(a.steps)),
                  if (a.caloriesKcal != null) ('Calories', '${a.caloriesKcal} kcal'),
                  if (a.avgHeartRateBpm != null) ('Average heart rate', '${a.avgHeartRateBpm} bpm'),
                ]),
        ),
      ),
    );
  }

  Widget _details(BuildContext context, ActivityLogEntity a, List<(String, String)> rows) {
    final theme = Theme.of(context);
    final kind = TrainingKind.of(a.kind);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          borderColor: kind.color,
          child: Row(
            children: [
              Icon(activityIcon(a.type), color: kind.color, size: 32),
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
                    Text(DateFormat.yMMMMEEEEd().add_jm().format(a.startedLocal), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            children: [
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                      Text(value, style: theme.textTheme.titleSmall),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (a.notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(child: Text(a.notes, style: theme.textTheme.bodyMedium)),
        ],
      ],
    );
  }
}
