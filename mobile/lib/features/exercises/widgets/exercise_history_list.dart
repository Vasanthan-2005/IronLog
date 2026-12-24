import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

String setText(ExerciseHistorySetItem set, TrainingUnits units) => liftText(
  units,
  weightGrams: set.weightGrams,
  reps: set.reps,
  distanceMm: set.distanceMm,
  durationSeconds: set.durationSeconds,
);

/// Every workout with the exercise, the latest first.
class ExerciseHistoryList extends StatelessWidget {
  const ExerciseHistoryList({super.key, required this.detail, required this.units});

  final ExerciseDetailEntity detail;
  final TrainingUnits units;

  @override
  Widget build(BuildContext context) {
    final history = detail.history;
    if (history.isEmpty) {
      return const SliverToBoxAdapter(
        child: AppCard(
          child: AppEmptyState(
            icon: Icons.history_rounded,
            title: 'Not Done Yet',
            message: 'Every workout with this exercise is listed here, with all its sets.',
          ),
        ),
      );
    }
    return SliverList.separated(
      itemCount: history.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, i) => _HistoryEntry(entry: history[i], units: units),
    );
  }
}

class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry({required this.entry, required this.units});

  final ExerciseHistoryEntry entry;
  final TrainingUnits units;

  /// Warm-ups are named, the working sets counted, as during a workout.
  static String _label(List<ExerciseHistorySetItem> sets, int index) {
    final type = sets[index].setType;
    if (!type.isWorkingSet) return type.label;
    final number = sets.take(index + 1).where((s) => s.setType.isWorkingSet).length;
    return type == SetType.normal ? 'Set $number' : '$number · ${type.label}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateTime.fromMillisecondsSinceEpoch(entry.performedAtMs, isUtc: true).toLocal();
    final volume = entry.totalVolumeGramReps > 0
        ? entry.totalVolumeGramReps
        : entry.estimatedEffectiveVolumeGramReps;
    final seconds = entry.totalDurationSeconds > 0 ? entry.totalDurationSeconds : entry.isometricDurationSeconds;
    final facts = [
      if (volume > 0) formatVolume(volume, units.weight),
      if (entry.totalReps > 0) countOf(entry.totalReps, 'rep'),
      if (seconds > 0) formatHold(seconds),
    ];
    return AppCard(
      onTap: () => unawaited(context.push('/history/${entry.workoutId}')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${DateFormat.E().format(date)}, ${formatDay(date)}', style: theme.textTheme.titleSmall),
                    Text([entry.workoutName, ...facts].join(' · '), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final (i, set) in entry.sets.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: Text(
                      _label(entry.sets, i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      setText(set, units),
                      style: theme.textTheme.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTypography.tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
