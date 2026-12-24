// Writes the food list of the app for the server, which reads photos with it.
// flutter test tool/export_foods.dart   ->   ../backend/src/food_catalog.json
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

/// One line per food, so that changes can be read.
String foodCatalogForServer() {
  num short(double v) => v == v.roundToDouble() ? v.round() : v;
  final lines = [
    for (final FoodCatalogItem f in NutritionFoodCatalog.items)
      jsonEncode({
        'id': f.id,
        'name': f.name,
        'category': f.category,
        'unit': f.defaultUnit.dbValue,
        'gramsPerUnit': {for (final e in f.gramsPerUnit.entries) e.key.dbValue: short(e.value)},
        'kcal': short(f.caloriesPer100),
        'protein': short(f.proteinPer100),
        'carbs': short(f.carbsPer100),
        'fat': short(f.fatPer100),
        'fiber': f.fiberPer100 == null ? null : short(f.fiberPer100!),
        if (f.caloriesLow != null) 'kcalLow': short(f.caloriesLow!),
        if (f.caloriesHigh != null) 'kcalHigh': short(f.caloriesHigh!),
        if (f.isLiquid) 'liquid': true,
        'type': f.dataType.name,
        'source': f.sourceName,
        'aliases': f.aliases,
        if (f.looksLike.isNotEmpty) 'looksLike': f.looksLike,
      }),
  ];
  return '[\n${lines.join(',\n')}\n]\n';
}

void main() {
  test('export the food list', () {
    File('../backend/src/food_catalog.json').writeAsStringSync(foodCatalogForServer());
  });
}
