import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/services/exercise_progress.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// The progress of one exercise: a chart of what can be followed, the best of it, and the latest
/// workout next to the one before. All of it comes from the sets that were logged.
class ExerciseProgressView extends StatefulWidget {
  const ExerciseProgressView({
    super.key,
    required this.detail,
    required this.units,
    this.start,
    this.end,
    this.header,
  });

  final ExerciseDetailEntity detail;
  final TrainingUnits units;

  /// The days the chart shows; without them all there are. [end] is the first day after them.
  final DateTime? start;
  final DateTime? end;

  /// Above the chart, such as the choice of the days.
  final Widget? header;

  @override
  State<ExerciseProgressView> createState() => _ExerciseProgressViewState();
}

class _ExerciseProgressViewState extends State<ExerciseProgressView> {
  ProgressMetric? _chosen;
  int? _selected;

  @override
  void didUpdateWidget(ExerciseProgressView old) {
    super.didUpdateWidget(old);
    if (old.detail != widget.detail || old.start != widget.start || old.end != widget.end) _selected = null;
    if (old.detail.exercise.id != widget.detail.exercise.id) _chosen = null;
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.detail.exercise.exerciseType;
    final history = widget.detail.history;
    final all = {
      for (final metric in ProgressMetric.of(type))
        if (progressOf(metric, history, type) case final points when points.isNotEmpty) metric: points,
    };
    if (all.isEmpty) {
      return const AppCard(
        child: AppEmptyState(
          icon: Icons.show_chart_rounded,
          title: 'No Progress Yet',
          message: 'Log this exercise in a workout. From the first one on you see your best sets here, and from the '
              'second one how you improve.',
        ),
      );
    }
    final metric = all.containsKey(_chosen) ? _chosen! : all.keys.first;
    final comparison = compareLatest(history, type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _chartCard(all, metric),
        const SizedBox(height: AppSpacing.md),
        _bestCard(all),
        if (comparison.any((c) => c.previous != null)) ...[
          const SizedBox(height: AppSpacing.md),
          _comparisonCard(comparison),
        ],
      ],
    );
  }

  Widget _chartCard(Map<ProgressMetric, List<ProgressPoint>> all, ProgressMetric metric) {
    final theme = Theme.of(context);
    final units = widget.units;
    final points = progressOf(
      metric,
      widget.detail.history,
      widget.detail.exercise.exerciseType,
      start: widget.start,
      end: widget.end,
    );
    final selected = _selected != null && _selected! < points.length ? _selected : null;
    final shown = points.isEmpty ? null : points[selected ?? points.length - 1];
    final best = bestOf(all[metric]!)!;
    final change = points.length < 2 ? 0 : points.last.value - points.first.value;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.header != null) ...[widget.header!, const SizedBox(height: AppSpacing.sm)],
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final m in all.keys)
                AppChip(
                  label: m.shortLabel,
                  selected: m == metric,
                  onTap: () => setState(() {
                    _chosen = m;
                    _selected = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(metric.label, style: theme.textTheme.bodySmall),
          if (shown == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Center(
                child: Text(
                  'Not done in this time. The last time was on ${formatDay(all[metric]!.last.date)}.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else ...[
            Text(progressText(metric, shown.value, units), style: AppTypography.metric(context, size: 26)),
            Text(
              [
                if (selected == null) 'Latest',
                formatDay(shown.date),
                shown.entry.workoutName,
                if (shown.entry.workoutId == best.entry.workoutId) 'Best so far',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (points.length < 2)
              Text('The line appears from the second workout in this time on.', style: theme.textTheme.bodySmall)
            else ...[
              TrendChart(
                color: AppColors.gym,
                selected: selected,
                onSelected: (i) => setState(() => _selected = i),
                isTime: metric == ProgressMetric.longestDuration || metric == ProgressMetric.totalDuration,
                points: [for (final p in points) (date: p.date, value: progressNumber(metric, p.value, units))],
                semantics: [for (final p in points) '${formatDay(p.date)}: ${progressText(metric, p.value, units)}'],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                change == 0
                    ? 'The same as on ${formatDay(points.first.date)}, over ${countOf(points.length, 'workout')}.'
                    : '${progressText(metric, change.abs(), units)} ${change > 0 ? 'more' : 'less'} than on '
                          '${formatDay(points.first.date)}, over ${countOf(points.length, 'workout')}.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _bestCard(Map<ProgressMetric, List<ProgressPoint>> all) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.gold),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text('Best Performance', style: Theme.of(context).textTheme.titleMedium)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final MapEntry(key: metric, value: points) in all.entries)
          if (bestOf(points) case final best?)
            _row(
              label: metric.label,
              note: formatDay(best.date),
              value: progressText(metric, best.value, widget.units),
              isFirst: metric == all.keys.first,
            ),
      ],
    ),
  );

  Widget _comparisonCard(List<SessionComparison> comparison) {
    final theme = Theme.of(context);
    final latestFirst = widget.detail.history.toList()..sort((a, b) => b.performedAtMs.compareTo(a.performedAtMs));
    String day(ExerciseHistoryEntry e) =>
        formatDay(dayOf(DateTime.fromMillisecondsSinceEpoch(e.performedAtMs, isUtc: true).toLocal()));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Latest Workout', style: theme.textTheme.titleMedium),
          Text(
            '${day(latestFirst.first)} compared with ${day(latestFirst[1])}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final (i, c) in comparison.indexed)
            _row(
              label: c.metric.label,
              value: progressText(c.metric, c.latest, widget.units),
              difference: c.difference,
              note: switch (c.difference) {
                null => 'Not logged before',
                0 => 'The same as before',
                final d =>
                  '${progressText(c.metric, d.abs(), widget.units)} ${d > 0 ? 'more' : 'less'} than '
                      '${progressText(c.metric, c.previous!, widget.units)}',
              },
              isFirst: i == 0,
            ),
        ],
      ),
    );
  }

  Widget _row({
    required String label,
    required String value,
    required String note,
    required bool isFirst,
    int? difference,
  }) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        children: [
          if (!isFirst) const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: theme.textTheme.titleSmall),
                      Text(note, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (difference != null && difference != 0) ...[
                  Icon(
                    difference > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 16,
                    color: difference > 0 ? AppColors.success : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(value, style: AppTypography.metric(context, size: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
