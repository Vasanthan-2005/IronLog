import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';
import 'package:ironlog/features/splits/workout_splits_screen.dart';

/// Changes the days of a split and their exercises.
class SplitEditorScreen extends ConsumerStatefulWidget {
  const SplitEditorScreen({super.key, required this.split});

  final WorkoutSplitEntity split;

  @override
  ConsumerState<SplitEditorScreen> createState() => _SplitEditorScreenState();
}

class _SplitEditorScreenState extends ConsumerState<SplitEditorScreen> {
  late final _name = TextEditingController(text: widget.split.name);
  late final _goal = TextEditingController(text: widget.split.goal);
  late final _description = TextEditingController(text: widget.split.description);
  late final List<SplitDayTemplate> _days = List.of(widget.split.days);
  bool _isChanged = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _description.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) => setState(() {
    change();
    _isChanged = true;
  });

  void _move(int from, int to) => _change(() => _days.insert(to, _days.removeAt(from)));

  void _setExercises(int day, List<SplitExercisePreset> exercises) =>
      _change(() => _days[day] = _days[day].copyWith(exercises: exercises));

  Future<void> _addExercises(int day) async {
    final ids = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => const ExerciseLibraryScreen(pickerMode: true, allowMultiSelect: true)),
    );
    if (ids == null || ids.isEmpty || !mounted) return;
    final known = ref.read(splitExerciseNamesProvider).value ?? const <String, ExerciseEntity>{};
    _setExercises(day, [
      ..._days[day].exercises,
      for (final id in ids) _presetOf(id, known[id]),
    ]);
  }

  static SplitExercisePreset _presetOf(String id, ExerciseEntity? exercise) => SplitExercisePreset(
    exerciseId: id,
    restSeconds: exercise == null
        ? 90
        : TrainingCalculators.recommendRestSeconds(
            exerciseName: exercise.name,
            equipment: exercise.equipment,
            exerciseType: exercise.exerciseType,
            primaryMuscleSlug: exercise.primaryMuscleSlug,
          ),
    sets: [
      for (final spec in TrainingCalculators.buildDefaultSetSpecs(exercise?.exerciseType ?? ExerciseType.weightedReps))
        SplitSetPreset(
          reps: spec.reps,
          durationSeconds: spec.durationSeconds,
          minReps: spec.reps == null ? null : (spec.reps! - 2).clamp(1, 30),
          maxReps: spec.reps,
        ),
    ],
  );

  Future<void> _editSets(int day, int index, String name) async {
    final edited = await AppBottomSheet.show<SplitExercisePreset>(
      context: context,
      title: name,
      builder: (_) => _SetsSheet(preset: _days[day].exercises[index]),
    );
    if (edited == null || !mounted) return;
    _setExercises(day, [..._days[day].exercises]..[index] = edited);
  }

  Future<void> _renameDay(int day) async {
    final name = await AppDialog.askText(
      context: context,
      title: 'Rename Day ${day + 1}',
      label: 'Name',
      initial: _days[day].dayName,
    );
    if (name != null && mounted) _change(() => _days[day] = _days[day].copyWith(dayName: name));
  }

  Future<void> _save() async {
    final split = widget.split;
    final messenger = ScaffoldMessenger.of(context);
    if (_days.every((day) => day.isRestDay)) {
      messenger.showSnackBar(const SnackBar(content: Text('A split needs at least one training day.')));
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref
          .read(routineRepositoryProvider)
          .saveSplit(
            split.copyWith(
              name: _name.text.trim().isEmpty ? split.name : _name.text.trim(),
              goal: _goal.text.trim(),
              description: _description.text.trim(),
              // Written again when the number of days is another one.
              frequencyLabel: _days.where((day) => !day.isRestDay).length == split.trainingDayCount ? null : '',
              days: _days,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on AppFailure catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('The split could not be saved.')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final exercises = ref.watch(splitExerciseNamesProvider).value ?? const <String, ExerciseEntity>{};
    return PopScope(
      canPop: !_isChanged || _isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leaves = await AppDialog.confirm(
          context: context,
          title: 'Discard Changes?',
          message: 'What you changed in this split is not saved yet.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (leaves) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Split'),
          actions: [
            TextButton(onPressed: _isSaving ? null : _save, child: const Text('Save')),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
            children: [
              AppTextField(controller: _name, label: 'Name', onChanged: (_) => _change(() {})),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: _goal, label: 'Goal', onChanged: (_) => _change(() {})),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: _description, label: 'Notes', maxLines: 2, onChanged: (_) => _change(() {})),
              const SizedBox(height: AppSpacing.lg),
              for (var day = 0; day < _days.length; day++) ...[
                _dayCard(day, exercises),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Training Day',
                      icon: Icons.add_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _change(
                        () => _days.add(
                          SplitDayTemplate(dayName: 'Day ${_days.length + 1}', notes: '', exercises: const []),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Rest Day',
                      icon: Icons.add_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _change(() => _days.add(RoutineSplitTemplates.restDay)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayCard(int index, Map<String, ExerciseEntity> exercises) {
    final day = _days[index];
    return AppGroup(
      children: [
        AppRow(
          icon: day.isRestDay ? Icons.hotel_rounded : null,
          title: day.isRestDay ? 'Day ${index + 1} · Rest' : 'Day ${index + 1} · ${day.dayName}',
          onTap: day.isRestDay ? null : () => _renameDay(index),
          trailing: _Menu(
            tooltip: 'Menu of day ${index + 1}',
            entries: [
              if (!day.isRestDay) ('Rename', () => _renameDay(index)),
              if (index > 0) ('Move Up', () => _move(index, index - 1)),
              if (index < _days.length - 1) ('Move Down', () => _move(index, index + 1)),
              if (day.isRestDay)
                (
                  'Make It a Training Day',
                  () => _change(
                    () => _days[index] = SplitDayTemplate(
                      dayName: 'Day ${index + 1}',
                      notes: '',
                      exercises: const [],
                    ),
                  ),
                )
              else
                ('Make It a Rest Day', () => _change(() => _days[index] = RoutineSplitTemplates.restDay)),
              if (_days.length > 1) ('Remove', () => _change(() => _days.removeAt(index))),
            ],
          ),
        ),
        if (!day.isRestDay) ...[
          for (final (i, preset) in day.exercises.indexed)
            AppRow(
              title: exercises[preset.exerciseId]?.name ?? 'Exercise',
              subtitle: splitPrescription(preset),
              onTap: () => _editSets(index, i, exercises[preset.exerciseId]?.name ?? 'Exercise'),
              trailing: _Menu(
                tooltip: 'Exercise menu',
                entries: [
                  ('Sets, Reps and Rest', () => _editSets(index, i, exercises[preset.exerciseId]?.name ?? 'Exercise')),
                  if (i > 0) ('Move Up', () => _moveExercise(index, i, i - 1)),
                  if (i < day.exercises.length - 1) ('Move Down', () => _moveExercise(index, i, i + 1)),
                  ('Remove', () => _setExercises(index, [...day.exercises]..removeAt(i))),
                ],
              ),
            ),
          AppRow(
            icon: Icons.add_rounded,
            iconColor: Theme.of(context).colorScheme.primary,
            title: 'Add Exercises',
            showsChevron: false,
            onTap: () => _addExercises(index),
          ),
        ],
      ],
    );
  }

  void _moveExercise(int day, int from, int to) {
    final list = [..._days[day].exercises];
    list.insert(to, list.removeAt(from));
    _setExercises(day, list);
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.tooltip, required this.entries});

  final String tooltip;
  final List<(String, VoidCallback)> entries;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: tooltip,
    onSelected: (action) => action(),
    itemBuilder: (_) => [for (final (label, action) in entries) PopupMenuItem(value: action, child: Text(label))],
  );
}

class _SetsSheet extends StatefulWidget {
  const _SetsSheet({required this.preset});

  final SplitExercisePreset preset;

  @override
  State<_SetsSheet> createState() => _SetsSheetState();
}

class _SetsSheetState extends State<_SetsSheet> {
  late final _first = widget.preset.sets.firstOrNull ?? const SplitSetPreset(reps: 10, minReps: 8, maxReps: 12);

  /// A hold such as a plank has seconds instead of reps.
  late final _isTimed = _first.reps == null && _first.durationSeconds != null;
  late int _sets = widget.preset.sets.length.clamp(1, 10);
  late int _minReps = _first.minReps ?? _first.reps ?? 8;
  late int _maxReps = _first.maxReps ?? _first.reps ?? 12;
  late int _seconds = _first.durationSeconds ?? 30;
  late int _rest = widget.preset.restSeconds;

  void _save() => Navigator.of(context).pop(
    widget.preset.copyWith(
      restSeconds: _rest,
      sets: List.filled(
        _sets,
        _isTimed
            ? SplitSetPreset(reps: null, durationSeconds: _seconds)
            : SplitSetPreset(reps: ((_minReps + _maxReps) / 2).round(), minReps: _minReps, maxReps: _maxReps),
      ),
    ),
  );

  Widget _row(String title, Widget stepper) => AppRow(title: title, trailing: stepper);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(
          'Sets',
          NumberStepper(
            label: 'sets',
            value: _sets,
            min: 1,
            max: 10,
            onChanged: (value) => setState(() => _sets = value),
          ),
        ),
        if (_isTimed)
          _row(
            'Time',
            NumberStepper(
              label: 'time',
              value: _seconds,
              min: 5,
              max: 600,
              step: 5,
              textOf: formatHold,
              onChanged: (value) => setState(() => _seconds = value),
            ),
          )
        else ...[
          _row(
            'Reps from',
            NumberStepper(
              label: 'reps',
              value: _minReps,
              min: 1,
              max: 40,
              onChanged: (value) => setState(() {
                _minReps = value;
                if (_maxReps < value) _maxReps = value;
              }),
            ),
          ),
          _row(
            'Reps to',
            NumberStepper(
              label: 'reps',
              value: _maxReps,
              min: _minReps,
              max: 40,
              onChanged: (value) => setState(() => _maxReps = value),
            ),
          ),
        ],
        _row(
          'Rest',
          NumberStepper(
            label: 'rest',
            value: _rest,
            min: 0,
            max: 600,
            step: 15,
            textOf: formatHold,
            onChanged: (value) => setState(() => _rest = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
          child: AppButton(label: 'Apply', onPressed: _save),
        ),
      ],
    ),
  );
}
