import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/achievements.dart';
import 'package:ironlog/features/achievements/achievement_badge.dart';

/// Everything that can be reached with training: what is earned, what comes next, and all medals.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Achievements')),
    body: SafeArea(
      child: AsyncContent(
        value: ref.watch(achievementsProvider),
        errorMessage: 'Your achievements could not be worked out.',
        onRetry: () => ref
          ..invalidate(trainingSessionsProvider)
          ..invalidate(personalRecordsProvider),
        builder: (context, achievements) => LayoutBuilder(
          builder: (context, box) {
            final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
            final next = achievements.next();
            return ListView(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl),
              children: [
                _Overview(achievements),
                if (next.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  AppGroup(title: 'Next Up', indent: 72, children: [for (final a in next) _NextRow(a)]),
                ],
                for (final group in AchievementGroup.values) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _Medals(group: group, achievements: achievements.of(group)),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// How far an open achievement is, "7 of 10 workouts".
String _wayText(Achievement a, WeightUnit unit) => switch (a.measure) {
  AchievementMeasure.workouts => '${formatCount(a.reached)} of ${countOf(a.goal, 'workout')}',
  AchievementMeasure.daysInARow => '${a.reached} of ${a.goal} days in a row',
  AchievementMeasure.weeksInARow => '${a.reached} of ${a.goal} weeks in a row',
  AchievementMeasure.records => '${formatCount(a.reached)} of ${countOf(a.goal, 'record')}',
  AchievementMeasure.volume => '${formatVolume(a.reached, unit)} of ${formatVolume(a.goal, unit)}',
  AchievementMeasure.targets => '${formatCount(a.reached)} of ${countOf(a.goal, 'target')}',
  AchievementMeasure.heavierLifts || AchievementMeasure.biggestWorkouts => 'Not yet',
};

/// "Dec 3", or "3 times" for what happens again and again.
String _earnedText(Achievement a) =>
    a.isRepeatable && a.reached > 1 ? countOf(a.reached, 'time') : formatDay(a.earnedAt!);

class _Overview extends StatelessWidget {
  const _Overview(this.achievements);

  final Achievements achievements;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final earned = achievements.earned.length;
    final all = achievements.all.length;
    final latest = achievements.latest;
    return AppCard(
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: earned / all),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.square(
                  dimension: 84,
                  child: CircularProgressIndicator(
                    value: value,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    color: AppColors.gold,
                    backgroundColor: scheme.surfaceContainerHighest,
                    semanticsLabel: 'Earned achievements',
                  ),
                ),
                child!,
              ],
            ),
            child: ExcludeSemantics(
              child: Text('$earned', textScaler: TextScaler.noScaling, style: AppTypography.metric(context, size: 28)),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  earned == all ? 'All $all earned' : '$earned of $all earned',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  latest == null
                      ? 'Finish a workout to earn your first medal.'
                      : 'Latest: ${latest.title}, ${formatDay(latest.earnedAt!)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextRow extends ConsumerWidget {
  const _NextRow(this.achievement);

  final Achievement achievement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unit = ref.watch(trainingUnitsProvider).weight;
    return MergeSemantics(
      child: InkWell(
        onTap: () => showAchievement(context, achievement),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Row(
            children: [
              AchievementBadge(achievement, size: 44),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(achievement.title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    _Bar(achievement),
                    const SizedBox(height: 6),
                    Text(_wayText(achievement, unit), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.achievement);

  final Achievement achievement;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LinearProgressIndicator(
      value: achievement.progress,
      minHeight: 6,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      color: lookOf(achievement.group).color,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    ),
  );
}

/// All medals of a group, side by side.
class _Medals extends StatelessWidget {
  const _Medals({required this.group, required this.achievements});

  final AchievementGroup group;
  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final earned = achievements.where((a) => a.isEarned).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Row(
            children: [
              Expanded(child: Text(group.label, style: theme.textTheme.titleMedium)),
              Text('$earned of ${achievements.length}', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: LayoutBuilder(
            builder: (context, box) {
              // Large text needs wider places.
              final place = 104 * MediaQuery.textScalerOf(context).scale(10) / 10;
              final columns = (box.maxWidth / place).floor().clamp(2, 6);
              return Wrap(
                children: [for (final a in achievements) SizedBox(width: box.maxWidth / columns, child: _Medal(a))],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Medal extends ConsumerWidget {
  const _Medal(this.achievement);

  final Achievement achievement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unit = ref.watch(trainingUnitsProvider).weight;
    final a = achievement;
    final state = a.isEarned ? _earnedText(a) : '${(a.progress * 100).floor()}%';
    return Semantics(
      button: true,
      label: '${a.title}. ${a.isEarned ? 'Earned: ${_earnedText(a)}' : 'Open: ${_wayText(a, unit)}'}',
      excludeSemantics: true,
      onTap: () => showAchievement(context, a),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: () => showAchievement(context, a),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs, vertical: AppSpacing.sm),
          child: Column(
            children: [
              AchievementBadge(a),
              const SizedBox(height: AppSpacing.xs),
              Text(
                a.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: a.isEarned ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(state, textAlign: TextAlign.center, style: theme.textTheme.bodySmall!.copyWith(fontSize: 11.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// What an achievement takes, and when it was earned or how far it is.
Future<void> showAchievement(BuildContext context, Achievement achievement) =>
    AppBottomSheet.show<void>(context: context, title: achievement.title, builder: (_) => _Details(achievement));

class _Details extends ConsumerWidget {
  const _Details(this.achievement);

  final Achievement achievement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final a = achievement;
    final unit = ref.watch(trainingUnitsProvider).weight;
    final again = a.isRepeatable && a.reached > 1;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl),
      child: Column(
        children: [
          AchievementBadge(a, size: 128),
          const SizedBox(height: AppSpacing.md),
          Text(a.rule, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.md),
          if (a.isEarned) ...[
            Text(
              again ? 'Earned ${countOf(a.reached, 'time')}' : 'Earned on ${formatDay(a.earnedAt!)}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (again) ...[
              const SizedBox(height: 4),
              Text(
                'First on ${formatDay(a.earnedAt!)}, last on ${formatDay(a.lastAt!)}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ] else ...[
            if (!a.isRepeatable) ...[_Bar(a), const SizedBox(height: AppSpacing.xs)],
            Text(_wayText(a, unit), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          ],
        ],
      ),
    );
  }
}

/// The medals of one workout, for the page after it. Nothing when it earned none.
class NewAchievements extends ConsumerWidget {
  const NewAchievements({super.key, required this.workoutStart});

  final DateTime workoutStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(achievementsProvider).value?.earnedAt(workoutStart) ?? const <Achievement>[];
    if (earned.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: AppGroup(
        title: earned.length == 1 ? 'New Achievement' : '${earned.length} New Achievements',
        indent: 72,
        children: [
          for (final a in earned)
            AppRow(
              leading: AchievementBadge(a, size: 44),
              title: a.title,
              subtitle: a.isRepeatable && a.reached > 1 ? 'For the ${_ordinal(a.reached)} time' : a.rule,
              onTap: () => showAchievement(context, a),
            ),
        ],
      ),
    );
  }

  /// "2nd", "11th"
  static String _ordinal(int n) => switch ((n % 100, n % 10)) {
    (>= 11 && <= 13, _) => '${n}th',
    (_, 1) => '${n}st',
    (_, 2) => '${n}nd',
    (_, 3) => '${n}rd',
    _ => '${n}th',
  };
}
