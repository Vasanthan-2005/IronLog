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
    final prevVolGrams = widget.summary.previousSessionVolumeGramReps;
    final bestPriorGrams = widget.summary.bestPriorVolumeGramReps;

    final praises = <String>[];
    if (widget.summary.totalSessionsCompleted == 1) {
      praises.add(
        'First session complete — great start to building your habit!',
      );
    } else if (widget.summary.totalSessionsCompleted == 5 ||
        widget.summary.totalSessionsCompleted == 10 ||
        widget.summary.totalSessionsCompleted % 25 == 0) {
      praises.add(
        'Session #${widget.summary.totalSessionsCompleted} milestone unlocked! Your consistency stands out.',
      );
    } else {
      praises.add(
        'Session #${widget.summary.totalSessionsCompleted} finished — strong work showing up today!',
      );
    }

    if (widget.summary.totalVolumeGramReps > 0 &&
        bestPriorGrams != null &&
        bestPriorGrams > 0 &&
        widget.summary.totalVolumeGramReps > bestPriorGrams) {
      final delta = UnitConverter.gramsToWeight(
        widget.summary.totalVolumeGramReps - bestPriorGrams,
        weightUnit,
      ).round();
      praises.add(
        'New All-Time Session Volume Best! +$delta ${weightUnit.label} above your previous record.',
      );
    } else if (widget.summary.totalVolumeGramReps > 0 &&
        prevVolGrams != null &&
        prevVolGrams > 0 &&
        widget.summary.totalVolumeGramReps > prevVolGrams) {
      final delta = UnitConverter.gramsToWeight(
        widget.summary.totalVolumeGramReps - prevVolGrams,
        weightUnit,
      ).round();
      praises.add(
        '+$delta ${weightUnit.label} more volume than your last workout!',
      );
    }

    if (widget.summary.newRecords.isNotEmpty) {
      praises.add(
        'Crushed ${widget.summary.newRecords.length} new Personal Record(s)!',
      );
    }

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
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderColor: AppColors.success.withValues(alpha: 0.45),
              backgroundColor: AppColors.successSoft.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: AppColors.success,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Session Highlights',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ...praises.map(
                    (msg) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $msg', style: theme.textTheme.bodyMedium),
                    ),
                  ),
                ],
              ),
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
