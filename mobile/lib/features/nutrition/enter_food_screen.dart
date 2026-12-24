import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/food_parts.dart';
import 'package:ironlog/features/nutrition/food_photo_analysis_screen.dart';
import 'package:uuid/uuid.dart';

enum _Mode { search, byHand, photo }

/// Adds a food to a day: from the list, typed in, or read from a photo. Also changes one.
class EnterFoodScreen extends ConsumerStatefulWidget {
  const EnterFoodScreen({
    super.key,
    required this.dateKey,
    this.initialMeal = MealSlot.first,
    this.existingEntry,
    this.initialAiMode = false,
  });

  final String dateKey;
  final MealSlot initialMeal;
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

  late _Mode _mode;
  late MealSlot _meal;
  late FoodMeasurementUnit _unit;
  late String _idempotencyKey;
  String _selectedCategory = 'All';
  bool _saveToCustomFoods = false;
  bool _saving = false;
  String? _errorText;
  FoodCatalogItem? _selectedCatalogItem;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    _meal = widget.existingEntry?.mealSlot ?? widget.initialMeal;
    _mode = !_isEditing && widget.initialAiMode ? _Mode.photo : _Mode.search;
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
      if (_selectedCatalogItem == null) _mode = _Mode.byHand;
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
    final parsed = parseDecimalInput(_servingWeightCtrl.text);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  void _selectCatalogFood(FoodCatalogItem item) {
    setState(() {
      _selectedCatalogItem = item;
      _mode = _Mode.search;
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
    final qty = parseDecimalInput(_qtyCtrl.text) ?? 0;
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
    final qty = parseDecimalInput(_qtyCtrl.text);
    final cal = parseDecimalInput(_calCtrl.text);
    final prot = parseDecimalInput(_proteinCtrl.text);
    final carbs = parseDecimalInput(_carbsCtrl.text);
    final fat = parseDecimalInput(_fatCtrl.text);
    final fiberRaw = _fiberCtrl.text.trim();
    final fiber = fiberRaw.isEmpty ? null : parseDecimalInput(fiberRaw);

    if (foodName.isEmpty) {
      setState(() => _errorText = 'Enter a name for the food.');
      return;
    }
    if (qty == null || qty <= 0) {
      setState(() => _errorText = 'Enter an amount above zero.');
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
      setState(() => _errorText = 'Check the numbers: calories, protein, carbs and fat cannot be empty or below zero.');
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
      if (_mode == _Mode.byHand && _saveToCustomFoods && !_isEditing) {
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
            mealSlot: _meal,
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
            mealSlot: _meal,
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'This food could not be saved. Please try again.';
        _saving = false;
      });
    }
  }

  bool get _weighed => _unit == FoodMeasurementUnit.grams || _unit == FoodMeasurementUnit.ml;

  void _changeAmount(int direction) {
    final amount = parseDecimalInput(_qtyCtrl.text) ?? 0;
    final next = (amount + direction * (_weighed ? 25.0 : 0.5)).clamp(_weighed ? 1.0 : 0.5, 10000.0);
    setState(() {
      _qtyCtrl.text = _fmtQty(next);
      _recalculateMacros();
    });
  }

  void _chooseUnit(FoodMeasurementUnit unit) => setState(() {
    _unit = unit;
    if (_selectedCatalogItem == null) return;
    // "1 serving" is not "1 g", so a number that makes no sense for the new unit starts over.
    final amount = parseDecimalInput(_qtyCtrl.text) ?? 0;
    if (_weighed && amount <= 5) _qtyCtrl.text = '100';
    if (!_weighed && amount >= 20) _qtyCtrl.text = '1';
    _syncServingWeightField();
    _recalculateMacros();
  });

  void _chooseMode(_Mode mode) => setState(() {
    _mode = mode;
    _errorText = null;
    if (mode == _Mode.byHand) _selectedCatalogItem = null;
  });

  @override
  Widget build(BuildContext context) {
    final units = _selectedCatalogItem?.supportedUnits ?? FoodMeasurementUnit.values;
    if (!units.contains(_unit)) _unit = units.first;
    final showsForm = _isEditing || _mode == _Mode.byHand || _selectedCatalogItem != null;

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Food' : 'Add Food')),
      bottomNavigationBar: showsForm && _mode != _Mode.photo
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
              child: AppButton(
                label: _saving ? 'Saving…' : 'Save',
                icon: Icons.check_rounded,
                onPressed: _saving ? null : _saveManualOrCatalog,
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            if (!_isEditing)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
                child: AppSegments<_Mode>(
                  options: const [
                    (_Mode.search, 'Search'),
                    (_Mode.byHand, 'By Hand'),
                    (_Mode.photo, 'Photo'),
                  ],
                  selected: _mode,
                  onChanged: _chooseMode,
                ),
              ),
            Expanded(
              child: _mode == _Mode.photo
                  ? FoodPhotoAnalysisBody(
                      dateKey: widget.dateKey,
                      initialMeal: _meal,
                      onMealChanged: (m) => _meal = m,
                      onSwitchToManual: (m) {
                        _meal = m;
                        _chooseMode(_Mode.byHand);
                      },
                      onSaved: () {
                        if (mounted) Navigator.of(context).pop(true);
                      },
                    )
                  : CustomScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                MealPicker(
                                  selected: _meal,
                                  onChanged: (meal) => setState(() => _meal = meal),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                if (showsForm) ..._form(units) else ..._search(),
                              ],
                            ),
                          ),
                        ),
                        if (!showsForm) _results(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _search() => [
    AppTextField(
      controller: _searchCtrl,
      hint: 'Search foods',
      prefixIcon: Icons.search_rounded,
      onChanged: (_) => setState(() {}),
      suffixIcon: _searchCtrl.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(_searchCtrl.clear),
            ),
    ),
    const SizedBox(height: AppSpacing.sm),
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in NutritionFoodCatalog.categories)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: AppChip(
                label: category,
                selected: _selectedCategory == category,
                onTap: () => setState(() => _selectedCategory = category),
              ),
            ),
        ],
      ),
    ),
  ];

  Widget _results() {
    final foods = NutritionFoodCatalog.search(
      _searchCtrl.text,
      category: _selectedCategory,
      customFoods: ref.watch(customFoodsProvider).value ?? const [],
    );
    if (foods.isEmpty) {
      return SliverToBoxAdapter(
        child: AppEmptyState(
          icon: Icons.search_off_rounded,
          title: 'Nothing Found',
          message: 'You can enter this food by hand and save it for next time.',
          actionLabel: 'Enter by Hand',
          onAction: () {
            _nameCtrl.text = _searchCtrl.text.trim();
            _chooseMode(_Mode.byHand);
          },
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      sliver: SliverAppGroup(
        itemCount: foods.length,
        itemBuilder: (context, i) {
          final food = foods[i];
          final unit = food.defaultUnit;
          final amount = unit == FoodMeasurementUnit.grams || unit == FoodMeasurementUnit.ml ? 100.0 : 1.0;
          final values = food.calculateMacros(amount, unit);
          return AppRow(
            title: food.name,
            subtitle:
                '${amountText(amount)} ${unit.shortLabel} · ${values.caloriesKcal.round()} kcal'
                '${food.isCustom ? ' · your own' : ''}\n'
                '${macroText(protein: values.proteinGrams, carbs: values.carbsGrams, fat: values.fatGrams)}',
            onTap: () => _selectCatalogFood(food),
          );
        },
      ),
    );
  }

  Widget _number(TextEditingController controller, String label, {String? hint, bool recalculates = false}) =>
      AppTextField(
        controller: controller,
        label: label,
        hint: hint,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {
          if (recalculates) _recalculateMacros();
        }),
      );

  List<Widget> _form(List<FoodMeasurementUnit> units) {
    final theme = Theme.of(context);
    final food = _selectedCatalogItem;
    final liquid = food?.isLiquid ?? false;
    return [
      if (food != null && !_isEditing) ...[
        _ChosenFood(food: food, onChange: () => setState(() => _selectedCatalogItem = null)),
        const SizedBox(height: AppSpacing.md),
      ] else ...[
        AppTextField(controller: _nameCtrl, label: 'Name'),
        const SizedBox(height: AppSpacing.sm),
      ],
      Row(
        children: [
          IconButton(
            tooltip: 'Less',
            icon: const Icon(Icons.remove_rounded),
            onPressed: () => _changeAmount(-1),
          ),
          Expanded(child: _number(_qtyCtrl, 'Amount', recalculates: true)),
          IconButton(tooltip: 'More', icon: const Icon(Icons.add_rounded), onPressed: () => _changeAmount(1)),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final unit in units)
            AppChip(label: unit.displayLabel, selected: _unit == unit, onTap: () => _chooseUnit(unit)),
        ],
      ),
      if (food != null && !_weighed) ...[
        const SizedBox(height: AppSpacing.md),
        _number(
          _servingWeightCtrl,
          'Weight of 1 ${_unit.shortLabel} (${liquid ? 'ml' : 'g'})',
          recalculates: true,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Total: ${food.gramsFor(parseDecimalInput(_qtyCtrl.text) ?? 0, _unit, customGramsPerUnit: _customGramsPerUnit()).round()} ${liquid ? 'ml' : 'g'}',
          style: theme.textTheme.bodySmall,
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      Text('What It Contains', style: theme.textTheme.titleMedium),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(child: _number(_calCtrl, 'Calories (kcal)')),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _number(_proteinCtrl, 'Protein (g)')),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(child: _number(_carbsCtrl, 'Carbs (g)')),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _number(_fatCtrl, 'Fat (g)')),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      _number(_fiberCtrl, 'Fiber (g)', hint: 'Optional'),
      if (_mode == _Mode.byHand && !_isEditing)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Keep this food for next time'),
          value: _saveToCustomFoods,
          onChanged: (value) => setState(() => _saveToCustomFoods = value),
        )
      else
        const SizedBox(height: AppSpacing.sm),
      AppTextField(controller: _notesCtrl, label: 'Note'),
      if (_errorText case final error?) ...[
        const SizedBox(height: AppSpacing.sm),
        Text(error, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
      ],
    ];
  }
}

/// The food taken from the list: how it is prepared, how sure the values are, and their source.
class _ChosenFood extends StatefulWidget {
  const _ChosenFood({required this.food, required this.onChange});

  final FoodCatalogItem food;
  final VoidCallback onChange;

  @override
  State<_ChosenFood> createState() => _ChosenFoodState();
}

class _ChosenFoodState extends State<_ChosenFood> {
  bool _showsSource = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = widget.food;
    final per = food.isLiquid ? '100 ml' : '100 g';
    final low = food.caloriesLow;
    final high = food.caloriesHigh;
    final facts = [
      [
        food.effectiveDataType.displayLabel,
        if (food.preparationState.isNotEmpty) food.preparationState,
      ].join(' · '),
      if (low != null && high != null)
        'Usually ${low.round()} to ${high.round()} kcal per $per, depending on how it is made',
      ?food.sourceNotes,
    ];
    final source = [food.sourceName, food.sourceReference].where((text) => text.isNotEmpty).join(' · ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(food.name, style: theme.textTheme.titleMedium)),
              TextButton(onPressed: widget.onChange, child: const Text('Change')),
            ],
          ),
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm, bottom: 2),
              child: Text(fact, style: theme.textTheme.bodySmall),
            ),
          if (source.isNotEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => setState(() => _showsSource = !_showsSource),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Text(
                  _showsSource ? source : 'Where the values come from',
                  style: theme.textTheme.bodySmall?.copyWith(
                    decoration: _showsSource ? null : TextDecoration.underline,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
