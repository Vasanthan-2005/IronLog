import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/superset_mark.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:uuid/uuid.dart';

/// Makes a routine or changes one.
class RoutineBuilderScreen extends ConsumerStatefulWidget {
  const RoutineBuilderScreen({super.key, this.routineId});

  final String? routineId;

  @override
  ConsumerState<RoutineBuilderScreen> createState() => _RoutineBuilderScreenState();
}

enum _Load { running, done, missing, failed }

class _RoutineBuilderScreenState extends ConsumerState<RoutineBuilderScreen> {
  static const _uuid = Uuid();
  static const _defaultName = 'New Routine';

  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _exercises = <RoutineExerciseEntity>[];
  var _load = _Load.running;
  bool _isChanged = false;
  bool _isSaving = false;
  late String? _routineId = widget.routineId;

  @override
  void initState() {
    super.initState();
    if (_routineId == null) {
      _load = _Load.done;
    } else {
      unawaited(_open());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final detail = await ref.read(routineRepositoryProvider).getRoutineDetail(_routineId!);
      if (!mounted) return;
      setState(() {
        _name.text = detail.routine.name;
        _notes.text = detail.routine.notes;
        _exercises
          ..clear()
          ..addAll(detail.exercises);
        _load = _Load.done;
      });
    } on NotFoundFailure {
      if (mounted) setState(() => _load = _Load.missing);
    } catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'routines'));
      if (mounted) setState(() => _load = _Load.failed);
    }
  }

  /// Applies [change] to the exercise as it is at that moment. Text needs no rebuild: its field
  /// already shows it.
  void _edit(int index, RoutineExerciseEntity Function(RoutineExerciseEntity exercise) change, {bool isText = false}) {
    final wasChanged = _isChanged;
    _exercises[index] = change(_exercises[index]);
    _isChanged = true;
    if (!isText || !wasChanged) setState(() {});
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _isChanged = true;
  });

  Future<List<String>?> _pickExercises({required bool several}) => Navigator.of(context).push<List<String>>(
    MaterialPageRoute(builder: (_) => ExerciseLibraryScreen(pickerMode: true, allowMultiSelect: several)),
  );

  Future<void> _addExercises() async {
    final ids = await _pickExercises(several: true);
    if (ids == null || ids.isEmpty) return;
    final library = ref.read(exerciseRepositoryProvider);
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final details = await Future.wait(ids.map(library.getExerciseDetail));
    if (!mounted) return;
    _change(() {
      for (final detail in details) {
        final id = _uuid.v4();
        _exercises.add(
          RoutineExerciseEntity(
            id: id,
            routineId: _routineId ?? '',
            exerciseId: detail.exercise.id,
            exercise: detail.exercise,
            sortOrder: _exercises.length,
            restSeconds: settings.defaultRestSeconds,
            sets: [
              for (final (i, spec) in TrainingCalculators.buildDefaultSetSpecs(detail.exercise.exerciseType).indexed)
                RoutineSetEntity(
                  id: _uuid.v4(),
                  routineExerciseId: id,
                  sortOrder: i,
                  targetReps: spec.reps,
                  targetDurationSeconds: spec.durationSeconds,
                ),
            ],
          ),
        );
      }
    });
  }

  Future<void> _replace(int index) async {
    final ids = await _pickExercises(several: false);
    if (ids == null || ids.isEmpty) return;
    final exercise = (await ref.read(exerciseRepositoryProvider).getExerciseDetail(ids.first)).exercise;
    if (!mounted) return;
    final type = exercise.exerciseType;
    _edit(
      index,
      (old) => old.copyWith(
        exerciseId: exercise.id,
        exercise: exercise,
        sets: [
          for (final set in old.sets)
            RoutineSetEntity(
              // A new id, so that the fields show the new targets.
              id: _uuid.v4(),
              routineExerciseId: old.id,
              sortOrder: set.sortOrder,
              setType: set.setType,
              targetReps: type.tracksReps ? set.targetReps ?? 10 : null,
              minReps: type.tracksReps ? set.minReps : null,
              maxReps: type.tracksReps ? set.maxReps : null,
              targetDurationSeconds: type.tracksDuration ? set.targetDurationSeconds ?? 30 : null,
              restSeconds: set.restSeconds,
            ),
        ],
      ),
    );
  }

  /// The exercise at [index] and the one below are done in turns, with those already grouped
  /// with either of them.
  void _joinWithNext(int index) => _change(() {
    final joined = {_exercises[index].supersetGroupId, _exercises[index + 1].supersetGroupId}..remove(null);
    final group = joined.firstOrNull ?? _uuid.v4();
    for (var i = 0; i < _exercises.length; i++) {
      if (i == index || i == index + 1 || joined.contains(_exercises[i].supersetGroupId)) {
        _exercises[i] = _exercises[i].copyWith(supersetGroupId: () => group);
      }
    }
  });

  void _leaveSuperset(int index) => _change(() => _takeOutOfSuperset(index));

  void _takeOutOfSuperset(int index) {
    final group = _exercises[index].supersetGroupId;
    if (group == null) return;
    final members = [
      for (final (i, e) in _exercises.indexed)
        if (e.supersetGroupId == group) i,
    ];
    // One exercise alone is no superset.
    for (final i in members.length <= 2 ? members : [index]) {
      _exercises[i] = _exercises[i].copyWith(supersetGroupId: () => null, supersetOrder: () => null);
    }
  }

  void _remove(int index) => _change(() {
    _takeOutOfSuperset(index);
    _exercises.removeAt(index);
  });

  void _addSet(int index, {bool isWarmup = false}) => _edit(index, (exercise) {
    final type = exercise.exercise.exerciseType;
    final last = isWarmup ? null : exercise.sets.lastOrNull;
    final set = RoutineSetEntity(
      id: _uuid.v4(),
      routineExerciseId: exercise.id,
      sortOrder: exercise.sets.length,
      setType: isWarmup ? SetType.warmup : SetType.normal,
      targetWeightGrams: last?.targetWeightGrams,
      targetReps: type.tracksReps ? last?.targetReps ?? (isWarmup ? 10 : 8) : null,
      minReps: last?.minReps,
      maxReps: last?.maxReps,
      targetDurationSeconds: type.tracksDuration ? last?.targetDurationSeconds ?? (isWarmup ? 20 : 30) : null,
    );
    return exercise.copyWith(sets: isWarmup ? [set, ...exercise.sets] : [...exercise.sets, set]);
  });

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty ? _defaultName : _name.text.trim();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);
    try {
      final routines = ref.read(routineRepositoryProvider);
      // Saving again after a failure must not make a second routine.
      final id = _routineId ??= (await routines.createRoutine(name: name, notes: _notes.text.trim())).id;
      await routines.saveRoutineStructure(routineId: id, name: name, notes: _notes.text.trim(), exercises: _exercises);
      if (!mounted) return;
      setState(() => _isChanged = false);
      navigator.pop(id);
    } catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'routines'));
      messenger.showSnackBar(const SnackBar(content: Text('The routine could not be saved. Please try again.')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_isChanged,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final leaves = await AppDialog.confirm(
        context: context,
        title: 'Discard Changes?',
        message: 'What you changed in this routine is not saved yet.',
        confirmLabel: 'Discard',
        destructive: true,
      );
      if (leaves) navigator.pop();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.routineId == null ? 'New Routine' : 'Edit Routine'),
        actions: [
          if (_load == _Load.done) TextButton(onPressed: _isSaving ? null : _save, child: const Text('Save')),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      bottomNavigationBar: _load != _Load.done || _exercises.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
                child: AppButton(
                  label: 'Add Exercises',
                  icon: Icons.add_rounded,
                  variant: AppButtonVariant.secondary,
                  onPressed: _addExercises,
                ),
              ),
            ),
      body: SafeArea(
        child: switch (_load) {
          _Load.running => const AppLoadingIndicator(),
          _Load.missing => const AppEmptyState(
            icon: Icons.search_off_rounded,
            title: 'This Routine Is Gone',
            message: 'It was deleted. The workouts you did with it are still in your history.',
          ),
          _Load.failed => AppErrorView(
            message: 'The routine could not be loaded.',
            onRetry: () {
              setState(() => _load = _Load.running);
              unawaited(_open());
            },
          ),
          _Load.done => _form(context),
        },
      ),
    ),
  );

  Widget _form(BuildContext context) {
    final supersets = supersetNumbers(_exercises.map((e) => e.supersetGroupId));
    final unit = ref.watch(trainingUnitsProvider).weight;
    void onText(String _) {
      if (!_isChanged) _change(() {});
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
          sliver: SliverList.list(
            children: [
              AppTextField(controller: _name, label: 'Name', hint: _defaultName, onChanged: onText),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: _notes, label: 'Notes', maxLines: 2, onChanged: onText),
            ],
          ),
        ),
        if (_exercises.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppEmptyState(
              icon: Icons.fitness_center_rounded,
              title: 'No Exercises Yet',
              message: 'Choose the exercises, then set the sets, reps and rest times.',
              actionLabel: 'Add Exercises',
              onAction: _addExercises,
            ),
          )
        else
          SliverReorderableList(
            itemCount: _exercises.length,
            onReorderItem: (from, to) => _change(() => _exercises.insert(to, _exercises.removeAt(from))),
            itemBuilder: (context, index) => Padding(
              key: ValueKey(_exercises[index].id),
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
              child: _card(context, index, supersets[_exercises[index].supersetGroupId], unit),
            ),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, int index, int? superset, WeightUnit unit) {
    final theme = Theme.of(context);
    final exercise = _exercises[index];
    var number = 0;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.xs, AppSpacing.xs, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Semantics(
                  label: 'Hold and drag to move',
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Icon(Icons.drag_indicator_rounded, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => context.push('/exercises/${exercise.exerciseId}'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(exercise.exercise.name, style: theme.textTheme.titleMedium),
                        if (superset != null) SupersetMark(superset),
                      ],
                    ),
                  ),
                ),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: 'Exercise menu',
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  if (index < _exercises.length - 1 &&
                      (exercise.supersetGroupId == null ||
                          exercise.supersetGroupId != _exercises[index + 1].supersetGroupId))
                    PopupMenuItem(value: () => _joinWithNext(index), child: const Text('Superset with Next')),
                  if (exercise.supersetGroupId != null)
                    PopupMenuItem(value: () => _leaveSuperset(index), child: const Text('Remove from Superset')),
                  PopupMenuItem(value: () => unawaited(_replace(index)), child: const Text('Replace')),
                  PopupMenuItem(
                    value: () => _remove(index),
                    child: Text('Remove', style: TextStyle(color: theme.colorScheme.error)),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final set in exercise.sets)
                  _SetRow(
                    // Its fields hold text, so they must move with the set.
                    key: ValueKey(set.id),
                    label: set.setType.shortBadge.isEmpty ? '${++number}' : set.setType.shortBadge,
                    set: set,
                    type: exercise.exercise.exerciseType,
                    unit: unit,
                    onChanged: (change, {bool isText = false}) => _edit(
                      index,
                      (e) => e.copyWith(sets: [for (final s in e.sets) s.id == set.id ? change(s) : s]),
                      isText: isText,
                    ),
                    onRemove: () => _edit(
                      index,
                      (e) => e.copyWith(
                        sets: [
                          for (final s in e.sets)
                            if (s.id != set.id) s,
                        ],
                      ),
                    ),
                  ),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    TextButton.icon(
                      onPressed: () => _addSet(index),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Set'),
                    ),
                    TextButton.icon(
                      onPressed: () => _addSet(index, isWarmup: true),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Warm-up'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: Text('Rest', style: theme.textTheme.titleSmall)),
                    NumberStepper(
                      label: 'rest',
                      value: exercise.restSeconds,
                      min: 0,
                      max: 600,
                      step: 15,
                      textOf: (seconds) => seconds == 0 ? 'None' : formatHold(seconds),
                      onChanged: (seconds) => _edit(index, (e) => e.copyWith(restSeconds: seconds)),
                    ),
                  ],
                ),
                TextFormField(
                  initialValue: exercise.notes,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Note, for example "pause at the bottom"', isDense: true),
                  onChanged: (text) => _edit(index, (e) => e.copyWith(notes: text), isText: true),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef _SetChange = void Function(RoutineSetEntity Function(RoutineSetEntity set) change, {bool isText});

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.label,
    required this.set,
    required this.type,
    required this.unit,
    required this.onChanged,
    required this.onRemove,
  });

  /// Its number, or a letter for special kinds.
  final String label;
  final RoutineSetEntity set;
  final ExerciseType type;
  final WeightUnit unit;
  final _SetChange onChanged;
  final VoidCallback onRemove;

  static final _range = RegExp(r'^(\d+)\s*(?:-|–|to)\s*(\d+)$');

  void _setReps(String text) {
    final range = _range.firstMatch(text.trim());
    if (range == null) {
      final reps = int.tryParse(text.trim().replaceAll(RegExp(r'\s*(?:-|–|to)$'), ''));
      onChanged((set) => set.copyWith(targetReps: () => reps, minReps: () => null, maxReps: () => null), isText: true);
      return;
    }
    final a = int.parse(range[1]!), b = int.parse(range[2]!);
    final (low, high) = a <= b ? (a, b) : (b, a);
    onChanged((set) => set.copyWith(targetReps: () => low, minReps: () => low, maxReps: () => high), isText: true);
  }

  Widget _field({
    required bool isLarge,
    required String unit,
    required String text,
    required ValueChanged<String> onChanged,
    TextInputType keyboard = TextInputType.number,
  }) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xs),
      child: TextFormField(
        initialValue: text,
        keyboardType: keyboard,
        // Beside large numbers there is no room for the unit, so it moves above them.
        decoration: isLarge
            ? InputDecoration(
                labelText: unit,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              )
            : InputDecoration(hintText: unit, suffixText: unit, isDense: true),
        onChanged: onChanged,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 11.5;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          PopupMenuButton<SetType>(
            tooltip: 'Kind of set',
            initialValue: set.setType,
            onSelected: (type) => onChanged((set) => set.copyWith(setType: type)),
            itemBuilder: (_) => [
              for (final type in SetType.values) PopupMenuItem(value: type, child: Text(type.label)),
            ],
            child: Container(
              width: 40,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Text(label, style: theme.textTheme.labelLarge),
            ),
          ),
          if (type.tracksWeight)
            _field(
              isLarge: isLarge,
              unit: unit.label,
              text: switch (set.targetWeightGrams) {
                final grams? => UnitConverter.formatWeight(grams, unit, includeUnit: false),
                null => '',
              },
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (text) {
                final weight = parseDecimalInput(text);
                onChanged(
                  (set) => set.copyWith(
                    targetWeightGrams: () => weight == null ? null : UnitConverter.weightToGrams(weight, unit),
                  ),
                  isText: true,
                );
              },
            ),
          if (type.tracksReps)
            _field(
              isLarge: isLarge,
              unit: 'reps',
              text: switch ((set.minReps, set.maxReps)) {
                (final min?, final max?) => '$min-$max',
                _ => '${set.targetReps ?? ''}',
              },
              // Has the dash for a range such as 8-12.
              keyboard: const TextInputType.numberWithOptions(signed: true),
              onChanged: _setReps,
            ),
          if (type.tracksDuration)
            _field(
              isLarge: isLarge,
              unit: 'sec',
              text: '${set.targetDurationSeconds ?? ''}',
              onChanged: (text) {
                final seconds = int.tryParse(text.trim());
                onChanged((set) => set.copyWith(targetDurationSeconds: () => seconds), isText: true);
              },
            ),
          IconButton(
            tooltip: 'Remove set',
            icon: Icon(Icons.close_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
