import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

final exerciseDetailProvider =
    FutureProvider.family<ExerciseDetailEntity, String>((ref, id) {
      return ref.watch(exerciseRepositoryProvider).getExerciseDetail(id);
    });

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final String exerciseId;

  Future<void> _addNoteDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    var pinned = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add Exercise Note'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: controller,
                label: 'Cue or setup note',
                hint: 'e.g. Bench pin 4, slow eccentric',
                maxLines: 3,
                autofocus: true,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: pinned,
                title: const Text('Pin note'),
                onChanged: (v) => setState(() => pinned = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && controller.text.trim().isNotEmpty) {
      await ref
          .read(exerciseRepositoryProvider)
          .addExerciseNote(
            exerciseId: exerciseId,
            note: controller.text.trim(),
            isPinned: pinned,
          );
      ref.invalidate(exerciseDetailProvider(exerciseId));
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(exerciseDetailProvider(exerciseId));
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final theme = Theme.of(context);

    return detailAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(exerciseDetailProvider(exerciseId)),
        ),
      ),
      data: (detail) {
        final ex = detail.exercise;
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(ex.name),
              actions: [
                IconButton(
                  tooltip: 'Favorite',
                  icon: Icon(
                    ex.isFavorite ? Icons.star : Icons.star_border,
                    color: ex.isFavorite ? AppColors.gold : null,
                  ),
                  onPressed: () async {
                    await ref
                        .read(exerciseRepositoryProvider)
                        .toggleFavorite(ex.id);
                    ref.invalidate(exerciseDetailProvider(exerciseId));
                  },
                ),
                if (ex.isCustom)
                  IconButton(
                    tooltip: 'Edit Custom Exercise',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      await context.push('/exercises/${ex.id}/edit');
                      ref.invalidate(exerciseDetailProvider(exerciseId));
                    },
                  ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Overview'),
                  Tab(text: 'Charts'),
                  Tab(text: 'History'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildOverviewTab(
                  context,
                  ref,
                  detail,
                  weightUnit,
                  distanceUnit,
                  theme,
                ),
                _buildChartsTab(context, detail, weightUnit, theme),
                _buildHistoryTab(
                  context,
                  detail,
                  weightUnit,
                  distanceUnit,
                  theme,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(
    BuildContext context,
    WidgetRef ref,
    ExerciseDetailEntity detail,
    WeightUnit weightUnit,
    DistanceUnit distanceUnit,
    ThemeData theme,
  ) {
    final ex = detail.exercise;
    final bestSetLabel =
        detail.bestSetWeightGrams != null && detail.bestSetReps != null
        ? '${UnitConverter.formatWeight(detail.bestSetWeightGrams!, weightUnit)} × ${detail.bestSetReps}'
        : detail.bestDurationSeconds != null
        ? UnitConverter.formatDuration(detail.bestDurationSeconds!)
        : detail.bestDistanceMm != null
        ? UnitConverter.formatDistance(detail.bestDistanceMm!, distanceUnit)
        : '—';

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          child: Row(
            children: [
              ExerciseIllustration(
                equipment: ex.equipment,
                exerciseType: ex.exerciseType,
                muscleSlug: ex.primaryMuscleSlug,
                size: 64,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ex.name, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        AppChip(label: ex.equipment.label),
                        AppChip(label: ex.exerciseType.label),
                        if (ex.primaryMuscleName != null)
                          AppChip(label: ex.primaryMuscleName!, selected: true),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (detail.secondaryMuscles.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              Text('Secondary:', style: theme.textTheme.labelMedium),
              ...detail.secondaryMuscles.map(
                (m) => Text(m.name, style: theme.textTheme.bodySmall),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: 1.75,
          children: [
            _StatBox(label: 'Workouts', value: '${detail.totalWorkouts}'),
            _StatBox(
              label: 'Est. 1RM',
              value: detail.bestEstimated1RmGrams != null
                  ? UnitConverter.formatWeight(
                      detail.bestEstimated1RmGrams!,
                      weightUnit,
                    )
                  : '—',
            ),
            _StatBox(label: 'Best Set', value: bestSetLabel),
            _StatBox(
              label: 'Total Volume',
              value:
                  '${UnitConverter.gramsToWeight(detail.totalVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (ex.description.isNotEmpty || ex.instructions.isNotEmpty) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Instructions', style: theme.textTheme.titleMedium),
                if (ex.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(ex.description, style: theme.textTheme.bodyMedium),
                ],
                if (ex.instructions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(ex.instructions, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppSectionHeader(
          title: 'Pinned & Personal Notes',
          actionLabel: 'Add Note',
          onAction: () => _addNoteDialog(context, ref),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (detail.notes.isEmpty)
          AppCard(
            child: Text(
              'Save bench heights, grip cues, or pain-free range reminders here.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          ...detail.notes.map((n) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: AppCard(
                borderColor: n.isPinned ? AppColors.gold : null,
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        n.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                        color: n.isPinned ? AppColors.gold : null,
                      ),
                      onPressed: () async {
                        await ref
                            .read(exerciseRepositoryProvider)
                            .togglePinExerciseNote(n.id);
                        ref.invalidate(exerciseDetailProvider(exerciseId));
                      },
                    ),
                    Expanded(
                      child: Text(n.note, style: theme.textTheme.bodyMedium),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await ref
                            .read(exerciseRepositoryProvider)
                            .deleteExerciseNote(n.id);
                        ref.invalidate(exerciseDetailProvider(exerciseId));
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
        if (ex.isCustom) ...[
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: ex.isArchived ? 'Restore Exercise' : 'Archive Exercise',
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              final repo = ref.read(exerciseRepositoryProvider);
              if (ex.isArchived) {
                await repo.unarchiveExercise(ex.id);
              } else {
                await repo.archiveExercise(ex.id);
              }
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildChartsTab(
    BuildContext context,
    ExerciseDetailEntity detail,
    WeightUnit weightUnit,
    ThemeData theme,
  ) {
    final chron = detail.history.reversed.toList();
    if (chron.isEmpty) {
      return const AppEmptyState(
        icon: Icons.show_chart,
        title: 'No Performance Data Yet',
        message: 'Log this exercise in a completed workout to see progression curves.',
      );
    }

    final spots = <FlSpot>[];
    for (var i = 0; i < chron.length; i++) {
      final entry = chron[i];
      final maxWeight = entry.sets
          .map((s) => s.weightGrams ?? 0)
          .fold<int>(0, (a, b) => a > b ? a : b);
      final val = UnitConverter.gramsToWeight(maxWeight, weightUnit);
      spots.add(FlSpot(i.toDouble(), val));
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top Weight Progression (${weightUnit.label})',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 220,
                child: LineChart(
                  LineChartData(
                    gridData: const FlGridData(show: true),
                    titlesData: const FlTitlesData(
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        color: AppColors.ember,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(
    BuildContext context,
    ExerciseDetailEntity detail,
    WeightUnit weightUnit,
    DistanceUnit distanceUnit,
    ThemeData theme,
  ) {
    if (detail.history.isEmpty) {
      return const AppEmptyState(
        icon: Icons.history,
        title: 'No Logged Sessions',
        message: 'This exercise has not been completed in a workout yet.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: detail.history.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final item = detail.history[index];
        final dt = DateTime.fromMillisecondsSinceEpoch(
          item.performedAtMs,
          isUtc: true,
        ).toLocal();
        return AppCard(
          onTap: () => context.push('/history/${item.workoutId}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      item.workoutName,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    DateFormat.yMMMd().format(dt),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ...item.sets.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final s = entry.value;
                final parts = <String>[];
                if (s.weightGrams != null) {
                  parts.add(
                    UnitConverter.formatWeight(s.weightGrams!, weightUnit),
                  );
                }
                if (s.reps != null) parts.add('${s.reps} reps');
                if (s.durationSeconds != null) {
                  parts.add(UnitConverter.formatDuration(s.durationSeconds!));
                }
                if (s.distanceMm != null) {
                  parts.add(
                    UnitConverter.formatDistance(s.distanceMm!, distanceUnit),
                  );
                }
                if (s.rpeTenths != null) {
                  parts.add('RPE ${(s.rpeTenths! / 10).toStringAsFixed(1)}');
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    'Set $idx${s.setType.shortBadge.isNotEmpty ? ' (${s.setType.shortBadge})' : ''}: ${parts.join(' × ')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 16),
          ),
        ],
      ),
    );
  }
}
