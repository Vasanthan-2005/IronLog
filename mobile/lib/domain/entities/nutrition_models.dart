import 'package:flutter/foundation.dart';

/// A meal of the day. Meals have numbers and no names, and a day has as many as wanted.
@immutable
class MealSlot implements Comparable<MealSlot> {
  const MealSlot(this.number) : assert(number > 0);

  /// Meals that every day shows, also when nothing was eaten yet.
  static const int usualCount = 4;

  static const MealSlot first = MealSlot(1);

  final int number;

  String get dbValue => 'meal_$number';
  String get label => 'Meal $number';

  /// Foods that were saved when the meals still had names keep their place in the day.
  static const Map<String, int> _named = {
    'breakfast': 1,
    'lunch': 2,
    'evening_snacks': 3,
    'snacks': 3,
    'dinner': 4,
  };

  static MealSlot fromDb(String value) {
    final text = value.toLowerCase().trim();
    final number = text.startsWith('meal_') ? int.tryParse(text.substring(5)) : _named[text];
    return MealSlot(number == null || number < 1 ? 1 : number);
  }

  /// The meal that a food added now belongs to: the one of the last hour and a half, or the
  /// next one. [eaten] are the foods of today.
  static MealSlot forNow(List<FoodEntryEntity> eaten, DateTime now) {
    if (eaten.isEmpty) return first;
    final last = eaten.reduce((a, b) => b.loggedAtMs > a.loggedAtMs ? b : a);
    final pause = now.millisecondsSinceEpoch - last.loggedAtMs;
    if (pause < const Duration(minutes: 90).inMilliseconds) return last.mealSlot;
    final highest = eaten.map((e) => e.mealSlot.number).reduce((a, b) => a > b ? a : b);
    return MealSlot(highest + 1);
  }

  @override
  int compareTo(MealSlot other) => number.compareTo(other.number);

  @override
  bool operator ==(Object other) => other is MealSlot && other.number == number;

  @override
  int get hashCode => number.hashCode;

  @override
  String toString() => label;
}

/// Supported units for manual and AI-assisted food portions.
enum FoodMeasurementUnit {
  grams('g', 'g', 'grams'),
  ml('ml', 'ml', 'ml'),
  piece('piece', 'pc', 'piece(s)'),
  katori('katori', 'katori', 'katori'),
  cup('cup', 'cup', 'cup'),
  tbsp('tbsp', 'tbsp', 'tbsp'),
  tsp('tsp', 'tsp', 'tsp'),
  slice('slice', 'slice', 'slice'),
  serving('serving', 'serving', 'serving');

  const FoodMeasurementUnit(this.dbValue, this.shortLabel, this.displayLabel);

  final String dbValue;
  final String shortLabel;
  final String displayLabel;

  static FoodMeasurementUnit fromDb(String value) =>
      FoodMeasurementUnit.values.firstWhere(
        (e) => e.dbValue == value.toLowerCase().trim(),
        orElse: () => FoodMeasurementUnit.serving,
      );
}

/// Origin of a persisted nutrition entry.
enum FoodEntrySource {
  manualCatalog('manual_catalog', 'Food DB'),
  manualCustom('manual_custom', 'Custom'),
  aiVision('ai_vision', 'AI Estimate');

  const FoodEntrySource(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static FoodEntrySource fromDb(String value) =>
      FoodEntrySource.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => FoodEntrySource.manualCustom,
      );
}

/// Visual uncertainty level returned by AI portion & food detection.
enum EstimateConfidence {
  high('high', 'Clearly seen'),
  medium('medium', 'Please check'),
  low('low', 'Not sure');

  const EstimateConfidence(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static EstimateConfidence? fromDbOrNull(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final c in EstimateConfidence.values) {
      if (c.dbValue == value.toLowerCase()) return c;
    }
    return EstimateConfidence.medium;
  }
}

/// Formats a local calendar date consistently as `YYYY-MM-DD`.
String nutritionDateKey(DateTime localDate) {
  final y = localDate.year.toString().padLeft(4, '0');
  final m = localDate.month.toString().padLeft(2, '0');
  final d = localDate.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Macro values calculated for a given food portion.
@immutable
class MacroBreakdown {
  const MacroBreakdown({
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.fiberGrams,
    this.estimatedGrams,
  });

  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double? fiberGrams;
  final double? estimatedGrams;
}

/// User's configurable daily nutrition targets + optional custom backend endpoint.
@immutable
class NutritionTargetsEntity {
  const NutritionTargetsEntity({
    required this.id,
    this.caloriesKcal = 2200,
    this.proteinGrams = 140.0,
    this.carbsGrams = 240.0,
    this.fatGrams = 70.0,
    this.fiberGrams = 30.0,
    this.nutritionApiBaseUrl,
    required this.updatedAtMs,
  });

  final String id;
  final int caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double fiberGrams;
  final String? nutritionApiBaseUrl;
  final int updatedAtMs;

  NutritionTargetsEntity copyWith({
    int? caloriesKcal,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    double? fiberGrams,
    String? Function()? nutritionApiBaseUrl,
    int? updatedAtMs,
  }) {
    return NutritionTargetsEntity(
      id: id,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      fiberGrams: fiberGrams ?? this.fiberGrams,
      nutritionApiBaseUrl: nutritionApiBaseUrl != null
          ? nutritionApiBaseUrl()
          : this.nutritionApiBaseUrl,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// Offline-first food reference entry (per 100g/ml + household unit conversions).
enum FoodNutritionDataType {
  verifiedReference,
  estimatedRecipe,
  manufacturerLabel,
  userCustom;

  String get displayLabel => switch (this) {
    FoodNutritionDataType.verifiedReference => 'Verified reference',
    FoodNutritionDataType.estimatedRecipe => 'Recipe estimate',
    FoodNutritionDataType.manufacturerLabel => 'Manufacturer label',
    FoodNutritionDataType.userCustom => 'Custom food',
  };
}

class FoodCatalogItem {
  const FoodCatalogItem({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultUnit,
    required this.gramsPerUnit,
    required this.caloriesPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatPer100,
    this.fiberPer100,
    this.isLiquid = false,
    this.isCustom = false,
    this.aliases = const [],
    this.dataType = FoodNutritionDataType.estimatedRecipe,
    this.sourceName = '',
    this.sourceReference = '',
    this.preparationState = '',
    this.lastVerifiedDate = '2026-12-08',
    this.sourceNotes,
    this.caloriesLow,
    this.caloriesHigh,
    this.looksLike = const [],
  });

  final String id;
  final String name;
  final String category;
  final FoodMeasurementUnit defaultUnit;

  /// Map of unit -> grams (or ml when [isLiquid] is true) per 1 unit.
  final Map<FoodMeasurementUnit, double> gramsPerUnit;
  final double caloriesPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;
  final double? fiberPer100;
  final bool isLiquid;
  final bool isCustom;
  final List<String> aliases;
  final FoodNutritionDataType dataType;
  final String sourceName;
  final String sourceReference;
  final String preparationState;
  final String lastVerifiedDate;
  final String? sourceNotes;

  /// Per 100 g with little and with much oil, or with leaner and fatter meat.
  final double? caloriesLow;
  final double? caloriesHigh;

  /// Foods that are easily mistaken for this one on a photo.
  final List<String> looksLike;

  FoodNutritionDataType get effectiveDataType =>
      isCustom ? FoodNutritionDataType.userCustom : dataType;

  List<FoodMeasurementUnit> get supportedUnits {
    final base = isLiquid
        ? FoodMeasurementUnit.ml
        : FoodMeasurementUnit.grams;
    final units = <FoodMeasurementUnit>[
      if (gramsPerUnit.containsKey(defaultUnit)) defaultUnit,
      base,
      ...gramsPerUnit.keys.where((u) => u != defaultUnit && u != base),
    ];
    return units;
  }

  /// Resolves equivalent grams/ml for [quantity] in [unit], optionally using [customGramsPerUnit].
  double gramsFor(
    double quantity,
    FoodMeasurementUnit unit, {
    double? customGramsPerUnit,
  }) {
    if (quantity <= 0) return 0;
    if (unit == FoodMeasurementUnit.grams || unit == FoodMeasurementUnit.ml) {
      return quantity;
    }
    final override = (customGramsPerUnit != null && customGramsPerUnit > 0)
        ? customGramsPerUnit
        : null;
    final perUnit =
        override ??
        gramsPerUnit[unit] ??
        gramsPerUnit[defaultUnit] ??
        (gramsPerUnit.values.isNotEmpty ? gramsPerUnit.values.first : 100.0);
    return quantity * perUnit;
  }

  /// Calculates rounded macro breakdown for [quantity] of [unit].
  MacroBreakdown calculateMacros(
    double quantity,
    FoodMeasurementUnit unit, {
    double? customGramsPerUnit,
  }) {
    final g = gramsFor(quantity, unit, customGramsPerUnit: customGramsPerUnit);
    final factor = g / 100.0;
    double r1(double v) => (v * 10).roundToDouble() / 10.0;
    return MacroBreakdown(
      caloriesKcal: (caloriesPer100 * factor).roundToDouble(),
      proteinGrams: r1(proteinPer100 * factor),
      carbsGrams: r1(carbsPer100 * factor),
      fatGrams: r1(fatPer100 * factor),
      fiberGrams: fiberPer100 == null ? null : r1(fiberPer100! * factor),
      estimatedGrams: r1(g),
    );
  }
}

/// Persisted daily nutrition log record.
@immutable
class FoodEntryEntity {
  const FoodEntryEntity({
    required this.id,
    required this.loggedDateKey,
    required this.loggedAtMs,
    required this.mealSlot,
    this.foodId,
    required this.foodName,
    required this.quantity,
    required this.unit,
    this.estimatedGrams,
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.fiberGrams,
    this.source = FoodEntrySource.manualCatalog,
    this.isEstimated = false,
    this.confidence,
    this.uncertaintyNote,
    this.aiRequestKey,
    this.notes = '',
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String loggedDateKey;
  final int loggedAtMs;
  final MealSlot mealSlot;
  final String? foodId;
  final String foodName;
  final double quantity;
  final FoodMeasurementUnit unit;
  final double? estimatedGrams;
  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double? fiberGrams;
  final FoodEntrySource source;
  final bool isEstimated;
  final EstimateConfidence? confidence;
  final String? uncertaintyNote;
  final String? aiRequestKey;
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;

  FoodEntryEntity copyWith({
    String? id,
    String? loggedDateKey,
    int? loggedAtMs,
    MealSlot? mealSlot,
    String? Function()? foodId,
    String? foodName,
    double? quantity,
    FoodMeasurementUnit? unit,
    double? Function()? estimatedGrams,
    double? caloriesKcal,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    double? Function()? fiberGrams,
    FoodEntrySource? source,
    bool? isEstimated,
    EstimateConfidence? Function()? confidence,
    String? Function()? uncertaintyNote,
    String? Function()? aiRequestKey,
    String? notes,
    int? updatedAtMs,
  }) {
    return FoodEntryEntity(
      id: id ?? this.id,
      loggedDateKey: loggedDateKey ?? this.loggedDateKey,
      loggedAtMs: loggedAtMs ?? this.loggedAtMs,
      mealSlot: mealSlot ?? this.mealSlot,
      foodId: foodId != null ? foodId() : this.foodId,
      foodName: foodName ?? this.foodName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      estimatedGrams: estimatedGrams != null
          ? estimatedGrams()
          : this.estimatedGrams,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      fiberGrams: fiberGrams != null ? fiberGrams() : this.fiberGrams,
      source: source ?? this.source,
      isEstimated: isEstimated ?? this.isEstimated,
      confidence: confidence != null ? confidence() : this.confidence,
      uncertaintyNote: uncertaintyNote != null
          ? uncertaintyNote()
          : this.uncertaintyNote,
      aiRequestKey: aiRequestKey != null ? aiRequestKey() : this.aiRequestKey,
      notes: notes ?? this.notes,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// Aggregated nutrition totals and meal breakdown for a single day.
@immutable
class DailyNutritionSummary {
  const DailyNutritionSummary({
    required this.dateKey,
    required this.targets,
    required this.entries,
    required this.entriesByMeal,
    required this.totalCaloriesKcal,
    required this.totalProteinGrams,
    required this.totalCarbsGrams,
    required this.totalFatGrams,
    required this.totalFiberGrams,
    required this.estimatedEntryCount,
  });

  final String dateKey;
  final NutritionTargetsEntity targets;
  final List<FoodEntryEntity> entries;
  final Map<MealSlot, List<FoodEntryEntity>> entriesByMeal;
  final double totalCaloriesKcal;
  final double totalProteinGrams;
  final double totalCarbsGrams;
  final double totalFatGrams;
  final double totalFiberGrams;
  final int estimatedEntryCount;

  double get caloriesProgress => targets.caloriesKcal <= 0
      ? 0
      : (totalCaloriesKcal / targets.caloriesKcal).clamp(0.0, 2.0);
  double get proteinProgress => targets.proteinGrams <= 0
      ? 0
      : (totalProteinGrams / targets.proteinGrams).clamp(0.0, 2.0);
  double get carbsProgress => targets.carbsGrams <= 0
      ? 0
      : (totalCarbsGrams / targets.carbsGrams).clamp(0.0, 2.0);
  double get fatProgress => targets.fatGrams <= 0
      ? 0
      : (totalFatGrams / targets.fatGrams).clamp(0.0, 2.0);
  double get fiberProgress => targets.fiberGrams <= 0
      ? 0
      : (totalFiberGrams / targets.fiberGrams).clamp(0.0, 2.0);

  /// The meals to show: the usual ones, and as many more as were used.
  List<MealSlot> get meals {
    final highest = entriesByMeal.keys.fold(0, (most, meal) => meal.number > most ? meal.number : most);
    return [
      for (var n = 1; n <= (highest > MealSlot.usualCount ? highest : MealSlot.usualCount); n++) MealSlot(n),
    ];
  }
}

/// Single editable item detected from an AI food photo analysis response.
@immutable
class VisionAnalyzedFoodItem {
  const VisionAnalyzedFoodItem({
    required this.tempId,
    required this.name,
    required this.quantity,
    required this.unit,
    this.estimatedGrams,
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.fiberGrams,
    this.confidence = EstimateConfidence.medium,
    this.visualBasis,
    this.referenceSource,
    this.uncertaintyNote,
    this.foodId,
    this.caloriesLow,
    this.caloriesHigh,
    this.alternatives = const [],
    this.selected = true,
  });

  final String tempId;
  final String name;
  final double quantity;
  final FoodMeasurementUnit unit;
  final double? estimatedGrams;
  final double caloriesKcal;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double? fiberGrams;
  final EstimateConfidence confidence;
  final String? visualBasis;
  final String? referenceSource;
  final String? uncertaintyNote;

  /// The food of the list that this is, or null when the list does not have it.
  final String? foodId;

  /// Between which numbers the calories probably lie.
  final double? caloriesLow;
  final double? caloriesHigh;

  /// Foods of the list that it could be as well, the most likely first.
  final List<String> alternatives;
  final bool selected;

  /// The same amount of another food, chosen by the user.
  VisionAnalyzedFoodItem asFood(FoodCatalogItem food) {
    final grams = estimatedGrams ?? food.gramsFor(quantity, unit);
    final values = food.calculateMacros(grams, FoodMeasurementUnit.grams);
    final spread = caloriesKcal > 0 && caloriesLow != null && caloriesHigh != null
        ? (low: caloriesLow! / caloriesKcal, high: caloriesHigh! / caloriesKcal)
        : null;
    return VisionAnalyzedFoodItem(
      tempId: tempId,
      name: food.name,
      quantity: quantity,
      unit: unit,
      estimatedGrams: grams,
      caloriesKcal: values.caloriesKcal,
      proteinGrams: values.proteinGrams,
      carbsGrams: values.carbsGrams,
      fatGrams: values.fatGrams,
      fiberGrams: values.fiberGrams,
      confidence: confidence == EstimateConfidence.low ? EstimateConfidence.medium : confidence,
      visualBasis: visualBasis,
      referenceSource: food.sourceName,
      uncertaintyNote: uncertaintyNote,
      foodId: food.id,
      caloriesLow: spread == null ? null : (values.caloriesKcal * spread.low).roundToDouble(),
      caloriesHigh: spread == null ? null : (values.caloriesKcal * spread.high).roundToDouble(),
      alternatives: [
        for (final id in [?foodId, ...alternatives])
          if (id != food.id) id,
      ],
      selected: selected,
    );
  }

  /// Returns a scaled copy when the user adjusts [newQuantity], preserving per-unit ratios.
  VisionAnalyzedFoodItem scaleToQuantity(double newQuantity) {
    final safeQty = newQuantity <= 0 ? 0.0 : newQuantity;
    if (quantity <= 0) {
      return copyWith(quantity: safeQty);
    }
    final ratio = safeQty / quantity;
    double r1(double v) => (v * 10).roundToDouble() / 10.0;
    return VisionAnalyzedFoodItem(
      tempId: tempId,
      name: name,
      quantity: safeQty,
      unit: unit,
      estimatedGrams: estimatedGrams == null ? null : r1(estimatedGrams! * ratio),
      caloriesKcal: (caloriesKcal * ratio).roundToDouble(),
      proteinGrams: r1(proteinGrams * ratio),
      carbsGrams: r1(carbsGrams * ratio),
      fatGrams: r1(fatGrams * ratio),
      fiberGrams: fiberGrams == null ? null : r1(fiberGrams! * ratio),
      confidence: confidence,
      visualBasis: visualBasis,
      referenceSource: referenceSource,
      uncertaintyNote: uncertaintyNote,
      foodId: foodId,
      caloriesLow: caloriesLow == null ? null : (caloriesLow! * ratio).roundToDouble(),
      caloriesHigh: caloriesHigh == null ? null : (caloriesHigh! * ratio).roundToDouble(),
      alternatives: alternatives,
      selected: selected,
    );
  }

  /// Returns a scaled copy when the user directly enters [newGrams] for the food portion.
  VisionAnalyzedFoodItem scaleToGrams(double newGrams) {
    final safeGrams = newGrams <= 0 ? 0.0 : newGrams;
    final baseG = estimatedGrams;
    if (baseG == null || baseG <= 0) {
      return copyWith(estimatedGrams: () => safeGrams);
    }
    final ratio = safeGrams / baseG;
    double r1(double v) => (v * 10).roundToDouble() / 10.0;
    double r2(double v) => (v * 100).roundToDouble() / 100.0;
    return VisionAnalyzedFoodItem(
      tempId: tempId,
      name: name,
      quantity: unit == FoodMeasurementUnit.grams ? r1(safeGrams) : r2(quantity * ratio),
      unit: unit,
      estimatedGrams: r1(safeGrams),
      caloriesKcal: (caloriesKcal * ratio).roundToDouble(),
      proteinGrams: r1(proteinGrams * ratio),
      carbsGrams: r1(carbsGrams * ratio),
      fatGrams: r1(fatGrams * ratio),
      fiberGrams: fiberGrams == null ? null : r1(fiberGrams! * ratio),
      confidence: confidence,
      visualBasis: visualBasis,
      referenceSource: referenceSource,
      uncertaintyNote: uncertaintyNote,
      foodId: foodId,
      caloriesLow: caloriesLow == null ? null : (caloriesLow! * ratio).roundToDouble(),
      caloriesHigh: caloriesHigh == null ? null : (caloriesHigh! * ratio).roundToDouble(),
      alternatives: alternatives,
      selected: selected,
    );
  }

  VisionAnalyzedFoodItem copyWith({
    String? name,
    double? quantity,
    FoodMeasurementUnit? unit,
    double? Function()? estimatedGrams,
    double? caloriesKcal,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    double? Function()? fiberGrams,
    EstimateConfidence? confidence,
    String? Function()? visualBasis,
    String? Function()? referenceSource,
    String? Function()? uncertaintyNote,
    String? Function()? foodId,
    ({double low, double high})? Function()? caloriesRange,
    bool? selected,
  }) {
    return VisionAnalyzedFoodItem(
      tempId: tempId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      estimatedGrams: estimatedGrams != null
          ? estimatedGrams()
          : this.estimatedGrams,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      fiberGrams: fiberGrams != null ? fiberGrams() : this.fiberGrams,
      confidence: confidence ?? this.confidence,
      visualBasis: visualBasis != null ? visualBasis() : this.visualBasis,
      referenceSource: referenceSource != null
          ? referenceSource()
          : this.referenceSource,
      uncertaintyNote: uncertaintyNote != null
          ? uncertaintyNote()
          : this.uncertaintyNote,
      foodId: foodId != null ? foodId() : this.foodId,
      caloriesLow: caloriesRange != null ? caloriesRange()?.low : caloriesLow,
      caloriesHigh: caloriesRange != null ? caloriesRange()?.high : caloriesHigh,
      alternatives: alternatives,
      selected: selected ?? this.selected,
    );
  }

  factory VisionAnalyzedFoodItem.fromJson(
    Map<String, dynamic> json, {
    required String fallbackId,
  }) {
    double asNum(Object? v, [double def = 0]) {
      if (v is num) return v < 0 ? 0.0 : v.toDouble();
      if (v is String) {
        final parsed = double.tryParse(v.trim());
        if (parsed != null) return parsed < 0 ? 0.0 : parsed;
      }
      return def;
    }

    double? optNum(Object? v) {
      if (v == null) return null;
      if (v is num) return v < 0 ? 0.0 : v.toDouble();
      if (v is String) {
        final parsed = double.tryParse(v.trim());
        if (parsed != null) return parsed < 0 ? 0.0 : parsed;
      }
      return null;
    }

    final qty = asNum(json['quantity'], 1.0);
    final rawBasis = (json['visualBasis'] as String?)?.trim();
    final rawRef = (json['referenceSource'] as String?)?.trim();
    return VisionAnalyzedFoodItem(
      tempId: (json['id'] as String?) ?? fallbackId,
      name: ((json['name'] as String?) ?? 'Unknown Food').trim(),
      quantity: qty <= 0 ? 1.0 : qty,
      unit: FoodMeasurementUnit.fromDb(
        (json['unit'] as String?) ?? 'serving',
      ),
      estimatedGrams: optNum(json['estimatedGrams']),
      caloriesKcal: asNum(json['caloriesKcal']),
      proteinGrams: asNum(json['proteinGrams']),
      carbsGrams: asNum(json['carbsGrams']),
      fatGrams: asNum(json['fatGrams']),
      fiberGrams: optNum(json['fiberGrams']),
      confidence:
          EstimateConfidence.fromDbOrNull(json['confidence'] as String?) ??
          EstimateConfidence.medium,
      visualBasis: (rawBasis != null && rawBasis.isNotEmpty) ? rawBasis : null,
      referenceSource: (rawRef != null && rawRef.isNotEmpty) ? rawRef : null,
      uncertaintyNote: (json['uncertaintyNote'] as String?)?.trim(),
      foodId: json['referenceId'] as String?,
      caloriesLow: optNum(json['caloriesLow']),
      caloriesHigh: optNum(json['caloriesHigh']),
      alternatives: [
        for (final id in json['alternatives'] is List ? json['alternatives'] as List : const [])
          if (id is String) id,
      ],
    );
  }
}

/// Complete response envelope from the backend food image analysis API.
@immutable
class VisionAnalysisResult {
  const VisionAnalysisResult({
    required this.requestId,
    required this.items,
    required this.estimateDisclaimer,
    this.uncertaintyNotes = const [],
    this.modelProvider = 'vision-backend',
    required this.analyzedAtMs,
  });

  final String requestId;
  final List<VisionAnalyzedFoodItem> items;
  final String estimateDisclaimer;
  final List<String> uncertaintyNotes;
  final String modelProvider;
  final int analyzedAtMs;

  factory VisionAnalysisResult.fromJson(
    Map<String, dynamic> json, {
    required String requestId,
  }) {
    final rawItems = (json['items'] as List<dynamic>? ?? const []);
    final items = <VisionAnalyzedFoodItem>[];
    for (var i = 0; i < rawItems.length; i++) {
      final raw = rawItems[i];
      if (raw is Map<String, dynamic>) {
        items.add(
          VisionAnalyzedFoodItem.fromJson(raw, fallbackId: '$requestId-$i'),
        );
      } else if (raw is Map) {
        items.add(
          VisionAnalyzedFoodItem.fromJson(
            raw.map((k, v) => MapEntry('$k', v)),
            fallbackId: '$requestId-$i',
          ),
        );
      }
    }
    final rawNotes = (json['uncertaintyNotes'] as List<dynamic>? ?? const [])
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final disclaimer =
        (json['estimateDisclaimer'] as String?)?.trim().isNotEmpty == true
        ? (json['estimateDisclaimer'] as String).trim()
        : 'AI estimates: visual portion sizes, hidden oil/ghee, and cooking methods are approximate. Review and adjust before saving.';

    return VisionAnalysisResult(
      requestId: (json['requestId'] as String?) ?? requestId,
      items: items,
      estimateDisclaimer: disclaimer,
      uncertaintyNotes: rawNotes,
      modelProvider: (json['provider'] as String?) ?? 'vision-backend',
      analyzedAtMs:
          (json['analyzedAtMs'] as int?) ??
          DateTime.now().toUtc().millisecondsSinceEpoch,
    );
  }
}
