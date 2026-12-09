import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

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
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    final detail = await ref
        .read(workoutRepositoryProvider)
        .getWorkoutDetail(widget.workoutId);
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _nameCtrl.text = detail.workout.name;
      _notesCtrl.text = detail.workout.notes;
      _durMinCtrl.text = (detail.workout.durationSeconds / 60)
          .round()
          .toString();
      _exercises = List.from(detail.exercises);
    });
  }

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
      final durMins = int.tryParse(_durMinCtrl.text.trim()) ?? 1;
      final updatedWorkout = WorkoutEntity(
        id: detail.workout.id,
        routineId: detail.workout.routineId,
        name: _nameCtrl.text.trim(),
        startedAtMs: detail.workout.startedAtMs,
        endedAtMs: detail.workout.endedAtMs,
        durationSeconds: (durMins * 60).clamp(1, 864000),
        status: WorkoutStatus.completed,
        notes: _notesCtrl.text.trim(),
        bodyweightGramsSnapshot: detail.workout.bodyweightGramsSnapshot,
        createdAtMs: detail.workout.createdAtMs,
        updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );

      await ref
          .read(workoutRepositoryProvider)
          .saveEditedCompletedWorkout(
            WorkoutDetailEntity(workout: updatedWorkout, exercises: _exercises),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail == null) {
      return const Scaffold(body: AppLoadingIndicator());
    }
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;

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
            AppTextField(controller: _nameCtrl, label: 'Workout Name'),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _durMinCtrl,
              label: 'Duration (minutes)',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: 'Workout Notes',
              maxLines: 2,
            ),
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
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              SizedBox(width: 28, child: Text('${sIdx + 1}')),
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
                                      final parsed = double.tryParse(v.trim());
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        weightGrams: () => parsed == null
                                            ? null
                                            : UnitConverter.weightToGrams(
                                                parsed,
                                                weightUnit,
                                              ),
                                      );
                                      _exercises[exIdx] = ex.copyWith(
                                        sets: nextSets,
                                      );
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
                                        reps: () => int.tryParse(v.trim()),
                                      );
                                      _exercises[exIdx] = ex.copyWith(
                                        sets: nextSets,
                                      );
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
                                      labelText: 'Duration (s)',
                                      isDense: true,
                                    ),
                                    onChanged: (v) {
                                      final nextSets =
                                          List<WorkoutSetEntity>.from(ex.sets);
                                      nextSets[sIdx] = s.copyWith(
                                        durationSeconds: () =>
                                            int.tryParse(v.trim()),
                                      );
                                      _exercises[exIdx] = ex.copyWith(
                                        sets: nextSets,
                                      );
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
  }
}
