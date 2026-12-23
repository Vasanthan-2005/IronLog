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
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';

final exerciseDetailProvider =
    FutureProvider.family<ExerciseDetailEntity, String>((ref, id) {
  ref.watch(currentUserIdProvider);
      return ref.watch(exerciseRepositoryProvider).getExerciseDetail(id);
    });

enum _ExerciseChartMetric {
  heaviestWeight('Heaviest Weight'),
  oneRepMax('One Rep Max'),
  bestSetVolume('Best Set Volume'),
  sessionVolume('Session Volume'),
  estEffectiveVolume('Est. Effective Vol.'),
  totalReps('Total Reps'),
  mostRepsSet('Most Reps (Set)'),
  sessionReps('Session Reps'),
  longestDuration('Longest Duration'),
  totalDuration('Total Duration'),
  greatestDistance('Greatest Distance');

  const _ExerciseChartMetric(this.label);
  final String label;
}

class ExerciseDetailScreen extends ConsumerStatefulWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<ExerciseDetailScreen> createState() =>
      _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends ConsumerState<ExerciseDetailScreen> {
  _ExerciseChartMetric? _selectedMetric;
  TimeFilterRange _chartRange = TimeFilterRange.oneYear;

  List<_ExerciseChartMetric> _metricsForType(ExerciseType type) {
    return switch (type) {
      ExerciseType.weightedReps => const [
        _ExerciseChartMetric.heaviestWeight,
        _ExerciseChartMetric.oneRepMax,
        _ExerciseChartMetric.bestSetVolume,
        _ExerciseChartMetric.sessionVolume,
        _ExerciseChartMetric.totalReps,
      ],
      ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
        _ExerciseChartMetric.mostRepsSet,
        _ExerciseChartMetric.sessionReps,
        _ExerciseChartMetric.estEffectiveVolume,
      ],
      ExerciseType.duration => const [
        _ExerciseChartMetric.longestDuration,
        _ExerciseChartMetric.totalDuration,
      ],
      ExerciseType.distance || ExerciseType.cardio => const [
        _ExerciseChartMetric.greatestDistance,
        _ExerciseChartMetric.totalDuration,
      ],
    };
  }

  Future<void> _addNoteDialog(BuildContext context) async {
    final controller = TextEditingController();
    var pinned = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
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
                onChanged: (v) => setDialogState(() => pinned = v ?? false),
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
            exerciseId: widget.exerciseId,
            note: controller.text.trim(),
            isPinned: pinned,
          );
      ref.invalidate(exerciseDetailProvider(widget.exerciseId));
    }
    controller.dispose();
  }

  void _showLoggingGuide(ExerciseEntity ex) {
    final guidance = switch (ex.equipment) {
      EquipmentType.dumbbell => 'For unilateral dumbbell movements (like Dumbbell Row), log the weight of a single dumbbell you hold per hand. For bilateral presses/curls, log the weight of one dumbbell or total load consistently.',
      EquipmentType.barbell || EquipmentType.ezBar || EquipmentType.trapBar => 'Include the weight of the barbell itself (typically 20 kg / 45 lb) plus all loaded plates on both sides.',
      EquipmentType.bodyweight => 'Log completed repetitions cleanly (or add any extra belt/vest load if weighted).',
      _ => 'Log the selected stack or plate resistance consistently across sessions for accurate 1RM and volume trends.',
    };

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('How to log ${ex.equipment.label.toLowerCase()} exercises'),
        content: Text(guidance),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(exerciseDetailProvider(widget.exerciseId));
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
          onRetry: () =>
              ref.invalidate(exerciseDetailProvider(widget.exerciseId)),
        ),
      ),
      data: (detail) {
        final ex = detail.exercise;
        final availableMetrics = _metricsForType(ex.exerciseType);
        final activeMetric = availableMetrics.contains(_selectedMetric)
            ? _selectedMetric!
            : availableMetrics.first;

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
                    ref.invalidate(exerciseDetailProvider(widget.exerciseId));
                  },
                ),
                if (ex.isCustom)
                  IconButton(
                    tooltip: 'Edit Custom Exercise',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      await context.push('/exercises/${ex.id}/edit');
                      ref.invalidate(exerciseDetailProvider(widget.exerciseId));
                    },
                  ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Summary'),
                  Tab(text: 'History'),
                  Tab(text: 'How to'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildSummaryTab(
                  context,
                  detail,
                  availableMetrics,
                  activeMetric,
                  weightUnit,
                  distanceUnit,
                  theme,
                ),
                _buildHistoryTab(
                  context,
                  detail,
                  weightUnit,
                  distanceUnit,
                  theme,
                ),
                _buildHowToTab(context, detail, theme),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryTab(
    BuildContext context,
    ExerciseDetailEntity detail,
    List<_ExerciseChartMetric> availableMetrics,
    _ExerciseChartMetric activeMetric,
    WeightUnit weightUnit,
    DistanceUnit distanceUnit,
    ThemeData theme,
  ) {
    final ex = detail.exercise;
    final now = DateTime.now();
    final cutoffMs = _chartRange.days == null
        ? null
        : now
              .subtract(Duration(days: _chartRange.days!))
              .toUtc()
              .millisecondsSinceEpoch;

    final filteredEntries = detail.history
        .where((h) => cutoffMs == null || h.performedAtMs >= cutoffMs)
        .toList()
        .reversed
        .toList();

    final points = <({DateTime date, double value, String formatted})>[];
    for (final entry in filteredEntries) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        entry.performedAtMs,
        isUtc: true,
      ).toLocal();
      final workingSets = entry.sets
          .where((s) => s.setType != SetType.warmup)
          .toList();
      final sourceSets = workingSets.isNotEmpty ? workingSets : entry.sets;

      double? val;
      String formatted = '—';

      switch (activeMetric) {
        case _ExerciseChartMetric.heaviestWeight:
          final maxG = sourceSets
              .map((s) => s.weightGrams ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxG > 0) {
            val = UnitConverter.gramsToWeight(maxG, weightUnit);
            formatted = UnitConverter.formatWeight(maxG, weightUnit);
          }
        case _ExerciseChartMetric.oneRepMax:
          var best1Rm = 0;
          for (final s in sourceSets) {
            final est = UnitConverter.calculateEstimated1RmGrams(
              exerciseType: ex.exerciseType,
              weightGrams: s.weightGrams,
              reps: s.reps,
            );
            if (est != null && est > best1Rm) best1Rm = est;
          }
          if (best1Rm > 0) {
            val = UnitConverter.gramsToWeight(best1Rm, weightUnit);
            formatted = UnitConverter.formatWeight(best1Rm, weightUnit);
          }
        case _ExerciseChartMetric.bestSetVolume:
          var bestVol = 0;
          for (final s in sourceSets) {
            final sv = UnitConverter.calculateSetVolumeGramReps(
              exerciseType: ex.exerciseType,
              weightGrams: s.weightGrams,
              reps: s.reps,
            );
            if (sv > bestVol) bestVol = sv;
          }
          if (bestVol > 0) {
            val = UnitConverter.gramsToWeight(bestVol, weightUnit);
            formatted = UnitConverter.formatWeight(bestVol, weightUnit);
          }
        case _ExerciseChartMetric.sessionVolume:
          if (entry.totalVolumeGramReps > 0) {
            val = UnitConverter.gramsToWeight(
              entry.totalVolumeGramReps,
              weightUnit,
            );
            formatted = UnitConverter.formatWeight(
              entry.totalVolumeGramReps,
              weightUnit,
            );
          }
        case _ExerciseChartMetric.estEffectiveVolume:
          if (entry.estimatedEffectiveVolumeGramReps > 0) {
            val = UnitConverter.gramsToWeight(
              entry.estimatedEffectiveVolumeGramReps,
              weightUnit,
            );
            formatted = UnitConverter.formatWeight(
              entry.estimatedEffectiveVolumeGramReps,
              weightUnit,
            );
          }
        case _ExerciseChartMetric.totalReps:
        case _ExerciseChartMetric.sessionReps:
          final totalR = sourceSets.fold<int>(
            0,
            (sum, s) => sum + (s.reps ?? 0),
          );
          if (totalR > 0) {
            val = totalR.toDouble();
            formatted = '$totalR reps';
          }
        case _ExerciseChartMetric.mostRepsSet:
          final maxR = sourceSets
              .map((s) => s.reps ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxR > 0) {
            val = maxR.toDouble();
            formatted = '$maxR reps';
          }
        case _ExerciseChartMetric.longestDuration:
          final maxD = sourceSets
              .map((s) => s.durationSeconds ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxD > 0) {
            val = maxD.toDouble();
            formatted = UnitConverter.formatDuration(maxD);
          }
        case _ExerciseChartMetric.totalDuration:
          final totD = sourceSets.fold<int>(
            0,
            (sum, s) => sum + (s.durationSeconds ?? 0),
          );
          if (totD > 0) {
            val = totD.toDouble();
            formatted = UnitConverter.formatDuration(totD);
          }
        case _ExerciseChartMetric.greatestDistance:
          final maxDist = sourceSets
              .map((s) => s.distanceMm ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b);
          if (maxDist > 0) {
            val = UnitConverter.mmToDistance(maxDist, distanceUnit);
            formatted = UnitConverter.formatDistance(maxDist, distanceUnit);
          }
      }

      if (val != null) {
        points.add((date: dt, value: val, formatted: formatted));
      }
    }

    final latestPoint = points.isNotEmpty ? points.last : null;
    final secondaryText = detail.secondaryMuscles.map((m) => m.name).join(', ');
    final prescription = TrainingCalculators.recommendExercisePrescription(ex);

    final bestSetLabel =
        detail.bestSetWeightGrams != null &&
            detail.bestSetWeightGrams! > 0 &&
            detail.bestSetReps != null
        ? '${UnitConverter.formatWeight(detail.bestSetWeightGrams!, weightUnit)} × ${detail.bestSetReps}'
        : detail.bestDurationSeconds != null
        ? UnitConverter.formatDuration(detail.bestDurationSeconds!)
        : detail.bestSetReps != null && detail.bestSetReps! > 0
        ? '${detail.bestSetReps} reps'
        : detail.bestDistanceMm != null
        ? UnitConverter.formatDistance(detail.bestDistanceMm!, distanceUnit)
        : '—';
    final isDurationEx =
        ex.calculationProfile.isDurationBased ||
        ex.exerciseType == ExerciseType.duration;
    final isRepOnlyBwEx =
        ex.exerciseType == ExerciseType.bodyweightReps ||
        ex.exerciseType == ExerciseType.assistedBodyweight;
    final totalLoggedSets = detail.history.fold<int>(
      0,
      (sum, h) => sum + h.sets.length,
    );
    final totalDurSec = detail.totalDurationSeconds > 0
        ? detail.totalDurationSeconds
        : detail.isometricDurationSeconds;
    final displayBwVol = detail.totalVolumeGramReps > 0
        ? detail.totalVolumeGramReps
        : detail.estimatedEffectiveVolumeGramReps;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        ExerciseAnimation(
          exerciseId: ex.id,
          assetPath: detail.mediaAssetPath,
          exercise: ex,
          secondaryMuscleSlugs: detail.secondaryMuscles
              .map((m) => m.slug)
              .toList(),
          height: 224,
          autoPlay: true,
          loop: true,
          showPlaybackControl: true,
          showMuscleLegend: true,
          interactive3D: true,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(ex.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Primary: ${ex.primaryMuscleName ?? ''}',
          style: theme.textTheme.bodySmall,
        ),
        if (secondaryText.isNotEmpty)
          Text('Secondary: $secondaryText', style: theme.textTheme.bodySmall),
        Builder(
          builder: (context) {
            final calc = ex.calculationProfile;
            final chips = <Widget>[
              AppChip(label: calc.resistanceMode.label, selected: false),
              if (calc.isUnilateral)
                const AppChip(label: 'Unilateral (Per Side)', selected: false),
              if (calc.bodyweightFactor != null)
                AppChip(
                  label:
                      'BW Factor: ${(calc.bodyweightFactor! * 100).round()}%',
                  selected: false,
                ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: chips),
                if (calc.configurationNote != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    calc.configurationNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: () => _showLoggingGuide(ex),
          borderRadius: BorderRadius.circular(AppRadius.xs),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lightbulb_outline,
                  size: 16,
                  color: theme.colorScheme.secondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'How to log ${ex.equipment.label.toLowerCase()} exercises',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.recommend_outlined,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Recommended Target • ${prescription.focusTag}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  AppChip(label: prescription.setsLabel, selected: true),
                  AppChip(label: prescription.repsLabel, selected: true),
                  AppChip(label: prescription.restLabel),
                ],
              ),
              if (ex.description.isNotEmpty || ex.instructions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  ex.description.isNotEmpty ? ex.description : ex.instructions,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Headline metric + timeframe dropdown
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: latestPoint?.formatted ?? 'No data',
                      style: AppTypography.metric(context, size: 20),
                    ),
                    if (latestPoint != null)
                      TextSpan(
                        text: '  ${DateFormat.MMMd().format(latestPoint.date)}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            PopupMenuButton<TimeFilterRange>(
              initialValue: _chartRange,
              onSelected: (r) => setState(() => _chartRange = r),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: TimeFilterRange.sevenDays,
                  child: Text('1W (7 Days)'),
                ),
                PopupMenuItem(
                  value: TimeFilterRange.thirtyDays,
                  child: Text('1M (30 Days)'),
                ),
                PopupMenuItem(
                  value: TimeFilterRange.ninetyDays,
                  child: Text('3M (90 Days)'),
                ),
                PopupMenuItem(
                  value: TimeFilterRange.sixMonths,
                  child: Text('6M (6 Months)'),
                ),
                PopupMenuItem(
                  value: TimeFilterRange.oneYear,
                  child: Text('1Y (1 Year)'),
                ),
                PopupMenuItem(
                  value: TimeFilterRange.allTime,
                  child: Text('All Time'),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      switch (_chartRange) {
                        TimeFilterRange.sevenDays => '1W',
                        TimeFilterRange.thirtyDays => '1M',
                        TimeFilterRange.ninetyDays => '3M',
                        TimeFilterRange.sixMonths => '6M',
                        TimeFilterRange.oneYear => '1Y',
                        _ => 'All',
                      },
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Interactive Square-Grid Line Chart
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
          child: points.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(
                    child: Text(
                      'Log completed sets for ${ex.name} to plot ${activeMetric.label}.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              : AnalyticsGridLineChart(
                  height: 205,
                  points: points
                      .map(
                        (p) => AnalyticsChartPoint(
                          date: p.date,
                          value: p.value,
                          formattedValue: p.formatted,
                        ),
                      )
                      .toList(),
                ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Horizontal Metric Selector Pills (Hevy style)
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: availableMetrics.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, idx) {
              final m = availableMetrics[idx];
              return AppChip(
                label: m.label,
                selected: m == activeMetric,
                onTap: () => setState(() => _selectedMetric = m),
              );
            },
          ),
        ),

        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            const Icon(Icons.emoji_events, color: AppColors.gold, size: 20),
            const SizedBox(width: AppSpacing.xs),
            Text('Personal Records', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
          childAspectRatio: 1.75,
          children: isDurationEx
              ? [
                  _StatBox(
                    label: 'Longest Hold (PR)',
                    value: detail.bestDurationSeconds != null
                        ? '${UnitConverter.formatDuration(detail.bestDurationSeconds!)} (${detail.bestDurationSeconds}s)'
                        : '—',
                  ),
                  _StatBox(
                    label: 'Total Duration Vol.',
                    value: totalDurSec > 0
                        ? '${UnitConverter.formatDuration(totalDurSec)} (${totalDurSec}s)'
                        : '—',
                  ),
                  _StatBox(
                    label: 'Logged Sessions',
                    value: '${detail.totalWorkouts}',
                  ),
                  _StatBox(
                    label: 'Completed Sets',
                    value: '$totalLoggedSets',
                  ),
                ]
              : isRepOnlyBwEx
              ? [
                  _StatBox(label: 'Best Set', value: bestSetLabel),
                  _StatBox(
                    label: 'Total Reps',
                    value: '${detail.totalReps} reps',
                  ),
                  _StatBox(
                    label: 'Effective Volume',
                    value:
                        '${UnitConverter.gramsToWeight(displayBwVol, weightUnit).round()} ${weightUnit.label}',
                  ),
                  _StatBox(
                    label: detail.heaviestWeightGrams != null
                        ? 'Best Added Load'
                        : 'Logged Sessions',
                    value: detail.heaviestWeightGrams != null
                        ? UnitConverter.formatWeight(
                            detail.heaviestWeightGrams!,
                            weightUnit,
                          )
                        : '${detail.totalWorkouts}',
                  ),
                ]
              : [
                  _StatBox(
                    label: 'Heaviest Weight',
                    value: detail.heaviestWeightGrams != null
                        ? UnitConverter.formatWeight(
                            detail.heaviestWeightGrams!,
                            weightUnit,
                          )
                        : '—',
                  ),
                  _StatBox(
                    label: 'Estimated 1RM',
                    value: detail.bestEstimated1RmGrams != null
                        ? UnitConverter.formatWeight(
                            detail.bestEstimated1RmGrams!,
                            weightUnit,
                          )
                        : '—',
                  ),
                  _StatBox(label: 'Best Set', value: bestSetLabel),
                  _StatBox(
                    label: detail.totalVolumeGramReps == 0 &&
                            detail.estimatedEffectiveVolumeGramReps > 0
                        ? 'Est. Effective Vol.'
                        : 'Total Volume',
                    value:
                        '${UnitConverter.gramsToWeight(detail.totalVolumeGramReps == 0 && detail.estimatedEffectiveVolumeGramReps > 0 ? detail.estimatedEffectiveVolumeGramReps : detail.totalVolumeGramReps, weightUnit).round()} ${weightUnit.label}',
                  ),
                ],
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
        final isDurEx =
            detail.exercise.calculationProfile.isDurationBased ||
            detail.exercise.exerciseType == ExerciseType.duration;
        final sessionDur = item.totalDurationSeconds > 0
            ? item.totalDurationSeconds
            : item.isometricDurationSeconds;
        final sessionVol = UnitConverter.gramsToWeight(
          item.totalVolumeGramReps > 0
              ? item.totalVolumeGramReps
              : item.estimatedEffectiveVolumeGramReps,
          weightUnit,
        ).round();
        final summaryBadgeText = isDurEx && sessionDur > 0
            ? 'Total: ${UnitConverter.formatDuration(sessionDur)}${item.bestDurationSeconds != null ? ' · Best ${UnitConverter.formatDuration(item.bestDurationSeconds!)}' : ''}'
            : sessionVol > 0
            ? 'Volume: $sessionVol ${weightUnit.label}${item.totalReps > 0 ? ' · ${item.totalReps} reps' : ''}'
            : item.totalReps > 0
            ? 'Total: ${item.totalReps} reps'
            : null;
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
              if (summaryBadgeText != null) ...[
                const SizedBox(height: 3),
                Text(
                  summaryBadgeText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ],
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

  Widget _buildHowToTab(
    BuildContext context,
    ExerciseDetailEntity detail,
    ThemeData theme,
  ) {
    final ex = detail.exercise;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Form & Execution', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                ex.description.isNotEmpty
                    ? ex.description
                    : 'Controlled compound or isolation movement.',
                style: theme.textTheme.bodyMedium,
              ),
              if (ex.instructions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(ex.instructions, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  AppChip(label: ex.equipment.label),
                  AppChip(label: ex.exerciseType.label),
                  if (ex.primaryMuscleName != null)
                    AppChip(label: ex.primaryMuscleName!, selected: true),
                  ...detail.secondaryMuscles.map((m) => AppChip(label: m.name)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Builder(
                builder: (context) {
                  final userProfile =
                      ref.watch(userProfileProvider).asData?.value;
                  final bodyModel =
                      userProfile?.gender.dbValue ??
                      ref
                          .watch(userSettingsProvider)
                          .asData
                          ?.value
                          .bodyModel
                          .dbValue ??
                      'male';
                  final profile = AnatomyCatalog.buildWorkoutProfile([
                    AnatomyExerciseInput(
                      exerciseId: ex.id,
                      exerciseName: ex.name,
                      equipment: ex.equipment,
                      primaryMuscleSlug: ex.primaryMuscleSlug ?? 'chest',
                      secondaryMuscleSlugs: detail.secondaryMuscles
                          .map((m) => m.slug)
                          .toList(),
                      completedSets: 1,
                    ),
                  ]);
                  return AnatomicalBodyMap(
                    bodyModel: bodyModel,
                    profile: profile,
                    primaryMuscleSlug: ex.primaryMuscleSlug ?? 'chest',
                    secondaryMuscleSlugs: detail.secondaryMuscles
                        .map((m) => m.slug)
                        .toList(),
                    height: 300,
                    compact: true,
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppSectionHeader(
          title: 'Pinned & Personal Notes',
          actionLabel: 'Add Note',
          onAction: () => _addNoteDialog(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (detail.notes.isEmpty)
          AppCard(
            child: Text(
              'Save bench heights, grip cues, or setup reminders here.',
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
                        ref.invalidate(
                          exerciseDetailProvider(widget.exerciseId),
                        );
                      },
                    ),
                    Expanded(
                      child: Text(n.note, style: theme.textTheme.bodyMedium),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        color: theme.colorScheme.error,
                      ),
                      onPressed: () async {
                        await ref
                            .read(exerciseRepositoryProvider)
                            .deleteExerciseNote(n.id);
                        ref.invalidate(
                          exerciseDetailProvider(widget.exerciseId),
                        );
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
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metric(context, size: 15),
          ),
        ],
      ),
    );
  }
}
