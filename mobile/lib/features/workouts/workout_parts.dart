import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';

// What the page of a finished workout and the page right after finishing have in common.

/// Time, volume, sets and reps, compared with the last workout of the same routine.
class WorkoutFacts extends ConsumerWidget {
  const WorkoutFacts(this.summary, {super.key});

  final WorkoutSummaryResult summary;

  static double? _change(int now, int before) => before <= 0 ? null : (now - before) * 100 / before;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final units = ref.watch(trainingUnitsProvider);
    final before = summary.previousSameRoutine;
    final holdSeconds = summary.totalDurationVolumeSeconds > 0
        ? summary.totalDurationVolumeSeconds
        : summary.isometricDurationSeconds;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatGrid(
            tiles: [
              StatTile(
                label: 'Duration',
                value: UnitConverter.formatDuration(summary.durationSeconds),
                change: before == null ? null : _change(summary.durationSeconds, before.previousDurationSeconds),
                isNeutral: true,
              ),
              StatTile(
                label: 'Volume',
                value: formatVolume(summary.totalVolumeGramReps, units.weight),
                change: before == null
                    ? null
                    : _change(summary.totalVolumeGramReps, before.previousTotalVolumeGramReps),
              ),
              StatTile(
                label: 'Sets',
                value: formatCount(summary.completedSetCount),
                change: before == null ? null : _change(summary.completedSetCount, before.previousCompletedSets),
              ),
              StatTile(
                label: 'Reps',
                value: formatCount(summary.totalReps),
                change: before == null ? null : _change(summary.totalReps, before.previousTotalReps),
              ),
              if (holdSeconds > 0) ...[
                StatTile(label: 'Hold Time', value: formatHold(holdSeconds)),
                StatTile(label: 'Exercises', value: '${summary.exerciseCount}'),
              ],
            ],
          ),
          if (before != null) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(
                'Compared with ${before.previousWorkoutName} on '
                '${formatDay(DateTime.fromMillisecondsSinceEpoch(before.previousStartedAtMs))}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          if (summary.hasUnresolvedBodyweight) ...[
            const Divider(),
            InkWell(
              onTap: () => unawaited(context.push('/profile-setup')),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(
                  'Add your weight to your profile to count bodyweight exercises in the volume.',
                  style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.primary),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The records of a workout, one row for each exercise.
class WorkoutRecords extends ConsumerWidget {
  const WorkoutRecords(this.records, {super.key});

  final List<PersonalRecordEntity> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(trainingUnitsProvider);
    return AppGroup(
      title: records.length == 1 ? 'New Personal Record' : '${records.length} New Personal Records',
      children: [
        for (final MapEntry(key: exerciseId, value: ofExercise) in groupBy(records, (r) => r.exerciseId).entries)
          AppRow(
            icon: Icons.emoji_events_rounded,
            iconColor: AppColors.gold,
            title: ofExercise.first.exerciseName ?? 'Exercise',
            subtitle: [
              for (final record in ofExercise)
                '${record.recordType.label}: ${recordText(record.recordType, record.valuePrimary, units)}',
            ].join('\n'),
            onTap: () => context.push('/exercises/$exerciseId'),
          ),
      ],
    );
  }
}

/// The muscles that were trained, on the body.
class WorkoutMuscles extends ConsumerWidget {
  const WorkoutMuscles(this.summary, {super.key});

  final WorkoutSummaryResult summary;

  AnatomyMuscleStats? _statsOf(String subKey, String parentSlug) {
    final contributions = summary.anatomyProfile.contributionsBySubKey[subKey];
    if (contributions == null || contributions.isEmpty) return null;
    var primarySets = 0, secondarySets = 0, volume = 0;
    for (final c in contributions) {
      if (c.role == MuscleInvolvementRole.primary) {
        primarySets += c.sets;
        volume += c.volumeGramReps;
      } else {
        secondarySets += c.sets;
        volume += c.volumeGramReps ~/ 2;
      }
    }
    return AnatomyMuscleStats(
      exerciseCount: {for (final c in contributions) c.exerciseId}.length,
      totalSets: primarySets + secondarySets,
      totalVolumeGramReps: volume,
      sessionFrequency: 1,
      primarySets: primarySets,
      secondarySets: secondarySets,
      lastTrainedMs: summary.workout.startedAtMs,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weightUnit = ref.watch(trainingUnitsProvider).weight;
    final bodyModel =
        ref.watch(userProfileProvider.select((p) => p.value?.gender.dbValue)) ??
        ref.watch(userSettingsProvider.select((s) => s.value?.bodyModel.dbValue)) ??
        'male';
    void openIn3D([String? slug, String view = 'front']) => showRotatable3DMuscleModal(
      context,
      muscleIntensity: summary.muscleIntensity,
      muscleSetCounts: summary.muscleSetCounts,
      exercises: summary.exercises,
      weightUnit: weightUnit,
      bodyModel: bodyModel,
      anatomyProfile: summary.anatomyProfile,
      initialSelectedSlug: slug,
      initialViewPreset: view,
      statsLookup: _statsOf,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: 'Muscles Trained', actionLabel: 'View in 3D', onAction: openIn3D),
        const SizedBox(height: AppSpacing.xs),
        AppCard(
          child: AnatomicalBodyMap(
            bodyModel: bodyModel,
            profile: summary.anatomyProfile,
            muscleIntensity: summary.muscleIntensity,
            muscleSetCounts: summary.muscleSetCounts,
            weightUnit: weightUnit,
            statsLookup: _statsOf,
            height: 340,
            onOpen3DViewModal: openIn3D,
          ),
        ),
      ],
    );
  }
}
