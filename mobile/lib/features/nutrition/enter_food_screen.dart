import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/food_photo_analysis_screen.dart';
import 'package:uuid/uuid.dart';

enum _EnterFoodMode { searchAndManual, aiPhotoScan }

/// Step 2 of the Macros workflow: Search foods, log manually, or scan a meal
/// photo with AI, select meal category (Breakfast/Lunch/Snacks/Dinner), review
/// calculated macros, and confirm saving into local SQLite storage.
class EnterFoodScreen extends ConsumerStatefulWidget {
  const EnterFoodScreen({
    super.key,
    required this.dateKey,
    this.initialMeal = MealCategory.lunch,
    this.existingEntry,
    this.initialAiMode = false,
  });

  final String dateKey;
  final MealCategory initialMeal;
  final FoodEntryEntity? existingEntry;
  final bool initialAiMode;

  @override
  ConsumerState<EnterFoodScreen> createState() => _EnterFoodScreenState();
}

class _EnterFoodScreenState extends ConsumerState<EnterFoodScreen> {
  static const _uuid = Uuid();

  final _searchCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _calCtrl = TextEditingController(text: '0');
  final _proteinCtrl = TextEditingController(text: '0');
  final _carbsCtrl = TextEditingController(text: '0');
  final _fatCtrl = TextEditingController(text: '0');
  final _fiberCtrl = TextEditingController();
  final _servingWeightCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late _EnterFoodMode _mode;
  late MealCategory _meal;
  late FoodMeasurementUnit _unit;
  late String _idempotencyKey;
  String _selectedCategory = 'All';
  bool _manualMode = false;
  bool _saveToCustomFoods = false;
  bool _saving = false;
  String? _errorText;
  FoodCatalogItem? _selectedCatalogItem;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    _meal = widget.existingEntry?.mealCategory ?? widget.initialMeal;
    _mode = (_isEditing || !widget.initialAiMode)
        ? _EnterFoodMode.searchAndManual
        : _EnterFoodMode.aiPhotoScan;
    _idempotencyKey = 'manual-${_uuid.v4()}';

    final existing = widget.existingEntry;
    if (existing != null) {
      _unit = existing.unit;
      _nameCtrl.text = existing.foodName;
      _qtyCtrl.text = _fmtQty(existing.quantity);
      _calCtrl.text = existing.caloriesKcal.round().toString();
      _proteinCtrl.text = _fmtDec(existing.proteinGrams);
      _carbsCtrl.text = _fmtDec(existing.carbsGrams);
      _fatCtrl.text = _fmtDec(existing.fatGrams);
      _fiberCtrl.text = existing.fiberGrams != null
          ? _fmtDec(existing.fiberGrams!)
          : '';
      _notesCtrl.text = existing.notes;
      _selectedCatalogItem = existing.foodId != null
          ? NutritionFoodCatalog.findById(existing.foodId)
          : null;
      _manualMode = _selectedCatalogItem == null;
      if (_selectedCatalogItem != null &&
          existing.estimatedGrams != null &&
          existing.quantity > 0 &&
          _unit != FoodMeasurementUnit.grams &&
          _unit != FoodMeasurementUnit.ml) {
        _servingWeightCtrl.text = _fmtDec(
          existing.estimatedGrams! / existing.quantity,
        );
      } else {
        _syncServingWeightField();
      }
    } else {
      _unit = FoodMeasurementUnit.serving;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _calCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _servingWeightCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _fmtQty(double q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toStringAsFixed(1);

  String _fmtDec(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _syncServingWeightField() {
    final item = _selectedCatalogItem;
    if (item == null ||
        _unit == FoodMeasurementUnit.grams ||
        _unit == FoodMeasurementUnit.ml) {
      _servingWeightCtrl.clear();
      return;
    }
    _servingWeightCtrl.text = _fmtDec(item.gramsFor(1, _unit));
  }

  double? _customGramsPerUnit() {
    if (_unit == FoodMeasurementUnit.grams ||
        _unit == FoodMeasurementUnit.ml) {
      return null;
    }
    final parsed = double.tryParse(_servingWeightCtrl.text.trim());
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  void _selectCatalogFood(FoodCatalogItem item) {
    setState(() {
      _selectedCatalogItem = item;
      _manualMode = false;
      _nameCtrl.text = item.name;
      _unit = item.defaultUnit;
      _qtyCtrl.text =
          (item.defaultUnit == FoodMeasurementUnit.grams ||
                  item.defaultUnit == FoodMeasurementUnit.ml)
              ? '100'
              : '1';
      _syncServingWeightField();
      _errorText = null;
      _recalculateMacros();
    });
  }

  void _recalculateMacros() {
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final item = _selectedCatalogItem;
    if (item == null) {
      if (_isEditing &&
          widget.existingEntry != null &&
          widget.existingEntry!.quantity > 0 &&
          qty > 0) {
        final orig = widget.existingEntry!;
        final ratio = qty / orig.quantity;
        double r1(double v) => (v * 10).roundToDouble() / 10.0;
        _calCtrl.text = (orig.caloriesKcal * ratio).round().toString();
        _proteinCtrl.text = _fmtDec(r1(orig.proteinGrams * ratio));
        _carbsCtrl.text = _fmtDec(r1(orig.carbsGrams * ratio));
        _fatCtrl.text = _fmtDec(r1(orig.fatGrams * ratio));
        _fiberCtrl.text = orig.fiberGrams == null
            ? ''
            : _fmtDec(r1(orig.fiberGrams! * ratio));
      }
      return;
    }
    final breakdown = item.calculateMacros(
      qty,
      _unit,
      customGramsPerUnit: _customGramsPerUnit(),
    );
    _calCtrl.text = breakdown.caloriesKcal.round().toString();
    _proteinCtrl.text = _fmtDec(breakdown.proteinGrams);
    _carbsCtrl.text = _fmtDec(breakdown.carbsGrams);
    _fatCtrl.text = _fmtDec(breakdown.fatGrams);
    _fiberCtrl.text = breakdown.fiberGrams == null
        ? ''
        : _fmtDec(breakdown.fiberGrams!);
  }

  Future<void> _saveManualOrCatalog() async {
    if (_saving) return;

    final foodName = _nameCtrl.text.trim();
    final qty = double.tryParse(_qtyCtrl.text.trim());
    final cal = double.tryParse(_calCtrl.text.trim());
    final prot = double.tryParse(_proteinCtrl.text.trim());
    final carbs = double.tryParse(_carbsCtrl.text.trim());
    final fat = double.tryParse(_fatCtrl.text.trim());
    final fiberRaw = _fiberCtrl.text.trim();
    final fiber = fiberRaw.isEmpty ? null : double.tryParse(fiberRaw);

    if (foodName.isEmpty) {
      setState(() => _errorText = 'Please search and pick a food, or enter a name.');
      return;
    }
    if (qty == null || qty <= 0) {
      setState(() => _errorText = 'Quantity must be greater than zero.');
      return;
    }
    if (cal == null ||
        cal < 0 ||
        prot == null ||
        prot < 0 ||
        carbs == null ||
        carbs < 0 ||
        fat == null ||
        fat < 0 ||
        (fiberRaw.isNotEmpty && (fiber == null || fiber < 0))) {
      setState(() => _errorText = 'Calories and macros must be 0 or higher.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final repo = ref.read(nutritionRepositoryProvider);
      final selectedItem = _selectedCatalogItem;
      final estGrams = selectedItem?.gramsFor(
        qty,
        _unit,
        customGramsPerUnit: _customGramsPerUnit(),
      );
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      double r1(double v) => (v * 10).roundToDouble() / 10.0;

      String? foodId = selectedItem?.id ?? widget.existingEntry?.foodId;
      if (_manualMode && _saveToCustomFoods && !_isEditing) {
        final savedCustom = await repo.saveCustomFood(
          FoodCatalogItem(
            id: '',
            name: foodName,
            category: 'Custom',
            defaultUnit: _unit,
            gramsPerUnit: {_unit: 100.0},
            caloriesPer100: cal / qty,
            proteinPer100: prot / qty,
            carbsPer100: carbs / qty,
            fatPer100: fat / qty,
            fiberPer100: fiber == null ? null : fiber / qty,
            isLiquid: _unit == FoodMeasurementUnit.ml,
            isCustom: true,
            dataType: FoodNutritionDataType.userCustom,
            sourceName: 'User Custom Food',
          ),
        );
        foodId = savedCustom.id;
      }

      if (_isEditing) {
        final orig = widget.existingEntry!;
        double? nextEstimatedGrams = estGrams ?? orig.estimatedGrams;
        if (estGrams == null &&
            orig.estimatedGrams != null &&
            orig.quantity > 0) {
          nextEstimatedGrams = r1(orig.estimatedGrams! * (qty / orig.quantity));
        }
        await repo.updateFoodEntry(
          orig.copyWith(
            mealCategory: _meal,
            foodName: foodName,
            quantity: qty,
            unit: _unit,
            estimatedGrams: () => nextEstimatedGrams,
            caloriesKcal: cal.roundToDouble(),
            proteinGrams: r1(prot),
            carbsGrams: r1(carbs),
            fatGrams: r1(fat),
            fiberGrams: () => fiber == null ? null : r1(fiber),
            notes: _notesCtrl.text.trim(),
            updatedAtMs: now,
          ),
        );
      } else {
        await repo.addFoodEntry(
          FoodEntryEntity(
            id: '',
            loggedDateKey: widget.dateKey,
            loggedAtMs: now,
            mealCategory: _meal,
            foodId: foodId,
            foodName: foodName,
            quantity: qty,
            unit: _unit,
            estimatedGrams: estGrams,
            caloriesKcal: cal.roundToDouble(),
            proteinGrams: r1(prot),
            carbsGrams: r1(carbs),
            fatGrams: r1(fat),
            fiberGrams: fiber == null ? null : r1(fiber),
            source: selectedItem != null
                ? FoodEntrySource.manualCatalog
                : FoodEntrySource.manualCustom,
            isEstimated: false,
            aiRequestKey: _idempotencyKey,
            notes: _notesCtrl.text.trim(),
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customFoods =
        ref.watch(customFoodsProvider).asData?.value ?? const <FoodCatalogItem>[];
    final catalogMatches = NutritionFoodCatalog.search(
      _searchCtrl.text,
      category: _selectedCategory,
      customFoods: customFoods,
    );

    final availableUnits = _selectedCatalogItem != null
        ? _selectedCatalogItem!.supportedUnits
        : FoodMeasurementUnit.values;
    if (!availableUnits.contains(_unit)) {
      _unit = availableUnits.first;
    }

    final previewCal = double.tryParse(_calCtrl.text.trim()) ?? 0;
    final previewP = double.tryParse(_proteinCtrl.text.trim()) ?? 0;
    final previewC = double.tryParse(_carbsCtrl.text.trim()) ?? 0;
    final previewF = double.tryParse(_fatCtrl.text.trim()) ?? 0;
    final hasSelectionOrManual =
        _manualMode || _isEditing || _selectedCatalogItem != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Food Entry' : 'Enter Food'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_isEditing)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_EnterFoodMode>(
                    segments: const [
                      ButtonSegment(
                        value: _EnterFoodMode.searchAndManual,
                        icon: Icon(Icons.search_rounded, size: 18),
                        label: Text('Search & Manual'),
                      ),
                      ButtonSegment(
                        value: _EnterFoodMode.aiPhotoScan,
                        icon: Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text('AI Photo Scan'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (sel) =>
                        setState(() => _mode = sel.first),
                  ),
                ),
              ),
            Expanded(
              child: _mode == _EnterFoodMode.aiPhotoScan && !_isEditing
                  ? FoodPhotoAnalysisBody(
                      dateKey: widget.dateKey,
                      initialMeal: _meal,
                      onMealChanged: (m) => _meal = m,
                      onSwitchToManual: (m) => setState(() {
                        _meal = m;
                        _mode = _EnterFoodMode.searchAndManual;
                        _manualMode = true;
                      }),
                      onSaved: () {
                        if (mounted) Navigator.of(context).pop(true);
                      },
                    )
                  : ListView(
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
                              onTap: () => setState(() => _meal = m),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        if (!_isEditing) ...[
                          Row(
                            children: [
                              Expanded(
                                child: AppChip(
                                  label:
                                      'Food Database (${catalogMatches.length})',
                                  selected: !_manualMode,
                                  onTap: () =>
                                      setState(() => _manualMode = false),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: AppChip(
                                  label: 'Enter Manually',
                                  selected: _manualMode,
                                  onTap: () => setState(() {
                                    _manualMode = true;
                                    _selectedCatalogItem = null;
                                  }),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],

                        if (!_manualMode && !_isEditing) ...[
                          AppTextField(
                            controller: _searchCtrl,
                            hint:
                                'Search idli, dosa, rice, chicken, paneer, vegetables...',
                            prefixIcon: Icons.search,
                            onChanged: (_) => setState(() {}),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SizedBox(
                            height: 36,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: NutritionFoodCatalog.categories.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: AppSpacing.xs),
                              itemBuilder: (_, idx) {
                                final cat =
                                    NutritionFoodCatalog.categories[idx];
                                return AppChip(
                                  label: cat,
                                  selected: _selectedCategory == cat,
                                  onTap: () =>
                                      setState(() => _selectedCategory = cat),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          if (_selectedCatalogItem == null)
                            Container(
                              constraints: const BoxConstraints(maxHeight: 260),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                border: Border.all(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                              child: catalogMatches.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.all(AppSpacing.md),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'No matching food found for "${_searchCtrl.text.trim()}".',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          AppButton(
                                            label: 'Enter Food Manually',
                                            compact: true,
                                            variant: AppButtonVariant.tonal,
                                            onPressed: () => setState(() {
                                              _manualMode = true;
                                              _nameCtrl.text =
                                                  _searchCtrl.text.trim();
                                            }),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      shrinkWrap: true,
                                      itemCount: catalogMatches.take(40).length,
                                      separatorBuilder: (_, _) =>
                                          const Divider(height: 1),
                                      itemBuilder: (context, idx) {
                                        final item = catalogMatches[idx];
                                        final def = item.calculateMacros(
                                          (item.defaultUnit ==
                                                      FoodMeasurementUnit
                                                          .grams ||
                                                  item.defaultUnit ==
                                                      FoodMeasurementUnit.ml)
                                              ? 100
                                              : 1,
                                          item.defaultUnit,
                                        );
                                        final refUnit =
                                            (item.defaultUnit ==
                                                        FoodMeasurementUnit
                                                            .grams ||
                                                    item.defaultUnit ==
                                                        FoodMeasurementUnit.ml)
                                                ? '100 ${item.defaultUnit.shortLabel}'
                                                : '1 ${item.defaultUnit.shortLabel}';
                                        return ListTile(
                                          dense: true,
                                          title: Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          subtitle: Text(
                                            '$refUnit · ${def.caloriesKcal.round()} kcal · P ${def.proteinGrams}g · C ${def.carbsGrams}g · F ${def.fatGrams}g',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          trailing: item.isCustom
                                              ? const Icon(
                                                  Icons.star_rounded,
                                                  size: 16,
                                                )
                                              : const Icon(
                                                  Icons.add_circle_outline,
                                                  size: 18,
                                                ),
                                          onTap: () => _selectCatalogFood(item),
                                        );
                                      },
                                    ),
                            )
                          else
                            AppCard(
                              borderColor: theme.colorScheme.primary.withValues(
                                alpha: 0.45,
                              ),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _selectedCatalogItem!.name,
                                              style: theme.textTheme.titleSmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                _SourceBadge(
                                                  dataType:
                                                      _selectedCatalogItem!
                                                          .effectiveDataType,
                                                ),
                                                if (_selectedCatalogItem!
                                                    .preparationState
                                                    .isNotEmpty)
                                                  Text(
                                                    _selectedCatalogItem!
                                                        .preparationState,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => setState(
                                          () => _selectedCatalogItem = null,
                                        ),
                                        child: const Text('Change'),
                                      ),
                                    ],
                                  ),
                                  if (_selectedCatalogItem!
                                          .sourceName
                                          .isNotEmpty ||
                                      _selectedCatalogItem!
                                          .sourceReference
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      [
                                        if (_selectedCatalogItem!
                                            .sourceName
                                            .isNotEmpty)
                                          _selectedCatalogItem!.sourceName,
                                        if (_selectedCatalogItem!
                                            .sourceReference
                                            .isNotEmpty)
                                          _selectedCatalogItem!.sourceReference,
                                        if (_selectedCatalogItem!
                                            .lastVerifiedDate
                                            .isNotEmpty)
                                          'Verified ${_selectedCatalogItem!.lastVerifiedDate}',
                                      ].join(' · '),
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        if (hasSelectionOrManual) ...[
                          AppTextField(
                            controller: _nameCtrl,
                            label: 'Food Item Name',
                            hint: 'e.g. Steamed White Rice / Paneer Bhurji',
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: AppTextField(
                                  controller: _qtyCtrl,
                                  label: 'Quantity',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (_) =>
                                      setState(_recalculateMacros),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              IconButton(
                                tooltip: 'Decrease quantity',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  final cur =
                                      double.tryParse(_qtyCtrl.text.trim()) ??
                                          1;
                                  final step =
                                      (_unit == FoodMeasurementUnit.grams ||
                                              _unit == FoodMeasurementUnit.ml)
                                          ? 25.0
                                          : 0.5;
                                  final next =
                                      (cur - step).clamp(0.1, 10000.0);
                                  setState(() {
                                    _qtyCtrl.text = _fmtQty(next);
                                    _recalculateMacros();
                                  });
                                },
                              ),
                              IconButton(
                                tooltip: 'Increase quantity',
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () {
                                  final cur =
                                      double.tryParse(_qtyCtrl.text.trim()) ??
                                          0;
                                  final step =
                                      (_unit == FoodMeasurementUnit.grams ||
                                              _unit == FoodMeasurementUnit.ml)
                                          ? 25.0
                                          : 0.5;
                                  final next = cur + step;
                                  setState(() {
                                    _qtyCtrl.text = _fmtQty(next);
                                    _recalculateMacros();
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Serving Unit',
                            style: theme.textTheme.labelMedium,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: availableUnits.map((u) {
                              return AppChip(
                                label: u.displayLabel,
                                selected: _unit == u,
                                onTap: () => setState(() {
                                  _unit = u;
                                  if (_selectedCatalogItem != null) {
                                    if ((u == FoodMeasurementUnit.grams ||
                                            u == FoodMeasurementUnit.ml) &&
                                        (double.tryParse(
                                                  _qtyCtrl.text.trim(),
                                                ) ??
                                                0) <=
                                            5) {
                                      _qtyCtrl.text = '100';
                                    } else if (u != FoodMeasurementUnit.grams &&
                                        u != FoodMeasurementUnit.ml &&
                                        (double.tryParse(
                                                  _qtyCtrl.text.trim(),
                                                ) ??
                                                0) >=
                                            20) {
                                      _qtyCtrl.text = '1';
                                    }
                                    _syncServingWeightField();
                                    _recalculateMacros();
                                  }
                                }),
                              );
                            }).toList(),
                          ),
                          if (_selectedCatalogItem != null &&
                              _unit != FoodMeasurementUnit.grams &&
                              _unit != FoodMeasurementUnit.ml) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    controller: _servingWeightCtrl,
                                    label:
                                        'Weight per ${_unit.shortLabel} (${_selectedCatalogItem!.isLiquid ? 'ml' : 'g'})',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    onChanged: (_) =>
                                        setState(_recalculateMacros),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  'Total: ${_selectedCatalogItem!.gramsFor(double.tryParse(_qtyCtrl.text.trim()) ?? 0, _unit, customGramsPerUnit: _customGramsPerUnit()).round()} ${_selectedCatalogItem!.isLiquid ? 'ml' : 'g'}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          AppCard(
                            borderColor: theme.colorScheme.primary.withValues(
                              alpha: 0.35,
                            ),
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Calculated Meal Summary (${_meal.label})',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${previewCal.round()} kcal · P ${_fmtDec(previewP)}g · C ${_fmtDec(previewC)}g · F ${_fmtDec(previewF)}g',
                                  style: AppTypography.metric(context, size: 14),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Nutrition Values (Editable)',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Expanded(
                                child: AppTextField(
                                  controller: _calCtrl,
                                  label: 'Calories (kcal)',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: AppTextField(
                                  controller: _proteinCtrl,
                                  label: 'Protein (g)',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Expanded(
                                child: AppTextField(
                                  controller: _carbsCtrl,
                                  label: 'Carbs (g)',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: AppTextField(
                                  controller: _fatCtrl,
                                  label: 'Fat (g)',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: AppTextField(
                                  controller: _fiberCtrl,
                                  label: 'Fiber (g)',
                                  hint: 'opt.',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_manualMode && !_isEditing) ...[
                            const SizedBox(height: AppSpacing.xs),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Save food for offline reuse'),
                              value: _saveToCustomFoods,
                              onChanged: (v) =>
                                  setState(() => _saveToCustomFoods = v),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xs),
                          AppTextField(
                            controller: _notesCtrl,
                            label: 'Notes (optional)',
                            hint: 'e.g. Homemade, 1 tsp ghee',
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _errorText!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.danger,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(
                            label: _saving
                                ? 'Saving...'
                                : (_isEditing
                                    ? 'Save Changes'
                                    : 'Confirm & Save Meal'),
                            icon: Icons.check_rounded,
                            onPressed: _saving ? null : _saveManualOrCatalog,
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.dataType});

  final FoodNutritionDataType dataType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color accent = switch (dataType) {
      FoodNutritionDataType.verifiedReference => AppColors.success,
      FoodNutritionDataType.manufacturerLabel => AppColors.cyan,
      FoodNutritionDataType.estimatedRecipe => AppColors.warning,
      FoodNutritionDataType.userCustom => theme.colorScheme.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        dataType.displayLabel,
        style: theme.textTheme.labelSmall?.copyWith(
          color: accent,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
