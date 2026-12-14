import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class FoodPhotoAnalysisScreen extends StatelessWidget {
  const FoodPhotoAnalysisScreen({
    super.key,
    required this.dateKey,
    this.initialMeal = MealCategory.lunch,
    this.initialImageBytes,
    this.initialImageMimeType,
  });

  final String dateKey;
  final MealCategory initialMeal;
  final Uint8List? initialImageBytes;
  final String? initialImageMimeType;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Meal Photo (AI)')),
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
    this.initialMeal = MealCategory.lunch,
    this.initialImageBytes,
    this.initialImageMimeType,
    this.onMealChanged,
    this.onSwitchToManual,
    this.onSaved,
  });

  final String dateKey;
  final MealCategory initialMeal;
  final Uint8List? initialImageBytes;
  final String? initialImageMimeType;
  final ValueChanged<MealCategory>? onMealChanged;
  final ValueChanged<MealCategory>? onSwitchToManual;
  final VoidCallback? onSaved;

  @override
  ConsumerState<FoodPhotoAnalysisBody> createState() =>
      _FoodPhotoAnalysisBodyState();
}

class _FoodPhotoAnalysisBodyState
    extends ConsumerState<FoodPhotoAnalysisBody> {
  static const _uuid = Uuid();

  final _contextCtrl = TextEditingController();
  late MealCategory _meal;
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
        _errorMessage = 'Could not load selected photo: $e';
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
        mealHint: _meal,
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
        _errorMessage = 'Unexpected error while analyzing image: $e';
        _analyzing = false;
      });
    }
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
          mealCategory: _meal,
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
              'AI photo estimate — portion size may vary.',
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
              'Saved ${entries.length} estimated item(s) to daily log.',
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
          _errorMessage = 'Could not save entries: $e';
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
        Text('Meal Category', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: MealCategory.values.map((m) {
            return AppChip(
              label: m.label,
              selected: _meal == m,
              onTap: () {
                setState(() => _meal = m);
                widget.onMealChanged?.call(m);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          borderColor: AppColors.cyan.withValues(alpha: 0.45),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.wifi_tethering_rounded,
                color: AppColors.cyan,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'AI food photo recognition requires an internet connection and provides portion estimates for your review before saving. Manual logging remains fully offline.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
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
                      'Capture or Upload a Meal Photo',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Supports Indian thalis, rice, roti/chapati, idli, dosa, dal, chicken, eggs & mixed meals.',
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
                      label: 'Helpful Context (optional)',
                      hint: 'e.g. 150g chicken roast, 1 boiled egg, 1 tsp oil (optional scale hint)',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: _analyzing
                                ? 'Analyzing Photo...'
                                : 'Analyze Food Photo',
                            icon: Icons.auto_awesome_rounded,
                            onPressed: _analyzing ? null : _analyzeImage,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: 'Pick another image',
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
                  Text('Analyzing meal items & portion estimates...'),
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
                                ? 'Internet Connection Required'
                                : 'Food Photo Analysis Unavailable',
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
                            label: 'Retry Analysis',
                            compact: true,
                            variant: AppButtonVariant.tonal,
                            onPressed: _imageBytes == null ? null : _analyzeImage,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppButton(
                            label: 'Add Manually Offline',
                            compact: true,
                            onPressed: () async {
                              if (widget.onSwitchToManual != null) {
                                widget.onSwitchToManual!(_meal);
                                return;
                              }
                              final saved = await showAddEditFoodEntrySheet(
                                context,
                                dateKey: widget.dateKey,
                                initialMeal: _meal,
                              );
                              if (saved && context.mounted) {
                                if (Navigator.of(context).canPop()) {
                                  Navigator.of(context).pop(true);
                                } else {
                                  setState(() => _saving = false);
                                }
                              }
                            },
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
                        label: const Text('Server Settings & Test'),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_result != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                borderColor: AppColors.warning.withValues(alpha: 0.65),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: AppColors.warning,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'AI Portion & Macro Estimates',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _result!.estimateDisclaimer,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (_result!.uncertaintyNotes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ..._result!.uncertaintyNotes.map(
                        (n) => Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '• $n',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_editableItems.isEmpty)
                AppCard(
                  child: Column(
                    children: [
                      const Text(
                        'No clear food items were detected in this image.',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AppButton(
                        label: 'Enter Meal Manually',
                        compact: true,
                        onPressed: () async {
                          if (widget.onSwitchToManual != null) {
                            widget.onSwitchToManual!(_meal);
                            return;
                          }
                          final saved = await showAddEditFoodEntrySheet(
                            context,
                            dateKey: widget.dateKey,
                            initialMeal: _meal,
                          );
                          if (saved && context.mounted) {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop(true);
                            } else {
                              setState(() => _saving = false);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                )
              else ...[
                AppSectionHeader(
                  title: 'Detected Items (${_editableItems.length})',
                  subtitle: 'Tap Edit to refine portions or add missed items',
                  actionLabel: '+ Add Item',
                  onAction: _addMissingDetectedItem,
                ),
                const SizedBox(height: AppSpacing.xs),
                ..._editableItems.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final item = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: AppCard(
                      borderColor: item.selected
                          ? theme.colorScheme.primary.withValues(alpha: 0.4)
                          : theme.colorScheme.outline,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Checkbox(
                                value: item.selected,
                                onChanged: (v) {
                                  setState(() {
                                    _editableItems[idx] = item.copyWith(
                                      selected: v ?? true,
                                    );
                                  });
                                },
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    Text(
                                      'Est. ${item.quantity} ${item.unit.shortLabel}'
                                      '${item.estimatedGrams != null ? ' (~${item.estimatedGrams!.round()} g)' : ''}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit item & portion',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _editDetectedItem(idx),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                AppChip(
                                  label: item.confidence.label,
                                  selected:
                                      item.confidence == EstimateConfidence.high,
                                ),
                                Text(
                                  '${item.caloriesKcal.round()} kcal',
                                  style: AppTypography.metric(context, size: 14),
                                ),
                                Text(
                                  'P ${item.proteinGrams.toStringAsFixed(1)}g',
                                  style: theme.textTheme.bodySmall,
                                ),
                                Text(
                                  'C ${item.carbsGrams.toStringAsFixed(1)}g',
                                  style: theme.textTheme.bodySmall,
                                ),
                                Text(
                                  'F ${item.fatGrams.toStringAsFixed(1)}g',
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (item.fiberGrams != null)
                                  Text(
                                    'Fib ${item.fiberGrams!.toStringAsFixed(1)}g',
                                    style: theme.textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          if (item.visualBasis != null &&
                              item.visualBasis!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Text(
                                item.visualBasis!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                          if (item.referenceSource != null &&
                              item.referenceSource!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Text(
                                'Ref: ${item.referenceSource!}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],
                          if (item.uncertaintyNote != null &&
                              item.uncertaintyNote!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: Text(
                                item.uncertaintyNote!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Combined Meal Estimate (${selectedItems.length} selected)',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$totCal kcal · P ${totP.toStringAsFixed(1)}g · C ${totC.toStringAsFixed(1)}g · F ${totF.toStringAsFixed(1)}g · Fib ${totFib.toStringAsFixed(1)}g',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: _saving
                      ? 'Saving...'
                      : 'Confirm & Save Meal (${selectedItems.length})',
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
  late FoodMeasurementUnit _unit;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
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

  void _syncCaloriesFromMacros() {
    final p = double.tryParse(_pCtrl.text.trim()) ?? 0;
    final c = double.tryParse(_cCtrl.text.trim()) ?? 0;
    final f = double.tryParse(_fCtrl.text.trim()) ?? 0;
    final calcKcal = (p * 4 + c * 4 + f * 9).round();
    _calCtrl.text = calcKcal.toString();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return AlertDialog(
      title: Text(
        widget.isNewItem ? 'Add Missing Item' : 'Verify & Adjust Item',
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
                      final nextQ = double.tryParse(val.trim());
                      if (nextQ != null && nextQ > 0) {
                        _applyScaledMacros(
                          item.scaleToQuantity(nextQ),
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
                    items: FoodMeasurementUnit.values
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
                      if (v != null) setState(() => _unit = v);
                    },
                  ),
                ),
              ],
            ),
            if (item.estimatedGrams != null) ...[
              const SizedBox(height: AppSpacing.xs),
              AppTextField(
                controller: _gramsCtrl,
                label: 'Estimated Weight (g)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (val) {
                  final nextG = double.tryParse(val.trim());
                  if (nextG != null && nextG > 0) {
                    _applyScaledMacros(
                      item.scaleToGrams(nextG),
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
            final q = double.tryParse(_qtyCtrl.text.trim()) ?? item.quantity;
            final estG = _gramsCtrl.text.trim().isEmpty
                ? item.estimatedGrams
                : double.tryParse(_gramsCtrl.text.trim()) ?? item.estimatedGrams;
            final cal =
                double.tryParse(_calCtrl.text.trim()) ?? item.caloriesKcal;
            final p = double.tryParse(_pCtrl.text.trim()) ?? item.proteinGrams;
            final c = double.tryParse(_cCtrl.text.trim()) ?? item.carbsGrams;
            final f = double.tryParse(_fCtrl.text.trim()) ?? item.fatGrams;
            final fib = _fibCtrl.text.trim().isEmpty
                ? null
                : double.tryParse(_fibCtrl.text.trim());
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
              ),
            );
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
