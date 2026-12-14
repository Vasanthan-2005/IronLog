import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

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
  final _bwFactorCtrl = TextEditingController();

  EquipmentType _equipment = EquipmentType.barbell;
  ExerciseType _exerciseType = ExerciseType.weightedReps;
  ResistanceCalculationMode? _resistanceMode;
  bool _isUnilateral = false;
  String? _primaryMuscleId;
  final Set<String> _secondaryMuscleIds = {};
  String? _uploadedImagePath;
  bool _clearExistingImage = false;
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
      _resistanceMode = ex.resistanceMode;
      _isUnilateral = ex.isUnilateral ?? false;
      if (ex.bodyweightFactorBps != null) {
        _bwFactorCtrl.text = (ex.bodyweightFactorBps! / 100).round().toString();
      }
      _primaryMuscleId = ex.primaryMuscleId;
      _secondaryMuscleIds
        ..clear()
        ..addAll(ex.secondaryMuscleIds);
      final asset = detail.mediaAssetPath;
      if (asset != null &&
          !asset.startsWith('rig://') &&
          !asset.startsWith('generated://')) {
        _uploadedImagePath = asset;
      }
      _loaded = true;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (picked == null) return;

      final docsDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(docsDir.path, 'exercise_media'));
      if (!await mediaDir.exists()) {
        await mediaDir.create(recursive: true);
      }
      final ext = p.extension(picked.path).isEmpty
          ? '.jpg'
          : p.extension(picked.path);
      final dest = p.join(mediaDir.path, '${const Uuid().v4()}$ext');
      await File(picked.path).copy(dest);

      if (!mounted) return;
      setState(() {
        _uploadedImagePath = dest;
        _clearExistingImage = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _instCtrl.dispose();
    _incCtrl.dispose();
    _noteCtrl.dispose();
    _bwFactorCtrl.dispose();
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
      final bwPct = int.tryParse(_bwFactorCtrl.text.trim());
      final bwFactorBps = (bwPct != null && bwPct > 0 && bwPct <= 200)
          ? bwPct * 100
          : null;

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
          imagePath: _uploadedImagePath,
          clearImage: _clearExistingImage,
          resistanceMode: _resistanceMode,
          bodyweightFactorBps: bwFactorBps,
          isUnilateral: _isUnilateral,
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
          imagePath: _uploadedImagePath,
          resistanceMode: _resistanceMode,
          bodyweightFactorBps: bwFactorBps,
          isUnilateral: _isUnilateral,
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
              Text(
                'Exercise Image / Visual (Optional)',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              ExerciseAnimation(
                exerciseId: widget.exerciseId,
                assetPath: _uploadedImagePath,
                exercise: _uploadedImagePath == null
                    ? ExerciseEntity(
                        id: widget.exerciseId ?? 'preview-custom',
                        name: _nameCtrl.text.trim().isEmpty
                            ? 'Custom Exercise'
                            : _nameCtrl.text.trim(),
                        equipment: _equipment,
                        primaryMuscleId: _primaryMuscleId ?? '',
                        primaryMuscleSlug: muscles
                            .where((m) => m.id == _primaryMuscleId)
                            .map((m) => m.slug)
                            .firstOrNull,
                        exerciseType: _exerciseType,
                        isCustom: true,
                        createdAtMs: 0,
                        updatedAtMs: 0,
                      )
                    : null,
                height: 156,
                autoPlay: true,
                showPlaybackControl: _uploadedImagePath == null,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Camera'),
                    ),
                  ),
                  if (_uploadedImagePath != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      tooltip: 'Remove Uploaded Image',
                      onPressed: () => setState(() {
                        _uploadedImagePath = null;
                        _clearExistingImage = true;
                      }),
                      icon: Icon(
                        Icons.delete_outline,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.md),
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
                isExpanded: true,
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
                isExpanded: true,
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
              DropdownButtonFormField<ResistanceCalculationMode?>(
                initialValue: _resistanceMode,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Resistance Formula Mode (Optional)',
                ),
                items: [
                  const DropdownMenuItem<ResistanceCalculationMode?>(
                    value: null,
                    child: Text('Auto-detect from Equipment & Type'),
                  ),
                  ...ResistanceCalculationMode.values.map(
                    (m) => DropdownMenuItem<ResistanceCalculationMode?>(
                      value: m,
                      child: Text(m.label),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _resistanceMode = v),
              ),
              if (_resistanceMode?.usesBodyweight == true ||
                  _exerciseType == ExerciseType.bodyweightReps) ...[
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _bwFactorCtrl,
                  label: 'Bodyweight Percentage % (e.g. 65 for Push-Up, 100 for Pull-Up)',
                  hint: 'Auto-estimated if blank',
                  keyboardType: TextInputType.number,
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Unilateral Movement (Single-Arm / Single-Leg)'),
                subtitle: const Text(
                  'Prevents automatic double-counting when logging per-side weight.',
                ),
                value: _isUnilateral,
                onChanged: (v) => setState(() => _isUnilateral = v),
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
