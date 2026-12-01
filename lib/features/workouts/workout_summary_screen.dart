import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({super.key, required this.summary});

  final WorkoutSummaryResult summary;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() =>
      _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen> {
  bool _routineUpdated = false;

  Future<void> _updateOriginalRoutine() async {
    final routineId = widget.summary.sourceRoutineId;
    if (routineId == null) return;

    final confirm = await AppDialog.confirm(
      context: context,
      title: 'Update Original Routine?',
      message: 'Overwrite the routine template exercises and target sets with the workout you just completed?',
      confirmLabel: 'Update Routine',
    );
    if (!confirm) return;

    await ref
        .read(workoutRepositoryProvider)
        .updateRoutineFromWorkout(
          routineId: routineId,
          workoutId: widget.summary.workout.id,
        );
    if (!mounted) return;
    setState(() => _routineUpdated = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Original routine template updated.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final theme = Theme.of(context);
    final vol = UnitConverter.gramsToWeight(
      widget.summary.totalVolumeGramReps,
      weightUnit,
    ).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Complete')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 64),
            const SizedBox(height: AppSpacing.md),
            Text(
              widget.summary.workout.name,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _SummaryStat(
                    label: 'Duration',
                    value: UnitConverter.formatDuration(
                      widget.summary.durationSeconds,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _SummaryStat(
                    label: 'Sets',
                    value: '${widget.summary.completedSetCount}',
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _SummaryStat(
                    label: 'Volume',
                    value: '$vol ${weightUnit.label}',
                  ),
                ),
              ],
            ),
            if (widget.summary.newRecords.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                title:
                    'New Personal Records (${widget.summary.newRecords.length})',
              ),
              const SizedBox(height: AppSpacing.xs),
              ...widget.summary.newRecords.map(
                (pr) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: AppCard(
                    borderColor: AppColors.gold,
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events, color: AppColors.gold),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pr.exerciseName ?? 'Exercise',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                pr.recordType.label,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (widget.summary.sourceRoutineId != null && !_routineUpdated) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Update Original Routine Template',
                icon: Icons.sync,
                variant: AppButtonVariant.secondary,
                onPressed: _updateOriginalRoutine,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'View Workout Details',
              variant: AppButtonVariant.tonal,
              onPressed: () => context.pushReplacement(
                '/history/${widget.summary.workout.id}',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(label: 'Done', onPressed: () => context.go('/home')),
          ],
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(value, style: AppTypography.metric(context, size: 16)),
        ],
      ),
    );
  }
}
