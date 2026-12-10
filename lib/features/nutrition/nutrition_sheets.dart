import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

/// Opens modal bottom sheet to add a food entry (offline catalog or custom) or
/// edit an existing entry.
Future<bool> showAddEditFoodEntrySheet(
  BuildContext context, {
  required String dateKey,
  MealCategory initialMeal = MealCategory.breakfast,
  FoodEntryEntity? existingEntry,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddEditFoodEntrySheet(
      dateKey: dateKey,
      initialMeal: existingEntry?.mealCategory ?? initialMeal,
      existingEntry: existingEntry,
    ),
  );
  return saved == true;
}

class _AddEditFoodEntrySheet extends ConsumerStatefulWidget {
  const _AddEditFoodEntrySheet({
    required this.dateKey,
    required this.initialMeal,
    this.existingEntry,
  });

  final String dateKey;
  final MealCategory initialMeal;
  final FoodEntryEntity? existingEntry;

  @override
  ConsumerState<_AddEditFoodEntrySheet> createState() =>
      _AddEditFoodEntrySheetState();
}

class _AddEditFoodEntrySheetState
    extends ConsumerState<_AddEditFoodEntrySheet> {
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

  late MealCategory _meal;
  late FoodMeasurementUnit _unit;
  String _selectedCategory = 'All';
  bool _customMode = false;
  bool _saveToCustomFoods = false;
  bool _saving = false;
  String? _errorText;
  FoodCatalogItem? _selectedCatalogItem;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    _meal = widget.initialMeal;
    final e = widget.existingEntry;
    if (e != null) {
      _unit = e.unit;
      _nameCtrl.text = e.foodName;
      _qtyCtrl.text = _fmtQty(e.quantity);
      _calCtrl.text = e.caloriesKcal.round().toString();
      _proteinCtrl.text = _fmtDec(e.proteinGrams);
      _carbsCtrl.text = _fmtDec(e.carbsGrams);
      _fatCtrl.text = _fmtDec(e.fatGrams);
      _fiberCtrl.text = e.fiberGrams != null ? _fmtDec(e.fiberGrams!) : '';
      _notesCtrl.text = e.notes;
      _selectedCatalogItem =
          e.foodId != null ? NutritionFoodCatalog.findById(e.foodId) : null;
      _customMode = _selectedCatalogItem == null;
      if (_selectedCatalogItem != null &&
          e.estimatedGrams != null &&
          e.quantity > 0 &&
          _unit != FoodMeasurementUnit.grams &&
          _unit != FoodMeasurementUnit.ml) {
        _servingWeightCtrl.text = _fmtDec(e.estimatedGrams! / e.quantity);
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
      _customMode = false;
      _nameCtrl.text = item.name;
      _unit = item.defaultUnit;
      _qtyCtrl.text =
          (item.defaultUnit == FoodMeasurementUnit.grams ||
                  item.defaultUnit == FoodMeasurementUnit.ml)
              ? '100'
              : '1';
      _syncServingWeightField();
      _errorText = null;
      _recalculateFromCatalog();
    });
  }

  void _recalculateFromCatalog() {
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

  Future<void> _save() async {
    final foodName = _nameCtrl.text.trim();
    final qty = double.tryParse(_qtyCtrl.text.trim());
    final cal = double.tryParse(_calCtrl.text.trim());
    final prot = double.tryParse(_proteinCtrl.text.trim());
    final carbs = double.tryParse(_carbsCtrl.text.trim());
    final fat = double.tryParse(_fatCtrl.text.trim());
    final fiberRaw = _fiberCtrl.text.trim();
    final fiber = fiberRaw.isEmpty ? null : double.tryParse(fiberRaw);

    if (foodName.isEmpty) {
      setState(() => _errorText = 'Please enter or select a food name.');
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
      final customItem = _selectedCatalogItem;
      final estGrams = customItem?.gramsFor(
        qty,
        _unit,
        customGramsPerUnit: _customGramsPerUnit(),
      );
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;

      String? foodId = customItem?.id ?? widget.existingEntry?.foodId;
      if (_customMode && _saveToCustomFoods && !_isEditing) {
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
          nextEstimatedGrams =
              ((orig.estimatedGrams! * (qty / orig.quantity)) * 10)
                  .roundToDouble() /
              10.0;
        }
        await repo.updateFoodEntry(
          orig.copyWith(
            mealCategory: _meal,
            foodName: foodName,
            quantity: qty,
            unit: _unit,
            estimatedGrams: () => nextEstimatedGrams,
            caloriesKcal: cal.roundToDouble(),
            proteinGrams: (prot * 10).roundToDouble() / 10.0,
            carbsGrams: (carbs * 10).roundToDouble() / 10.0,
            fatGrams: (fat * 10).roundToDouble() / 10.0,
            fiberGrams: () => fiber == null
                ? null
                : (fiber * 10).roundToDouble() / 10.0,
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
            caloriesKcal: cal,
            proteinGrams: prot,
            carbsGrams: carbs,
            fatGrams: fat,
            fiberGrams: fiber,
            source: customItem != null
                ? FoodEntrySource.manualCatalog
                : FoodEntrySource.manualCustom,
            isEstimated: false,
            notes: _notesCtrl.text.trim(),
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString();
          _saving = false;
        });
      }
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

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.90,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        builder: (context, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit Food Entry' : 'Add Food Entry',
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(
                          'Offline food database & custom macro entry',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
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
                  const SizedBox(height: AppSpacing.sm),
                  if (!_isEditing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: AppChip(
                            label: 'Food Database (${catalogMatches.length})',
                            selected: !_customMode,
                            onTap: () => setState(() => _customMode = false),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppChip(
                            label: 'Custom Food / Macros',
                            selected: _customMode,
                            onTap: () => setState(() {
                              _customMode = true;
                              _selectedCatalogItem = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  if (!_customMode && !_isEditing) ...[
                    AppTextField(
                      controller: _searchCtrl,
                      hint: 'Search idli, dosa, pongal, poriyal, keerai, banana...',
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
                          final cat = NutritionFoodCatalog.categories[idx];
                          return AppChip(
                            label: cat,
                            selected: _selectedCategory == cat,
                            onTap: () => setState(() => _selectedCategory = cat),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_selectedCatalogItem == null)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 230),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: theme.colorScheme.outline),
                        ),
                        child: catalogMatches.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'No matching offline food found for "${_searchCtrl.text.trim()}".',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    AppButton(
                                      label: 'Enter as Custom Food',
                                      compact: true,
                                      variant: AppButtonVariant.tonal,
                                      onPressed: () {
                                        setState(() {
                                          _customMode = true;
                                          _nameCtrl.text =
                                              _searchCtrl.text.trim();
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: catalogMatches.take(30).length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, idx) {
                                  final item = catalogMatches[idx];
                                  final def = item.calculateMacros(
                                    (item.defaultUnit ==
                                                FoodMeasurementUnit.grams ||
                                            item.defaultUnit ==
                                                FoodMeasurementUnit.ml)
                                        ? 100
                                        : 1,
                                    item.defaultUnit,
                                  );
                                  final refUnit =
                                      (item.defaultUnit ==
                                                  FoodMeasurementUnit.grams ||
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
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                          _FoodDataTypeBadge(
                                            dataType: _selectedCatalogItem!
                                                .effectiveDataType,
                                          ),
                                          if (_selectedCatalogItem!
                                              .preparationState
                                              .isNotEmpty)
                                            Text(
                                              _selectedCatalogItem!
                                                  .preparationState,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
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
                            if (_selectedCatalogItem!.sourceName.isNotEmpty ||
                                _selectedCatalogItem!
                                    .sourceReference.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                [
                                  if (_selectedCatalogItem!
                                      .sourceName.isNotEmpty)
                                    _selectedCatalogItem!.sourceName,
                                  if (_selectedCatalogItem!
                                      .sourceReference.isNotEmpty)
                                    _selectedCatalogItem!.sourceReference,
                                  if (_selectedCatalogItem!
                                      .lastVerifiedDate.isNotEmpty)
                                    'Verified ${_selectedCatalogItem!.lastVerifiedDate}',
                                ].join(' · '),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (_selectedCatalogItem!.sourceNotes != null &&
                                _selectedCatalogItem!
                                    .sourceNotes!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                _selectedCatalogItem!.sourceNotes!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  if (_customMode || _isEditing || _selectedCatalogItem != null) ...[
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
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(_recalculateFromCatalog),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: 'Decrease quantity',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            final cur =
                                double.tryParse(_qtyCtrl.text.trim()) ?? 1;
                            final step =
                                (_unit == FoodMeasurementUnit.grams ||
                                        _unit == FoodMeasurementUnit.ml)
                                    ? 25.0
                                    : 0.5;
                            final next = (cur - step).clamp(0.1, 10000.0);
                            setState(() {
                              _qtyCtrl.text = _fmtQty(next);
                              _recalculateFromCatalog();
                            });
                          },
                        ),
                        IconButton(
                          tooltip: 'Increase quantity',
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () {
                            final cur =
                                double.tryParse(_qtyCtrl.text.trim()) ?? 0;
                            final step =
                                (_unit == FoodMeasurementUnit.grams ||
                                        _unit == FoodMeasurementUnit.ml)
                                    ? 25.0
                                    : 0.5;
                            final next = cur + step;
                            setState(() {
                              _qtyCtrl.text = _fmtQty(next);
                              _recalculateFromCatalog();
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text('Measurement Unit', style: theme.textTheme.labelMedium),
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
                                  (double.tryParse(_qtyCtrl.text.trim()) ??
                                          0) <=
                                      5) {
                                _qtyCtrl.text = '100';
                              } else if (u != FoodMeasurementUnit.grams &&
                                  u != FoodMeasurementUnit.ml &&
                                  (double.tryParse(_qtyCtrl.text.trim()) ??
                                          0) >=
                                      20) {
                                _qtyCtrl.text = '1';
                              }
                              _syncServingWeightField();
                              _recalculateFromCatalog();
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
                                  setState(_recalculateFromCatalog),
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

                    Text(
                      'Nutritional Breakdown',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _calCtrl,
                            label: 'Calories (kcal)',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppTextField(
                            controller: _proteinCtrl,
                            label: 'Protein (g)',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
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
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppTextField(
                            controller: _fatCtrl,
                            label: 'Fat (g)',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: AppTextField(
                            controller: _fiberCtrl,
                            label: 'Fiber (g)',
                            hint: 'opt.',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_customMode && !_isEditing) ...[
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
                  ],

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
                        : (_isEditing ? 'Save Changes' : 'Add to Daily Log'),
                    icon: Icons.check_rounded,
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Configures daily calorie, protein, carb, fat, fiber targets and optional
/// backend endpoint URL for AI food recognition.
Future<bool> showNutritionTargetsSheet(
  BuildContext context, {
  required NutritionTargetsEntity currentTargets,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _NutritionTargetsSheet(currentTargets: currentTargets),
  );
  return saved == true;
}

class _NutritionTargetsSheet extends ConsumerStatefulWidget {
  const _NutritionTargetsSheet({required this.currentTargets});

  final NutritionTargetsEntity currentTargets;

  @override
  ConsumerState<_NutritionTargetsSheet> createState() =>
      _NutritionTargetsSheetState();
}

class _NutritionTargetsSheetState
    extends ConsumerState<_NutritionTargetsSheet> {
  late final TextEditingController _calCtrl;
  late final TextEditingController _protCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _urlCtrl;
  String? _error;
  bool _saving = false;
  bool _testingServer = false;
  String? _serverTestMessage;
  bool _serverTestOk = false;
  String? _envDefaultUrl;

  @override
  void initState() {
    super.initState();
    final t = widget.currentTargets;
    _calCtrl = TextEditingController(text: '${t.caloriesKcal}');
    _protCtrl = TextEditingController(text: t.proteinGrams.round().toString());
    _carbCtrl = TextEditingController(text: t.carbsGrams.round().toString());
    _fatCtrl = TextEditingController(text: t.fatGrams.round().toString());
    _fiberCtrl = TextEditingController(text: t.fiberGrams.round().toString());
    _urlCtrl = TextEditingController(text: t.nutritionApiBaseUrl ?? '');
    AppEnvConfig.resolveDefaultEnvBackendUrl().then((url) {
      if (mounted && url.isNotEmpty) {
        setState(() => _envDefaultUrl = url);
      }
    });
  }

  @override
  void dispose() {
    _calCtrl.dispose();
    _protCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(double calFactor) {
    final profile = ref.read(userProfileProvider).asData?.value;
    final weightKg = (profile?.currentWeightGrams ?? 70000) / 1000.0;
    final maintenance = (weightKg * 32).round();
    final targetCal = (maintenance * calFactor).round().clamp(1200, 5000);
    final prot = (weightKg * 1.8).round();
    final fat = ((targetCal * 0.27) / 9.0).round();
    final carbs = ((targetCal - prot * 4 - fat * 9) / 4.0)
        .round()
        .clamp(60, 700);
    final fiber = (targetCal / 1000.0 * 14).round().clamp(20, 60);

    setState(() {
      _calCtrl.text = '$targetCal';
      _protCtrl.text = '$prot';
      _carbCtrl.text = '$carbs';
      _fatCtrl.text = '$fat';
      _fiberCtrl.text = '$fiber';
    });
  }

  Future<void> _save() async {
    final cal = int.tryParse(_calCtrl.text.trim());
    final prot = double.tryParse(_protCtrl.text.trim());
    final carbs = double.tryParse(_carbCtrl.text.trim());
    final fat = double.tryParse(_fatCtrl.text.trim());
    final fiber = double.tryParse(_fiberCtrl.text.trim());

    if (cal == null ||
        cal < 0 ||
        prot == null ||
        prot < 0 ||
        carbs == null ||
        carbs < 0 ||
        fat == null ||
        fat < 0 ||
        fiber == null ||
        fiber < 0) {
      setState(() => _error = 'Please enter valid non-negative numbers.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(nutritionRepositoryProvider)
          .saveNutritionTargets(
            widget.currentTargets.copyWith(
              caloriesKcal: cal,
              proteinGrams: prot,
              carbsGrams: carbs,
              fatGrams: fat,
              fiberGrams: fiber,
              nutritionApiBaseUrl: () => _urlCtrl.text.trim(),
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _saving = false;
        });
      }
    }
  }

  Future<void> _testConnection() async {
    final client = ref.read(nutritionVisionClientProvider);
    if (client is! HttpNutritionVisionService) return;
    setState(() {
      _testingServer = true;
      _serverTestMessage = null;
    });
    final res = await client.checkServerHealth(
      customBackendBaseUrl: _urlCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _testingServer = false;
      _serverTestOk = res.ok;
      _serverTestMessage = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Daily Nutrition Targets', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Used to track your daily calorie, macro, and fiber goals.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                AppChip(
                  label: 'Fat Loss Preset',
                  onTap: () => _applyPreset(0.82),
                ),
                AppChip(
                  label: 'Maintenance Preset',
                  onTap: () => _applyPreset(1.0),
                ),
                AppChip(
                  label: 'Lean Bulk Preset',
                  onTap: () => _applyPreset(1.15),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _calCtrl,
              label: 'Daily Calories Target (kcal)',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _protCtrl,
                    label: 'Protein (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _carbCtrl,
                    label: 'Carbs (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _fatCtrl,
                    label: 'Fat (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _fiberCtrl,
                    label: 'Fiber (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'AI Vision Backend URL (Optional)',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'All external AI & nutrition keys stay securely on your backend server — zero secrets stored in the app.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(
              controller: _urlCtrl,
              label: 'Backend Server URL',
              hint: _envDefaultUrl ?? 'e.g. http://192.168.6.163:8787 or https://...',
              keyboardType: TextInputType.url,
            ),
            if (_envDefaultUrl != null) ...[
              const SizedBox(height: 4),
              Text(
                'Default from .env: $_envDefaultUrl (leave blank to use .env)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _testingServer ? null : _testConnection,
                icon: _testingServer
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_find_rounded, size: 18),
                label: Text(
                  _testingServer ? 'Testing Server...' : 'Test Connection',
                ),
              ),
            ),
            if (_serverTestMessage != null) ...[
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: (_serverTestOk ? AppColors.success : AppColors.warning)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: _serverTestOk ? AppColors.success : AppColors.warning,
                  ),
                ),
                child: Text(
                  _serverTestMessage!,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: _saving ? 'Saving...' : 'Save Targets',
              icon: Icons.check_rounded,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodDataTypeBadge extends StatelessWidget {
  const _FoodDataTypeBadge({required this.dataType});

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
