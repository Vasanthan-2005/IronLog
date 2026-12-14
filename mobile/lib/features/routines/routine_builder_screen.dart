import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:uuid/uuid.dart';

class RoutineBuilderScreen extends ConsumerStatefulWidget {
  const RoutineBuilderScreen({super.key, this.routineId});

  final String? routineId;

  @override
  ConsumerState<RoutineBuilderScreen> createState() =>
      _RoutineBuilderScreenState();
}

class _RoutineBuilderScreenState extends ConsumerState<RoutineBuilderScreen> {
  static const _uuid = Uuid();
  final _nameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final List<RoutineExerciseEntity> _exercises = [];
  final Set<String> _supersetSelection = {};
  bool _loaded = false;
  bool _saving = false;
  String? _activeRoutineId;

  @override
  void initState() {
    super.initState();
    _activeRoutineId = widget.routineId;
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (_activeRoutineId == null) {
      setState(() {
        _nameCtrl.text = 'New Routine';
        _loaded = true;
      });
      return;
    }

    final detail = await ref
        .read(routineRepositoryProvider)
        .getRoutineDetail(_activeRoutineId!);
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = detail.routine.name;
      _notesCtrl.text = detail.routine.notes;
      _exercises
        ..clear()
        ..addAll(detail.exercises);
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _addExercises() async {
    final picked = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => const ExerciseLibraryScreen(
          pickerMode: true,
          allowMultiSelect: true,
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;

    final exRepo = ref.read(exerciseRepositoryProvider);
    final settings = await ref.read(settingsRepositoryProvider).getSettings();

    final newItems = <RoutineExerciseEntity>[];
    for (final exId in picked) {
      final detail = await exRepo.getExerciseDetail(exId);
      final reId = _uuid.v4();
      final defaultSpecs = TrainingCalculators.buildDefaultSetSpecs(
        detail.exercise.exerciseType,
      );
      newItems.add(
        RoutineExerciseEntity(
          id: reId,
          routineId: _activeRoutineId ?? '',
          exerciseId: exId,
          exercise: detail.exercise,
          sortOrder: _exercises.length + newItems.length,
          restSeconds: settings.defaultRestSeconds,
          sets: [
            for (var i = 0; i < defaultSpecs.length; i++)
              RoutineSetEntity(
                id: _uuid.v4(),
                routineExerciseId: reId,
                sortOrder: i,
                setType: SetType.normal,
                targetReps: defaultSpecs[i].reps,
                targetDurationSeconds: defaultSpecs[i].durationSeconds,
              ),
          ],
        ),
      );
    }

    if (!mounted) return;
    setState(() => _exercises.addAll(newItems));
  }

  Future<void> _replaceExercise(int index) async {
    final picked = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => const ExerciseLibraryScreen(
          pickerMode: true,
          allowMultiSelect: false,
        ),
      ),
    );
    if (picked == null || picked.isEmpty) return;
    final detail = await ref
        .read(exerciseRepositoryProvider)
        .getExerciseDetail(picked.first);
    if (!mounted) return;
    setState(() {
      _exercises[index] = _exercises[index].copyWith(
        exerciseId: detail.exercise.id,
        exercise: detail.exercise,
      );
    });
  }

  void _groupSelectedIntoSuperset() {
    if (_supersetSelection.length < 2) return;
    final groupId = _uuid.v4();
    setState(() {
      var order = 0;
      for (var i = 0; i < _exercises.length; i++) {
        if (_supersetSelection.contains(_exercises[i].id)) {
          _exercises[i] = _exercises[i].copyWith(
            supersetGroupId: () => groupId,
            supersetOrder: () => order++,
          );
        }
      }
      _supersetSelection.clear();
    });
  }

  void _removeFromSuperset(int index) {
    final targetGroup = _exercises[index].supersetGroupId;
    if (targetGroup == null) return;
    setState(() {
      _exercises[index] = _exercises[index].copyWith(
        supersetGroupId: () => null,
        supersetOrder: () => null,
      );
      final remaining = _exercises
          .where((e) => e.supersetGroupId == targetGroup)
          .toList();
      if (remaining.length < 2) {
        for (var i = 0; i < _exercises.length; i++) {
          if (_exercises[i].supersetGroupId == targetGroup) {
            _exercises[i] = _exercises[i].copyWith(
              supersetGroupId: () => null,
              supersetOrder: () => null,
            );
          }
        }
      }
    });
  }

  void _dissolveSuperset(String groupId) {
    setState(() {
      for (var i = 0; i < _exercises.length; i++) {
        if (_exercises[i].supersetGroupId == groupId) {
          _exercises[i] = _exercises[i].copyWith(
            supersetGroupId: () => null,
            supersetOrder: () => null,
          );
        }
      }
    });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Routine name cannot be empty.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(routineRepositoryProvider);
      var routineId = _activeRoutineId;
      if (routineId == null) {
        final created = await repo.createRoutine(
          name: name,
          notes: _notesCtrl.text.trim(),
        );
        routineId = created.id;
      }

      await repo.saveRoutineStructure(
        routineId: routineId,
        name: name,
        notes: _notesCtrl.text.trim(),
        exercises: _exercises,
      );

      if (!mounted) return;
      Navigator.of(context).pop(routineId);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: AppLoadingIndicator());
    }

    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final theme = Theme.of(context);

    final supersetPaletteIndex = <String, int>{};
    for (final ex in _exercises) {
      if (ex.supersetGroupId != null) {
        supersetPaletteIndex.putIfAbsent(
          ex.supersetGroupId!,
          () => supersetPaletteIndex.length,
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _activeRoutineId == null ? 'Create Routine' : 'Edit Routine',
        ),
        actions: [
          if (_supersetSelection.length >= 2)
            TextButton.icon(
              onPressed: _groupSelectedIntoSuperset,
              icon: const Icon(Icons.link),
              label: Text('Superset (${_supersetSelection.length})'),
            ),
          TextButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addExercises,
        icon: const Icon(Icons.add),
        label: const Text('Add Exercises'),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  children: [
                    AppTextField(
                      controller: _nameCtrl,
                      label: 'Routine Name',
                      hint: 'e.g. Upper Body Power',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: _notesCtrl,
                      label: 'Routine Notes',
                      maxLines: 2,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Drag handle to reorder • Tap link icon to group into a Superset / Giant Set.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_exercises.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(
                  icon: Icons.fitness_center,
                  title: 'No Exercises Added',
                  message: 'Tap Add Exercises to program sets, reps, and rest times.',
                  actionLabel: 'Add Exercises',
                  onAction: _addExercises,
                ),
              )
            else
              SliverReorderableList(
                itemCount: _exercises.length,
                onReorderItem: (oldIndex, newIndex) {
                  setState(() {
                    final item = _exercises.removeAt(oldIndex);
                    _exercises.insert(newIndex, item);
                  });
                },
                itemBuilder: (context, index) {
                  final re = _exercises[index];
                  final isSelectedForSs = _supersetSelection.contains(re.id);
                  final ssIdx = re.supersetGroupId == null
                      ? null
                      : supersetPaletteIndex[re.supersetGroupId!];
                  final ssColor = ssIdx == null
                      ? null
                      : AppColors.supersetColors[ssIdx %
                            AppColors.supersetColors.length];

                  return Padding(
                    key: ValueKey(re.id),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: AppCard(
                      borderColor: isSelectedForSs
                          ? theme.colorScheme.primary
                          : ssColor,
                      onLongPress: () =>
                          context.push('/exercises/${re.exerciseId}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: const Padding(
                                  padding: EdgeInsets.only(
                                    right: AppSpacing.xs,
                                  ),
                                  child: Icon(Icons.drag_handle),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      re.exercise.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    if (ssColor != null)
                                      Text(
                                        'Superset ${ssIdx! + 1}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(color: ssColor),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: re.supersetGroupId == null
                                    ? 'Select for superset'
                                    : 'Superset options',
                                icon: Icon(
                                  isSelectedForSs
                                      ? Icons.check_circle
                                      : Icons.link,
                                  color: isSelectedForSs
                                      ? theme.colorScheme.primary
                                      : ssColor,
                                ),
                                onPressed: () {
                                  if (re.supersetGroupId != null) {
                                    _removeFromSuperset(index);
                                  } else {
                                    setState(() {
                                      if (isSelectedForSs) {
                                        _supersetSelection.remove(re.id);
                                      } else {
                                        _supersetSelection.add(re.id);
                                      }
                                    });
                                  }
                                },
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) async {
                                  if (action == 'replace') {
                                    await _replaceExercise(index);
                                  } else if (action == 'dissolve' &&
                                      re.supersetGroupId != null) {
                                    _dissolveSuperset(re.supersetGroupId!);
                                  } else if (action == 'remove') {
                                    setState(() => _exercises.removeAt(index));
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'replace',
                                    child: Text('Replace Exercise'),
                                  ),
                                  if (re.supersetGroupId != null)
                                    const PopupMenuItem(
                                      value: 'dissolve',
                                      child: Text('Dissolve Superset'),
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
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              const Icon(Icons.timer_outlined, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'Rest: ${re.restSeconds}s',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              ActionChip(
                                label: const Text('-15s'),
                                onPressed: () => setState(() {
                                  _exercises[index] = re.copyWith(
                                    restSeconds: (re.restSeconds - 15).clamp(
                                      0,
                                      600,
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(width: 4),
                              ActionChip(
                                label: const Text('+15s'),
                                onPressed: () => setState(() {
                                  _exercises[index] = re.copyWith(
                                    restSeconds: (re.restSeconds + 15).clamp(
                                      0,
                                      600,
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextFormField(
                            initialValue: re.notes,
                            decoration: const InputDecoration(
                              hintText:
                                  'Exercise note (e.g. pause 1s at bottom)',
                              isDense: true,
                            ),
                            onChanged: (v) {
                              _exercises[index] = re.copyWith(notes: v);
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ...re.sets.asMap().entries.map((entry) {
                            final sIdx = entry.key;
                            final s = entry.value;
                            return _RoutineSetEditorRow(
                              index: sIdx,
                              set: s,
                              exerciseType: re.exercise.exerciseType,
                              weightUnit: weightUnit,
                              onChanged: (updated) {
                                final nextSets = List<RoutineSetEntity>.from(
                                  re.sets,
                                );
                                nextSets[sIdx] = updated;
                                setState(() {
                                  _exercises[index] = re.copyWith(
                                    sets: nextSets,
                                  );
                                });
                              },
                              onRemove: () {
                                final nextSets = List<RoutineSetEntity>.from(
                                  re.sets,
                                )..removeAt(sIdx);
                                setState(() {
                                  _exercises[index] = re.copyWith(
                                    sets: nextSets,
                                  );
                                });
                              },
                            );
                          }),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  final last = re.sets.isNotEmpty
                                      ? re.sets.last
                                      : null;
                                  final nextSets =
                                      List<RoutineSetEntity>.from(re.sets)..add(
                                        RoutineSetEntity(
                                          id: _uuid.v4(),
                                          routineExerciseId: re.id,
                                          sortOrder: re.sets.length,
                                          setType: SetType.normal,
                                          targetWeightGrams:
                                              last?.targetWeightGrams,
                                          targetReps:
                                              re.exercise.exerciseType.tracksReps
                                                  ? (last?.targetReps ?? 8)
                                                  : null,
                                          targetDurationSeconds:
                                              re.exercise.exerciseType.tracksDuration
                                                  ? (last?.targetDurationSeconds ??
                                                      30)
                                                  : null,
                                          minReps: last?.minReps,
                                          maxReps: last?.maxReps,
                                        ),
                                      );
                                  setState(() {
                                    _exercises[index] = re.copyWith(
                                      sets: nextSets,
                                    );
                                  });
                                },
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Add Set'),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  final nextSets =
                                      List<RoutineSetEntity>.from(re.sets)
                                        ..insert(
                                          0,
                                          RoutineSetEntity(
                                            id: _uuid.v4(),
                                            routineExerciseId: re.id,
                                            sortOrder: 0,
                                            setType: SetType.warmup,
                                            targetReps: re.exercise.exerciseType
                                                    .tracksReps
                                                ? 10
                                                : null,
                                            targetDurationSeconds: re.exercise
                                                    .exerciseType.tracksDuration
                                                ? 20
                                                : null,
                                          ),
                                        );
                                  setState(() {
                                    _exercises[index] = re.copyWith(
                                      sets: nextSets,
                                    );
                                  });
                                },
                                icon: const Icon(
                                  Icons.whatshot_outlined,
                                  size: 18,
                                ),
                                label: const Text('Warm-up'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ),
      ),
    );
  }
}

class _RoutineSetEditorRow extends StatelessWidget {
  const _RoutineSetEditorRow({
    required this.index,
    required this.set,
    required this.exerciseType,
    required this.weightUnit,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final RoutineSetEntity set;
  final ExerciseType exerciseType;
  final WeightUnit weightUnit;
  final ValueChanged<RoutineSetEntity> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final badge = set.setType.shortBadge.isEmpty
        ? '${index + 1}'
        : set.setType.shortBadge;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          PopupMenuButton<SetType>(
            onSelected: (t) => onChanged(set.copyWith(setType: t)),
            itemBuilder: (_) => SetType.values
                .map((t) => PopupMenuItem(value: t, child: Text(t.label)))
                .toList(),
            child: Container(
              width: 34,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text(badge, style: Theme.of(context).textTheme.labelLarge),
            ),
          ),
          const SizedBox(width: 6),
          if (exerciseType.tracksWeight) ...[
            Expanded(
              child: TextFormField(
                initialValue: set.targetWeightGrams == null
                    ? ''
                    : UnitConverter.formatWeight(
                        set.targetWeightGrams!,
                        weightUnit,
                        includeUnit: false,
                      ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  hintText: weightUnit.label,
                  isDense: true,
                ),
                onChanged: (v) {
                  final parsed = double.tryParse(v.trim());
                  onChanged(
                    set.copyWith(
                      targetWeightGrams: () => parsed == null
                          ? null
                          : UnitConverter.weightToGrams(parsed, weightUnit),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (exerciseType.tracksReps) ...[
            Expanded(
              child: TextFormField(
                initialValue: set.minReps != null && set.maxReps != null
                    ? '${set.minReps}-${set.maxReps}'
                    : set.targetReps?.toString() ?? '',
                decoration: const InputDecoration(
                  hintText: 'Reps or 8-12',
                  isDense: true,
                ),
                onChanged: (v) {
                  final txt = v.trim();
                  if (txt.contains('-')) {
                    final parts = txt.split('-');
                    final minR = int.tryParse(parts[0].trim());
                    final maxR = parts.length > 1
                        ? int.tryParse(parts[1].trim())
                        : null;
                    onChanged(
                      set.copyWith(
                        minReps: () => minR,
                        maxReps: () => maxR,
                        targetReps: () => minR,
                      ),
                    );
                  } else {
                    final r = int.tryParse(txt);
                    onChanged(
                      set.copyWith(
                        targetReps: () => r,
                        minReps: () => null,
                        maxReps: () => null,
                      ),
                    );
                  }
                },
              ),
            ),
          ],
          if (exerciseType.tracksDuration) ...[
            Expanded(
              child: TextFormField(
                initialValue: set.targetDurationSeconds?.toString() ?? '',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: 'Sec',
                  isDense: true,
                ),
                onChanged: (v) {
                  onChanged(
                    set.copyWith(
                      targetDurationSeconds: () => int.tryParse(v.trim()),
                    ),
                  );
                },
              ),
            ),
          ],
          IconButton(
            icon: Icon(
              Icons.close,
              size: 18,
              color: Theme.of(context).colorScheme.error,
            ),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
