import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/workouts/workout_phase_section.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:uuid/uuid.dart';

class EditCompletedWorkoutScreen extends ConsumerStatefulWidget {
  const EditCompletedWorkoutScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  ConsumerState<EditCompletedWorkoutScreen> createState() =>
      _EditCompletedWorkoutScreenState();
}

class _EditCompletedWorkoutScreenState
    extends ConsumerState<EditCompletedWorkoutScreen> {
  final _nameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _durMinCtrl = TextEditingController();
  WorkoutDetailEntity? _detail;
  List<WorkoutExerciseEntity> _exercises = [];
  List<WorkoutPhaseActivityEntity> _phases = [];
  bool _saving = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final WorkoutDetailEntity detail;
    try {
      detail = await ref
          .read(workoutRepositoryProvider)
          .getWorkoutDetail(widget.workoutId);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
      return;
    }
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _nameCtrl.text = detail.workout.name;
      _notesCtrl.text = detail.workout.notes;
      _durMinCtrl.text = _minutesText(detail.workout);
      _exercises = List.from(detail.exercises);
      _phases = List.of(detail.phaseActivities);
    });
  }

  static String _minutesText(WorkoutEntity w) =>
      (w.durationSeconds / 60).round().toString();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    _durMinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final detail = _detail;
    if (detail == null) return;
    setState(() => _saving = true);
    try {
      // The field shows whole minutes: only a changed value replaces the seconds.
      final typed = _durMinCtrl.text.trim();
      final minutes = typed == _minutesText(detail.workout)
          ? null
          : int.tryParse(typed);
      final updatedWorkout = WorkoutEntity(
        id: detail.workout.id,
        routineId: detail.workout.routineId,
        name: _nameCtrl.text.trim(),
        startedAtMs: detail.workout.startedAtMs,
        endedAtMs: detail.workout.endedAtMs,
        durationSeconds: minutes == null
            ? detail.workout.durationSeconds
            : (minutes * 60).clamp(1, 864000),
        status: WorkoutStatus.completed,
        notes: _notesCtrl.text.trim(),
        bodyweightGramsSnapshot: detail.workout.bodyweightGramsSnapshot,
        createdAtMs: detail.workout.createdAtMs,
        updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );

      await ref
          .read(workoutRepositoryProvider)
          .saveEditedCompletedWorkout(
            WorkoutDetailEntity(
              workout: updatedWorkout,
              exercises: _exercises,
              phaseActivities: _phases,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The workout could not be saved. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// A typed whole number of 0 or more, or null.
  static int? _wholeNumber(String text) {
    final value = int.tryParse(text.trim());
    return value == null || value >= 0 ? value : 0;
  }

  Future<void> _deleteSetAt(int exIdx, int sIdx) async {
    final ex = _exercises[exIdx];
    final target = ex.sets[sIdx];
    final hasData = target.isCompleted ||
        (target.weightGrams != null && target.weightGrams! > 0) ||
        (target.reps != null && target.reps! > 0) ||
        (target.durationSeconds != null && target.durationSeconds! > 0);
    if (hasData) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete This Set?'),
          content: const Text(
            'Your statistics change with it when you save.',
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
                'Delete',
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
    final nextSets = List<WorkoutSetEntity>.from(ex.sets)..removeAt(sIdx);
    final renumbered = <WorkoutSetEntity>[
      for (var i = 0; i < nextSets.length; i++)
        nextSets[i].copyWith(sortOrder: i),
    ];
    setState(() {
      _exercises[exIdx] = ex.copyWith(sets: renumbered);
    });
  }

  /// Changes here are part of the edit: they are stored with Save.
  Widget _phaseSection(WorkoutPhase phase) => WorkoutPhaseSection(
    phase: phase,
    activities: _phases.where((a) => a.phase == phase).toList(),
    onSave: (a) => setState(() {
      final i = a.id.isEmpty ? -1 : _phases.indexWhere((p) => p.id == a.id);
      // A new one gets its id now, so it can be edited again before saving.
      i < 0 ? _phases.add(a.copyWith(id: const Uuid().v4())) : _phases[i] = a;
    }),
    onDelete: (a) => setState(() => _phases.removeWhere((p) => p.id == a.id)),
    onDeleteSection: () => setState(() => _phases.removeWhere((p) => p.phase == phase)),
  );

  /// "W" for a warm-up, otherwise the number among the working sets, as everywhere else.
  static String _setMark(List<WorkoutSetEntity> sets, int index) => sets[index].setType.isWorkingSet
      ? '${sets.take(index + 1).where((s) => s.setType.isWorkingSet).length}'
      : 'W';

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail == null && _loadError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: const AppErrorView(message: 'This workout could not be loaded.'),
      );
    }
    if (detail == null) {
      return const Scaffold(body: AppLoadingIndicator());
    }
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final distanceUnit = settings?.distanceUnit ?? DistanceUnit.km;
    // The bodyweight of that day; today's only if none was stored.
    final bodyweight =
        detail.workout.bodyweightGramsSnapshot ??
        ref.watch(userProfileProvider).asData?.value?.currentWeightGrams;
    final liveSummary = ExerciseCalculationEngine.calculateWorkout(
      exercises: [
        for (final ex in _exercises)
          (
            workoutExerciseId: ex.id,
            profile: ex.calculationProfile,
            sets: ex.sets,
            loadInputMode: ex.loadInputMode,
          ),
      ],
      bodyweightGrams: bodyweight,
    );
    final liveVolumeVal = UnitConverter.gramsToWeight(
      liveSummary.combinedDisplayVolumeGramReps,
      weightUnit,
    ).round();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Workout'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(
              [
                '${liveSummary.completedSetCount} sets',
                '${NumberFormat.decimalPattern('en_US').format(liveVolumeVal)} ${weightUnit.label}',
                if (liveSummary.totalDurationVolumeSeconds > 0)
                  '${liveSummary.totalDurationVolumeSeconds} sec held',
              ].join(' · '),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(controller: _nameCtrl, label: 'Name'),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _durMinCtrl,
              label: 'Duration (minutes)',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: 'Notes',
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.md),
            _phaseSection(WorkoutPhase.warmup),
            const SizedBox(height: AppSpacing.md),
            ..._exercises.asMap().entries.map((exEntry) {
              final exIdx = exEntry.key;
              final ex = exEntry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ex.exerciseName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ...ex.sets.asMap().entries.map((sEntry) {
                        final sIdx = sEntry.key;
                        final s = sEntry.value;
                        return Padding(
                          key: ValueKey('edit-set-${ex.id}-${s.id}-$sIdx'),
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(width: 28, child: Text(_setMark(ex.sets, sIdx))),
                              if (ex.exerciseType.tracksWeight) ...[
                                Expanded(
                                  child: TextFormField(
                                    initialValue: s.weightGrams == null
                                        ? ''
                                        : UnitConverter.formatWeight(
                                            s.weightGrams!,
                                            weightUnit,
                                            includeUnit: false,
                                          ),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: weightUnit.label,
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final parsed = parseDecimalInput(v);
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        weightGrams: () => parsed == null
                                            ? null
                                            : UnitConverter.weightToGrams(
                                                parsed < 0 ? 0 : parsed,
                                                weightUnit,
                                              ),
                                      );
                                      setState(() {
                                        _exercises[exIdx] = ex.copyWith(
                                          sets: nextSets,
                                        );
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              if (ex.exerciseType.tracksReps)
                                Expanded(
                                  child: TextFormField(
                                    initialValue: s.reps?.toString() ?? '',
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Reps',
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        reps: () => _wholeNumber(v),
                                      );
                                      setState(() {
                                        _exercises[exIdx] = ex.copyWith(
                                          sets: nextSets,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              if (ex.exerciseType.tracksDuration) ...[
                                if (ex.exerciseType.tracksReps)
                                  const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    initialValue:
                                        s.durationSeconds?.toString() ?? '',
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Seconds',
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        durationSeconds: () => _wholeNumber(v),
                                      );
                                      setState(() {
                                        _exercises[exIdx] = ex.copyWith(
                                          sets: nextSets,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              ],
                              if (ex.exerciseType.tracksDistance) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    initialValue: s.distanceMm == null
                                        ? ''
                                        : UnitConverter.formatDistance(
                                            s.distanceMm!,
                                            distanceUnit,
                                            includeUnit: false,
                                          ),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: distanceUnit.label,
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final parsed = parseDecimalInput(v);
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        distanceMm: () => parsed == null
                                            ? null
                                            : UnitConverter.distanceToMm(
                                                parsed < 0 ? 0 : parsed,
                                                distanceUnit,
                                              ),
                                      );
                                      setState(() {
                                        _exercises[exIdx] = ex.copyWith(
                                          sets: nextSets,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              ],
                              Checkbox(
                                value: s.isCompleted,
                                onChanged: (checked) {
                                  final nextSets = List<WorkoutSetEntity>.from(
                                    ex.sets,
                                  );
                                  nextSets[sIdx] = s.copyWith(
                                    isCompleted: checked ?? false,
                                  );
                                  setState(() {
                                    _exercises[exIdx] = ex.copyWith(
                                      sets: nextSets,
                                    );
                                  });
                                },
                              ),
                              IconButton(
                                tooltip: 'Remove set',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _deleteSetAt(exIdx, sIdx),
                                icon: const Icon(Icons.close_rounded),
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
            _phaseSection(WorkoutPhase.cooldown),
          ],
        ),
      ),
    );
  }
}
