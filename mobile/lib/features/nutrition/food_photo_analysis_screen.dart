import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/enter_food_screen.dart';
import 'package:ironlog/features/nutrition/food_parts.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class FoodPhotoAnalysisScreen extends StatelessWidget {
  const FoodPhotoAnalysisScreen({
    super.key,
    required this.dateKey,
    this.initialMeal = MealSlot.first,
    this.initialImageBytes,
    this.initialImageMimeType,
  });

  final String dateKey;
  final MealSlot initialMeal;
  final Uint8List? initialImageBytes;
  final String? initialImageMimeType;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a Meal')),
      body: SafeArea(
        child: FoodPhotoAnalysisBody(
          dateKey: dateKey,
          initialMeal: initialMeal,
          initialImageBytes: initialImageBytes,
          initialImageMimeType: initialImageMimeType,
        ),
      ),
    );
  }
}

/// Reusable AI meal photo analyzer body shared by `/nutrition/scan` and `/nutrition/enter`.
class FoodPhotoAnalysisBody extends ConsumerStatefulWidget {
  const FoodPhotoAnalysisBody({
    super.key,
    required this.dateKey,
    this.initialMeal = MealSlot.first,
    this.initialImageBytes,
    this.initialImageMimeType,
    this.onMealChanged,
    this.onSwitchToManual,
    this.onSaved,
  });

  final String dateKey;
  final MealSlot initialMeal;
  final Uint8List? initialImageBytes;
  final String? initialImageMimeType;
  final ValueChanged<MealSlot>? onMealChanged;
  final ValueChanged<MealSlot>? onSwitchToManual;
  final VoidCallback? onSaved;

  @override
  ConsumerState<FoodPhotoAnalysisBody> createState() =>
      _FoodPhotoAnalysisBodyState();
}

class _FoodPhotoAnalysisBodyState
    extends ConsumerState<FoodPhotoAnalysisBody> {
  static const _uuid = Uuid();

  final _contextCtrl = TextEditingController();
  late MealSlot _meal;
  Uint8List? _imageBytes;
  String _mimeType = 'image/jpeg';
  String? _activeRequestId;
  bool _analyzing = false;
  bool _saving = false;
  bool _isOfflineError = false;
  String? _errorMessage;
  VisionAnalysisResult? _result;
  List<VisionAnalyzedFoodItem> _editableItems = [];

  @override
  void initState() {
    super.initState();
    _meal = widget.initialMeal;
    if (widget.initialImageBytes != null) {
      _imageBytes = widget.initialImageBytes;
      _mimeType = widget.initialImageMimeType ?? 'image/jpeg';
      _activeRequestId = _uuid.v4();
    }
  }

  @override
  void dispose() {
    _contextCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
      if (picked == null) return;

      final bytes = await File(picked.path).readAsBytes();
      final ext = p.extension(picked.path).toLowerCase();
      final mime = switch (ext) {
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        _ => 'image/jpeg',
      };

      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _mimeType = mime;
        _activeRequestId = _uuid.v4();
        _result = null;
        _editableItems = [];
        _errorMessage = null;
        _isOfflineError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'This photo could not be opened. Please choose another one.';
        _isOfflineError = false;
      });
    }
  }

  Future<void> _analyzeImage() async {
    final bytes = _imageBytes;
    if (bytes == null || bytes.isEmpty || _analyzing) return;

    final requestId = _activeRequestId ?? _uuid.v4();
    setState(() {
      _activeRequestId = requestId;
      _analyzing = true;
      _errorMessage = null;
      _isOfflineError = false;
    });

    try {
      final targets = await ref
          .read(nutritionRepositoryProvider)
          .getNutritionTargets();
      final client = ref.read(nutritionVisionClientProvider);
      final analysis = await client.analyzeFoodImage(
        imageBytes: bytes,
        mimeType: _mimeType,
        requestId: requestId,
        customBackendBaseUrl: targets.nutritionApiBaseUrl,
        contextNote: _contextCtrl.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _result = analysis;
        _editableItems = List<VisionAnalyzedFoodItem>.from(analysis.items);
        _analyzing = false;
      });
    } on OfflineConnectivityFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _isOfflineError = true;
        _errorMessage = e.message;
        _analyzing = false;
      });
    } on AppFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _isOfflineError = false;
        _errorMessage = e.message;
        _analyzing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isOfflineError = false;
        _errorMessage = 'Something went wrong while reading the photo. Please try again.';
        _analyzing = false;
      });
    }
  }

  Future<void> _enterByHand() async {
    if (widget.onSwitchToManual case final switchTo?) {
      switchTo(_meal);
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EnterFoodScreen(dateKey: widget.dateKey, initialMeal: _meal)),
    );
    if (saved == true && mounted && Navigator.of(context).canPop()) Navigator.of(context).pop(true);
  }

  Future<void> _editDetectedItem(int index) async {
    final item = _editableItems[index];
    final updated = await showDialog<VisionAnalyzedFoodItem>(
      context: context,
      builder: (_) => _EditDetectedFoodDialog(item: item),
    );
    if (updated != null && mounted) {
      setState(() => _editableItems[index] = updated);
    }
  }

  Future<void> _saveSelected() async {
    final selected = _editableItems.where((i) => i.selected).toList();
    if (selected.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final reqKey = _result?.requestId ?? _activeRequestId ?? _uuid.v4();
      double r1(double v) => (v * 10).roundToDouble() / 10.0;
      final entries = selected.map((item) {
        return FoodEntryEntity(
          id: '',
          loggedDateKey: widget.dateKey,
          loggedAtMs: now,
          mealSlot: _meal,
          foodId: item.foodId,
          foodName: item.name,
          quantity: item.quantity,
          unit: item.unit,
          estimatedGrams: item.estimatedGrams,
          caloriesKcal: item.caloriesKcal.roundToDouble(),
          proteinGrams: r1(item.proteinGrams),
          carbsGrams: r1(item.carbsGrams),
          fatGrams: r1(item.fatGrams),
          fiberGrams: item.fiberGrams == null ? null : r1(item.fiberGrams!),
          source: FoodEntrySource.aiVision,
          isEstimated: true,
          confidence: item.confidence,
          uncertaintyNote:
              item.uncertaintyNote ??
              'Estimated from a photo. The real amount may differ.',
          aiRequestKey: reqKey,
          createdAtMs: now,
          updatedAtMs: now,
        );
      }).toList();

      await ref
          .read(nutritionRepositoryProvider)
          .addVisionEntriesBatch(requestId: reqKey, entries: entries);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              entries.length == 1 ? '1 food saved' : '${entries.length} foods saved',
            ),
          ),
        );
        if (widget.onSaved != null) {
          widget.onSaved!();
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          setState(() => _saving = false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'The foods could not be saved. Please try again.';
          _saving = false;
        });
      }
    }
  }

  Future<void> _addMissingDetectedItem() async {
    final draft = VisionAnalyzedFoodItem(
      tempId: _uuid.v4(),
      name: '',
      quantity: 1,
      unit: FoodMeasurementUnit.serving,
      caloriesKcal: 0,
      proteinGrams: 0,
      carbsGrams: 0,
      fatGrams: 0,
      confidence: EstimateConfidence.medium,
      uncertaintyNote: 'Added manually to photo meal scan.',
    );
    final created = await showDialog<VisionAnalyzedFoodItem>(
      context: context,
      builder: (_) => _EditDetectedFoodDialog(item: draft, isNewItem: true),
    );
    if (created != null && mounted && created.name.trim().isNotEmpty) {
      setState(() => _editableItems.add(created));
    }
  }

  @override
  void didUpdateWidget(covariant FoodPhotoAnalysisBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMeal != widget.initialMeal) {
      _meal = widget.initialMeal;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedItems = _editableItems.where((i) => i.selected).toList();
    final totCal = selectedItems.fold<int>(
      0,
      (s, i) => s + i.caloriesKcal.round(),
    );
    final low = selectedItems.fold<double>(0, (s, i) => s + (i.caloriesLow ?? i.caloriesKcal));
    final high = selectedItems.fold<double>(0, (s, i) => s + (i.caloriesHigh ?? i.caloriesKcal));
    final totP = selectedItems.fold<double>(0, (s, i) => s + i.proteinGrams);
    final totC = selectedItems.fold<double>(0, (s, i) => s + i.carbsGrams);
    final totF = selectedItems.fold<double>(0, (s, i) => s + i.fatGrams);
    final totFib = selectedItems.fold<double>(
      0,
      (s, i) => s + (i.fiberGrams ?? 0),
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
            Text('Meal', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            MealPicker(
              selected: _meal,
              onChanged: (meal) {
                setState(() => _meal = meal);
                widget.onMealChanged?.call(meal);
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // Photo Preview & Picker
            if (_imageBytes == null)
              AppCard(
                child: Column(
                  children: [
                    Icon(
                      Icons.camera_alt_outlined,
                      size: 42,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Take a Photo of Your Meal',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'The foods and amounts are estimated from the photo, and you check them before saving. This needs the internet.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Camera',
                            icon: Icons.photo_camera_outlined,
                            onPressed: () => _pickPhoto(ImageSource.camera),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppButton(
                            label: 'Gallery',
                            icon: Icons.photo_library_outlined,
                            variant: AppButtonVariant.tonal,
                            onPressed: () => _pickPhoto(ImageSource.gallery),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: Image.memory(
                        _imageBytes!,
                        height: 190,
              cacheWidth: 1080,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          height: 120,
                          width: double.infinity,
                          color: theme.colorScheme.surfaceContainerHighest,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.image_outlined,
                            size: 36,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: _contextCtrl,
                      label: 'Details (optional)',
                      hint: 'For example 150 g chicken, 1 boiled egg',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: _analyzing
                                ? 'Reading the Photo…'
                                : 'Read the Photo',
                            icon: Icons.auto_awesome_rounded,
                            onPressed: _analyzing ? null : _analyzeImage,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: 'Choose another photo',
                          icon: const Icon(Icons.photo_library_outlined),
                          onPressed: _analyzing
                              ? null
                              : () => _pickPhoto(ImageSource.gallery),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            if (_analyzing) ...[
              const SizedBox(height: AppSpacing.lg),
              const Column(
                children: [
                  AppLoadingIndicator(),
                  SizedBox(height: AppSpacing.sm),
                  Text('Looking for foods and amounts…'),
                ],
              ),
            ],

            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                borderColor: _isOfflineError
                    ? AppColors.warning
                    : AppColors.danger,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isOfflineError
                              ? Icons.wifi_off_rounded
                              : Icons.error_outline_rounded,
                          color: _isOfflineError
                              ? AppColors.warning
                              : AppColors.danger,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            _isOfflineError
                                ? 'No Internet Connection'
                                : 'The Photo Could Not Be Read',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(_errorMessage!, style: theme.textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Try Again',
                            compact: true,
                            variant: AppButtonVariant.tonal,
                            onPressed: _imageBytes == null ? null : _analyzeImage,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppButton(
                            label: 'Enter by Hand',
                            compact: true,
                            onPressed: _enterByHand,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () async {
                          final current = await ref
                              .read(nutritionRepositoryProvider)
                              .getNutritionTargets();
                          if (!context.mounted) return;
                          await showNutritionTargetsSheet(
                            context,
                            currentTargets: current,
                          );
                        },
                        icon: const Icon(Icons.settings_ethernet_rounded, size: 16),
                        label: const Text('Server Settings'),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_result != null) ...[
              const SizedBox(height: AppSpacing.md),
              _EstimateNote(result: _result!),
              const SizedBox(height: AppSpacing.md),
              if (_editableItems.isEmpty)
                AppCard(
                  child: Column(
                    children: [
                      const Text(
                        'No food was found in this photo.',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AppButton(
                        label: 'Enter by Hand',
                        compact: true,
                        onPressed: _enterByHand,
                      ),
                    ],
                  ),
                )
              else ...[
                AppSectionHeader(
                  title: 'Foods Found (${_editableItems.length})',
                  subtitle: 'Check the amounts before you save',
                  actionLabel: 'Add Food',
                  onAction: _addMissingDetectedItem,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final (index, item) in _editableItems.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: _FoundFood(
                      item: item,
                      onSelected: (on) =>
                          setState(() => _editableItems[index] = item.copyWith(selected: on)),
                      onEdit: () => _editDetectedItem(index),
                      onSwap: (food) => setState(() => _editableItems[index] = item.asFood(food)),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Together (${selectedItems.length} chosen)',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'About $totCal kcal',
                        style: AppTypography.metric(context, size: 20),
                      ),
                      if (high - low >= 20)
                        Text(
                          'Probably between ${low.round()} and ${high.round()} kcal',
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 6),
                      Text(
                        '${shortMacros(protein: totP, carbs: totC, fat: totF)} · Fiber ${totFib.round()} g',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: _saving
                      ? 'Saving…'
                      : 'Save (${selectedItems.length})',
                  icon: Icons.check_circle_outline_rounded,
                  onPressed:
                      (_saving || selectedItems.isEmpty) ? null : _saveSelected,
                ),
              ],
            ],
          ],
        );
  }
}

/// Says once that all numbers are estimates, and what could not be seen.
class _EstimateNote extends StatelessWidget {
  const _EstimateNote({required this.result});

  final VisionAnalysisResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text('These Are Estimates', style: theme.textTheme.titleSmall)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(result.estimateDisclaimer, style: theme.textTheme.bodySmall),
          for (final note in result.uncertaintyNotes)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text('• $note', style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// One food that was found on the photo: what it is, how much, and what else it could be.
class _FoundFood extends StatelessWidget {
  const _FoundFood({
    required this.item,
    required this.onSelected,
    required this.onEdit,
    required this.onSwap,
  });

  final VisionAnalyzedFoodItem item;
  final ValueChanged<bool> onSelected;
  final VoidCallback onEdit;
  final ValueChanged<FoodCatalogItem> onSwap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final low = item.caloriesLow;
    final high = item.caloriesHigh;
    final weighed = item.unit == FoodMeasurementUnit.grams || item.unit == FoodMeasurementUnit.ml;
    final others = [
      for (final id in item.alternatives.take(3)) ?NutritionFoodCatalog.findById(id),
    ];
    final sure = item.confidence == EstimateConfidence.high;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.xxs, AppSpacing.xs, AppSpacing.xs, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(value: item.selected, onChanged: (on) => onSelected(on ?? true)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: theme.textTheme.titleSmall),
                      Text(
                        [
                          '${amountText(item.quantity)} ${item.unit.shortLabel}'
                              '${item.estimatedGrams != null && !weighed ? ' (about ${item.estimatedGrams!.round()} g)' : ''}',
                          '${item.caloriesKcal.round()} kcal',
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: onEdit),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.xs, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (low != null && high != null && high - low >= 10)
                  Text(
                    'Probably ${low.round()} to ${high.round()} kcal',
                    style: theme.textTheme.bodySmall,
                  ),
                Text(
                  macroText(protein: item.proteinGrams, carbs: item.carbsGrams, fat: item.fatGrams),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Icon(
                      sure ? Icons.check_circle_outline_rounded : Icons.help_outline_rounded,
                      size: 16,
                      color: sure ? AppColors.success : AppColors.warning,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        [
                          item.confidence.label,
                          if (item.foodId == null) 'not in the food list, so the values are a rough guess',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (item.visualBasis case final seen? when seen.isNotEmpty)
                  Text(seen, style: theme.textTheme.bodySmall),
                if (item.uncertaintyNote case final note? when note.isNotEmpty)
                  Text(note, style: theme.textTheme.bodySmall),
                if (others.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text('Is it something else?', style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.xxs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final food in others) AppChip(label: food.name, onTap: () => onSwap(food)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditDetectedFoodDialog extends StatefulWidget {
  const _EditDetectedFoodDialog({
    required this.item,
    this.isNewItem = false,
  });

  final VisionAnalyzedFoodItem item;
  final bool isNewItem;

  @override
  State<_EditDetectedFoodDialog> createState() =>
      _EditDetectedFoodDialogState();
}

class _EditDetectedFoodDialogState extends State<_EditDetectedFoodDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _gramsCtrl;
  late final TextEditingController _calCtrl;
  late final TextEditingController _pCtrl;
  late final TextEditingController _cCtrl;
  late final TextEditingController _fCtrl;
  late final TextEditingController _fibCtrl;
  /// What a new quantity or weight is worked out from.
  late VisionAnalyzedFoodItem _base;
  late FoodMeasurementUnit _unit;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _base = item;
    _unit = item.unit;
    _nameCtrl = TextEditingController(text: item.name);
    _qtyCtrl = TextEditingController(
      text: item.quantity == item.quantity.roundToDouble()
          ? item.quantity.toInt().toString()
          : item.quantity.toStringAsFixed(1),
    );
    _gramsCtrl = TextEditingController(
      text: item.estimatedGrams == null
          ? ''
          : (item.estimatedGrams! == item.estimatedGrams!.roundToDouble()
              ? item.estimatedGrams!.toInt().toString()
              : item.estimatedGrams!.toStringAsFixed(1)),
    );
    _calCtrl = TextEditingController(
      text: item.caloriesKcal.round().toString(),
    );
    _pCtrl = TextEditingController(text: item.proteinGrams.toStringAsFixed(1));
    _cCtrl = TextEditingController(text: item.carbsGrams.toStringAsFixed(1));
    _fCtrl = TextEditingController(text: item.fatGrams.toStringAsFixed(1));
    _fibCtrl = TextEditingController(
      text: item.fiberGrams != null ? item.fiberGrams!.toStringAsFixed(1) : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _gramsCtrl.dispose();
    _calCtrl.dispose();
    _pCtrl.dispose();
    _cCtrl.dispose();
    _fCtrl.dispose();
    _fibCtrl.dispose();
    super.dispose();
  }

  void _applyScaledMacros(VisionAnalyzedFoodItem scaled, {required bool updateQty, required bool updateGrams}) {
    if (updateQty) {
      _qtyCtrl.text = scaled.quantity == scaled.quantity.roundToDouble()
          ? scaled.quantity.toInt().toString()
          : scaled.quantity.toStringAsFixed(1);
    }
    if (updateGrams && scaled.estimatedGrams != null) {
      _gramsCtrl.text = scaled.estimatedGrams!.round().toString();
    }
    _calCtrl.text = scaled.caloriesKcal.round().toString();
    _pCtrl.text = scaled.proteinGrams.toStringAsFixed(1);
    _cCtrl.text = scaled.carbsGrams.toStringAsFixed(1);
    _fCtrl.text = scaled.fatGrams.toStringAsFixed(1);
    _fibCtrl.text = scaled.fiberGrams != null
        ? scaled.fiberGrams!.toStringAsFixed(1)
        : '';
  }

  /// Units whose weight is known for this food. The user can name any for an own food.
  List<FoodMeasurementUnit> get _units {
    if (widget.isNewItem || widget.item.estimatedGrams == null) return FoodMeasurementUnit.values;
    final food = NutritionFoodCatalog.findById(widget.item.foodId);
    return {widget.item.unit, ...?food?.supportedUnits, FoodMeasurementUnit.grams}.toList();
  }

  /// The same amount of food in another unit: 2 pieces become 100 g, not 2 g.
  void _changeUnit(FoodMeasurementUnit unit) {
    final item = widget.item;
    final grams = parseDecimalInput(_gramsCtrl.text) ?? item.estimatedGrams;
    final double? each;
    if (unit == FoodMeasurementUnit.grams || unit == FoodMeasurementUnit.ml) {
      each = 1;
    } else if (unit == item.unit && item.quantity > 0 && item.estimatedGrams != null) {
      each = item.estimatedGrams! / item.quantity;
    } else {
      each = NutritionFoodCatalog.findById(item.foodId)?.gramsPerUnit[unit];
    }
    setState(() {
      _unit = unit;
      if (grams == null || grams <= 0 || each == null || each <= 0) return;
      final quantity = (grams / each * 10).round() / 10;
      _base = item.scaleToGrams(grams).copyWith(quantity: quantity > 0 ? quantity : 0.1, unit: unit);
      _qtyCtrl.text = NumberFormat('0.#').format(_base.quantity);
    });
  }

  void _syncCaloriesFromMacros() {
    final p = parseDecimalInput(_pCtrl.text) ?? 0;
    final c = parseDecimalInput(_cCtrl.text) ?? 0;
    final f = parseDecimalInput(_fCtrl.text) ?? 0;
    final calcKcal = (p * 4 + c * 4 + f * 9).round();
    _calCtrl.text = calcKcal.toString();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return AlertDialog(
      title: Text(
        widget.isNewItem ? 'Add Food' : 'Edit Food',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(controller: _nameCtrl, label: 'Food Name'),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _qtyCtrl,
                    label: 'Quantity',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (val) {
                      final nextQ = parseDecimalInput(val);
                      if (nextQ != null && nextQ > 0) {
                        _applyScaledMacros(
                          _base.scaleToQuantity(nextQ),
                          updateQty: false,
                          updateGrams: true,
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: DropdownButtonFormField<FoodMeasurementUnit>(
                    isExpanded: true,
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: _units
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(
                              u.shortLabel,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) _changeUnit(v);
                    },
                  ),
                ),
              ],
            ),
            if (item.estimatedGrams != null) ...[
              const SizedBox(height: AppSpacing.xs),
              AppTextField(
                controller: _gramsCtrl,
                label: 'Weight (g)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (val) {
                  final nextG = parseDecimalInput(val);
                  if (nextG != null && nextG > 0) {
                    _applyScaledMacros(
                      _base.scaleToGrams(nextG),
                      updateQty: true,
                      updateGrams: false,
                    );
                  }
                },
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _calCtrl,
                    label: 'Calories',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _pCtrl,
                    label: 'Protein (g)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _syncCaloriesFromMacros(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _cCtrl,
                    label: 'Carbs (g)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _syncCaloriesFromMacros(),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _fCtrl,
                    label: 'Fat (g)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _syncCaloriesFromMacros(),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _fibCtrl,
                    label: 'Fiber (g)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final q = parseDecimalInput(_qtyCtrl.text) ?? item.quantity;
            final estG = _gramsCtrl.text.trim().isEmpty
                ? item.estimatedGrams
                : parseDecimalInput(_gramsCtrl.text) ?? item.estimatedGrams;
            final cal =
                parseDecimalInput(_calCtrl.text) ?? item.caloriesKcal;
            final p = parseDecimalInput(_pCtrl.text) ?? item.proteinGrams;
            final c = parseDecimalInput(_cCtrl.text) ?? item.carbsGrams;
            final f = parseDecimalInput(_fCtrl.text) ?? item.fatGrams;
            final fib = _fibCtrl.text.trim().isEmpty
                ? null
                : parseDecimalInput(_fibCtrl.text);
            double r1(double v) => (v * 10).roundToDouble() / 10.0;
            Navigator.of(context).pop(
              item.copyWith(
                name: _nameCtrl.text.trim().isEmpty
                    ? (widget.isNewItem ? 'Custom Food' : item.name)
                    : _nameCtrl.text.trim(),
                quantity: q <= 0 ? item.quantity : q,
                unit: _unit,
                estimatedGrams: () => estG != null && estG >= 0 ? estG : item.estimatedGrams,
                caloriesKcal: (cal < 0 ? 0 : cal).roundToDouble(),
                proteinGrams: r1(p < 0 ? 0 : p),
                carbsGrams: r1(c < 0 ? 0 : c),
                fatGrams: r1(f < 0 ? 0 : f),
                fiberGrams: () =>
                    fib == null ? null : r1(fib < 0 ? 0 : fib),
                foodId: _nameCtrl.text.trim() == item.name ? null : () => null,
                caloriesRange: () => null,
              ),
            );
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
