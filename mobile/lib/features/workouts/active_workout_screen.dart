import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/workouts/workout_phase_section.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/pr_celebration_overlay.dart';
import 'package:ironlog/core/widgets/superset_mark.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/widgets/dispose_with_dialog.dart';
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

  /// Wall clock, moved every second. Only the widgets that show a running time
  /// listen to it, so the exercise list is not rebuilt each second.
  final _nowMs = ValueNotifier<int>(
    DateTime.now().toUtc().millisecondsSinceEpoch,
  );
  int _lastRestRemaining = 0;
  bool _restAlertFiredForCurrentTimer = false;
  final Map<String, GlobalKey> _exerciseKeys = {};
  bool _finishing = false;
  bool _reorderMode = false;
  String? _encouragementMessage;
  Timer? _encouragementTimer;
  PrCelebrationPayload? _activePrCelebration;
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
    if (!mounted) return;
    await feedback.setKeepScreenAwake(settings.keepScreenAwake);
    if (!mounted) return;
    final active = ref.read(activeWorkoutProvider).asData?.value;
    if (active != null) {
      await feedback.showActiveWorkoutOngoing(
        workoutName: active.workout.name,
        subtitle: '${countOf(active.completedSetCount, 'set')} done. Tap to return.',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncRestTimerOnResume());
      if (mounted) {
        _nowMs.value = DateTime.now().toUtc().millisecondsSinceEpoch;
      }
    }
  }

  Future<void> _syncRestTimerOnResume() async {
    final feedback = _feedbackService;
    if (feedback == null) return;
    final firedTargetMs = await feedback.consumeFiredAlarmTargetMs();
    if (!mounted) return;
    final detail = ref.read(activeWorkoutProvider).asData?.value;
    if (detail == null) return;
    final w = detail.workout;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final targetMs = w.computeRestTargetAtMs();
    if (w.activeTimerDurationSeconds != null &&
        !w.activeTimerPaused &&
        ((firedTargetMs != null && targetMs != null && firedTargetMs == targetMs) ||
            w.computeRestRemainingSeconds(nowMs) == 0)) {
      _restAlertFiredForCurrentTimer = true;
      await ref.read(workoutRepositoryProvider).setRestTimer(
        workoutId: w.id,
        startedAtMs: null,
        targetAtMs: null,
        durationSeconds: null,
        remainingSeconds: null,
        isPaused: false,
        exerciseId: null,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _encouragementTimer?.cancel();
    _nowMs.dispose();
    _feedbackService?.setKeepScreenAwake(false);
    super.dispose();
  }

  void _showEncouragement(String message) {
    if (!mounted) return;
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
          final targetMs = w.computeRestTargetAtMs();
          String targetExName = '';
          if (w.activeTimerExerciseId != null &&
              w.activeTimerExerciseId != '__muscle_transition__') {
            for (final ex in detail.exercises) {
              if (ex.id == w.activeTimerExerciseId) {
                targetExName = ex.exerciseName;
                break;
              }
            }
          }
          unawaited(
            ref
                .read(feedbackServiceProvider)
                .playRestAlert(
                  soundEnabled: settings?.timerSoundEnabled ?? true,
                  soundKey: settings?.timerSoundKey ?? 'cling',
                  volumePercent: settings?.timerVolume ?? 85,
                  hapticEnabled: settings?.hapticFeedback ?? true,
                  notificationEnabled:
                      settings?.restCompletionNotification ?? true,
                  vibratePattern:
                      (settings?.vibrationPattern ?? RestVibrationPattern.pulse)
                          .dbValue,
                  exerciseName: targetExName,
                  targetAtMs: targetMs,
                ),
          );
          unawaited(
            ref
                .read(workoutRepositoryProvider)
                .setRestTimer(
                  workoutId: w.id,
                  startedAtMs: null,
                  targetAtMs: null,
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
    _nowMs.value = nextNow;
  }

  WorkoutInteractionCoordinator get _coordinator =>
      WorkoutInteractionCoordinator(
        workoutRepository: ref.read(workoutRepositoryProvider),
        feedbackService: ref.read(feedbackServiceProvider),
        prRepository: ref.read(personalRecordRepositoryProvider),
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
    if (picked == null || picked.isEmpty || !mounted) return;
    final repo = ref.read(workoutRepositoryProvider);
    for (final exId in picked) {
      await repo.addExerciseToWorkout(workoutId: workoutId, exerciseId: exId);
    }
  }

  Future<void> _editWorkoutMeta(WorkoutEntity w) async {
    final nameCtrl = TextEditingController(text: w.name);
    final notesCtrl = TextEditingController(text: w.notes);
    final shownSeconds = w.durationSeconds > 0
        ? w.durationSeconds
        : w.computeElapsedSeconds(_nowMs.value);
    final shownMinutes = '${(shownSeconds / 60).round()}';
    final durCtrl = TextEditingController(text: shownMinutes);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => DisposeWithDialog(
        notifiers: [nameCtrl, notesCtrl, durCtrl],
        child: AlertDialog(
          title: const Text('Edit Workout Details'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(controller: nameCtrl, label: 'Workout Name'),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: durCtrl,
                label: 'Minutes (0 = use the clock)',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: notesCtrl,
                label: 'Notes',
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
      ),
    );
    if (ok == true) {
      // The field shows the running time. Saving it back untouched would freeze
      // the workout at that length, so only a changed value is an override.
      final typed = durCtrl.text.trim();
      final mins = typed == shownMinutes
          ? null
          : (typed.isEmpty ? 0 : int.tryParse(typed));
      await ref
          .read(workoutRepositoryProvider)
          .updateWorkoutMeta(
            workoutId: w.id,
            name: nameCtrl.text.trim(),
            notes: notesCtrl.text.trim(),
            durationSeconds: mins == null || mins < 0 ? null : mins * 60,
          );
    }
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
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The workout could not be finished. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _discardWorkout(String workoutId) async {
    final confirm = await AppDialog.confirm(
      context: context,
      title: 'Discard Workout?',
      message: 'All sets of this workout are deleted for good.',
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

  Widget _phaseSection(WorkoutDetailEntity detail, WorkoutPhase phase) => WorkoutPhaseMinutes(
    phase: phase,
    activities: detail.phase(phase),
    onChanged: (minutes) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(workoutRepositoryProvider).setPhaseMinutes(detail.workout.id, phase, minutes);
      } catch (_) {
        messenger.showSnackBar(const SnackBar(content: Text('This could not be saved. Please try again.')));
      }
    },
  );

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeWorkoutProvider);
    ref.listen(activeWorkoutProvider, (previous, next) {
      // Finished without a tap on "Finish": the screen may go dark again.
      if (previous?.value != null && next.hasValue && next.value == null) _feedbackService?.setKeepScreenAwake(false);
    });
    final profile = ref.watch(userProfileProvider).asData?.value;
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    final theme = Theme.of(context);

    return activeAsync.when(
      loading: () => const Scaffold(body: AppLoadingIndicator()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: const AppErrorView(message: 'The workout could not be loaded.'),
      ),
      data: (detail) {
        if (detail == null) {
          final finished = ref.watch(autoFinishedWorkoutProvider).value;
          if (finished != null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Workout')),
              body: AppEmptyState(
                icon: Icons.timer_off_outlined,
                title: '${finished.name} Finished',
                message: autoFinishedText(finished),
                actionLabel: 'View Workout',
                onAction: () {
                  ref.read(workoutRepositoryProvider).dismissAutoFinished();
                  context.pushReplacement('/history/${finished.workoutId}');
                },
              ),
            );
          }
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
        bool hasRestTimerAt(int nowMs) =>
            w.activeTimerDurationSeconds != null &&
            (w.computeRestRemainingSeconds(nowMs) > 0 || w.activeTimerPaused);

        final supersetOrder = supersetNumbers(detail.exercises.map((e) => e.supersetGroupId));

        final effectiveBw = w.bodyweightGramsSnapshot ?? profile?.currentWeightGrams;
        final volDisplay = formatVolume(
          detail.effectiveTotalVolumeGramReps(overrideBodyweightGrams: effectiveBw),
          weightUnit,
        );

        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
            leading: IconButton(
              tooltip: 'Minimize Workout',
              icon: const Icon(Icons.keyboard_arrow_down),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
            title: Semantics(
              button: true,
              hint: 'Edit workout details',
              child: GestureDetector(
                onTap: () => _editWorkoutMeta(w),
                child: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            actions: [
              ValueListenableBuilder(
                valueListenable: _nowMs,
                builder: (context, nowMs, _) {
                  final hasRestTimer = hasRestTimerAt(nowMs);
                  return IconButton(
                    tooltip: hasRestTimer ? 'Hide Rest Timer' : 'Start Rest Timer',
                    icon: Icon(hasRestTimer ? Icons.timer : Icons.timer_outlined),
                    color: hasRestTimer ? theme.colorScheme.primary : null,
                    onPressed: () {
                      unawaited(
                        ref
                            .read(feedbackServiceProvider)
                            .triggerLightHaptic(settings?.hapticFeedback ?? true),
                      );
                      if (hasRestTimer) {
                        _coordinator.skipRestTimer(w.id);
                      } else {
                        final firstEx = detail.exercises.isNotEmpty
                            ? detail.exercises.first
                            : null;
                        final manualDuration = settings?.defaultRestSeconds ?? 90;
                        final smartDuration =
                            (settings?.restTimerMode ?? RestTimerMode.auto) ==
                                    RestTimerMode.auto &&
                                firstEx != null
                            ? TrainingCalculators.recommendRestSeconds(
                                exerciseName: firstEx.exerciseName,
                                equipment: firstEx.equipment,
                                exerciseType: firstEx.exerciseType,
                                primaryMuscleSlug: firstEx.primaryMuscleSlug,
                              )
                            : manualDuration;
                        _coordinator.startRestTimer(
                          workoutId: w.id,
                          durationSeconds: smartDuration,
                          exerciseName: firstEx?.exerciseName ?? 'Workout',
                          exerciseId: firstEx?.id,
                          soundEnabled: settings?.timerSoundEnabled ?? true,
                          hapticEnabled: settings?.hapticFeedback ?? true,
                          notificationEnabled:
                              settings?.restCompletionNotification ?? true,
                          soundKey: settings?.timerSoundKey ?? 'cling',
                          vibrationPattern:
                              settings?.vibrationPattern ??
                              RestVibrationPattern.pulse,
                          timerVolume: settings?.timerVolume ?? 85,
                        );
                      }
                    },
                  );
                },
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
                        child: ValueListenableBuilder(
                          valueListenable: _nowMs,
                          builder: (context, nowMs, _) => _TelemetryItem(
                            label: w.isPaused ? 'Paused' : 'Duration',
                            value: UnitConverter.formatClockDuration(
                              w.computeElapsedSeconds(nowMs),
                            ),
                          ),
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
                          value: volDisplay,
                        ),
                      ),
                      IconButton(
                        tooltip: w.isPaused ? 'Resume Clock' : 'Pause Clock',
                        icon: Icon(w.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                        onPressed: () {
                          unawaited(
                            ref.read(feedbackServiceProvider).triggerLightHaptic(settings?.hapticFeedback ?? true),
                          );
                          ref.read(workoutRepositoryProvider).togglePauseWorkout(w.id);
                        },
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
                ValueListenableBuilder(
                  valueListenable: _nowMs,
                  builder: (context, nowMs, _) {
                    if (!hasRestTimerAt(nowMs)) return const SizedBox.shrink();
                    return _RestTimerDock(
                      workout: w,
                      exercises: detail.exercises,
                      remainingSeconds: w.computeRestRemainingSeconds(nowMs),
                      onTogglePause: () => _coordinator.togglePauseRestTimer(
                        w,
                        'Next Set',
                        soundEnabled: settings?.timerSoundEnabled ?? true,
                        hapticEnabled: settings?.hapticFeedback ?? true,
                        notificationEnabled:
                            settings?.restCompletionNotification ?? true,
                        soundKey: settings?.timerSoundKey ?? 'cling',
                        vibrationPattern:
                            settings?.vibrationPattern ??
                            RestVibrationPattern.pulse,
                        timerVolume: settings?.timerVolume ?? 85,
                      ),
                      onAdjust: (delta) => _coordinator.adjustRestTimer(
                        workout: w,
                        deltaSeconds: delta,
                        exerciseName: 'Next Set',
                        soundEnabled: settings?.timerSoundEnabled ?? true,
                        hapticEnabled: settings?.hapticFeedback ?? true,
                        notificationEnabled:
                            settings?.restCompletionNotification ?? true,
                        soundKey: settings?.timerSoundKey ?? 'cling',
                        vibrationPattern:
                            settings?.vibrationPattern ??
                            RestVibrationPattern.pulse,
                        timerVolume: settings?.timerVolume ?? 85,
                      ),
                      onSkip: () => _coordinator.skipRestTimer(w.id),
                      onReset: () => _coordinator.startRestTimer(
                        workoutId: w.id,
                        durationSeconds:
                            w.activeTimerDurationSeconds ??
                            settings?.defaultRestSeconds ??
                            90,
                        exerciseName: 'Next Set',
                        exerciseId: w.activeTimerExerciseId,
                        soundEnabled: settings?.timerSoundEnabled ?? true,
                        hapticEnabled: settings?.hapticFeedback ?? true,
                        notificationEnabled:
                            settings?.restCompletionNotification ?? true,
                        soundKey: settings?.timerSoundKey ?? 'cling',
                        vibrationPattern:
                            settings?.vibrationPattern ??
                            RestVibrationPattern.pulse,
                        timerVolume: settings?.timerVolume ?? 85,
                      ),
                    );
                  },
                ),

                // Exercises & Sets (inline collapse to short draggable cards on long-press)
                Expanded(
                  child: detail.exercises.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          children: [
                            _phaseSection(detail, WorkoutPhase.warmup),
                            const SizedBox(height: AppSpacing.md),
                            AppEmptyState(
                              icon: Icons.add_circle_outline,
                              title: 'Ready to Train',
                              message: 'Add exercises below to start logging sets, weights, and reps.',
                              actionLabel: 'Add Exercise',
                              onAction: () => _addExercise(w.id),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _phaseSection(detail, WorkoutPhase.cooldown),
                            const SizedBox(height: AppSpacing.sm),
                            AppButton(
                              label: 'Discard Workout',
                              icon: Icons.delete_outline,
                              variant: AppButtonVariant.destructiveText,
                              onPressed: () => _discardWorkout(w.id),
                            ),
                          ],
                        )
                      : ReorderableListView.builder(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: detail.exercises.length,
                          buildDefaultDragHandles: false,
                          onReorderStart: (_) {
                            unawaited(
                              ref
                                  .read(feedbackServiceProvider)
                                  .triggerLightHaptic(
                                    settings?.hapticFeedback ?? true,
                                  ),
                            );
                          },
                          proxyDecorator: (child, index, animation) {
                            return AnimatedBuilder(
                              animation: animation,
                              builder: (context, innerChild) {
                                final elev =
                                    lerpDouble(0, 12, animation.value) ?? 0;
                                return Material(
                                  color: Colors.transparent,
                                  elevation: elev,
                                  shadowColor: theme.colorScheme.primary
                                      .withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.lg,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.lg,
                                      ),
                                      border: Border.all(
                                        color: theme.colorScheme.primary,
                                        width: 1.6,
                                      ),
                                    ),
                                    child: innerChild,
                                  ),
                                );
                              },
                              child: child,
                            );
                          },
                          onReorderItem: (oldIndex, newIndex) async {
                            unawaited(
                              ref
                                  .read(feedbackServiceProvider)
                                  .triggerLightHaptic(
                                    settings?.hapticFeedback ?? true,
                                  ),
                            );
                            final ids = detail.exercises
                                .map((e) => e.id)
                                .toList();
                            final moved = ids.removeAt(oldIndex);
                            ids.insert(newIndex, moved);
                            await ref
                                .read(workoutRepositoryProvider)
                                .reorderWorkoutExercises(w.id, ids);
                          },
                          header: _reorderMode
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.swap_vert,
                                          size: 18,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Expanded(
                                          child: Text(
                                            'Drag to change the order',
                                            style: theme.textTheme.labelLarge,
                                          ),
                                        ),
                                        FilledButton.tonal(
                                          onPressed: () => setState(
                                            () => _reorderMode = false,
                                          ),
                                          child: const Text('Done'),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                  child: _phaseSection(detail, WorkoutPhase.warmup),
                                ),
                          footer: Column(
                            children: [
                              AppButton(
                                label: 'Add Exercise',
                                icon: Icons.add,
                                variant: AppButtonVariant.tonal,
                                onPressed: () => _addExercise(w.id),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                  bottom: AppSpacing.sm,
                                ),
                                child: _phaseSection(detail, WorkoutPhase.cooldown),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              AppButton(
                                label: 'Discard Workout',
                                icon: Icons.delete_outline,
                                variant: AppButtonVariant.destructiveText,
                                onPressed: () => _discardWorkout(w.id),
                              ),
                              const SizedBox(height: AppSpacing.xxl),
                            ],
                          ),
                          itemBuilder: (context, exIdx) {
                            final ex = detail.exercises[exIdx];
                            final ssIdx = ex.supersetGroupId == null
                                ? null
                                : supersetOrder[ex.supersetGroupId!];
                            final ssColor = ssIdx == null
                                ? null
                                : AppColors.supersetColors[ssIdx %
                                      AppColors.supersetColors.length];

                            if (_reorderMode) {
                              final doneCount = ex.sets
                                  .where((s) => s.isCompleted)
                                  .length;
                              return ReorderableDragStartListener(
                                key: ValueKey('ex-${ex.id}'),
                                index: exIdx,
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  child: AppCard(
                                    onTap: () =>
                                        setState(() => _reorderMode = false),
                                    borderColor:
                                        ssColor ??
                                        theme.colorScheme.primary.withValues(
                                          alpha: 0.4,
                                        ),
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
                                            '${exIdx + 1}',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        ExerciseIllustration(
                                          equipment: ex.equipment,
                                          exerciseType: ex.exerciseType,
                                          muscleSlug: ex.primaryMuscleSlug,
                                          exerciseId: ex.exerciseId,
                                          exerciseName: ex.exerciseName,
                                          size: 36,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                ex.exerciseName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    theme.textTheme.titleSmall,
                                              ),
                                              Text(
                                                '$doneCount of ${ex.sets.length} sets done',
                                                style:
                                                    theme.textTheme.labelSmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Icon(
                                          Icons.drag_handle,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }

                            final key = _exerciseKeys.putIfAbsent(
                              ex.id,
                              GlobalKey.new,
                            );
                            return ReorderableDelayedDragStartListener(
                              key: ValueKey('ex-${ex.id}'),
                              index: exIdx,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: KeyedSubtree(
                                  key: key,
                                  child: _WorkoutExerciseCard(
                                    workoutDetail: detail,
                                    effectiveBodyweightGrams: effectiveBw,
                                    exercise: ex,
                                  exerciseIndex: exIdx,
                                  supersetIndex: ssIdx,
                                  supersetColor: ssColor,
                                  weightUnit: weightUnit,
                                  distanceUnit: distanceUnit,
                                  hapticEnabled:
                                      settings?.hapticFeedback ?? true,
                                  onLongPressHeader: () {
                                    unawaited(
                                      ref
                                          .read(feedbackServiceProvider)
                                          .triggerLightHaptic(
                                            settings?.hapticFeedback ?? true,
                                          ),
                                    );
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
                                              settings?.hapticFeedback ?? true,
                                          restTimerEnabled:
                                              settings?.restTimerEnabled ??
                                              true,
                                          defaultRestSeconds:
                                              settings?.defaultRestSeconds ??
                                              90,
                                          betweenExercisesRestSeconds:
                                              settings
                                                  ?.betweenExercisesRestSeconds ??
                                              150,
                                          restTimerMode:
                                              settings?.restTimerMode ??
                                              RestTimerMode.auto,
                                          soundEnabled:
                                              settings?.timerSoundEnabled ??
                                              true,
                                          notificationEnabled:
                                              settings
                                                  ?.restCompletionNotification ??
                                              true,
                                          soundKey:
                                              settings?.timerSoundKey ??
                                              'cling',
                                          vibrationPattern:
                                              settings?.vibrationPattern ??
                                              RestVibrationPattern.pulse,
                                          timerVolume:
                                              settings?.timerVolume ?? 85,
                                          prSoundEnabled:
                                              settings?.prSoundEnabled ?? true,
                                          prSoundKey:
                                              settings?.prSoundKey ?? 'champion',
                                          prSoundVolume:
                                              settings?.prSoundVolume ?? 85,
                                          weightUnit: weightUnit,
                                        );
                                    if (res.encouragementMessage != null) {
                                      _showEncouragement(
                                        res.encouragementMessage!,
                                      );
                                    }
                                    if (res.prAchieved != null && mounted) {
                                      setState(
                                        () => _activePrCelebration =
                                            res.prAchieved,
                                      );
                                    }
                                    if (res.scrollToExerciseId != null) {
                                      await _scrollToExercise(
                                        res.scrollToExerciseId!,
                                      );
                                    }
                                  },
                                ),
                              ),
                            ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
            if (_activePrCelebration != null)
              PrCelebrationOverlay(
                key: ValueKey('pr-${_activePrCelebration!.dedupKey}'),
                payload: _activePrCelebration!,
                onDismissed: () {
                  if (mounted) {
                    setState(() => _activePrCelebration = null);
                  }
                },
              ),
          ],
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
    required this.exercises,
    required this.remainingSeconds,
    required this.onTogglePause,
    required this.onAdjust,
    required this.onSkip,
    required this.onReset,
  });

  final WorkoutEntity workout;
  final List<WorkoutExerciseEntity> exercises;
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

    WorkoutExerciseEntity? timerEx;
    if (workout.activeTimerExerciseId != null &&
        workout.activeTimerExerciseId != '__muscle_transition__') {
      for (final ex in exercises) {
        if (ex.id == workout.activeTimerExerciseId) {
          timerEx = ex;
          break;
        }
      }
    }

    final title = workout.activeTimerExerciseId == '__muscle_transition__' ? 'Rest before the next exercise' : 'Rest';

    final compactTextBtn = TextButton.styleFrom(
      minimumSize: const Size(48, 40),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      visualDensity: VisualDensity.compact,
    );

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
              Icon(Icons.timer, color: theme.colorScheme.primary, size: 22),
              const SizedBox(width: AppSpacing.xs),
              Text(
                UnitConverter.formatClockDuration(remainingSeconds),
                style: AppTypography.metric(
                  context,
                  size: 24,
                ).copyWith(color: theme.colorScheme.primary),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.labelLarge),
                    if (timerEx != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        timerEx.exerciseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: workout.activeTimerPaused ? 'Resume' : 'Pause',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: Icon(
                  workout.activeTimerPaused ? Icons.play_arrow : Icons.pause,
                ),
                onPressed: onTogglePause,
              ),
              IconButton(
                tooltip: 'Reset',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: const Icon(Icons.replay),
                onPressed: onReset,
              ),
              IconButton(
                tooltip: 'Skip Rest',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: const Icon(Icons.skip_next),
                onPressed: onSkip,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(value: progress, minHeight: 5),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                style: compactTextBtn,
                onPressed: () => onAdjust(-15),
                child: const Text('-15s'),
              ),
              TextButton(
                style: compactTextBtn,
                onPressed: () => onAdjust(15),
                child: const Text('+15s'),
              ),
              TextButton(
                style: compactTextBtn,
                onPressed: () => onAdjust(30),
                child: const Text('+30s'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WorkoutExerciseCard extends ConsumerWidget {
  const _WorkoutExerciseCard({
    required this.workoutDetail,
    this.effectiveBodyweightGrams,
    required this.exercise,
    required this.exerciseIndex,
    required this.supersetIndex,
    required this.supersetColor,
    required this.weightUnit,
    required this.distanceUnit,
    required this.hapticEnabled,
    required this.onLongPressHeader,
    required this.onToggleSet,
  });

  final WorkoutDetailEntity workoutDetail;
  final int? effectiveBodyweightGrams;
  final WorkoutExerciseEntity exercise;
  final int exerciseIndex;
  final int? supersetIndex;
  final Color? supersetColor;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final bool hapticEnabled;
  final VoidCallback onLongPressHeader;
  final ValueChanged<WorkoutSetEntity> onToggleSet;

  Future<void> _editNotesAndRest(BuildContext context, WidgetRef ref) async {
    final notesCtrl = TextEditingController(text: exercise.notes);
    var rest = exercise.restSeconds;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => DisposeWithDialog(
        notifiers: [notesCtrl],
        child: StatefulBuilder(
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
                Text('Rest: ${formatHold(rest)}'),
                Slider(
                  value: rest.toDouble().clamp(0, 300),
                  min: 0,
                  max: 300,
                  divisions: 20,
                  label: formatHold(rest),
                  onChanged: (v) => setState(() => rest = v.round()),
                ),
                Builder(
                  builder: (_) {
                    final autoRec = TrainingCalculators.recommendRestSeconds(
                      exerciseName: exercise.exerciseName,
                      equipment: exercise.equipment,
                      exerciseType: exercise.exerciseType,
                      primaryMuscleSlug: exercise.primaryMuscleSlug,
                    );
                    return TextButton.icon(
                      onPressed: () => setState(() => rest = autoRec),
                      icon: const Icon(Icons.auto_awesome, size: 16),
                      label: Text('Use Recommended (${formatHold(autoRec)})'),
                    );
                  },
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
      ),
    );
    if (ok == true) {
      final repo = ref.read(workoutRepositoryProvider);
      await repo.updateWorkoutExerciseNotes(exercise.id, notesCtrl.text.trim());
      await repo.updateWorkoutExerciseRest(exercise.id, rest);
    }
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
          title: const Text('Superset'),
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
        // A warm-up says nothing about the weight to work with.
        .where((s) => s.previous != null && s.setType.isWorkingSet)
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
            targetSetCount: exercise.sets.where((s) => s.setType.isWorkingSet).length.clamp(1, 6),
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
          Row(
            children: [
              InkWell(
                key: ValueKey('ex-icon-${exercise.id}'),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => context.push('/exercises/${exercise.exerciseId}'),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: ExerciseIllustration(
                    equipment: exercise.equipment,
                    exerciseType: exercise.exerciseType,
                    muscleSlug: exercise.primaryMuscleSlug,
                    exerciseId: exercise.exerciseId,
                    exerciseName: exercise.exerciseName,
                    size: 52,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      InkWell(
                      key: ValueKey('ex-title-${exercise.id}'),
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      onTap: () => context.push('/exercises/${exercise.exerciseId}'),
                      child: Text(exercise.exerciseName, style: theme.textTheme.titleMedium),
                    ),
                    if (supersetIndex case final superset?) ...[
                      const SizedBox(height: 2),
                      SupersetMark(superset),
                    ],
                    const SizedBox(height: 2),
                    Text(_facts(), style: theme.textTheme.bodySmall),
                    if (exercise.calculationProfile.supportsPerHandPairInput &&
                        !exercise.calculationProfile.isUnilateral) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      AppChip(
                        label: exercise.loadInputMode == LoadInputMode.perHand
                            ? 'Weight of one dumbbell'
                            : 'Weight of both dumbbells',
                        icon: Icons.swap_horiz_rounded,
                        onTap: () => ref
                            .read(workoutRepositoryProvider)
                            .updateWorkoutExerciseLoadInputMode(
                              exercise.id,
                              exercise.loadInputMode == LoadInputMode.perHand
                                  ? LoadInputMode.combinedTotal
                                  : LoadInputMode.perHand,
                            ),
                      ),
                    ],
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
                      case 'remove':
                        await repo.removeWorkoutExercise(exercise.id);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'reorder',
                      child: Text('Change the Order'),
                    ),
                    const PopupMenuItem(
                      value: 'showcase',
                      child: Text('How to Do It'),
                    ),
                    const PopupMenuItem(
                      value: 'notes',
                      child: Text('Note and Rest'),
                    ),
                    const PopupMenuItem(
                      value: 'superset',
                      child: Text('Superset with…'),
                    ),
                    if (exercise.supersetGroupId != null)
                      PopupMenuItem(
                        value: 'unsuperset',
                        child: Text(
                          'Remove from Superset',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'replace',
                      child: Text('Replace Exercise'),
                    ),
                    PopupMenuItem(
                      value: 'remove',
                      child: Text(
                        'Remove Exercise',
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          if (exercise.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(exercise.notes, style: theme.textTheme.bodySmall),
          ],
          if (overload != null && overload.recommendedWeightGrams > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  overload.shouldIncrease ? Icons.trending_up_rounded : Icons.lightbulb_outline_rounded,
                  size: 18,
                  color: overload.shouldIncrease ? AppColors.success : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Try ${UnitConverter.formatWeight(overload.recommendedWeightGrams, weightUnit)}. ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: overload.reason),
                      ],
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          DefaultTextStyle.merge(
            style: theme.textTheme.labelSmall,
            child: Row(
            children: [
              const SizedBox(width: 34, child: Text('Set')),
              const Expanded(flex: 2, child: Text('Last')),
              if (exercise.exerciseType.tracksWeight)
                Expanded(flex: 2, child: Text(weightUnit.label, textAlign: TextAlign.center)),
              if (exercise.exerciseType.tracksReps)
                const Expanded(flex: 2, child: Text('Reps', textAlign: TextAlign.center)),
              if (exercise.exerciseType.tracksDuration)
                const Expanded(flex: 2, child: Text('Seconds', textAlign: TextAlign.center)),
              if (exercise.exerciseType.tracksDistance)
                Expanded(
                  flex: 2,
                  child: Text(distanceUnit.label, textAlign: TextAlign.center),
                ),
              const SizedBox(width: 48),
            ],
          ),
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
              hapticEnabled: hapticEnabled,
              onToggleComplete: (latestSet) => onToggleSet(latestSet),
            );
          }),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: 'Add Set',
            icon: Icons.add,
            compact: true,
            variant: AppButtonVariant.secondary,
            onPressed: () {
              unawaited(
                ref
                    .read(feedbackServiceProvider)
                    .triggerLightHaptic(hapticEnabled),
              );
              ref.read(workoutRepositoryProvider).addSet(exercise.id);
            },
          ),
        ],
      ),
    );
  }

  /// "1:30 min rest · 1,200 kg", and what else counts for the volume.
  String _facts() {
    final profile = exercise.calculationProfile;
    final bodyweight = workoutDetail.workout.bodyweightGramsSnapshot ?? effectiveBodyweightGrams ?? 0;
    final totals = ExerciseCalculationEngine.calculateWorkoutExercise(
      profile: profile,
      sets: exercise.sets,
      bodyweightGrams: bodyweight == 0 ? null : bodyweight,
      loadInputMode: exercise.loadInputMode,
      excludeWarmupsFromWorking: false,
    );
    final holdSeconds = totals.rawAllSetsDurationSeconds > 0
        ? totals.rawAllSetsDurationSeconds
        : totals.totalDurationSeconds;
    final volume = totals.combinedDisplayVolumeGramReps;
    return [
      if (exercise.restSeconds > 0) '${formatHold(exercise.restSeconds)} rest',
      if (profile.isDurationBased) ...[
        if (holdSeconds > 0) '${formatHold(holdSeconds)} in total',
      ] else if (volume > 0)
        formatVolume(volume, weightUnit)
      else if (totals.totalReps > 0)
        countOf(totals.totalReps, 'rep'),
      if (profile.isUnilateral) 'each side',
      if (profile.dependsOnBodyweight)
        bodyweight > 0
            ? 'your ${UnitConverter.formatWeight(bodyweight, weightUnit)} count too'
            : 'add your weight in the profile to count it',
    ].join(' · ');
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
    required this.hapticEnabled,
    required this.onToggleComplete,
  });

  final int index;
  final int totalCount;
  final WorkoutSetEntity set;
  final WorkoutExerciseEntity exercise;
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final bool hapticEnabled;
  final ValueChanged<WorkoutSetEntity> onToggleComplete;

  @override
  ConsumerState<_WorkoutSetRow> createState() => _WorkoutSetRowState();
}

class _WorkoutSetRowState extends ConsumerState<_WorkoutSetRow> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _repsCtrl;
  late final TextEditingController _durCtrl;
  late final TextEditingController _distCtrl;
  final FocusNode _weightFocus = FocusNode();
  final FocusNode _repsFocus = FocusNode();
  final FocusNode _durFocus = FocusNode();
  final FocusNode _distFocus = FocusNode();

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
        !_weightFocus.hasFocus) {
      _weightCtrl.text = _formatWeightInput();
    }
    if (oldWidget.set.reps != widget.set.reps && !_repsFocus.hasFocus) {
      _repsCtrl.text = widget.set.reps?.toString() ?? '';
    }
    if (oldWidget.set.durationSeconds != widget.set.durationSeconds &&
        !_durFocus.hasFocus) {
      _durCtrl.text = widget.set.durationSeconds?.toString() ?? '';
    }
    if (oldWidget.set.distanceMm != widget.set.distanceMm &&
        !_distFocus.hasFocus) {
      _distCtrl.text = _formatDistInput();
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
    _weightFocus.dispose();
    _repsFocus.dispose();
    _durFocus.dispose();
    _distFocus.dispose();
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    _durCtrl.dispose();
    _distCtrl.dispose();
    super.dispose();
  }

  Future<void> _persist(WorkoutSetEntity next) async {
    await ref.read(workoutRepositoryProvider).updateSet(next);
  }

  /// The set as shown in the row. Every edit saves all fields from here: the
  /// widget's own copy can still miss a field typed a moment ago.
  WorkoutSetEntity _snapshotWithLiveControllers(WorkoutSetEntity base) {
    int? parsedWeight = base.weightGrams;
    if (widget.exercise.exerciseType.tracksWeight) {
      final rawW = _weightCtrl.text.trim();
      if (rawW.isEmpty) {
        parsedWeight = null;
      } else if (rawW != _formatWeightInput()) {
        // The text is rounded, so an untouched one must not replace the value.
        final pW = parseDecimalInput(rawW);
        if (pW != null) {
          parsedWeight = UnitConverter.weightToGrams(
            pW < 0 ? 0.0 : pW,
            widget.weightUnit,
          );
        }
      }
    }

    int? parsedReps = base.reps;
    if (widget.exercise.exerciseType.tracksReps) {
      final rawR = _repsCtrl.text.trim();
      if (rawR.isEmpty) {
        parsedReps = null;
      } else {
        final pR = int.tryParse(rawR);
        if (pR != null) {
          parsedReps = pR < 0 ? 0 : pR;
        }
      }
    }

    int? parsedDur = base.durationSeconds;
    if (widget.exercise.exerciseType.tracksDuration) {
      final rawD = _durCtrl.text.trim();
      if (rawD.isEmpty) {
        parsedDur = null;
      } else {
        final pD = int.tryParse(rawD);
        if (pD != null) {
          parsedDur = pD < 0 ? 0 : pD;
        }
      }
    }

    int? parsedDist = base.distanceMm;
    if (widget.exercise.exerciseType.tracksDistance) {
      final rawDist = _distCtrl.text.trim();
      if (rawDist.isEmpty) {
        parsedDist = null;
      } else if (rawDist != _formatDistInput()) {
        final pDist = parseDecimalInput(rawDist);
        if (pDist != null) {
          parsedDist = UnitConverter.distanceToMm(
            pDist < 0 ? 0.0 : pDist,
            widget.distanceUnit,
          );
        }
      }
    }

    return base.copyWith(
      weightGrams: () => parsedWeight,
      reps: () => parsedReps,
      durationSeconds: () => parsedDur,
      distanceMm: () => parsedDist,
    );
  }

  String _previousDisplay() {
    final p = widget.set.previous;
    if (p == null) return '—';
    if (widget.exercise.exerciseType.tracksWeight && p.weightGrams != null) {
      final wStr = UnitConverter.formatWeight(
        p.weightGrams!,
        widget.weightUnit,
        includeUnit: false,
      );
      if (p.reps != null) return '$wStr×${p.reps}';
      return '$wStr ${widget.weightUnit.label}';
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
        ? '${widget.exercise.sets.take(widget.index + 1).where((e) => e.setType.shortBadge.isEmpty).length}'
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
            tooltip: 'Set menu',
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
                await _confirmAndDeleteSet(context, s);
              }
            },
            itemBuilder: (_) => [
              ...SetType.values.map(
                (t) => PopupMenuItem(
                  value: 'type:${t.dbValue}',
                  child: Text(t.label),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'dup', child: Text('Duplicate Set')),
              if (widget.index > 0)
                const PopupMenuItem(value: 'up', child: Text('Move Up')),
              if (widget.index < widget.totalCount - 1)
                const PopupMenuItem(value: 'down', child: Text('Move Down')),
              PopupMenuItem(
                value: 'del',
                child: Text(
                  'Delete Set',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            child: Container(
              width: 34,
              height: 44,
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
                  focusNode: _weightFocus,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: AppTypography.tabular,
                  ),
                  decoration: const InputDecoration(
                    hintText: '—',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (v) {
                    final live = _snapshotWithLiveControllers(s);
                    final grams = live.weightGrams;
                    if (grams != null && grams > 0 && !s.isCompleted) {
                      unawaited(
                        ref
                            .read(workoutRepositoryProvider)
                            .updateSetAndCascadeWeight(
                              editedSet: live,
                              weightGrams: grams,
                              stepGrams: 0,
                            ),
                      );
                    } else {
                      _persist(live);
                    }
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
                  focusNode: _repsFocus,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: AppTypography.tabular,
                  ),
                  decoration: const InputDecoration(
                    hintText: '—',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (_) => _persist(_snapshotWithLiveControllers(s)),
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
                  focusNode: _durFocus,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'sec',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (_) => _persist(_snapshotWithLiveControllers(s)),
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
                  focusNode: _distFocus,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: '—',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (_) => _persist(_snapshotWithLiveControllers(s)),
                ),
              ),
            ),
          SizedBox(
            width: 48,
            height: 44,
            child: Semantics(
              button: true,
              checked: s.isCompleted,
              label: 'Set $badge done',
              child: Material(
              color: s.isCompleted
                  ? AppColors.success
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: InkWell(
                onTap: () =>
                    widget.onToggleComplete(_snapshotWithLiveControllers(s)),
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Icon(
                  Icons.check,
                  color: s.isCompleted
                      ? Colors.white
                      : theme.colorScheme.onSurfaceVariant,
                  size: 19,
                ),
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndDeleteSet(
    BuildContext context,
    WorkoutSetEntity set,
  ) async {
    final hasEnteredData = set.isCompleted ||
        (set.weightGrams != null && set.weightGrams! > 0) ||
        (set.reps != null && set.reps! > 0) ||
        (set.durationSeconds != null && set.durationSeconds! > 0);
    if (hasEnteredData) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete This Set?'),
          content: const Text(
            'Its weight and reps are removed from this workout.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor:
                    Theme.of(ctx).colorScheme.error.withValues(alpha: 0.14),
                foregroundColor: Theme.of(ctx).colorScheme.error,
              ),
              child: Text(
                'Delete Set',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted) return;
    await ref.read(workoutRepositoryProvider).deleteSet(set.id);
  }
}
