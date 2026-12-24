import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/charts.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// The kinds of training of a day.
List<TrainingKind> kindsOf(TrainingDay? day) => [
  if (day != null) ...[
    if (day.gym > 0) TrainingKind.gym,
    if (day.cardio > 0) TrainingKind.cardio,
    if (day.sport > 0) TrainingKind.sport,
  ],
];

/// A day in the colours of what was done, in calendars and week strips.
class TrainingDayCircle extends StatelessWidget {
  const TrainingDayCircle({
    super.key,
    required this.date,
    required this.kinds,
    required this.today,
    this.isSelected = false,
  });

  final DateTime date;
  final List<TrainingKind> kinds;
  final DateTime today;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = date == today;
    final isTrained = kinds.isNotEmpty;
    final isRest = !isTrained && date.isBefore(today);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: kinds.length > 1
            ? null
            : isTrained
            ? kinds.first.color
            : isRest
            ? AppColors.rest.withValues(alpha: 0.16)
            : Colors.transparent,
        // Bands with hard edges, one for each kind.
        gradient: kinds.length < 2
            ? null
            : LinearGradient(
                colors: [for (final k in kinds) ...[k.color, k.color]],
                stops: [
                  for (var i = 0; i < kinds.length; i++) ...[i / kinds.length, (i + 1) / kinds.length],
                ],
              ),
        border: isSelected
            ? Border.all(color: scheme.onSurface, width: 2)
            : isToday
            ? Border.all(color: isTrained ? scheme.onSurface.withValues(alpha: 0.7) : scheme.primary, width: 1.5)
            : null,
      ),
      // Large text has to fit into the circle.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${date.day}',
          style: theme.textTheme.labelMedium!.copyWith(
            fontWeight: isTrained || isToday || isSelected ? FontWeight.w800 : FontWeight.w500,
            color: isTrained
                ? Colors.white
                : isToday
                ? scheme.primary
                : isRest
                ? scheme.onSurfaceVariant
                : scheme.onSurface,
            fontFeatures: AppTypography.tabular,
          ),
        ),
      ),
    );
  }
}

/// "3 of 4 sessions" with a bar.
class GoalMeter extends StatelessWidget {
  const GoalMeter({super.key, required this.label, required this.done, required this.goal});

  final String label;
  final int done;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = done / goal;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: '$done',
              style: AppTypography.metric(context, size: 20),
              children: [TextSpan(text: ' of $goal sessions', style: theme.textTheme.bodySmall)],
            ),
          ),
          const SizedBox(height: 6),
          MeterBar(value: value > 1 ? 1 : value, color: value >= 1 ? AppColors.success : null),
        ],
      ),
    );
  }
}

/// For how many weeks in a row there was training.
class StreakLine extends StatelessWidget {
  const StreakLine({super.key, required this.consistency});

  final TrainingConsistency consistency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = consistency.currentStreak;
    return Row(
      children: [
        Icon(
          Icons.local_fire_department_rounded,
          size: 20,
          color: current > 0 ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: current == 0 ? 'No running streak' : '${countOf(current, 'week')} in a row',
              style: theme.textTheme.titleSmall,
              children: [
                TextSpan(
                  text: '  Longest: ${countOf(consistency.longestStreak, 'week')}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// How far this week and this month are, and how long the habit holds.
class ConsistencySummary extends StatelessWidget {
  const ConsistencySummary({super.key, required this.consistency, required this.now});

  final TrainingConsistency consistency;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: GoalMeter(
              label: 'This week',
              done: consistency.sessionsThisWeek,
              goal: consistency.weeklyGoal,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: GoalMeter(
              label: DateFormat.MMMM().format(now),
              done: consistency.sessionsThisMonth,
              goal: consistency.monthlyGoal,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      StreakLine(consistency: consistency),
    ],
  );
}
