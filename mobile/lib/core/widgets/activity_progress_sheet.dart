import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/analytics_line_chart.dart';
import 'package:ironlog/core/widgets/app_button.dart';
import 'package:ironlog/core/widgets/app_feedback.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/core/widgets/exercise_illustration.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Opens a bottom sheet showing the exercise's past-vs-current line chart
/// progression and completed sets for [workoutId].
Future<void> showActivityProgressSheet(
  BuildContext context, {
  required String exerciseId,
  required String exerciseName,
  required ExerciseType exerciseType,
  required String workoutId,
  required WeightUnit weightUnit,
  required DistanceUnit distanceUnit,
  String primaryMuscleName = '',
  int? currentBestWeightGrams,
  int? currentVolumeGramReps,
  int currentReps = 0,
  int? currentDurationSeconds,
}) {
  return AppBottomSheet.show<void>(
    context: context,
    title: exerciseName,
    builder: (ctx) => _ActivityProgressSheetBody(
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      exerciseType: exerciseType,
      workoutId: workoutId,
      weightUnit: weightUnit,
      distanceUnit: distanceUnit,
      primaryMuscleName: primaryMuscleName,
      currentBestWeightGrams: currentBestWeightGrams,
      currentVolumeGramReps: currentVolumeGramReps,
      currentReps: currentReps,
      currentDurationSeconds: currentDurationSeconds,
    ),
  );
}

enum _TrendMetric {
  heaviestWeight('Heaviest Weight'),
  sessionVolume('Session Volume'),
  oneRepMax('Est. 1RM'),
  totalReps('Total Reps'),
  mostRepsSet('Best Set Reps'),
  longestDuration('Best Time'),
  totalDuration('Total Time'),
  greatestDistance('Distance');

  const _TrendMetric(this.label);
  final String label;
}

class _ChartPoint {
  const _ChartPoint({
    required this.date,
    required this.value,
    required this.formatted,
    required this.workoutName,
    required this.isCurrent,
  });

  final DateTime date;
  final double value;
  final String formatted;
  final String workoutName;
  final bool isCurrent;
}

class _ActivityProgressSheetBody extends ConsumerStatefulWidget {
  const _ActivityProgressSheetBody({
    required this.exerciseId,
    required this.exerciseName,
    required this.exerciseType,
    required this.workoutId,
    required this.weightUnit,
    required this.distanceUnit,
    required this.primaryMuscleName,
    this.currentBestWeightGrams,
    this.currentVolumeGramReps,
    this.currentReps = 0,
    this.currentDurationSeconds,
  });

  final String exerciseId;
  final String exerciseName;
  final ExerciseType exerciseType;
  final String workoutId;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final String primaryMuscleName;
  final int? currentBestWeightGrams;
  final int? currentVolumeGramReps;
  final int currentReps;
  final int? currentDurationSeconds;

  @override
  ConsumerState<_ActivityProgressSheetBody> createState() =>
      _ActivityProgressSheetBodyState();
}

class _ActivityProgressSheetBodyState
    extends ConsumerState<_ActivityProgressSheetBody> {
  late Future<ExerciseDetailEntity> _detailFuture;
  _TrendMetric? _selectedMetric;

  @override
  void initState() {
    super.initState();
    _detailFuture = ref
        .read(exerciseRepositoryProvider)
        .getExerciseDetail(widget.exerciseId);
  }

  List<_TrendMetric> _metricsFor(ExerciseType type) {
    return switch (type) {
      ExerciseType.weightedReps => const [
        _TrendMetric.heaviestWeight,
        _TrendMetric.sessionVolume,
        _TrendMetric.oneRepMax,
        _TrendMetric.totalReps,
      ],
      ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
        _TrendMetric.mostRepsSet,
        _TrendMetric.totalReps,
        _TrendMetric.sessionVolume,
      ],
      ExerciseType.duration => const [
        _TrendMetric.longestDuration,
        _TrendMetric.totalDuration,
      ],
      ExerciseType.distance || ExerciseType.cardio => const [
        _TrendMetric.greatestDistance,
        _TrendMetric.totalDuration,
      ],
    };
  }

  List<_ChartPoint> _buildPoints(
    ExerciseDetailEntity detail,
    _TrendMetric metric,
  ) {
    final chronological = detail.history.reversed.toList();
    final points = <_ChartPoint>[];

    for (final entry in chronological) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        entry.performedAtMs,
        isUtc: true,
      ).toLocal();
      final working = entry.sets
          .where((s) => s.setType != SetType.warmup)
          .toList();
      final sets = working.isNotEmpty ? working : entry.sets;

      double? val;
      var formatted = '—';

      switch (metric) {
        case _TrendMetric.heaviestWeight:
          final maxG = sets
              .map((s) => s.weightGrams ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxG > 0) {
            val = UnitConverter.gramsToWeight(maxG, widget.weightUnit);
            formatted = UnitConverter.formatWeight(maxG, widget.weightUnit);
          }
        case _TrendMetric.sessionVolume:
          if (entry.totalVolumeGramReps > 0) {
            val = UnitConverter.gramsToWeight(
              entry.totalVolumeGramReps,
              widget.weightUnit,
            );
            formatted = UnitConverter.formatWeight(
              entry.totalVolumeGramReps,
              widget.weightUnit,
            );
          }
        case _TrendMetric.oneRepMax:
          var best = 0;
          for (final s in sets) {
            final est = UnitConverter.calculateEstimated1RmGrams(
              exerciseType: detail.exercise.exerciseType,
              weightGrams: s.weightGrams,
              reps: s.reps,
            );
            if (est != null && est > best) best = est;
          }
          if (best > 0) {
            val = UnitConverter.gramsToWeight(best, widget.weightUnit);
            formatted = UnitConverter.formatWeight(best, widget.weightUnit);
          }
        case _TrendMetric.totalReps:
          final reps = sets.fold<int>(0, (s, e) => s + (e.reps ?? 0));
          if (reps > 0) {
            val = reps.toDouble();
            formatted = '$reps reps';
          }
        case _TrendMetric.mostRepsSet:
          final maxR = sets
              .map((s) => s.reps ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxR > 0) {
            val = maxR.toDouble();
            formatted = '$maxR reps';
          }
        case _TrendMetric.longestDuration:
          final maxD = sets
              .map((s) => s.durationSeconds ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxD > 0) {
            val = maxD.toDouble();
            formatted = UnitConverter.formatDuration(maxD);
          }
        case _TrendMetric.totalDuration:
          final totD = sets.fold<int>(
            0,
            (s, e) => s + (e.durationSeconds ?? 0),
          );
          if (totD > 0) {
            val = totD.toDouble();
            formatted = UnitConverter.formatDuration(totD);
          }
        case _TrendMetric.greatestDistance:
          final maxDist = sets
              .map((s) => s.distanceMm ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxDist > 0) {
            val = UnitConverter.mmToDistance(maxDist, widget.distanceUnit);
            formatted = UnitConverter.formatDistance(
              maxDist,
              widget.distanceUnit,
            );
          }
      }

      if (val != null) {
        points.add(
          _ChartPoint(
            date: dt,
            value: val,
            formatted: formatted,
            workoutName: entry.workoutName,
            isCurrent: entry.workoutId == widget.workoutId,
          ),
        );
      }
    }

    // Fallback current point if summary was opened in isolation before DB sync.
    if (!points.any((p) => p.isCurrent)) {
      double? fallbackVal;
      String? fallbackFormatted;
      if (metric == _TrendMetric.heaviestWeight &&
          widget.currentBestWeightGrams != null &&
          widget.currentBestWeightGrams! > 0) {
        fallbackVal = UnitConverter.gramsToWeight(
          widget.currentBestWeightGrams!,
          widget.weightUnit,
        );
        fallbackFormatted = UnitConverter.formatWeight(
          widget.currentBestWeightGrams!,
          widget.weightUnit,
        );
      } else if (metric == _TrendMetric.sessionVolume &&
          widget.currentVolumeGramReps != null &&
          widget.currentVolumeGramReps! > 0) {
        fallbackVal = UnitConverter.gramsToWeight(
          widget.currentVolumeGramReps!,
          widget.weightUnit,
        );
        fallbackFormatted = UnitConverter.formatWeight(
          widget.currentVolumeGramReps!,
          widget.weightUnit,
        );
      } else if (metric == _TrendMetric.totalReps && widget.currentReps > 0) {
        fallbackVal = widget.currentReps.toDouble();
        fallbackFormatted = '${widget.currentReps} reps';
      } else if ((metric == _TrendMetric.longestDuration ||
              metric == _TrendMetric.totalDuration) &&
          widget.currentDurationSeconds != null &&
          widget.currentDurationSeconds! > 0) {
        fallbackVal = widget.currentDurationSeconds!.toDouble();
        fallbackFormatted = UnitConverter.formatDuration(
          widget.currentDurationSeconds!,
        );
      }
      if (fallbackVal != null && fallbackFormatted != null) {
        points.add(
          _ChartPoint(
            date: DateTime.now(),
            value: fallbackVal,
            formatted: fallbackFormatted,
            workoutName: 'Current Session',
            isCurrent: true,
          ),
        );
      }
    }

    return points;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return FutureBuilder<ExerciseDetailEntity>(
      future: _detailFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: AppLoadingIndicator(),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'Unable to load exercise history right now.',
              style: theme.textTheme.bodyMedium,
            ),
          );
        }

        final detail = snapshot.data!;
        final ex = detail.exercise;
        final metrics = _metricsFor(ex.exerciseType);
        final activeMetric = metrics.contains(_selectedMetric)
            ? _selectedMetric!
            : metrics.first;
        final points = _buildPoints(detail, activeMetric);
        final currentIdx = points.lastIndexWhere((p) => p.isCurrent);
        final currentPt = currentIdx >= 0
            ? points[currentIdx]
            : (points.isNotEmpty ? points.last : null);
        final prevPt = currentIdx > 0
            ? points[currentIdx - 1]
            : (currentIdx == -1 && points.length > 1
                  ? points[points.length - 2]
                  : null);

        final currentSessionEntry = detail.history
            .where((h) => h.workoutId == widget.workoutId)
            .firstOrNull;

        String? deltaLabel;
        bool deltaPositive = true;
        if (currentPt != null && prevPt != null) {
          final diff = currentPt.value - prevPt.value;
          deltaPositive = diff >= 0;
          final absDiff = diff.abs();
          final diffText = absDiff == absDiff.roundToDouble()
              ? absDiff.round().toString()
              : absDiff.toStringAsFixed(1);
          final suffix =
              activeMetric == _TrendMetric.heaviestWeight ||
                  activeMetric == _TrendMetric.sessionVolume ||
                  activeMetric == _TrendMetric.oneRepMax
              ? ' ${widget.weightUnit.label}'
              : (activeMetric == _TrendMetric.totalReps ||
                        activeMetric == _TrendMetric.mostRepsSet
                    ? ' reps'
                    : '');
          deltaLabel = '${diff >= 0 ? '+' : '-'}$diffText$suffix vs last';
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Exercise Meta Header
              Row(
                children: [
                  ExerciseIllustration(
                    exerciseId: ex.id,
                    exerciseName: ex.name,
                    assetPath: detail.mediaAssetPath,
                    equipment: ex.equipment,
                    exerciseType: ex.exerciseType,
                    muscleSlug: ex.primaryMuscleSlug,
                    size: 46,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ex.primaryMuscleName ?? widget.primaryMuscleName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${detail.history.length} total sessions logged',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push('/exercises/${ex.id}');
                    },
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Details'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Metric Selector Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: metrics.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final m = metrics[idx];
                    return AppChip(
                      label: m.label,
                      selected: m == activeMetric,
                      onTap: () => setState(() => _selectedMetric = m),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Current vs Previous Comparison Strip
              Row(
                children: [
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      borderColor: scheme.primary.withValues(alpha: 0.45),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Current', style: theme.textTheme.labelSmall),
                          const SizedBox(height: 2),
                          Text(
                            currentPt?.formatted ?? '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metric(
                              context,
                              size: 15,
                            ).copyWith(color: scheme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Previous', style: theme.textTheme.labelSmall),
                          const SizedBox(height: 2),
                          Text(
                            prevPt?.formatted ?? 'First log',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metric(context, size: 15),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (deltaLabel != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (deltaPositive
                                  ? AppColors.success
                                  : AppColors.warning)
                              .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      deltaLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: deltaPositive
                            ? AppColors.success
                            : AppColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),

              // Past & Current Progression Line Graph
              AppCard(
                padding: const EdgeInsets.fromLTRB(10, 16, 16, 10),
                child: points.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.lg,
                        ),
                        child: Center(
                          child: Text(
                            'No numeric data recorded for ${activeMetric.label}.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${activeMetric.label} History',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.gold,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Current',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AnalyticsGridLineChart(
                            height: 195,
                            points: points
                                .map(
                                  (p) => AnalyticsChartPoint(
                                    date: p.date,
                                    value: p.value,
                                    formattedValue: p.formatted,
                                    tooltipTitle: p.workoutName,
                                    isHighlighted: p.isCurrent,
                                  ),
                                )
                                .toList(),
                          ),
                          if (points.length == 1) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Baseline session recorded — complete this exercise again to chart your trend curve.',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ],
                      ),
              ),

              if (currentSessionEntry != null &&
                  currentSessionEntry.sets.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Sets This Session', style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Column(
                    children: currentSessionEntry.sets.asMap().entries.map((e) {
                      final idx = e.key + 1;
                      final s = e.value;
                      final parts = <String>[];
                      if (s.weightGrams != null) {
                        parts.add(
                          UnitConverter.formatWeight(
                            s.weightGrams!,
                            widget.weightUnit,
                          ),
                        );
                      }
                      if (s.reps != null) parts.add('${s.reps} reps');
                      if (s.durationSeconds != null) {
                        parts.add(
                          UnitConverter.formatDuration(s.durationSeconds!),
                        );
                      }
                      if (s.distanceMm != null) {
                        parts.add(
                          UnitConverter.formatDistance(
                            s.distanceMm!,
                            widget.distanceUnit,
                          ),
                        );
                      }
                      final badge = s.setType.shortBadge.isNotEmpty
                          ? ' (${s.setType.shortBadge})'
                          : '';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Text(
                              'Set $idx$badge',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                parts.join(' × '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: AppTypography.metric(context, size: 13),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Close',
                variant: AppButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }
}
