import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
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
  PrCelebrationPayload? _prCelebration;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeTriggerPrCelebration());
  }

  void _maybeTriggerPrCelebration() {
    if (!mounted || widget.summary.newRecords.isEmpty) return;
    final settings = ref.read(userSettingsProvider).asData?.value;
    if (!(settings?.prNotifications ?? true)) return;
    final wu = settings?.weightUnit ?? WeightUnit.kg;
    final workoutId = widget.summary.workout.id;
    PersonalRecordEntity? uncelebrated;
    for (final pr in widget.summary.newRecords) {
      final k = '$workoutId:${pr.exerciseId}:${pr.recordType.dbValue}:${pr.valuePrimary}';
      if (!WorkoutFeedbackService.consumePrCelebratedFlag(k)) {
        uncelebrated = pr;
        WorkoutFeedbackService.markPrCelebrated(k);
        break;
      }
    }
    if (uncelebrated == null) return;
    final valLabel = switch (uncelebrated.recordType) {
      PersonalRecordType.heaviestWeight ||
      PersonalRecordType.estimated1Rm => UnitConverter.formatWeight(
        uncelebrated.valuePrimary,
        wu,
      ),
      PersonalRecordType.bestReps => '${uncelebrated.valuePrimary} reps',
      PersonalRecordType.longestDuration => '${uncelebrated.valuePrimary}s hold',
      PersonalRecordType.bestSetVolume ||
      PersonalRecordType.bestWorkoutVolume =>
        '${UnitConverter.gramsToWeight(uncelebrated.valuePrimary, wu).round()} ${wu.label}',
      PersonalRecordType.greatestDistance => '${uncelebrated.valuePrimary}m',
    };
    setState(() {
      _prCelebration = PrCelebrationPayload(
        exerciseName: uncelebrated!.exerciseName ?? 'Lift',
        recordTypeLabel: uncelebrated.recordType.label,
        valueLabel: valLabel,
        dedupKey: '${uncelebrated.id}_summary',
      );
    });
    ref.read(feedbackServiceProvider).playPrAchievementChime(
      soundEnabled: settings?.prSoundEnabled ?? true,
      soundKey: settings?.prSoundKey ?? 'champion',
      volumePercent: settings?.prSoundVolume ?? 85,
      hapticEnabled: settings?.hapticFeedback ?? true,
    );
  }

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
    final profile = ref.watch(userProfileProvider).asData?.value;
    final bodyModel = profile?.gender.dbValue ?? settings?.bodyModel.dbValue ?? 'male';
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final summary = widget.summary;
    final workout = summary.workout;

    final startLocal = DateTime.fromMillisecondsSinceEpoch(
      workout.startedAtMs,
      isUtc: true,
    ).toLocal();
    final endLocal = DateTime.fromMillisecondsSinceEpoch(
      workout.endedAtMs ??
          (workout.startedAtMs + summary.durationSeconds * 1000),
      isUtc: true,
    ).toLocal();
    final dateFmt = DateFormat('EEE, MMM d, y');
    final timeFmt = DateFormat.jm();

    final vol = UnitConverter.gramsToWeight(
      summary.totalVolumeGramReps,
      weightUnit,
    ).round();
    final prevVolGrams = summary.previousSessionVolumeGramReps;
    final bestPriorGrams = summary.bestPriorVolumeGramReps;

    final praises = <String>[];
    if (summary.totalSessionsCompleted == 1) {
      praises.add(
        'First session complete — great start to building your habit!',
      );
    } else if (summary.totalSessionsCompleted == 5 ||
        summary.totalSessionsCompleted == 10 ||
        summary.totalSessionsCompleted % 25 == 0) {
      praises.add(
        'Session #${summary.totalSessionsCompleted} milestone unlocked! Your consistency stands out.',
      );
    } else {
      praises.add(
        'Session #${summary.totalSessionsCompleted} finished — strong work showing up today!',
      );
    }

    var isAllTimeVolBest = false;
    if (summary.totalVolumeGramReps > 0 &&
        bestPriorGrams != null &&
        bestPriorGrams > 0 &&
        summary.totalVolumeGramReps > bestPriorGrams) {
      isAllTimeVolBest = true;
      final delta = UnitConverter.gramsToWeight(
        summary.totalVolumeGramReps - bestPriorGrams,
        weightUnit,
      ).round();
      praises.add(
        'New All-Time Session Volume Best! +$delta ${weightUnit.label} above your previous record.',
      );
    } else if (summary.totalVolumeGramReps > 0 &&
        prevVolGrams != null &&
        prevVolGrams > 0 &&
        summary.totalVolumeGramReps > prevVolGrams) {
      final delta = UnitConverter.gramsToWeight(
        summary.totalVolumeGramReps - prevVolGrams,
        weightUnit,
      ).round();
      praises.add(
        '+$delta ${weightUnit.label} more volume than your last workout!',
      );
    }

    if (summary.newRecords.isNotEmpty) {
      praises.add(
        'Crushed ${summary.newRecords.length} new Personal Record(s)!',
      );
    }

    final routineComp = summary.previousSameRoutine;
    final maxExVol = summary.exercises.fold<int>(
      1,
      (prev, e) => math.max(prev, e.totalVolumeGramReps),
    );
    final exCountDisplay = summary.exerciseCount > 0
        ? summary.exerciseCount
        : summary.exercises.length;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(title: const Text('Workout Complete')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            // Hero Celebration Banner
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.92, end: 1.0),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primary.withValues(alpha: 0.24),
                      scheme.surface,
                    ],
                  ),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.5),
                    width: 1.4,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            (isAllTimeVolBest || summary.newRecords.isNotEmpty
                                    ? AppColors.gold
                                    : scheme.primary)
                                .withValues(alpha: 0.32),
                            (isAllTimeVolBest || summary.newRecords.isNotEmpty
                                    ? AppColors.gold
                                    : scheme.primary)
                                .withValues(alpha: 0.08),
                          ],
                        ),
                        border: Border.all(
                          color:
                              isAllTimeVolBest || summary.newRecords.isNotEmpty
                              ? AppColors.gold
                              : scheme.primary,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        isAllTimeVolBest || summary.newRecords.isNotEmpty
                            ? Icons.emoji_events_rounded
                            : Icons.verified_rounded,
                        color: isAllTimeVolBest || summary.newRecords.isNotEmpty
                            ? AppColors.gold
                            : scheme.primary,
                        size: 36,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        'SESSION #${summary.totalSessionsCompleted} COMPLETE',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      workout.name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dateFmt.format(startLocal),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.72,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: scheme.outline),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.md,
                        runSpacing: 6,
                        children: [
                          _TimeStampChip(
                            icon: Icons.play_arrow_rounded,
                            label: 'Start',
                            value: timeFmt.format(startLocal),
                          ),
                          _TimeStampChip(
                            icon: Icons.stop_rounded,
                            label: 'End',
                            value: timeFmt.format(endLocal),
                          ),
                          _TimeStampChip(
                            icon: Icons.timer_outlined,
                            label: 'Duration',
                            value: UnitConverter.formatDuration(
                              summary.durationSeconds,
                            ),
                            highlight: true,
                          ),
                          if (workout.warmupMinutes > 0)
                            _TimeStampChip(
                              icon: Icons.whatshot_outlined,
                              label: 'Warm-Up',
                              value: '${workout.warmupMinutes}m',
                            ),
                          if (workout.cooldownMinutes > 0)
                            _TimeStampChip(
                              icon: Icons.self_improvement_rounded,
                              label: 'Cool-Down',
                              value: '${workout.cooldownMinutes}m',
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.successSoft.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                color: AppColors.success,
                                size: 18,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'Session Highlights',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ...praises.map(
                            (msg) => Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '• $msg',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppSpacing.md),

            // Telemetry Bento Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpacing.xs,
              crossAxisSpacing: AppSpacing.xs,
              childAspectRatio: 1.95,
              children: [
                _SummaryStatCard(
                  icon: Icons.monitor_weight_outlined,
                  label: 'Total Volume',
                  value: '$vol ${weightUnit.label}',
                  accentHighlight: true,
                ),
                _SummaryStatCard(
                  icon: Icons.check_circle_outline,
                  label: 'Total Sets',
                  value: '${summary.completedSetCount}',
                ),
                _SummaryStatCard(
                  icon: Icons.repeat_rounded,
                  label: 'Total Reps',
                  value: '${summary.totalReps}',
                ),
                _SummaryStatCard(
                  icon: Icons.fitness_center_rounded,
                  label: 'Exercises',
                  value: '$exCountDisplay',
                ),
              ],
            ),
            if ((summary.estimatedEffectiveVolumeGramReps > 0 &&
                    summary.estimatedEffectiveVolumeGramReps !=
                        summary.totalVolumeGramReps) ||
                summary.isometricDurationSeconds > 0 ||
                summary.totalDurationVolumeSeconds > 0 ||
                summary.hasUnresolvedBodyweight) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (summary.externalWorkingVolumeGramReps > 0 &&
                      summary.externalWorkingVolumeGramReps !=
                          summary.totalVolumeGramReps)
                    Chip(
                      avatar: const Icon(Icons.layers_outlined, size: 15),
                      label: Text(
                        'External Working: ${UnitConverter.gramsToWeight(summary.externalWorkingVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                      ),
                    ),
                  if (summary.estimatedEffectiveVolumeGramReps > 0 &&
                      summary.estimatedEffectiveVolumeGramReps !=
                          summary.totalVolumeGramReps)
                    Chip(
                      avatar: const Icon(Icons.bolt_rounded, size: 15),
                      label: Text(
                        'Est. Effective: ${UnitConverter.gramsToWeight(summary.estimatedEffectiveVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                      ),
                    ),
                  if (summary.totalDurationVolumeSeconds > 0 ||
                      summary.isometricDurationSeconds > 0)
                    Chip(
                      avatar: const Icon(
                        Icons.hourglass_bottom_rounded,
                        size: 15,
                      ),
                      label: Text(
                        'Duration Hold: ${UnitConverter.formatDuration(summary.totalDurationVolumeSeconds > 0 ? summary.totalDurationVolumeSeconds : summary.isometricDurationSeconds)} (${summary.durationExerciseSetCount > 0 ? summary.durationExerciseSetCount : summary.isometricSetCount} sets)',
                      ),
                    ),
                  if (summary.hasUnresolvedBodyweight)
                    const Chip(
                      avatar: Icon(Icons.info_outline_rounded, size: 15),
                      label: Text(
                        'Add bodyweight in Profile to estimate BW resistance',
                      ),
                    ),
                ],
              ),
            ],

            // Muscles Worked 3D Heatmap
            if (summary.muscleIntensity.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              const AppSectionHeader(
                title: 'Muscles Worked',
                subtitle:
                    'Front & Back heat map • Tap figure for 360° 3D inspection',
              ),
              const SizedBox(height: AppSpacing.xs),
              AppCard(
                child: AnatomicalBodyMap(
                  bodyModel: bodyModel,
                  profile: summary.anatomyProfile,
                  muscleIntensity: summary.muscleIntensity,
                  muscleSetCounts: summary.muscleSetCounts,
                  weightUnit: weightUnit,
                  height: 340,
                  onOpen3DViewModal: (selectedSlug, viewPreset) {
                    showRotatable3DMuscleModal(
                      context,
                      bodyModel: bodyModel,
                      anatomyProfile: summary.anatomyProfile,
                      muscleIntensity: summary.muscleIntensity,
                      muscleSetCounts: summary.muscleSetCounts,
                      exercises: summary.exercises,
                      weightUnit: weightUnit,
                      initialSelectedSlug: selectedSlug,
                      initialViewPreset: viewPreset,
                    );
                  },
                ),
              ),
            ],

            // Same-Routine Comparison
            if (routineComp != null) ...[
              const SizedBox(height: AppSpacing.lg),
              const AppSectionHeader(title: 'Vs Last Routine Session'),
              const SizedBox(height: AppSpacing.xs),
              _RoutineComparisonCard(
                current: summary,
                previous: routineComp,
                weightUnit: weightUnit,
              ),
            ],

            // Personal Records Spotlight
            if (summary.newRecords.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                title: 'New Personal Records (${summary.newRecords.length})',
              ),
              const SizedBox(height: AppSpacing.xs),
              ...summary.newRecords.map(
                (pr) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      gradient: LinearGradient(
                        colors: [
                          AppColors.gold.withValues(alpha: 0.20),
                          scheme.surface,
                        ],
                      ),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.20),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.emoji_events,
                            color: AppColors.gold,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pr.exerciseName ?? 'Exercise',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                pr.recordType.label,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.gold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.gold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            'NEW PR',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            // Exercise-by-Exercise Breakdown
            if (summary.exercises.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                title: 'Exercises Logged (${summary.exercises.length})',
                subtitle:
                    'Tap any activity to inspect past & current lift trends',
              ),
              const SizedBox(height: AppSpacing.xs),
              ...summary.exercises.asMap().entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _ExerciseSummaryCard(
                    index: entry.key + 1,
                    ex: entry.value,
                    maxSessionExVol: maxExVol,
                    weightUnit: weightUnit,
                    onTap: () {
                      final ex = entry.value;
                      showActivityProgressSheet(
                        context,
                        exerciseId: ex.exerciseId,
                        exerciseName: ex.exerciseName,
                        exerciseType: ex.exerciseType,
                        workoutId: workout.id,
                        weightUnit: weightUnit,
                        distanceUnit: distanceUnit,
                        primaryMuscleName: ex.primaryMuscleName,
                        currentBestWeightGrams: ex.bestWeightGrams,
                        currentVolumeGramReps: ex.totalVolumeGramReps,
                        currentReps: ex.totalReps,
                      );
                    },
                  ),
                ),
              ),
            ],

            if (summary.sourceRoutineId != null && !_routineUpdated) ...[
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
              onPressed: () =>
                  context.pushReplacement('/history/${workout.id}'),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(label: 'Done', onPressed: () => context.go('/home')),
          ],
        ),
      ),
    ),
        if (_prCelebration != null)
          PrCelebrationOverlay(
            key: ValueKey('pr-sum-${_prCelebration!.dedupKey}'),
            payload: _prCelebration!,
            onDismissed: () {
              if (mounted) setState(() => _prCelebration = null);
            },
          ),
      ],
    );
  }
}

class _TimeStampChip extends StatelessWidget {
  const _TimeStampChip({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: highlight ? scheme.primary : scheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text('$label ', style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: AppTypography.metric(
            context,
            size: 12,
          ).copyWith(color: highlight ? scheme.primary : scheme.onSurface),
        ),
      ],
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.accentHighlight = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool accentHighlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      borderColor: accentHighlight
          ? scheme.primary.withValues(alpha: 0.45)
          : null,
      backgroundColor: accentHighlight
          ? scheme.primaryContainer.withValues(alpha: 0.5)
          : null,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentHighlight
                  ? scheme.primary.withValues(alpha: 0.20)
                  : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              icon,
              size: 18,
              color: accentHighlight ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.metric(context, size: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineComparisonCard extends StatelessWidget {
  const _RoutineComparisonCard({
    required this.current,
    required this.previous,
    required this.weightUnit,
  });

  final WorkoutSummaryResult current;
  final RoutineSessionComparison previous;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prevDate = DateFormat.yMMMd().format(
      DateTime.fromMillisecondsSinceEpoch(
        previous.previousStartedAtMs,
        isUtc: true,
      ).toLocal(),
    );
    final currVol = UnitConverter.gramsToWeight(
      current.totalVolumeGramReps,
      weightUnit,
    ).round();
    final prevVol = UnitConverter.gramsToWeight(
      previous.previousTotalVolumeGramReps,
      weightUnit,
    ).round();
    final volDiff = currVol - prevVol;
    final setsDiff = current.completedSetCount - previous.previousCompletedSets;
    final repsDiff = current.totalReps - previous.previousTotalReps;
    final durDiff = current.durationSeconds - previous.previousDurationSeconds;

    String signed(int v, [String suffix = '']) =>
        v >= 0 ? '+$v$suffix' : '$v$suffix';

    return AppCard(
      borderColor: theme.colorScheme.primary.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  Icons.compare_arrows,
                  color: theme.colorScheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${previous.previousWorkoutName} ($prevDate)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _DeltaMetric(
                  label: 'Volume',
                  value: signed(volDiff, ' ${weightUnit.label}'),
                  positive: volDiff >= 0,
                ),
              ),
              Expanded(
                child: _DeltaMetric(
                  label: 'Sets',
                  value: signed(setsDiff),
                  positive: setsDiff >= 0,
                ),
              ),
              Expanded(
                child: _DeltaMetric(
                  label: 'Reps',
                  value: signed(repsDiff),
                  positive: repsDiff >= 0,
                ),
              ),
              Expanded(
                child: _DeltaMetric(
                  label: 'Duration',
                  value:
                      '${durDiff >= 0 ? '+' : '-'}${UnitConverter.formatDuration(durDiff.abs())}',
                  positive: durDiff <= 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeltaMetric extends StatelessWidget {
  const _DeltaMetric({
    required this.label,
    required this.value,
    required this.positive,
  });

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final c = positive ? AppColors.success : AppColors.warning;
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              Icon(
                positive ? Icons.trending_up : Icons.trending_down,
                size: 12,
                color: c,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 12).copyWith(color: c),
          ),
        ],
      ),
    );
  }
}

class _ExerciseSummaryCard extends StatelessWidget {
  const _ExerciseSummaryCard({
    required this.index,
    required this.ex,
    required this.maxSessionExVol,
    required this.weightUnit,
    required this.onTap,
  });

  final int index;
  final ExerciseSummaryLine ex;
  final int maxSessionExVol;
  final WeightUnit weightUnit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDurationEx =
        ex.exerciseType == ExerciseType.duration ||
        ex.resistanceMode == ResistanceCalculationMode.isometricDuration;
    final durTotal = ex.totalDurationSeconds > 0
        ? ex.totalDurationSeconds
        : ex.isometricDurationSeconds;
    final vol = isDurationEx
        ? 0
        : UnitConverter.gramsToWeight(
            ex.totalVolumeGramReps,
            weightUnit,
          ).round();
    final volRatio = (!isDurationEx && maxSessionExVol > 0)
        ? (ex.totalVolumeGramReps / maxSessionExVol).clamp(0.0, 1.0)
        : 0.0;
    final bestLabel = isDurationEx
        ? (ex.bestDurationSeconds != null && ex.bestDurationSeconds! > 0
              ? 'Longest: ${UnitConverter.formatDuration(ex.bestDurationSeconds!)}'
              : null)
        : (ex.bestWeightGrams != null && ex.bestWeightGrams! > 0 && ex.bestSetReps != null
              ? 'Best: ${UnitConverter.formatWeight(ex.bestWeightGrams!, weightUnit, includeUnit: false)} × ${ex.bestSetReps} ${weightUnit.label}'
              : (ex.bestSetReps != null && ex.bestSetReps! > 0
                    ? 'Best: ${ex.bestSetReps} reps'
                    : null));

    int? volDelta;
    if (!isDurationEx &&
        ex.previousVolumeGramReps != null &&
        ex.previousVolumeGramReps! > 0) {
      volDelta =
          vol -
          UnitConverter.gramsToWeight(
            ex.previousVolumeGramReps!,
            weightUnit,
          ).round();
    }

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: Text(
                  '$index',
                  style: AppTypography.metric(
                    context,
                    size: 11,
                  ).copyWith(color: scheme.primary),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  ex.exerciseName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (isDurationEx && durTotal > 0)
                Text(
                  UnitConverter.formatDuration(durTotal),
                  style: AppTypography.metric(
                    context,
                    size: 14,
                  ).copyWith(color: scheme.primary),
                )
              else if (vol > 0)
                Text(
                  '$vol ${weightUnit.label}',
                  style: AppTypography.metric(
                    context,
                    size: 14,
                  ).copyWith(color: scheme.primary),
                ),
              const SizedBox(width: 6),
              Icon(Icons.show_chart_rounded, size: 18, color: scheme.primary),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (ex.primaryMuscleName.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    ex.primaryMuscleName,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              Text(
                isDurationEx
                    ? '${ex.completedSets} sets • ${UnitConverter.formatDuration(durTotal)} (${durTotal}s total)'
                    : '${ex.completedSets} sets • ${ex.totalReps} reps',
                style: theme.textTheme.bodySmall,
              ),
              if (bestLabel != null)
                Text(
                  '• $bestLabel',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (vol > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: volRatio,
                minHeight: 5,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ],
          if (volDelta != null) ...[
            const SizedBox(height: 4),
            Text(
              'Vs last routine: ${volDelta >= 0 ? '+$volDelta' : '$volDelta'} ${weightUnit.label}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: volDelta >= 0 ? AppColors.success : AppColors.warning,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
