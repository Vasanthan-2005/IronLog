import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:uuid/uuid.dart';

class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;
  int _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  int _lastRestRemaining = 0;
  bool _restAlertFiredForCurrentTimer = false;
  final Map<String, GlobalKey> _exerciseKeys = {};
  bool _finishing = false;
  bool _reorderMode = false;
  String? _encouragementMessage;
  Timer? _encouragementTimer;
  WorkoutFeedbackService? _feedbackService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _feedbackService = ref.read(feedbackServiceProvider);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    Future.microtask(_initSessionLifecycle);
  }

  Future<void> _initSessionLifecycle() async {
    if (!mounted) return;
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    if (!mounted) return;
    final feedback = _feedbackService;
    if (feedback == null) return;
    await feedback.initialize();
    await feedback.requestNotificationPermission();
    await feedback.setKeepScreenAwake(settings.keepScreenAwake);
    if (!mounted) return;
    final active = ref.read(activeWorkoutProvider).asData?.value;
    if (active != null) {
      await feedback.showActiveWorkoutOngoing(
        workoutName: active.workout.name,
        subtitle: '${active.completedSetCount} sets logged — tap to return',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Recalculate countdown & stopwatch purely from persisted timestamps.
      if (mounted) {
        setState(() {
          _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _encouragementTimer?.cancel();
    _feedbackService?.setKeepScreenAwake(false);
    super.dispose();
  }

  void _showEncouragement(String message) {
    _encouragementTimer?.cancel();
    setState(() => _encouragementMessage = message);
    _encouragementTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _encouragementMessage = null);
    });
  }

  void _onTick() {
    if (!mounted) return;
    final nextNow = DateTime.now().toUtc().millisecondsSinceEpoch;
    final detail = ref.read(activeWorkoutProvider).asData?.value;
    if (detail != null) {
      final w = detail.workout;
      if (w.activeTimerDurationSeconds != null && !w.activeTimerPaused) {
        final rem = w.computeRestRemainingSeconds(nextNow);
        if (_lastRestRemaining > 0 &&
            rem == 0 &&
            !_restAlertFiredForCurrentTimer) {
          _restAlertFiredForCurrentTimer = true;
          final settings = ref.read(userSettingsProvider).asData?.value;
          unawaited(
            ref
                .read(feedbackServiceProvider)
                .playRestAlert(
                  soundEnabled: settings?.timerSoundEnabled ?? true,
                  soundKey: settings?.timerSoundKey ?? 'chime',
                  volumePercent: settings?.timerVolume ?? 80,
                  hapticEnabled: settings?.hapticFeedback ?? true,
                ),
          );
          unawaited(
            ref
                .read(workoutRepositoryProvider)
                .setRestTimer(
                  workoutId: w.id,
                  startedAtMs: null,
                  durationSeconds: null,
                  remainingSeconds: null,
                  isPaused: false,
                  exerciseId: null,
                ),
          );
        } else if (rem > 0) {
          _restAlertFiredForCurrentTimer = false;
        }
        _lastRestRemaining = rem;
      } else {
        _lastRestRemaining = 0;
        _restAlertFiredForCurrentTimer = false;
      }
    }
    setState(() => _nowMs = nextNow);
  }

  WorkoutInteractionCoordinator get _coordinator =>
      WorkoutInteractionCoordinator(
        workoutRepository: ref.read(workoutRepositoryProvider),
        feedbackService: ref.read(feedbackServiceProvider),
      );

  Future<void> _addExercise(String workoutId) async {
    final picked = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => const ExerciseLibraryScreen(
          pickerMode: true,
          allowMultiSelect: true,
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    final repo = ref.read(workoutRepositoryProvider);
    for (final exId in picked) {
      await repo.addExerciseToWorkout(workoutId: workoutId, exerciseId: exId);
    }
  }

  Future<void> _editWorkoutMeta(WorkoutEntity w) async {
    final nameCtrl = TextEditingController(text: w.name);
    final notesCtrl = TextEditingController(text: w.notes);
    final currentElapsedMin = (w.computeElapsedSeconds(_nowMs) / 60).round();
    final durCtrl = TextEditingController(text: '$currentElapsedMin');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Workout Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(controller: nameCtrl, label: 'Workout Name'),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: durCtrl,
              label: 'Duration Override (minutes, 0 = auto)',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: notesCtrl,
              label: 'Session Notes',
              maxLines: 3,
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
    );
    if (ok == true) {
      final mins = int.tryParse(durCtrl.text.trim());
      await ref
          .read(workoutRepositoryProvider)
          .updateWorkoutMeta(
            workoutId: w.id,
            name: nameCtrl.text.trim(),
            notes: notesCtrl.text.trim(),
            durationSeconds: mins != null && mins > 0 ? mins * 60 : null,
          );
    }
    nameCtrl.dispose();
    notesCtrl.dispose();
    durCtrl.dispose();
  }

  Future<void> _finishWorkout(WorkoutDetailEntity detail) async {
    if (_finishing) return;
    if (detail.completedSetCount == 0) {
      final ok = await AppDialog.confirm(
        context: context,
        title: 'Finish Without Completed Sets?',
        message: 'No sets are marked complete yet. Mark sets complete or finish anyway.',
        confirmLabel: 'Finish Anyway',
      );
      if (!ok) return;
    }

    setState(() => _finishing = true);
    try {
      final feedback = ref.read(feedbackServiceProvider);
      await feedback.cancelRestTimerNotification();
      await feedback.cancelActiveWorkoutNotification();
      await feedback.setKeepScreenAwake(false);

      final summary = await ref
          .read(workoutRepositoryProvider)
          .finishWorkout(detail.workout.id);

      final settings = ref.read(userSettingsProvider).asData?.value;
      if ((settings?.prNotifications ?? true) &&
          summary.newRecords.isNotEmpty) {
        final first = summary.newRecords.first;
        unawaited(
          feedback.showPersonalRecordNotification(
            exerciseName: first.exerciseName ?? 'Lift',
            detail: '${summary.newRecords.length} new record(s) set!',
          ),
        );
      }

      if (!mounted) return;
      context.pushReplacement('/workout/summary', extra: summary);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _discardWorkout(String workoutId) async {
    final confirm = await AppDialog.confirm(
      context: context,
      title: 'Discard Workout?',
      message: 'This will cancel the current session and permanently discard unsaved sets.',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (!confirm) return;
    final feedback = ref.read(feedbackServiceProvider);
    await feedback.cancelRestTimerNotification();
    await feedback.cancelActiveWorkoutNotification();
    await feedback.setKeepScreenAwake(false);
    await ref.read(workoutRepositoryProvider).discardWorkout(workoutId);
    if (!mounted) return;
    context.go('/home');
  }

  Future<void> _scrollToExercise(String weId) async {
    final key = _exerciseKeys[weId];
    final ctx = key?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeWorkoutProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final showRpe = settings?.showRpe ?? true;
    final theme = Theme.of(context);

    return activeAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: AppErrorView(message: e.toString()),
      ),
      data: (detail) {
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Workout')),
            body: AppEmptyState(
              icon: Icons.fitness_center,
              title: 'No Active Workout',
              message:
                  'Start a routine or an empty workout from Home or Workouts.',
              actionLabel: 'Back to Home',
              onAction: () => context.go('/home'),
            ),
          );
        }

        final w = detail.workout;
        final elapsedSec = w.computeElapsedSeconds(_nowMs);
        final restRemaining = w.computeRestRemainingSeconds(_nowMs);
        final hasRestTimer =
            w.activeTimerDurationSeconds != null &&
            (restRemaining > 0 || w.activeTimerPaused);

        final supersetOrder = <String, int>{};
        for (final ex in detail.exercises) {
          if (ex.supersetGroupId != null) {
            supersetOrder.putIfAbsent(
              ex.supersetGroupId!,
              () => supersetOrder.length,
            );
          }
        }

        final volDisplay = UnitConverter.gramsToWeight(
          detail.totalVolumeGramReps,
          weightUnit,
        ).round();

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Minimize Workout',
              icon: const Icon(Icons.keyboard_arrow_down),
              onPressed: () => context.pop(),
            ),
            title: GestureDetector(
              onTap: () => _editWorkoutMeta(w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          w.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.edit, size: 14),
                    ],
                  ),
                  Text(
                    UnitConverter.formatClockDuration(elapsedSec),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: w.isPaused
                          ? AppColors.warning
                          : theme.colorScheme.primary,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                tooltip: w.isPaused ? 'Resume Clock' : 'Pause Clock',
                icon: Icon(w.isPaused ? Icons.play_arrow : Icons.pause),
                onPressed: () => ref
                    .read(workoutRepositoryProvider)
                    .togglePauseWorkout(w.id),
              ),
              IconButton(
                tooltip: 'Start Manual Rest Timer',
                icon: const Icon(Icons.timer_outlined),
                onPressed: () => _coordinator.startRestTimer(
                  workoutId: w.id,
                  durationSeconds: settings?.defaultRestSeconds ?? 90,
                  exerciseName: detail.exercises.isNotEmpty
                      ? detail.exercises.first.exerciseName
                      : 'Workout',
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: FilledButton(
                  onPressed: _finishing ? null : () => _finishWorkout(detail),
                  child: const Text('Finish'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                // Live Workout Stats Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(
                      bottom: BorderSide(color: theme.colorScheme.outline),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TelemetryItem(
                          label: 'Duration',
                          value: UnitConverter.formatClockDuration(elapsedSec),
                        ),
                      ),
                      Expanded(
                        child: _TelemetryItem(
                          label: 'Sets',
                          value: '${detail.completedSetCount}',
                        ),
                      ),
                      Expanded(
                        child: _TelemetryItem(
                          label: 'Volume',
                          value: '$volDisplay ${weightUnit.label}',
                        ),
                      ),
                    ],
                  ),
                ),

                // Minimal Encouragement Pulse Banner
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SizeTransition(
                      sizeFactor: anim,
                      alignment: Alignment.topCenter,
                      child: child,
                    ),
                  ),
                  child: _encouragementMessage == null
                      ? const SizedBox.shrink()
                      : Container(
                          key: ValueKey(_encouragementMessage),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.successSoft,
                            border: Border(
                              bottom: BorderSide(color: AppColors.success),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.bolt,
                                color: AppColors.success,
                                size: 18,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  _encouragementMessage!,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),

                // Rest Timer Dock
                if (hasRestTimer)
                  _RestTimerDock(
                    workout: w,
                    remainingSeconds: restRemaining,
                    onTogglePause: () =>
                        _coordinator.togglePauseRestTimer(w, 'Next Set'),
                    onAdjust: (delta) => _coordinator.adjustRestTimer(
                      workout: w,
                      deltaSeconds: delta,
                      exerciseName: 'Next Set',
                    ),
                    onSkip: () => _coordinator.skipRestTimer(w.id),
                    onReset: () => _coordinator.startRestTimer(
                      workoutId: w.id,
                      durationSeconds: settings?.defaultRestSeconds ?? 90,
                      exerciseName: 'Next Set',
                    ),
                  ),

                // Exercises & Sets (or compact Short-Tabs Drag-and-Drop Reorder Mode)
                Expanded(
                  child: _reorderMode && detail.exercises.isNotEmpty
                      ? Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.xs,
                              ),
                              color: theme.colorScheme.surfaceContainerHighest,
                              child: Row(
                                children: [
                                  const Icon(Icons.swap_vert, size: 18),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      'Drag tabs to reorder exercises',
                                      style: theme.textTheme.labelLarge,
                                    ),
                                  ),
                                  FilledButton.tonal(
                                    onPressed: () =>
                                        setState(() => _reorderMode = false),
                                    child: const Text('Done'),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ReorderableListView.builder(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                itemCount: detail.exercises.length,
                                buildDefaultDragHandles: false,
                                onReorderItem: (oldIndex, newIndex) async {
                                  final ids = detail.exercises
                                      .map((e) => e.id)
                                      .toList();
                                  final moved = ids.removeAt(oldIndex);
                                  ids.insert(newIndex, moved);
                                  await ref
                                      .read(workoutRepositoryProvider)
                                      .reorderWorkoutExercises(w.id, ids);
                                },
                                itemBuilder: (context, idx) {
                                  final ex = detail.exercises[idx];
                                  return ReorderableDragStartListener(
                                    key: ValueKey('tab-${ex.id}'),
                                    index: idx,
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppSpacing.xs,
                                      ),
                                      child: AppCard(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: AppSpacing.xs,
                                        ),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 13,
                                              backgroundColor: theme
                                                  .colorScheme
                                                  .primary
                                                  .withValues(alpha: 0.16),
                                              child: Text(
                                                '${idx + 1}',
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .primary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(
                                              width: AppSpacing.sm,
                                            ),
                                            ExerciseIllustration(
                                              equipment: ex.equipment,
                                              exerciseType: ex.exerciseType,
                                              muscleSlug: ex.primaryMuscleSlug,
                                              exerciseId: ex.exerciseId,
                                              size: 32,
                                            ),
                                            const SizedBox(
                                              width: AppSpacing.sm,
                                            ),
                                            Expanded(
                                              child: Text(
                                                ex.exerciseName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    theme.textTheme.titleSmall,
                                              ),
                                            ),
                                            Text(
                                              '${ex.sets.length} sets',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(
                                              width: AppSpacing.xs,
                                            ),
                                            const Icon(Icons.drag_handle),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        )
                      : ListView(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          children: [
                            if (detail.exercises.isEmpty)
                              AppEmptyState(
                                icon: Icons.add_circle_outline,
                                title: 'Ready to Train',
                                message: 'Add exercises below to start logging sets, weights, and reps.',
                                actionLabel: 'Add Exercise',
                                onAction: () => _addExercise(w.id),
                              )
                            else
                              ...detail.exercises.asMap().entries.map((entry) {
                                final exIdx = entry.key;
                                final ex = entry.value;
                                final key = _exerciseKeys.putIfAbsent(
                                  ex.id,
                                  GlobalKey.new,
                                );
                                final ssIdx = ex.supersetGroupId == null
                                    ? null
                                    : supersetOrder[ex.supersetGroupId!];
                                final ssColor = ssIdx == null
                                    ? null
                                    : AppColors.supersetColors[ssIdx %
                                          AppColors.supersetColors.length];

                                return Padding(
                                  key: key,
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.md,
                                  ),
                                  child: _WorkoutExerciseCard(
                                    workoutDetail: detail,
                                    exercise: ex,
                                    exerciseIndex: exIdx,
                                    supersetIndex: ssIdx,
                                    supersetColor: ssColor,
                                    weightUnit: weightUnit,
                                    distanceUnit: distanceUnit,
                                    showRpe: showRpe,
                                    onLongPressHeader: () {
                                      HapticFeedback.mediumImpact();
                                      setState(() => _reorderMode = true);
                                    },
                                    onToggleSet: (s) async {
                                      final res = await _coordinator
                                          .toggleSetCompletion(
                                            detail: detail,
                                            exercise: ex,
                                            set: s,
                                            smartSupersetScrolling:
                                                settings
                                                    ?.smartSupersetScrolling ??
                                                true,
                                            hapticEnabled:
                                                settings?.hapticFeedback ??
                                                true,
                                            restTimerEnabled:
                                                settings?.restTimerEnabled ??
                                                true,
                                            defaultRestSeconds:
                                                settings?.defaultRestSeconds ??
                                                90,
                                            weightUnit: weightUnit,
                                          );
                                      if (res.encouragementMessage != null) {
                                        _showEncouragement(
                                          res.encouragementMessage!,
                                        );
                                      }
                                      if (res.scrollToExerciseId != null) {
                                        await _scrollToExercise(
                                          res.scrollToExerciseId!,
                                        );
                                      }
                                    },
                                  ),
                                );
                              }),
                            const SizedBox(height: AppSpacing.sm),
                            AppButton(
                              label: 'Add Exercise',
                              icon: Icons.add,
                              variant: AppButtonVariant.tonal,
                              onPressed: () => _addExercise(w.id),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppButton(
                              label: 'Discard Workout',
                              icon: Icons.delete_outline,
                              variant: AppButtonVariant.ghost,
                              onPressed: () => _discardWorkout(w.id),
                            ),
                            const SizedBox(height: AppSpacing.xxl),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TelemetryItem extends StatelessWidget {
  const _TelemetryItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, style: AppTypography.metric(context, size: 15)),
      ],
    );
  }
}

class _RestTimerDock extends StatelessWidget {
  const _RestTimerDock({
    required this.workout,
    required this.remainingSeconds,
    required this.onTogglePause,
    required this.onAdjust,
    required this.onSkip,
    required this.onReset,
  });

  final WorkoutEntity workout;
  final int remainingSeconds;
  final VoidCallback onTogglePause;
  final ValueChanged<int> onAdjust;
  final VoidCallback onSkip;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final total = (workout.activeTimerDurationSeconds ?? 90).clamp(1, 3600);
    final progress = (remainingSeconds / total).clamp(0.0, 1.0);
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        border: Border(bottom: BorderSide(color: theme.colorScheme.primary)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.timer, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                UnitConverter.formatClockDuration(remainingSeconds),
                style: AppTypography.metric(
                  context,
                  size: 20,
                ).copyWith(color: theme.colorScheme.primary),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => onAdjust(-15),
                child: const Text('-15s'),
              ),
              TextButton(
                onPressed: () => onAdjust(15),
                child: const Text('+15s'),
              ),
              TextButton(
                onPressed: () => onAdjust(30),
                child: const Text('+30s'),
              ),
              IconButton(
                tooltip: workout.activeTimerPaused ? 'Resume' : 'Pause',
                icon: Icon(
                  workout.activeTimerPaused ? Icons.play_arrow : Icons.pause,
                ),
                onPressed: onTogglePause,
              ),
              IconButton(
                tooltip: 'Reset',
                icon: const Icon(Icons.replay),
                onPressed: onReset,
              ),
              IconButton(
                tooltip: 'Skip Rest',
                icon: const Icon(Icons.skip_next),
                onPressed: onSkip,
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(value: progress, minHeight: 4),
          ),
        ],
      ),
    );
  }
}

class _WorkoutExerciseCard extends ConsumerWidget {
  const _WorkoutExerciseCard({
    required this.workoutDetail,
    required this.exercise,
    required this.exerciseIndex,
    required this.supersetIndex,
    required this.supersetColor,
    required this.weightUnit,
    required this.distanceUnit,
    required this.showRpe,
    required this.onLongPressHeader,
    required this.onToggleSet,
  });

  final WorkoutDetailEntity workoutDetail;
  final WorkoutExerciseEntity exercise;
  final int exerciseIndex;
  final int? supersetIndex;
  final Color? supersetColor;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final bool showRpe;
  final VoidCallback onLongPressHeader;
  final ValueChanged<WorkoutSetEntity> onToggleSet;

  Future<void> _editNotesAndRest(BuildContext context, WidgetRef ref) async {
    final notesCtrl = TextEditingController(text: exercise.notes);
    var rest = exercise.restSeconds;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(exercise.exerciseName),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: notesCtrl,
                label: 'Exercise Note',
                maxLines: 3,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Rest Timer: ${rest}s'),
              Slider(
                value: rest.toDouble().clamp(0, 300),
                min: 0,
                max: 300,
                divisions: 20,
                label: '${rest}s',
                onChanged: (v) => setState(() => rest = v.round()),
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
    if (ok == true) {
      final repo = ref.read(workoutRepositoryProvider);
      await repo.updateWorkoutExerciseNotes(exercise.id, notesCtrl.text.trim());
      await repo.updateWorkoutExerciseRest(exercise.id, rest);
    }
    notesCtrl.dispose();
  }

  Future<void> _linkSupersetDialog(BuildContext context, WidgetRef ref) async {
    final others = workoutDetail.exercises
        .where((e) => e.id != exercise.id)
        .toList();
    if (others.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least two exercises to create a superset.'),
        ),
      );
      return;
    }

    final selected = <String>{exercise.id};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Group Superset'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: others.map((other) {
                return CheckboxListTile(
                  value: selected.contains(other.id),
                  title: Text(other.exerciseName),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        selected.add(other.id);
                      } else {
                        selected.remove(other.id);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected.length >= 2
                  ? () => Navigator.of(ctx).pop(true)
                  : null,
              child: const Text('Group'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && selected.length >= 2) {
      await ref
          .read(workoutRepositoryProvider)
          .setWorkoutExerciseSuperset(
            workoutExerciseIds: selected.toList(),
            supersetGroupId: const Uuid().v4(),
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final previousSets = exercise.sets
        .where((s) => s.previous != null)
        .map(
          (s) => WorkoutSetEntity(
            id: s.id,
            workoutExerciseId: s.workoutExerciseId,
            sortOrder: s.sortOrder,
            setType: s.setType,
            weightGrams: s.previous!.weightGrams,
            reps: s.previous!.reps,
            isCompleted: true,
          ),
        )
        .toList();

    final overload =
        previousSets.isNotEmpty &&
            exercise.exerciseType == ExerciseType.weightedReps
        ? TrainingCalculators.evaluateProgressiveOverload(
            exerciseType: exercise.exerciseType,
            previousWorkingSets: previousSets,
            targetSetCount: exercise.sets.length.clamp(1, 6),
            minTargetReps: 8,
            maxTargetReps: 12,
            progressionIncrementGrams: weightUnit == WeightUnit.kg
                ? 2500
                : 2268,
          )
        : null;

    return AppCard(
      borderColor: supersetColor,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: onLongPressHeader,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                GestureDetector(
                  onTap: () =>
                      context.push('/exercises/${exercise.exerciseId}'),
                  child: ExerciseIllustration(
                    equipment: exercise.equipment,
                    exerciseType: exercise.exerciseType,
                    muscleSlug: exercise.primaryMuscleSlug,
                    exerciseId: exercise.exerciseId,
                    size: 40,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () =>
                            context.push('/exercises/${exercise.exerciseId}'),
                        child: Text(
                          exercise.exerciseName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Rest ${exercise.restSeconds}s • Hold to reorder',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          if (supersetColor != null) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              '• Superset ${supersetIndex! + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: supersetColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) async {
                    final repo = ref.read(workoutRepositoryProvider);
                    switch (action) {
                      case 'reorder':
                        onLongPressHeader();
                      case 'showcase':
                        await context.push('/exercises/${exercise.exerciseId}');
                      case 'notes':
                        await _editNotesAndRest(context, ref);
                      case 'superset':
                        await _linkSupersetDialog(context, ref);
                      case 'unsuperset':
                        await repo.setWorkoutExerciseSuperset(
                          workoutExerciseIds: [exercise.id],
                          supersetGroupId: null,
                        );
                      case 'replace':
                        final picked = await Navigator.of(context)
                            .push<List<String>>(
                              MaterialPageRoute(
                                builder: (_) => const ExerciseLibraryScreen(
                                  pickerMode: true,
                                  allowMultiSelect: false,
                                ),
                              ),
                            );
                        if (picked != null && picked.isNotEmpty) {
                          await repo.replaceWorkoutExercise(
                            workoutExerciseId: exercise.id,
                            newExerciseId: picked.first,
                          );
                        }
                      case 'plates':
                        await context.push('/utilities/plates');
                      case 'remove':
                        await repo.removeWorkoutExercise(exercise.id);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'reorder',
                      child: Text('Reorder Exercises'),
                    ),
                    const PopupMenuItem(
                      value: 'showcase',
                      child: Text('Exercise Showcase'),
                    ),
                    const PopupMenuItem(
                      value: 'notes',
                      child: Text('Notes & Rest Timer'),
                    ),
                    const PopupMenuItem(
                      value: 'superset',
                      child: Text('Group Superset'),
                    ),
                    if (exercise.supersetGroupId != null)
                      const PopupMenuItem(
                        value: 'unsuperset',
                        child: Text('Remove from Superset'),
                      ),
                    const PopupMenuItem(
                      value: 'plates',
                      child: Text('Plate Calculator'),
                    ),
                    const PopupMenuItem(
                      value: 'replace',
                      child: Text('Replace Exercise'),
                    ),
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Remove Exercise'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (exercise.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(exercise.notes, style: theme.textTheme.bodySmall),
          ],
          if (overload != null && overload.recommendedWeightGrams > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: overload.shouldIncrease
                    ? AppColors.successSoft
                    : theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Row(
                children: [
                  Icon(
                    overload.shouldIncrease
                        ? Icons.trending_up
                        : Icons.info_outline,
                    size: 16,
                    color: overload.shouldIncrease
                        ? AppColors.success
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Suggested: ${UnitConverter.formatWeight(overload.recommendedWeightGrams, weightUnit)} — ${overload.reason}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          // Column Headers
          Row(
            children: [
              const SizedBox(width: 34, child: Text('SET')),
              const Expanded(flex: 2, child: Text('PREV')),
              if (exercise.exerciseType.tracksWeight)
                Expanded(flex: 2, child: Text(weightUnit.label.toUpperCase())),
              if (exercise.exerciseType.tracksReps)
                const Expanded(flex: 2, child: Text('REPS')),
              if (exercise.exerciseType.tracksDuration)
                const Expanded(flex: 2, child: Text('SEC')),
              if (exercise.exerciseType.tracksDistance)
                Expanded(
                  flex: 2,
                  child: Text(distanceUnit.label.toUpperCase()),
                ),
              if (showRpe && exercise.exerciseType.tracksReps)
                const SizedBox(width: 44, child: Text('RPE')),
              const SizedBox(width: 46),
            ],
          ),
          const SizedBox(height: 6),
          ...exercise.sets.asMap().entries.map((entry) {
            final idx = entry.key;
            final s = entry.value;
            return _WorkoutSetRow(
              key: ValueKey(s.id),
              index: idx,
              totalCount: exercise.sets.length,
              set: s,
              exercise: exercise,
              weightUnit: weightUnit,
              distanceUnit: distanceUnit,
              showRpe: showRpe,
              onToggleComplete: () => onToggleSet(s),
            );
          }),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: 'Add Set',
            icon: Icons.add,
            compact: true,
            variant: AppButtonVariant.secondary,
            onPressed: () =>
                ref.read(workoutRepositoryProvider).addSet(exercise.id),
          ),
        ],
      ),
    );
  }
}

class _WorkoutSetRow extends ConsumerStatefulWidget {
  const _WorkoutSetRow({
    super.key,
    required this.index,
    required this.totalCount,
    required this.set,
    required this.exercise,
    required this.weightUnit,
    required this.distanceUnit,
    required this.showRpe,
    required this.onToggleComplete,
  });

  final int index;
  final int totalCount;
  final WorkoutSetEntity set;
  final WorkoutExerciseEntity exercise;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final bool showRpe;
  final VoidCallback onToggleComplete;

  @override
  ConsumerState<_WorkoutSetRow> createState() => _WorkoutSetRowState();
}

class _WorkoutSetRowState extends ConsumerState<_WorkoutSetRow> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _repsCtrl;
  late final TextEditingController _durCtrl;
  late final TextEditingController _distCtrl;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(text: _formatWeightInput());
    _repsCtrl = TextEditingController(text: widget.set.reps?.toString() ?? '');
    _durCtrl = TextEditingController(
      text: widget.set.durationSeconds?.toString() ?? '',
    );
    _distCtrl = TextEditingController(text: _formatDistInput());
  }

  @override
  void didUpdateWidget(covariant _WorkoutSetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.set.weightGrams != widget.set.weightGrams &&
        !_weightCtrl.selection.isValid) {
      _weightCtrl.text = _formatWeightInput();
    }
    if (oldWidget.set.reps != widget.set.reps && !_repsCtrl.selection.isValid) {
      _repsCtrl.text = widget.set.reps?.toString() ?? '';
    }
  }

  String _formatWeightInput() {
    if (widget.set.weightGrams == null) return '';
    return UnitConverter.formatWeight(
      widget.set.weightGrams!,
      widget.weightUnit,
      includeUnit: false,
    );
  }

  String _formatDistInput() {
    if (widget.set.distanceMm == null) return '';
    return UnitConverter.formatDistance(
      widget.set.distanceMm!,
      widget.distanceUnit,
      includeUnit: false,
    );
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    _durCtrl.dispose();
    _distCtrl.dispose();
    super.dispose();
  }

  Future<void> _persist(WorkoutSetEntity next) async {
    await ref.read(workoutRepositoryProvider).updateSet(next);
  }

  String _previousDisplay() {
    final p = widget.set.previous;
    if (p == null) return '—';
    if (widget.exercise.exerciseType.tracksWeight &&
        p.weightGrams != null &&
        p.reps != null) {
      return '${UnitConverter.formatWeight(p.weightGrams!, widget.weightUnit, includeUnit: false)}×${p.reps}';
    }
    if (widget.exercise.exerciseType.tracksReps && p.reps != null) {
      return '${p.reps}r';
    }
    if (widget.exercise.exerciseType.tracksDuration &&
        p.durationSeconds != null) {
      return UnitConverter.formatDuration(p.durationSeconds!);
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.set;
    final theme = Theme.of(context);
    final badge = s.setType.shortBadge.isEmpty
        ? '${widget.index + 1}'
        : s.setType.shortBadge;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      decoration: BoxDecoration(
        color: s.isCompleted ? AppColors.successSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Row(
        children: [
          PopupMenuButton<String>(
            onSelected: (action) async {
              final repo = ref.read(workoutRepositoryProvider);
              if (action.startsWith('type:')) {
                final type = SetType.fromDb(action.substring(5));
                await _persist(s.copyWith(setType: type));
              } else if (action == 'dup') {
                await repo.duplicateSet(s.id);
              } else if (action == 'up' && widget.index > 0) {
                final ids = widget.exercise.sets.map((e) => e.id).toList();
                final moved = ids.removeAt(widget.index);
                ids.insert(widget.index - 1, moved);
                await repo.reorderSets(widget.exercise.id, ids);
              } else if (action == 'down' &&
                  widget.index < widget.totalCount - 1) {
                final ids = widget.exercise.sets.map((e) => e.id).toList();
                final moved = ids.removeAt(widget.index);
                ids.insert(widget.index + 1, moved);
                await repo.reorderSets(widget.exercise.id, ids);
              } else if (action == 'del') {
                await repo.deleteSet(s.id);
              }
            },
            itemBuilder: (_) => [
              ...SetType.values.map(
                (t) => PopupMenuItem(
                  value: 'type:${t.dbValue}',
                  child: Text('Type: ${t.label}'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'dup', child: Text('Duplicate Set')),
              if (widget.index > 0)
                const PopupMenuItem(value: 'up', child: Text('Move Up')),
              if (widget.index < widget.totalCount - 1)
                const PopupMenuItem(value: 'down', child: Text('Move Down')),
              const PopupMenuItem(value: 'del', child: Text('Delete Set')),
            ],
            child: Container(
              width: 30,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text(badge, style: theme.textTheme.labelLarge),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 2,
            child: Text(
              _previousDisplay(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFeatures: AppTypography.tabular,
              ),
            ),
          ),
          if (widget.exercise.exerciseType.tracksWeight)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextField(
                  controller: _weightCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: AppTypography.tabular,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim());
                    _persist(
                      s.copyWith(
                        weightGrams: () => parsed == null
                            ? null
                            : UnitConverter.weightToGrams(
                                parsed,
                                widget.weightUnit,
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (widget.exercise.exerciseType.tracksReps)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextField(
                  controller: _repsCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: AppTypography.tabular,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (v) {
                    _persist(s.copyWith(reps: () => int.tryParse(v.trim())));
                  },
                ),
              ),
            ),
          if (widget.exercise.exerciseType.tracksDuration)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextField(
                  controller: _durCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'sec',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (v) {
                    _persist(
                      s.copyWith(durationSeconds: () => int.tryParse(v.trim())),
                    );
                  },
                ),
              ),
            ),
          if (widget.exercise.exerciseType.tracksDistance)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextField(
                  controller: _distCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim());
                    _persist(
                      s.copyWith(
                        distanceMm: () => parsed == null
                            ? null
                            : UnitConverter.distanceToMm(
                                parsed,
                                widget.distanceUnit,
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (widget.showRpe && widget.exercise.exerciseType.tracksReps)
            PopupMenuButton<int?>(
              onSelected: (rpeTenths) =>
                  _persist(s.copyWith(rpeTenths: () => rpeTenths)),
              itemBuilder: (_) => [
                const PopupMenuItem<int?>(
                  value: null,
                  child: Text('Clear RPE'),
                ),
                ...const [60, 65, 70, 75, 80, 85, 90, 95, 100].map(
                  (r) => PopupMenuItem<int?>(
                    value: r,
                    child: Text('RPE ${(r / 10).toStringAsFixed(1)}'),
                  ),
                ),
              ],
              child: Container(
                width: 40,
                height: 36,
                alignment: Alignment.center,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: Text(
                  s.rpeTenths == null
                      ? 'RPE'
                      : (s.rpeTenths! / 10).toStringAsFixed(1),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ),
          SizedBox(
            width: 44,
            height: 38,
            child: Material(
              color: s.isCompleted
                  ? AppColors.success
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: InkWell(
                onTap: widget.onToggleComplete,
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Icon(
                  Icons.check,
                  color: s.isCompleted
                      ? Colors.white
                      : theme.colorScheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
