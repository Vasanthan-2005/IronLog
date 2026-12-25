import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

import '../tool/export_foods.dart' show foodCatalogForServer;

FoodEntryEntity _entry(MealSlot meal, {required DateTime at, String name = 'Idli'}) => FoodEntryEntity(
  id: '',
  loggedDateKey: nutritionDateKey(at),
  loggedAtMs: at.millisecondsSinceEpoch,
  mealSlot: meal,
  foodName: name,
  quantity: 2,
  unit: FoodMeasurementUnit.piece,
  caloriesKcal: 131,
  proteinGrams: 4,
  carbsGrams: 27,
  fatGrams: 0.5,
  createdAtMs: 0,
  updatedAtMs: 0,
);

void main() {
  group('Meals', () {
    test('have numbers, and the old names keep their place in the day', () {
      expect(MealSlot.fromDb('breakfast'), const MealSlot(1));
      expect(MealSlot.fromDb('lunch'), const MealSlot(2));
      expect(MealSlot.fromDb('evening_snacks'), const MealSlot(3));
      expect(MealSlot.fromDb('Snacks'), const MealSlot(3));
      expect(MealSlot.fromDb('dinner'), const MealSlot(4));
      expect(MealSlot.fromDb('meal_7'), const MealSlot(7));
      expect(MealSlot.fromDb('meal_x'), const MealSlot(1), reason: 'never lost');
      expect(MealSlot.fromDb(''), const MealSlot(1));
      for (var n = 1; n < 12; n++) {
        expect(MealSlot.fromDb(MealSlot(n).dbValue), MealSlot(n));
        expect(MealSlot(n).label, 'Meal $n');
      }
    });

    test('that were saved with names before are shown, counted and can be changed', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = NutritionRepositoryImpl(db);
      final day = DateTime(2026, 12, 20, 9);
      for (final (i, name) in ['breakfast', 'lunch', 'evening_snacks', 'dinner'].indexed) {
        await db
            .into(db.foodEntries)
            .insert(
              FoodEntriesCompanion.insert(
                id: 'old-$i',
                loggedDateKey: nutritionDateKey(day),
                loggedAtMs: day.millisecondsSinceEpoch + i,
                mealType: name,
                foodName: name,
                quantity: 1,
                unit: 'serving',
                caloriesKcal: 100,
                proteinGrams: 5,
                carbsGrams: 10,
                fatGrams: 4,
                fiberGrams: const Value(1),
                createdAtMs: 1,
                updatedAtMs: 1,
              ),
            );
      }
      var summary = await repository.getDailySummary(nutritionDateKey(day));
      expect(summary.totalCaloriesKcal, 400);
      expect(summary.meals.map((m) => m.number), [1, 2, 3, 4]);
      expect(summary.entriesByMeal[const MealSlot(4)]!.single.foodName, 'dinner');

      await repository.updateFoodEntry(
        summary.entriesByMeal[const MealSlot(4)]!.single.copyWith(mealSlot: const MealSlot(6)),
      );
      summary = await repository.getDailySummary(nutritionDateKey(day));
      expect(summary.meals.length, 6, reason: 'as many meals as wanted');
      expect(summary.entries.length, 4);
      expect(
        (await db.select(db.foodEntries).get()).where((r) => r.mealType == 'breakfast').length,
        1,
        reason: 'old records are not rewritten',
      );
    });

    test('a new food goes to the meal that is being eaten, else to the next one', () {
      final noon = DateTime(2026, 12, 20, 12);
      expect(MealSlot.forNow(const [], noon), const MealSlot(1));
      final eaten = [
        _entry(const MealSlot(1), at: noon.subtract(const Duration(hours: 4))),
        _entry(const MealSlot(2), at: noon.subtract(const Duration(minutes: 20))),
      ];
      expect(MealSlot.forNow(eaten, noon), const MealSlot(2));
      expect(MealSlot.forNow(eaten, noon.add(const Duration(hours: 3))), const MealSlot(3));
    });
  });

  group('Food list', () {
    test('is the same on the server, which reads the photos with it', () {
      final server = File('../backend/src/food_catalog.json').readAsStringSync().replaceAll('\r\n', '\n');
      expect(server == foodCatalogForServer(), isTrue, reason: 'run: flutter test tool/export_foods.dart');
    });

    test('has the foods of a Tamil Nadu kitchen, raw and cooked', () {
      const wanted = [
        'idli',
        'dosa',
        'plain dosa',
        'masala dosa',
        'ven pongal',
        'upma',
        'sambar',
        'rasam',
        'curd rice',
        'lemon rice',
        'tamarind rice',
        'chicken biryani',
        'mutton biryani',
        'chicken 65',
        'parotta',
        'chapati',
        'poori',
        'appam',
        'puttu',
        'coconut rice',
        'full meals',
        'beans poriyal',
        'vatha kulambu',
        'mor kulambu',
        'medu vada',
        'kesari',
        'payasam',
        'vanjaram',
        'nethili',
        'prawn',
        'crab',
        'mutton chukka',
        'egg curry',
        'murungai keerai',
        'vazhaipoo',
        'nungu',
        'tender coconut',
        'filter coffee',
        'murukku',
        'sundal',
        'thinai',
        'kambu',
        'samai',
        'ragi',
      ];
      for (final name in wanted) {
        expect(NutritionFoodCatalog.search(name), isNotEmpty, reason: name);
      }
      for (final (raw, cooked) in [
        ('mutton-raw', 'mutton-cooked'),
        ('white-rice-raw', 'white-rice-cooked'),
        ('prawn-raw', 'prawn-cooked'),
      ]) {
        final a = NutritionFoodCatalog.findById('food-$raw')!;
        final b = NutritionFoodCatalog.findById('food-$cooked')!;
        expect(a.caloriesPer100, isNot(b.caloriesPer100), reason: 'raw and cooked are different foods');
      }
    });

    test('names every food once, and look-alikes and ranges fit', () {
      const foods = NutritionFoodCatalog.items;
      final names = [for (final f in foods) f.name.toLowerCase()];
      expect(names.toSet().length, names.length);
      for (final food in foods) {
        for (final id in food.looksLike) {
          expect(NutritionFoodCatalog.itemsById[id], isNotNull, reason: '${food.id} -> $id');
        }
        if (food.caloriesLow case final low?) {
          expect(low, lessThanOrEqualTo(food.caloriesPer100), reason: food.id);
          expect(food.caloriesHigh, greaterThanOrEqualTo(food.caloriesPer100), reason: food.id);
        }
      }
    });

    test('is found with the usual spellings, and the best hit comes first', () {
      String first(String query) => NutritionFoodCatalog.search(query).first.id;
      expect(first('idli'), 'food-idli');
      expect(first('chapati'), 'food-chapati-phulka');
      expect(first('chicken biryani'), 'food-chicken-biryani');
      expect(first('biryani chicken'), 'food-chicken-biryani');
      expect(first('poori'), 'food-poori');
      expect(first('sambar'), 'food-sambar');
      for (final (typed, id) in [
        ('idly', 'food-idli'),
        ('sambhar', 'food-sambar'),
        ('pooree', 'food-poori'),
        ('biriyani', 'food-chicken-biryani'),
        ('vadai', 'food-medu-vada'),
      ]) {
        expect(NutritionFoodCatalog.search(typed).map((f) => f.id), contains(id), reason: typed);
      }
      expect(NutritionFoodCatalog.search('xyzxyz'), isEmpty);

      // Without a search: every food once, the Tamil dishes first, cooked before raw.
      final all = NutritionFoodCatalog.search('');
      expect(all.map((f) => f.id).toSet(), NutritionFoodCatalog.items.map((f) => f.id).toSet());
      expect(all, hasLength(NutritionFoodCatalog.items.length));
      expect(all.first.category, 'Tamil & South Indian');
      final rice = NutritionFoodCatalog.search('', category: 'Rice & Grains').map((f) => f.name).toList();
      expect(rice.indexOf('Steamed White Rice (Cooked)'), lessThan(rice.indexOf('White Rice (Raw, Milled)')));
      expect(first('white rice'), isNot('food-white-rice-raw'));
    });
  });

  group('A food read from a photo', () {
    const dosa = VisionAnalyzedFoodItem(
      tempId: '1',
      name: 'Plain Dosa',
      foodId: 'food-dosa-plain',
      quantity: 2,
      unit: FoodMeasurementUnit.piece,
      estimatedGrams: 200,
      caloriesKcal: 400,
      caloriesLow: 320,
      caloriesHigh: 500,
      proteinGrams: 8,
      carbsGrams: 60,
      fatGrams: 10,
      confidence: EstimateConfidence.low,
      alternatives: ['food-poori', 'food-idli'],
    );

    test('can be another one: same weight, other values, and back again', () {
      final poori = NutritionFoodCatalog.findById('food-poori')!;
      final changed = dosa.asFood(poori);
      expect(changed.foodId, 'food-poori');
      expect(changed.estimatedGrams, 200);
      expect(changed.caloriesKcal, (poori.caloriesPer100 * 2).roundToDouble());
      expect(changed.caloriesLow! / changed.caloriesKcal, closeTo(0.8, 0.01));
      expect(changed.alternatives, ['food-dosa-plain', 'food-idli']);
    });

    test('keeps its range when the amount changes', () {
      final half = dosa.scaleToQuantity(1);
      expect((half.caloriesLow, half.caloriesKcal, half.caloriesHigh), (160, 200, 250));
      expect(half.foodId, 'food-dosa-plain');
    });

    test('is understood from an old and from a new server', () {
      final old = VisionAnalyzedFoodItem.fromJson({
        'name': 'Dosa',
        'quantity': 1,
        'unit': 'piece',
        'caloriesKcal': 150,
        'referenceId': null,
      }, fallbackId: 'x');
      expect((old.caloriesLow, old.foodId), (null, null));
      expect(old.alternatives, isEmpty);
      final now = VisionAnalyzedFoodItem.fromJson({
        'name': 'Dosa',
        'quantity': 1,
        'unit': 'piece',
        'caloriesKcal': 150,
        'caloriesLow': 120,
        'caloriesHigh': 190,
        'referenceId': 'food-idli',
        'alternatives': ['food-poori', 3],
      }, fallbackId: 'x');
      expect(now.caloriesHigh, 190);
      expect(now.alternatives, ['food-poori']);
    });
  });
}
