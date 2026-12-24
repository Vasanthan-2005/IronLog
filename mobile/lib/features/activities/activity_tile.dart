import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// One value of an entry or a sum of entries.
typedef ActivityMetric = ({IconData? icon, String label, String value, String? note});

/// Values side by side, as many as the width and the text size allow.
class ActivityMetricGrid extends StatelessWidget {
  const ActivityMetricGrid({super.key, required this.metrics});

  final List<ActivityMetric> metrics;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = AppSpacing.xs;
      final least = 140 * MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = ((box.maxWidth + gap) / (least + gap)).floor().clamp(1, 4);
      return Column(
        children: [
          for (var row = 0; row < metrics.length; row += columns) ...[
            if (row > 0) const SizedBox(height: gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, metric) in metrics.skip(row).take(columns).indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    Expanded(child: _Metric(metric)),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.metric);

  final ActivityMetric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (metric.icon != null) ...[
                  Icon(metric.icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                ],
                Expanded(child: Text(metric.label, style: theme.textTheme.bodySmall)),
              ],
            ),
            const SizedBox(height: 4),
            Text(metric.value, style: AppTypography.metric(context, size: 18)),
            if (metric.note != null) Text(metric.note!, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// One logged activity in a list.
class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity, required this.onTap, this.distanceUnit});

  final ActivityLogEntity activity;
  final VoidCallback onTap;
  final DistanceUnit? distanceUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = TrainingKind.of(activity.kind);
    final duration = UnitConverter.formatDuration(activity.durationSeconds);
    // With large text the name needs the whole width.
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;
    final values = [
      if (large) duration,
      ?activity.distanceText(distanceUnit),
      ?activity.mainRateText(distanceUnit),
      if (activity.caloriesKcal != null) '${activity.caloriesKcal} kcal',
    ];
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          ActivityPicture(activity.type),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.name,
                  maxLines: large ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: kind.label,
                        style: TextStyle(color: kind.color, fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: ' · ${factLine([activity.whenText])}'),
                    ],
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                if (values.isNotEmpty) Text(factLine(values), style: theme.textTheme.bodySmall),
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
    );
  }
}
