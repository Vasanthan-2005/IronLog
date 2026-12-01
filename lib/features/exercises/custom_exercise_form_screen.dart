import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class CustomExerciseFormScreen extends ConsumerStatefulWidget {
  const CustomExerciseFormScreen({super.key, this.exerciseId});

  final String? exerciseId;

  @override
  ConsumerState<CustomExerciseFormScreen> createState() =>
      _CustomExerciseFormScreenState();
}

class _CustomExerciseFormScreenState
    extends ConsumerState<CustomExerciseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instCtrl = TextEditingController();
  final _incCtrl = TextEditingController(text: '2.5');
  final _noteCtrl = TextEditingController();

  EquipmentType _equipment = EquipmentType.barbell;
  ExerciseType _exerciseType = ExerciseType.weightedReps;
  String? _primaryMuscleId;
  final Set<String> _secondaryMuscleIds = {};
  bool _saving = false;
  bool _loaded = false;

  bool get isEditing => widget.exerciseId != null;

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      Future.microtask(_loadExisting);
    }
  }

  Future<void> _loadExisting() async {
    final detail = await ref
        .read(exerciseRepositoryProvider)
        .getExerciseDetail(widget.exerciseId!);
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final ex = detail.exercise;
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = ex.name;
      _descCtrl.text = ex.description;
      _instCtrl.text = ex.instructions;
      _incCtrl.text = UnitConverter.gramsToWeight(
        ex.defaultIncrementGrams,
        settings.weightUnit,
      ).toStringAsFixed(1);
      _equipment = ex.equipment;
      _exerciseType = ex.exerciseType;
      _primaryMuscleId = ex.primaryMuscleId;
      _secondaryMuscleIds
        ..clear()
        ..addAll(ex.secondaryMuscleIds);
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _instCtrl.dispose();
    _incCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_primaryMuscleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a primary muscle group.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final settings = await ref.read(settingsRepositoryProvider).getSettings();
      final incVal = double.tryParse(_incCtrl.text.trim()) ?? 2.5;
      final incGrams = UnitConverter.weightToGrams(
        incVal <= 0 ? 2.5 : incVal,
        settings.weightUnit,
      );

      final repo = ref.read(exerciseRepositoryProvider);
      if (isEditing) {
        await repo.updateCustomExercise(
          exerciseId: widget.exerciseId!,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          equipment: _equipment,
          primaryMuscleId: _primaryMuscleId!,
          secondaryMuscleIds: _secondaryMuscleIds.toList(),
          exerciseType: _exerciseType,
          instructions: _instCtrl.text.trim(),
          defaultIncrementGrams: incGrams,
        );
      } else {
        await repo.createCustomExercise(
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          equipment: _equipment,
          primaryMuscleId: _primaryMuscleId!,
          secondaryMuscleIds: _secondaryMuscleIds.toList(),
          exerciseType: _exerciseType,
          instructions: _instCtrl.text.trim(),
          defaultIncrementGrams: incGrams,
          initialNote: _noteCtrl.text.trim(),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muscles = ref.watch(muscleGroupsProvider).asData?.value ?? const [];
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    if (!isEditing && _primaryMuscleId == null && muscles.isNotEmpty) {
      _primaryMuscleId = muscles.first.id;
    }

    if (isEditing && !_loaded) {
      return const Scaffold(body: AppLoadingIndicator());
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Custom Exercise' : 'New Custom Exercise'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppTextField(
                controller: _nameCtrl,
                label: 'Exercise Name',
                hint: 'e.g. Deficit Seal Row',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Exercise name is required'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<ExerciseType>(
                initialValue: _exerciseType,
                decoration: const InputDecoration(labelText: 'Exercise Type'),
                items: ExerciseType.values
                    .map(
                      (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _exerciseType = v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<EquipmentType>(
                initialValue: _equipment,
                decoration: const InputDecoration(labelText: 'Equipment'),
                items: EquipmentType.values
                    .map(
                      (e) => DropdownMenuItem(value: e, child: Text(e.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _equipment = v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Primary Muscle', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: muscles.map((m) {
                  return AppChip(
                    label: m.name,
                    selected: _primaryMuscleId == m.id,
                    onTap: () {
                      setState(() {
                        _primaryMuscleId = m.id;
                        _secondaryMuscleIds.remove(m.id);
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Secondary Muscles (Optional)',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: muscles.where((m) => m.id != _primaryMuscleId).map((
                  m,
                ) {
                  final selected = _secondaryMuscleIds.contains(m.id);
                  return AppChip(
                    label: m.name,
                    selected: selected,
                    onTap: () {
                      setState(() {
                        if (selected) {
                          _secondaryMuscleIds.remove(m.id);
                        } else {
                          _secondaryMuscleIds.add(m.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _incCtrl,
                label: 'Default Progression Increment (${weightUnit.label})',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _descCtrl,
                label: 'Short Description',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _instCtrl,
                label: 'Execution Instructions',
                maxLines: 3,
              ),
              if (!isEditing) ...[
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _noteCtrl,
                  label: 'Pinned Personal Note (Optional)',
                  maxLines: 2,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: isEditing ? 'Save Changes' : 'Create Exercise',
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
