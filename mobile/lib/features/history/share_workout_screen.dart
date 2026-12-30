import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';
import 'package:ironlog/features/history/workout_detail_screen.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the share menu of the phone. Replaced in tests.
final shareProvider = Provider<Future<void> Function(ShareParams params)>((_) => SharePlus.instance.share);

/// What others get to see of a workout. Notes stay private.
class SharedWorkout {
  SharedWorkout(WorkoutDetailEntity detail, WorkoutSummaryResult summary, TrainingUnits units)
    : name = detail.workout.name,
      day = DateFormat.yMMMMEEEEd().format(DateTime.fromMillisecondsSinceEpoch(detail.workout.startedAtMs)),
      facts = [
        ('Duration', UnitConverter.formatDuration(summary.durationSeconds)),
        if (summary.totalVolumeGramReps > 0) ('Volume', formatVolume(summary.totalVolumeGramReps, units.weight)),
        ('Sets', formatCount(summary.completedSetCount)),
        if (summary.totalReps > 0) ('Reps', formatCount(summary.totalReps)),
      ],
      records = switch (detail.personalRecords.length) {
        0 => null,
        1 => 'New personal record',
        final count => '$count new personal records',
      },
      exercises = [
        for (final exercise in detail.exercises)
          if (exercise.sets.any((set) => set.isCompleted))
            (
              name: exercise.exerciseName,
              sets: [
                for (final set in exercise.sets)
                  if (set.isCompleted) _setText(set, units),
              ],
              hasRecord: detail.personalRecords.any((record) => record.exerciseId == exercise.exerciseId),
            ),
      ];

  final String name;
  final String day;
  final List<(String label, String value)> facts;
  final String? records;
  final List<({String name, List<String> sets, bool hasRecord})> exercises;

  /// "60 kg × 8" or "30 kg × 10 (warm-up)"
  static String _setText(WorkoutSetEntity set, TrainingUnits units) {
    final lift = liftText(
      units,
      weightGrams: set.weightGrams,
      reps: set.reps,
      distanceMm: set.distanceMm,
      durationSeconds: set.durationSeconds,
    );
    return [
      lift.isEmpty ? '1 set' : lift,
      if (set.setType != SetType.normal) '(${set.setType.label.toLowerCase()})',
    ].join(' ');
  }

  String get text => [
    name,
    day,
    [for (final (label, value) in facts) '$label: $value'].join(' · '),
    if (records case final records?) '🏆 $records',
    for (final exercise in exercises)
      '\n${exercise.name}${exercise.hasRecord ? ' 🏆' : ''}\n${exercise.sets.join(', ')}',
    '\nLogged with IRONLOG',
  ].join('\n');
}

/// Shows a finished workout the way others will see it, and shares it as a picture or as text.
class ShareWorkoutScreen extends ConsumerStatefulWidget {
  const ShareWorkoutScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  ConsumerState<ShareWorkoutScreen> createState() => _ShareWorkoutScreenState();
}

class _ShareWorkoutScreenState extends ConsumerState<ShareWorkoutScreen> {
  final _picture = GlobalKey();
  bool _isBusy = false;

  Future<void> _share(Future<ShareParams> Function() content) async {
    setState(() => _isBusy = true);
    try {
      await ref.read(shareProvider)(await content());
    } catch (e) {
      debugPrint('Share workout: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The workout could not be shared.')));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<ShareParams> _asPicture() async {
    final card = _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Three times the size is sharp on every phone; a very long workout stays drawable.
    final image = await card.toImage(pixelRatio: min(3, 4096 / card.size.height));
    final png = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    // Always the same file, so that nothing piles up. Signing out deletes it.
    final file = File(p.join((await getTemporaryDirectory()).path, 'ironlog_workout.png'));
    await file.writeAsBytes(png!.buffer.asUint8List());
    return ShareParams(files: [XFile(file.path, mimeType: 'image/png')]);
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(workoutDetailProvider(widget.workoutId));
    final summary = ref.watch(workoutDetailSummaryProvider(widget.workoutId)).value;
    final units = ref.watch(trainingUnitsProvider);
    final shared = switch (detail.value) {
      final detail? when summary != null => SharedWorkout(detail, summary, units),
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Share Workout')),
      bottomNavigationBar: shared == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppButton(
                      label: 'Share Picture',
                      icon: Icons.image_outlined,
                      isLoading: _isBusy,
                      onPressed: () => _share(_asPicture),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppButton(
                      label: 'Share as Text',
                      icon: Icons.notes_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: _isBusy
                          ? null
                          : () => _share(() async => ShareParams(text: shared.text, subject: shared.name)),
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: AsyncContent(
          value: detail,
          errorMessage: 'This workout could not be loaded. It may have been deleted.',
          onRetry: () => ref
            ..invalidate(workoutDetailProvider(widget.workoutId))
            ..invalidate(workoutDetailSummaryProvider(widget.workoutId)),
          builder: (context, _) => shared == null
              ? const AppLoadingIndicator()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: RepaintBoundary(key: _picture, child: _Card(shared)),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The picture. It looks the same from every phone, whatever its width and text size.
class _Card extends StatelessWidget {
  const _Card(this.workout);

  final SharedWorkout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const trophy = Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.gold, semanticLabel: 'Record');
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 360,
        color: scheme.surface,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppMark(size: 28),
            const SizedBox(height: AppSpacing.lg),
            Text(workout.name, style: theme.textTheme.headlineSmall),
            Text(workout.day, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                for (final (label, value) in workout.facts)
                  Expanded(
                    child: StatTile(label: label, value: value),
                  ),
              ],
            ),
            if (workout.records case final records?) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                spacing: AppSpacing.xs,
                children: [
                  const ExcludeSemantics(child: trophy),
                  Flexible(child: Text(records, style: theme.textTheme.titleSmall)),
                ],
              ),
            ],
            if (workout.exercises.isNotEmpty) const Divider(height: AppSpacing.xxl),
            for (final (i, exercise) in workout.exercises.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              Row(
                spacing: AppSpacing.xs,
                children: [
                  Flexible(child: Text(exercise.name, style: theme.textTheme.titleSmall)),
                  if (exercise.hasRecord) trophy,
                ],
              ),
              Text(
                // A line ends between two sets, not inside of one.
                exercise.sets.map((set) => set.replaceAll(' ', '\u00A0')).join(', '),
                style: theme.textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
