import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';
import 'package:ironlog/features/exercises/widgets/exercise_progress_view.dart';
import 'package:ironlog/features/statistics/statistics_period.dart';

/// How single exercises develop: the progress of one, and everything done in the period to
/// choose from.
class StatisticsExercises extends ConsumerStatefulWidget {
  const StatisticsExercises({
    super.key,
    required this.scope,
    required this.onChanged,
    required this.exerciseId,
    required this.onSelected,
  });

  final StatisticsScope scope;
  final ValueChanged<StatisticsScope> onChanged;

  /// The chosen exercise; without one the most frequent of the period.
  final String? exerciseId;
  final ValueChanged<String> onSelected;

  @override
  ConsumerState<StatisticsExercises> createState() => _StatisticsExercisesState();
}

class _StatisticsExercisesState extends ConsumerState<StatisticsExercises> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(String id) {
    widget.onSelected(id);
    if (_scroll.hasClients) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
    }
  }

  Future<void> _choose(List<ExerciseTotals> all) async {
    final id = await AppBottomSheet.show<String>(
      context: context,
      title: 'Choose an Exercise',
      builder: (_) => _ExerciseSearch(exercises: all),
    );
    if (id != null && mounted) _select(id);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(trainingSessionsProvider);
    final settings = ref.watch(userSettingsProvider).value;
    final all = loaded.value;
    if (all == null) {
      return loaded.hasError
          ? AppErrorView(
              message: 'Your exercises could not be loaded.',
              onRetry: () => ref.invalidate(trainingSessionsProvider),
            )
          : const AppLoadingIndicator();
    }
    final everything = exerciseTotals(all);
    if (everything.isEmpty) {
      return AppEmptyState(
        icon: Icons.fitness_center_rounded,
        title: 'No Exercises Yet',
        message: 'Finish a workout to follow your weights, repetitions and records for every exercise.',
        actionLabel: 'Start a Workout',
        onAction: () => context.go('/workouts'),
      );
    }

    final now = DateTime.now();
    final units = ref.watch(trainingUnitsProvider);
    final scope = widget.scope;
    final period = scope.period(
      now: now,
      weekStartDay: settings?.weekStartDay ?? DateTime.sunday,
      first: all.first.day,
    );
    final ranking = exerciseTotals(scope.apply(all).where((s) => period.contains(s.day)));
    final id = widget.exerciseId ?? ranking.firstOrNull?.exerciseId ?? everything.first.exerciseId;
    final detail = ref.watch(exerciseDetailProvider(id));
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final side = max(AppSpacing.md, (box.maxWidth - 760) / 2);
        return CustomScrollView(
          key: const PageStorageKey('statistics-exercises'),
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, 0),
              sliver: SliverList.list(
                children: [
                  StatisticsPeriodHeader(scope: scope, period: period, now: now, onChanged: widget.onChanged),
                  const SizedBox(height: AppSpacing.xs),
                  AsyncContent<ExerciseDetailEntity>(
                    value: detail,
                    onRetry: () => ref.invalidate(exerciseDetailProvider(id)),
                    loading: const SizedBox(height: 420, child: AppLoadingIndicator()),
                    errorMessage: 'This exercise could not be loaded.',
                    builder: (context, detail) => ExerciseProgressView(
                      detail: detail,
                      units: units,
                      start: period.start,
                      end: period.end,
                      header: _SelectedExercise(
                        exercise: detail.exercise,
                        onChange: () => unawaited(_choose(everything)),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppSectionHeader(
                    title: 'In This Period',
                    subtitle: ranking.isEmpty ? 'No exercises in these days' : countOf(ranking.length, 'exercise'),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xl),
              sliver: SliverList.separated(
                itemCount: ranking.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, i) {
                  final e = ranking[i];
                  final isShown = e.exerciseId == id;
                  return InkWell(
                    onTap: () => _select(e.exerciseId),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.name,
                                  style: theme.textTheme.titleSmall!.copyWith(
                                    color: isShown ? theme.colorScheme.primary : null,
                                  ),
                                ),
                                Text(
                                  [
                                    countOf(e.workouts, 'workout'),
                                    countOf(e.sets, 'set'),
                                    'last ${formatDay(e.lastDay, now: now)}',
                                  ].join(' · '),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            e.volumeGramReps > 0
                                ? formatVolume(e.volumeGramReps, units.weight)
                                : countOf(e.reps, 'rep'),
                            style: AppTypography.metric(context, size: 14),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SelectedExercise extends StatelessWidget {
  const _SelectedExercise({required this.exercise, required this.onChange});

  final ExerciseEntity exercise;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => unawaited(context.push('/exercises/${exercise.id}')),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name, style: theme.textTheme.titleLarge),
                Text(
                  '${exercise.primaryMuscleName} · ${exercise.equipment.label}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        TextButton.icon(
          onPressed: onChange,
          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
          label: const Text('Change'),
        ),
      ],
    );
  }
}

/// All exercises that were ever done, to search in.
class _ExerciseSearch extends StatefulWidget {
  const _ExerciseSearch({required this.exercises});

  final List<ExerciseTotals> exercises;

  @override
  State<_ExerciseSearch> createState() => _ExerciseSearchState();
}

class _ExerciseSearchState extends State<_ExerciseSearch> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final words = _query.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final found = [
      for (final e in widget.exercises)
        if (words.every(e.name.toLowerCase().contains)) e,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppTextField(
            hint: 'Search your exercises',
            prefixIcon: Icons.search_rounded,
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Flexible(
          child: found.isEmpty
              ? const AppEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Nothing Found',
                  message: 'Only exercises you have already done can be shown here.',
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: found.length,
                  itemBuilder: (context, i) => ListTile(
                    title: Text(found[i].name),
                    subtitle: Text(countOf(found[i].workouts, 'workout')),
                    onTap: () => Navigator.of(context).pop(found[i].exerciseId),
                  ),
                ),
        ),
      ],
    );
  }
}
