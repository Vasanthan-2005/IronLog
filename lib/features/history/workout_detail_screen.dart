import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/history/make_routine_dialog.dart';

final workoutDetailProvider =
    FutureProvider.family<WorkoutDetailEntity, String>((ref, id) {
      return ref.watch(workoutRepositoryProvider).getWorkoutDetail(id);
    });

final workoutDetailSummaryProvider =
    FutureProvider.family<WorkoutSummaryResult, String>((ref, id) {
      return ref.watch(workoutRepositoryProvider).getWorkoutSummary(id);
    });

class WorkoutDetailScreen extends ConsumerWidget {
  const WorkoutDetailScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(workoutDetailProvider(workoutId));
    final summaryAsync = ref.watch(workoutDetailSummaryProvider(workoutId));
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final profile = ref.watch(userProfileProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final bodyModel =
        profile?.gender.dbValue ?? settings?.bodyModel.dbValue ?? 'male';
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return detailAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(message: e.toString()),
      ),
      data: (detail) {
        final w = detail.workout;
        final summary = summaryAsync.asData?.value;
        final startLocal = DateTime.fromMillisecondsSinceEpoch(
          w.startedAtMs,
          isUtc: true,
        ).toLocal();
        final endLocal = DateTime.fromMillisecondsSinceEpoch(
          w.endedAtMs ?? (w.startedAtMs + w.durationSeconds * 1000),
          isUtc: true,
        ).toLocal();

        final calcSummary = detail.calculateSummary(
          overrideBodyweightGrams: profile?.currentWeightGrams,
        );
        final volGramReps = detail.effectiveTotalVolumeGramReps(
          overrideBodyweightGrams: profile?.currentWeightGrams,
        );
        final vol = UnitConverter.gramsToWeight(
          volGramReps,
          weightUnit,
        ).round();
        final estEffVol = UnitConverter.gramsToWeight(
          calcSummary.estimatedEffectiveVolumeGramReps,
          weightUnit,
        ).round();
        final isoSeconds = calcSummary.totalDurationVolumeSeconds > 0
            ? calcSummary.totalDurationVolumeSeconds
            : calcSummary.isometricDurationSeconds;
        final totalReps = summary?.totalReps ??
            detail.exercises.fold<int>(
              0,
              (sum, ex) =>
                  sum +
                  ex.sets
                      .where((s) => s.isCompleted)
                      .fold<int>(0, (rSum, s) => rSum + (s.reps ?? 0)),
            );

        final supersetOrder = <String, int>{};
        for (final ex in detail.exercises) {
          if (ex.supersetGroupId != null) {
            supersetOrder.putIfAbsent(
              ex.supersetGroupId!,
              () => supersetOrder.length,
            );
          }
        }

        final prSetIds = detail.personalRecords
            .map((p) => p.workoutSetId)
            .whereType<String>()
            .toSet();

        // Build exercise lookup aligned with summary lines so secondary muscles
        // and previous-session baselines attach to each breakdown card cleanly.
        final summaryByExId = <String, List<ExerciseSummaryLine>>{};
        if (summary != null) {
          for (final line in summary.exercises) {
            summaryByExId.putIfAbsent(line.exerciseId, () => []).add(line);
          }
        }

        final anatomyProfile = summary?.anatomyProfile ??
            AnatomyCatalog.buildWorkoutProfile([
              for (final ex in detail.exercises)
                AnatomyExerciseInput(
                  exerciseId: ex.exerciseId,
                  exerciseName: ex.exerciseName,
                  equipment: ex.equipment,
                  primaryMuscleSlug: ex.primaryMuscleSlug ?? 'other',
                  completedSets:
                      ex.sets.where((s) => s.isCompleted).length,
                  totalVolumeGramReps:
                      calcSummary
                          .exerciseSummaries[ex.id]
                          ?.combinedDisplayVolumeGramReps ??
                      0,
                ),
            ]);

        final muscleIntensity = summary?.muscleIntensity ??
            anatomyProfile.parentScores;
        final muscleSetCounts = summary?.muscleSetCounts ??
            anatomyProfile.parentSetCounts;
        final summaryExercises = summary?.exercises ??
            [
              for (final ex in detail.exercises)
                ExerciseSummaryLine(
                  exerciseId: ex.exerciseId,
                  exerciseName: ex.exerciseName,
                  exerciseType: ex.exerciseType,
                  completedSets: ex.sets.where((s) => s.isCompleted).length,
                  totalReps: ex.sets
                      .where((s) => s.isCompleted)
                      .fold<int>(0, (sSum, s) => sSum + (s.reps ?? 0)),
                  totalVolumeGramReps:
                      calcSummary
                          .exerciseSummaries[ex.id]
                          ?.combinedDisplayVolumeGramReps ??
                      0,
                  primaryMuscleSlug: ex.primaryMuscleSlug ?? '',
                  equipment: ex.equipment,
                ),
            ];

        AnatomyMuscleStats? historicalMuscleStats(
          String subKey,
          String parentSlug,
        ) {
          final contribs = anatomyProfile.contributionsBySubKey[subKey];
          if (contribs == null || contribs.isEmpty) {
            return null;
          }
          var pSets = 0;
          var sSets = 0;
          var volGramReps = 0;
          final exIds = <String>{};
          for (final c in contribs) {
            exIds.add(c.exerciseId);
            if (c.role == MuscleInvolvementRole.primary) {
              pSets += c.sets;
              volGramReps += c.volumeGramReps;
            } else {
              sSets += c.sets;
              volGramReps += c.volumeGramReps ~/ 2;
            }
          }
          return AnatomyMuscleStats(
            exerciseCount: exIds.length,
            totalSets: pSets + sSets,
            totalVolumeGramReps: volGramReps,
            sessionFrequency: 1,
            primarySets: pSets,
            secondarySets: sSets,
            lastTrainedMs: w.startedAtMs,
          );
        }

        final routineComp = summary?.previousSameRoutine;

        return Scaffold(
          appBar: AppBar(
            title: Text(w.name),
            actions: [
              IconButton(
                tooltip: 'Make Routine',
                icon: const Icon(Icons.playlist_add_rounded),
                onPressed: () => showMakeRoutineFromWorkoutDialog(
                  context,
                  ref,
                  workoutId: workoutId,
                  defaultName: w.name,
                  workoutNotes: w.notes,
                ),
              ),
              IconButton(
                tooltip: 'Edit Workout',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  await context.push('/history/$workoutId/edit');
                  ref.invalidate(workoutDetailProvider(workoutId));
                  ref.invalidate(workoutDetailSummaryProvider(workoutId));
                },
              ),
              PopupMenuButton<String>(
                onSelected: (action) async {
                  final repo = ref.read(workoutRepositoryProvider);
                  switch (action) {
                    case 'make_routine':
                      await showMakeRoutineFromWorkoutDialog(
                        context,
                        ref,
                        workoutId: workoutId,
                        defaultName: w.name,
                        workoutNotes: w.notes,
                      );
                    case 'start_again':
                      if (activeWorkout != null) {
                        unawaited(context.push('/workout/active'));
                        return;
                      }
                      await repo.startFromPreviousWorkout(workoutId);
                      if (!context.mounted) return;
                      unawaited(context.push('/workout/active'));
                    case 'duplicate':
                      final dup = await repo.duplicateCompletedWorkout(
                        workoutId,
                      );
                      if (!context.mounted) return;
                      await context.push('/history/${dup.id}');
                    case 'delete':
                      final ok = await AppDialog.confirm(
                        context: context,
                        title: 'Delete Workout?',
                        message:
                            'This deletes the workout and recalculates affected personal records.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (ok) {
                        await repo.deleteCompletedWorkout(workoutId);
                        if (context.mounted) Navigator.of(context).pop();
                      }
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'make_routine',
                    child: Text('Make Routine (Add to Split)'),
                  ),
                  const PopupMenuItem(
                    value: 'start_again',
                    child: Text('Start Workout From This'),
                  ),
                  const PopupMenuItem(
                    value: 'duplicate',
                    child: Text('Duplicate in History'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete Workout',
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // 1. Hero Session Overview Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    gradient: LinearGradient(
                      colors: [
                        scheme.primaryContainer.withValues(alpha: 0.7),
                        scheme.surfaceContainerHighest,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 14,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    summary != null
                                        ? 'Session #${summary.totalSessionsCompleted}'
                                        : 'Completed Session',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${DateFormat.jm().format(startLocal)} – ${DateFormat.jm().format(endLocal)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFeatures: AppTypography.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        w.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (w.warmupMinutes > 0 || w.cooldownMinutes > 0) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (w.warmupMinutes > 0)
                              AppChip(
                                label: 'Warm-Up ${w.warmupMinutes} min',
                                selected: true,
                              ),
                            if (w.cooldownMinutes > 0)
                              AppChip(
                                label: 'Cool-Down ${w.cooldownMinutes} min',
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        DateFormat.yMMMMEEEEd().format(startLocal),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _HeroStatPill(
                            icon: Icons.timer_outlined,
                            label: 'Duration',
                            value: UnitConverter.formatDuration(
                              w.durationSeconds,
                            ),
                          ),
                          _HeroStatPill(
                            icon: Icons.fitness_center,
                            label: 'Volume',
                            value: '$vol ${weightUnit.label}',
                          ),
                          if (estEffVol > 0 && estEffVol != vol)
                            _HeroStatPill(
                              icon: Icons.bolt_rounded,
                              label: 'Est. Effective',
                              value: '$estEffVol ${weightUnit.label}',
                            ),
                          if (isoSeconds > 0)
                            _HeroStatPill(
                              icon: Icons.hourglass_bottom_rounded,
                              label: 'Isometric Hold',
                              value: UnitConverter.formatDuration(isoSeconds),
                            ),
                          _HeroStatPill(
                            icon: Icons.check_circle_outline,
                            label: 'Completed Sets',
                            value: '${detail.completedSetCount}',
                          ),
                          _HeroStatPill(
                            icon: Icons.repeat_rounded,
                            label: 'Total Reps',
                            value: '$totalReps',
                          ),
                          _HeroStatPill(
                            icon: Icons.list_alt_rounded,
                            label: 'Exercises',
                            value: '${detail.exercises.length}',
                          ),
                        ],
                      ),
                      if (w.notes.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: scheme.surface.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.notes_rounded,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  w.notes,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 2. Personal Records Showcase
                if (detail.personalRecords.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    borderColor: AppColors.gold,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.emoji_events,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                '${detail.personalRecords.length} Personal Record${detail.personalRecords.length == 1 ? '' : 's'} Achieved',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: detail.personalRecords.map((pr) {
                            final prLabel = _formatPrValue(
                              pr,
                              weightUnit,
                              distanceUnit,
                            );
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                border: Border.all(
                                  color: AppColors.gold.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if ((pr.exerciseName ?? '').isNotEmpty)
                                    Text(
                                      pr.exerciseName!,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  Text(
                                    '${pr.recordType.label}: $prLabel',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.gold,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],

                // 3. Same-Routine Historical Comparison
                if (routineComp != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _HistoricalRoutineComparisonCard(
                    currentDurationSec: w.durationSeconds,
                    currentVolumeGramReps: volGramReps,
                    currentSets: detail.completedSetCount,
                    previous: routineComp,
                    weightUnit: weightUnit,
                  ),
                ],

                // 4. Historical 3D Muscular Anatomy (strictly this session)
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(
                  title: 'Muscles Worked in This Session',
                  actionLabel: '360° Inspect',
                  onAction: () => showRotatable3DMuscleModal(
                    context,
                    muscleIntensity: muscleIntensity,
                    muscleSetCounts: muscleSetCounts,
                    exercises: summaryExercises,
                    weightUnit: weightUnit,
                    bodyModel: bodyModel,
                    anatomyProfile: anatomyProfile,
                    statsLookup: historicalMuscleStats,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
                      AnatomicalBodyMap(
                        bodyModel: bodyModel,
                        profile: anatomyProfile,
                        muscleIntensity: muscleIntensity,
                        muscleSetCounts: muscleSetCounts,
                        weightUnit: weightUnit,
                        statsLookup: historicalMuscleStats,
                        height: 340,
                        onOpen3DViewModal: (slug, viewPreset) =>
                            showRotatable3DMuscleModal(
                              context,
                              muscleIntensity: muscleIntensity,
                              muscleSetCounts: muscleSetCounts,
                              exercises: summaryExercises,
                              weightUnit: weightUnit,
                              bodyModel: bodyModel,
                              anatomyProfile: anatomyProfile,
                              initialSelectedSlug: slug,
                              initialViewPreset: viewPreset,
                              statsLookup: historicalMuscleStats,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        anatomyProfile.subMuscleScores.isEmpty
                            ? 'Complete sets in this session to highlight worked muscles'
                            : 'Computed strictly from this workout • Tap any muscle to inspect sets & volume',
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                // 5. Exercise Breakdown Cards
                const SizedBox(height: AppSpacing.lg),
                AppSectionHeader(
                  title: 'Exercise Breakdown (${detail.exercises.length})',
                ),
                const SizedBox(height: AppSpacing.xs),
                ...detail.exercises.map((ex) {
                  final ssIdx = ex.supersetGroupId == null
                      ? null
                      : supersetOrder[ex.supersetGroupId!];
                  final ssColor = ssIdx == null
                      ? null
                      : AppColors.supersetColors[ssIdx %
                            AppColors.supersetColors.length];
                  final summaryBucket = summaryByExId[ex.exerciseId];
                  final summaryLine =
                      (summaryBucket != null && summaryBucket.isNotEmpty)
                      ? summaryBucket.removeAt(0)
                      : null;

                  final exCompletedSets = ex.sets
                      .where((s) => s.isCompleted)
                      .toList();
                  final exCalc = calcSummary.exerciseSummaries[ex.id];
                  final isDurationEx = ex.calculationProfile.isDurationBased;
                  final exVolGramReps = isDurationEx
                      ? 0
                      : (exCalc?.combinedDisplayVolumeGramReps ??
                            summaryLine?.totalVolumeGramReps ??
                            0);
                  final exTotalDurSec = isDurationEx
                      ? exCompletedSets.fold<int>(
                          0,
                          (sum, s) => sum + (s.durationSeconds ?? 0),
                        )
                      : 0;
                  final exBestDurSec = isDurationEx
                      ? exCompletedSets
                            .map((s) => s.durationSeconds ?? 0)
                            .fold<int>(0, (a, b) => a > b ? a : b)
                      : 0;
                  final exTotalReps = exCompletedSets.fold<int>(
                    0,
                    (sum, s) => sum + (s.reps ?? 0),
                  );
                  final exVolDisplay = UnitConverter.gramsToWeight(
                    exVolGramReps,
                    weightUnit,
                  ).round();

                  int? bestWeight = summaryLine?.bestWeightGrams;
                  int? bestReps = summaryLine?.bestSetReps;
                  if (bestWeight == null &&
                      !isDurationEx &&
                      exCompletedSets.isNotEmpty) {
                    for (final s in exCompletedSets) {
                      if ((s.weightGrams ?? 0) > (bestWeight ?? -1)) {
                        bestWeight = s.weightGrams;
                        bestReps = s.reps;
                      } else if ((s.reps ?? 0) > (bestReps ?? -1)) {
                        bestReps = s.reps;
                      }
                    }
                  }

                  final prevVol = summaryLine?.previousVolumeGramReps ??
                      ex.previousSessionVolumeGramReps;
                  final volDeltaGrams =
                      (prevVol > 0 && exVolGramReps > 0)
                      ? (exVolGramReps - prevVol)
                      : null;

                  final primaryLabel = _muscleDisplayName(
                    summaryLine?.primaryMuscleSlug.isNotEmpty == true
                        ? summaryLine!.primaryMuscleSlug
                        : (ex.primaryMuscleSlug ?? ''),
                  );
                  final secondaryLabels = [
                    for (final s
                        in (summaryLine?.secondaryMuscleSlugs ??
                            const <String>[]))
                      if (s.isNotEmpty &&
                          s != (ex.primaryMuscleSlug ?? ''))
                        _muscleDisplayName(s),
                  ];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      borderColor: ssColor,
                      onTap: () => context.push('/exercises/${ex.exerciseId}'),
                      onLongPress: () =>
                          context.push('/exercises/${ex.exerciseId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ExerciseIllustration(
                                equipment: ex.equipment,
                                exerciseType: ex.exerciseType,
                                muscleSlug: ex.primaryMuscleSlug,
                                exerciseId: ex.exerciseId,
                                size: 48,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ex.exerciseName,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        if (primaryLabel.isNotEmpty)
                                          _SmallMuscleBadge(
                                            label: primaryLabel,
                                            isPrimary: true,
                                          ),
                                        for (final sec in secondaryLabels.take(2))
                                          _SmallMuscleBadge(
                                            label: sec,
                                            isPrimary: false,
                                          ),
                                        if (ssColor != null)
                                          AppChip(
                                            label: 'Superset ${ssIdx! + 1}',
                                            selected: true,
                                            accentColor: ssColor,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Progress Trend',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.show_chart_rounded,
                                  size: 22,
                                  color: scheme.primary,
                                ),
                                onPressed: () => showActivityProgressSheet(
                                  context,
                                  exerciseId: ex.exerciseId,
                                  exerciseName: ex.exerciseName,
                                  exerciseType: ex.exerciseType,
                                  workoutId: w.id,
                                  weightUnit: weightUnit,
                                  distanceUnit: distanceUnit,
                                  primaryMuscleName: primaryLabel,
                                  currentBestWeightGrams: bestWeight,
                                  currentVolumeGramReps: exVolGramReps,
                                  currentReps: exTotalReps,
                                  currentDurationSeconds: exTotalDurSec,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: 4,
                            children: [
                              if (isDurationEx && exTotalDurSec > 0) ...[
                                Text(
                                  'Duration: ${UnitConverter.formatDuration(exTotalDurSec)} (${exTotalDurSec}s)',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                  ),
                                ),
                                if (exBestDurSec > 0)
                                  Text(
                                    'Longest Set: ${UnitConverter.formatDuration(exBestDurSec)}',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontFeatures: AppTypography.tabular,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ] else if (exVolGramReps > 0) ...[
                                Text(
                                  'Volume: $exVolDisplay ${weightUnit.label}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                  ),
                                ),
                                if (exTotalReps > 0)
                                  Text(
                                    '$exTotalReps reps',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontFeatures: AppTypography.tabular,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ] else if (exTotalReps > 0)
                                Text(
                                  'Total Reps: $exTotalReps',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                  ),
                                ),
                              if (!isDurationEx &&
                                  bestWeight != null &&
                                  bestWeight > 0)
                                Text(
                                  'Best Set: ${UnitConverter.formatWeight(bestWeight, weightUnit)}${bestReps != null ? ' × $bestReps' : ''}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              else if (!isDurationEx &&
                                  bestReps != null &&
                                  bestReps > 0)
                                Text(
                                  'Best Set: $bestReps reps',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontFeatures: AppTypography.tabular,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              if (volDeltaGrams != null)
                                Text(
                                  _formatVolumeDelta(
                                    volDeltaGrams,
                                    weightUnit,
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: volDeltaGrams >= 0
                                        ? AppColors.success
                                        : scheme.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),

                          if (ex.notes.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(ex.notes, style: theme.textTheme.bodySmall),
                          ],

                          const SizedBox(height: AppSpacing.xs),
                          const Divider(height: 12),
                          ...ex.sets.asMap().entries.map((entry) {
                            final idx = entry.key + 1;
                            final s = entry.value;
                            final isSetPr = prSetIds.contains(s.id);
                            final parts = <String>[];
                            if (s.weightGrams != null) {
                              parts.add(
                                UnitConverter.formatWeight(
                                  s.weightGrams!,
                                  weightUnit,
                                ),
                              );
                            }
                            if (s.reps != null) parts.add('${s.reps} reps');
                            if (s.durationSeconds != null) {
                              parts.add(
                                UnitConverter.formatDuration(
                                  s.durationSeconds!,
                                ),
                              );
                            }
                            if (s.distanceMm != null) {
                              parts.add(
                                UnitConverter.formatDistance(
                                  s.distanceMm!,
                                  distanceUnit,
                                ),
                              );
                            }
                            final badge = s.setType.shortBadge.isNotEmpty
                                ? ' (${s.setType.shortBadge})'
                                : '';
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Icon(
                                    s.isCompleted
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    size: 16,
                                    color: s.isCompleted
                                        ? AppColors.success
                                        : scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Set $idx$badge: ${parts.join(' × ')}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontFeatures: AppTypography.tabular,
                                        fontWeight: s.isCompleted
                                            ? FontWeight.w500
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  if (isSetPr)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.gold.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.emoji_events,
                                            size: 12,
                                            color: AppColors.gold,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'PR',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color: AppColors.gold,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  String _muscleDisplayName(String slug) {
    if (slug.isEmpty) return '';
    final subs = AnatomyCatalog.subMusclesForParent(slug);
    if (subs.isNotEmpty) return subs.first.parentName;
    final norm = AnatomyCatalog.normalizeParentSlug(slug);
    return norm[0].toUpperCase() + norm.substring(1);
  }

  String _formatVolumeDelta(int deltaGramReps, WeightUnit unit) {
    final absDisplay = UnitConverter.gramsToWeight(
      deltaGramReps.abs(),
      unit,
    ).round();
    final sign = deltaGramReps >= 0 ? '+' : '-';
    return '$sign$absDisplay ${unit.label} vs prev';
  }

  String _formatPrValue(
    PersonalRecordEntity pr,
    WeightUnit weightUnit,
    DistanceUnit distanceUnit,
  ) {
    return switch (pr.recordType) {
      PersonalRecordType.heaviestWeight ||
      PersonalRecordType.estimated1Rm =>
        '${UnitConverter.formatWeight(pr.valuePrimary, weightUnit)}${pr.valueSecondary != null ? ' × ${pr.valueSecondary}' : ''}',
      PersonalRecordType.bestReps => '${pr.valuePrimary} reps',
      PersonalRecordType.bestSetVolume ||
      PersonalRecordType.bestWorkoutVolume =>
        '${UnitConverter.gramsToWeight(pr.valuePrimary, weightUnit).round()} ${weightUnit.label}',
      PersonalRecordType.longestDuration =>
        UnitConverter.formatDuration(pr.valuePrimary),
      PersonalRecordType.greatestDistance =>
        UnitConverter.formatDistance(pr.valuePrimary, distanceUnit),
    };
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: scheme.primary),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(value, style: AppTypography.metric(context, size: 15)),
        ],
      ),
    );
  }
}

class _SmallMuscleBadge extends StatelessWidget {
  const _SmallMuscleBadge({required this.label, required this.isPrimary});

  final String label;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isPrimary
            ? scheme.primary.withValues(alpha: 0.14)
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isPrimary ? label : 'Sec: $label',
        style: theme.textTheme.labelSmall?.copyWith(
          color: isPrimary ? scheme.primary : scheme.onSurfaceVariant,
          fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _HistoricalRoutineComparisonCard extends StatelessWidget {
  const _HistoricalRoutineComparisonCard({
    required this.currentDurationSec,
    required this.currentVolumeGramReps,
    required this.currentSets,
    required this.previous,
    required this.weightUnit,
  });

  final int currentDurationSec;
  final int currentVolumeGramReps;
  final int currentSets;
  final RoutineSessionComparison previous;
  final WeightUnit weightUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prevDate = DateTime.fromMillisecondsSinceEpoch(
      previous.previousStartedAtMs,
      isUtc: true,
    ).toLocal();
    final volDelta = currentVolumeGramReps - previous.previousTotalVolumeGramReps;
    final volPct = previous.previousTotalVolumeGramReps > 0
        ? (volDelta * 100 / previous.previousTotalVolumeGramReps)
        : 0.0;
    final setDelta = currentSets - previous.previousCompletedSets;
    final durDeltaMin = ((currentDurationSec - previous.previousDurationSeconds) /
            60)
        .round();
    final volDeltaDisplay = UnitConverter.gramsToWeight(
      volDelta.abs(),
      weightUnit,
    ).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.compare_arrows_rounded, color: scheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Compared to Previous ${previous.previousWorkoutName}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                DateFormat.MMMd().format(prevDate),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _CompMetric(
                  label: 'Volume',
                  value:
                      '${volDelta >= 0 ? '+' : '-'}$volDeltaDisplay ${weightUnit.label}',
                  sub: previous.previousTotalVolumeGramReps > 0
                      ? '${volPct >= 0 ? '+' : ''}${volPct.toStringAsFixed(1)}%'
                      : null,
                  positive: volDelta >= 0,
                ),
              ),
              Expanded(
                child: _CompMetric(
                  label: 'Sets',
                  value: '${setDelta >= 0 ? '+' : ''}$setDelta sets',
                  sub: 'Prev ${previous.previousCompletedSets}',
                  positive: setDelta >= 0,
                ),
              ),
              Expanded(
                child: _CompMetric(
                  label: 'Duration',
                  value:
                      '${durDeltaMin >= 0 ? '+' : ''}${math.max(-999, durDeltaMin)} min',
                  sub: UnitConverter.formatDuration(
                    previous.previousDurationSeconds,
                  ),
                  positive: durDeltaMin <= 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompMetric extends StatelessWidget {
  const _CompMetric({
    required this.label,
    required this.value,
    required this.positive,
    this.sub,
  });

  final String label;
  final String value;
  final bool positive;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = positive ? AppColors.success : theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        Text(
          value,
          style: AppTypography.metric(context, size: 14).copyWith(color: color),
        ),
        if (sub != null)
          Text(
            sub!,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
