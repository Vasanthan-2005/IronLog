import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/seed/nutrition_food_catalog.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:uuid/uuid.dart';

class NutritionRepositoryImpl implements NutritionRepository {
  NutritionRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<NutritionTarget> _ensureTargetRow() async {
    final existing =
        await (_db.select(_db.nutritionTargets)
              ..where((t) => t.id.equals(AppDatabase.defaultNutritionTargetsId)))
            .getSingleOrNull();
    if (existing != null) return existing;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.nutritionTargets)
        .insert(
          NutritionTargetsCompanion.insert(
            id: AppDatabase.defaultNutritionTargetsId,
            updatedAtMs: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return (_db.select(_db.nutritionTargets)
          ..where((t) => t.id.equals(AppDatabase.defaultNutritionTargetsId)))
        .getSingle();
  }

  NutritionTargetsEntity _mapTarget(NutritionTarget row) =>
      NutritionTargetsEntity(
        id: row.id,
        caloriesKcal: row.caloriesKcal,
        proteinGrams: row.proteinGrams,
        carbsGrams: row.carbsGrams,
        fatGrams: row.fatGrams,
        fiberGrams: row.fiberGrams,
        nutritionApiBaseUrl: row.nutritionApiBaseUrl,
        updatedAtMs: row.updatedAtMs,
      );

  FoodEntryEntity _mapEntry(FoodEntry row) => FoodEntryEntity(
    id: row.id,
    loggedDateKey: row.loggedDateKey,
    loggedAtMs: row.loggedAtMs,
    mealCategory: MealCategory.fromDb(row.mealType),
    foodId: row.foodId,
    foodName: row.foodName,
    quantity: row.quantity,
    unit: FoodMeasurementUnit.fromDb(row.unit),
    estimatedGrams: row.estimatedGrams,
    caloriesKcal: row.caloriesKcal,
    proteinGrams: row.proteinGrams,
    carbsGrams: row.carbsGrams,
    fatGrams: row.fatGrams,
    fiberGrams: row.fiberGrams,
    source: FoodEntrySource.fromDb(row.source),
    isEstimated: row.isEstimated,
    confidence: EstimateConfidence.fromDbOrNull(row.confidenceLevel),
    uncertaintyNote: row.uncertaintyNote,
    aiRequestKey: row.aiRequestKey,
    notes: row.notes,
    createdAtMs: row.createdAtMs,
    updatedAtMs: row.updatedAtMs,
  );

  FoodCatalogItem _mapCustomFood(CustomFood row) {
    final unitMap = <FoodMeasurementUnit, double>{};
    try {
      final decoded = jsonDecode(row.gramsPerUnitJson);
      if (decoded is Map) {
        decoded.forEach((k, v) {
          if (v is num && v > 0) {
            unitMap[FoodMeasurementUnit.fromDb('$k')] = v.toDouble();
          }
        });
      }
    } catch (_) {}
    final defUnit = FoodMeasurementUnit.fromDb(row.defaultUnit);
    if (unitMap.isEmpty) {
      unitMap[defUnit] = 100.0;
    }
    return FoodCatalogItem(
      id: row.id,
      name: row.name,
      category: row.category,
      defaultUnit: defUnit,
      gramsPerUnit: unitMap,
      caloriesPer100: row.caloriesPer100,
      proteinPer100: row.proteinPer100,
      carbsPer100: row.carbsPer100,
      fatPer100: row.fatPer100,
      fiberPer100: row.fiberPer100,
      isLiquid: row.isLiquid,
      isCustom: true,
    );
  }

  DailyNutritionSummary _buildSummary(
    String dateKey,
    NutritionTargetsEntity targets,
    List<FoodEntryEntity> entries,
  ) {
    final byMeal = <MealCategory, List<FoodEntryEntity>>{
      for (final m in MealCategory.values) m: <FoodEntryEntity>[],
    };
    var totalCal = 0.0;
    var totalProt = 0.0;
    var totalCarbs = 0.0;
    var totalFat = 0.0;
    var totalFiber = 0.0;
    var estCount = 0;

    for (final e in entries) {
      byMeal.putIfAbsent(e.mealCategory, () => []).add(e);
      totalCal += e.caloriesKcal;
      totalProt += e.proteinGrams;
      totalCarbs += e.carbsGrams;
      totalFat += e.fatGrams;
      totalFiber += e.fiberGrams ?? 0.0;
      if (e.isEstimated) estCount++;
    }

    double r1(double v) => (v * 10).roundToDouble() / 10.0;
    return DailyNutritionSummary(
      dateKey: dateKey,
      targets: targets,
      entries: entries,
      entriesByMeal: byMeal,
      totalCaloriesKcal: totalCal.roundToDouble(),
      totalProteinGrams: r1(totalProt),
      totalCarbsGrams: r1(totalCarbs),
      totalFatGrams: r1(totalFat),
      totalFiberGrams: r1(totalFiber),
      estimatedEntryCount: estCount,
    );
  }

  void _validateEntry(FoodEntryEntity e) {
    if (e.foodName.trim().isEmpty) {
      throw const ValidationFailure('Food name cannot be empty.');
    }
    if (e.quantity <= 0) {
      throw const ValidationFailure('Quantity must be greater than zero.');
    }
    if (e.caloriesKcal < 0 ||
        e.proteinGrams < 0 ||
        e.carbsGrams < 0 ||
        e.fatGrams < 0 ||
        (e.fiberGrams != null && e.fiberGrams! < 0)) {
      throw const ValidationFailure(
        'Calories and macronutrients cannot be negative.',
      );
    }
  }

  @override
  Stream<NutritionTargetsEntity> watchNutritionTargets() {
    return (_db.select(_db.nutritionTargets)
          ..where((t) => t.id.equals(AppDatabase.defaultNutritionTargetsId)))
        .watchSingleOrNull()
        .asyncMap((row) async {
          if (row == null) return getNutritionTargets();
          return _mapTarget(row);
        });
  }

  @override
  Future<NutritionTargetsEntity> getNutritionTargets() async {
    return _mapTarget(await _ensureTargetRow());
  }

  @override
  Future<void> saveNutritionTargets(NutritionTargetsEntity targets) async {
    if (targets.caloriesKcal < 0 ||
        targets.proteinGrams < 0 ||
        targets.carbsGrams < 0 ||
        targets.fatGrams < 0 ||
        targets.fiberGrams < 0) {
      throw const ValidationFailure('Nutrition targets cannot be negative.');
    }
    await _ensureTargetRow();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rawUrl = targets.nutritionApiBaseUrl?.trim();
    await (_db.update(_db.nutritionTargets)
          ..where((t) => t.id.equals(AppDatabase.defaultNutritionTargetsId)))
        .write(
          NutritionTargetsCompanion(
            caloriesKcal: Value(targets.caloriesKcal),
            proteinGrams: Value(targets.proteinGrams),
            carbsGrams: Value(targets.carbsGrams),
            fatGrams: Value(targets.fatGrams),
            fiberGrams: Value(targets.fiberGrams),
            nutritionApiBaseUrl: Value(
              rawUrl == null || rawUrl.isEmpty ? null : rawUrl,
            ),
            updatedAtMs: Value(now),
          ),
        );
    final updatedTargets = await getNutritionTargets();
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'nutrition_targets',
      entityId: updatedTargets.id,
      payload: SyncOutboxWriter.serializeNutritionTargets(updatedTargets),
      recordUpdatedAtMs: updatedTargets.updatedAtMs,
    );
  }

  @override
  Stream<DailyNutritionSummary> watchDailySummary(String dateKey) {
    return _db
        .customSelect(
          'SELECT id FROM food_entries WHERE logged_date_key = ? ORDER BY logged_at_ms ASC;',
          variables: [Variable.withString(dateKey)],
          readsFrom: {_db.foodEntries, _db.nutritionTargets},
        )
        .watch()
        .asyncMap((_) => getDailySummary(dateKey));
  }

  @override
  Future<DailyNutritionSummary> getDailySummary(String dateKey) async {
    final targets = await getNutritionTargets();
    final rows =
        await (_db.select(_db.foodEntries)
              ..where((t) => t.loggedDateKey.equals(dateKey))
              ..orderBy([
                (t) => OrderingTerm.asc(t.loggedAtMs),
                (t) => OrderingTerm.asc(t.createdAtMs),
              ]))
            .get();
    return _buildSummary(dateKey, targets, rows.map(_mapEntry).toList());
  }

  @override
  Stream<List<FoodCatalogItem>> watchCustomFoods() {
    return (_db.select(
      _db.customFoods,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).watch().map(
      (rows) => rows.map(_mapCustomFood).toList(),
    );
  }

  @override
  Future<List<FoodCatalogItem>> searchFoods(
    String query, {
    String? category,
  }) async {
    final customRows = await (_db.select(
      _db.customFoods,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    final customs = customRows.map(_mapCustomFood).toList();
    return NutritionFoodCatalog.search(
      query,
      category: category,
      customFoods: customs,
    );
  }

  @override
  Future<FoodCatalogItem> saveCustomFood(FoodCatalogItem item) async {
    final trimmed = item.name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('Food name cannot be empty.');
    }
    if (item.caloriesPer100 < 0 ||
        item.proteinPer100 < 0 ||
        item.carbsPer100 < 0 ||
        item.fatPer100 < 0 ||
        (item.fiberPer100 != null && item.fiberPer100! < 0)) {
      throw const ValidationFailure('Macro values cannot be negative.');
    }

    final id = item.id.isEmpty ? _uuid.v4() : item.id;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final unitMapJson = jsonEncode({
      for (final e in item.gramsPerUnit.entries) e.key.dbValue: e.value,
    });

    await _db
        .into(_db.customFoods)
        .insertOnConflictUpdate(
          CustomFoodsCompanion.insert(
            id: id,
            name: trimmed,
            category: Value(item.category.trim().isEmpty ? 'Custom' : item.category),
            defaultUnit: Value(item.defaultUnit.dbValue),
            gramsPerUnitJson: Value(unitMapJson),
            caloriesPer100: item.caloriesPer100,
            proteinPer100: item.proteinPer100,
            carbsPer100: item.carbsPer100,
            fatPer100: item.fatPer100,
            fiberPer100: Value(item.fiberPer100),
            isLiquid: Value(item.isLiquid),
            createdAtMs: now,
          ),
        );

    final row = await (_db.select(
      _db.customFoods,
    )..where((t) => t.id.equals(id))).getSingle();
    return _mapCustomFood(row);
  }

  @override
  Future<void> deleteCustomFood(String foodId) async {
    await (_db.delete(
      _db.customFoods,
    )..where((t) => t.id.equals(foodId))).go();
  }

  @override
  Future<FoodEntryEntity> addFoodEntry(FoodEntryEntity entry) async {
    _validateEntry(entry);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final id = entry.id.isEmpty ? _uuid.v4() : entry.id;

    if (entry.aiRequestKey != null && entry.aiRequestKey!.isNotEmpty) {
      final duplicate = await (_db.select(_db.foodEntries)
            ..where(
              (t) =>
                  t.aiRequestKey.equals(entry.aiRequestKey!) &
                  t.loggedDateKey.equals(entry.loggedDateKey) &
                  t.mealType.equals(entry.mealCategory.dbValue) &
                  t.foodName.equals(entry.foodName.trim()),
            )
            ..limit(1))
          .getSingleOrNull();
      if (duplicate != null) {
        return _mapEntry(duplicate);
      }
    }

    await _db
        .into(_db.foodEntries)
        .insert(
          FoodEntriesCompanion.insert(
            id: id,
            loggedDateKey: entry.loggedDateKey,
            loggedAtMs: entry.loggedAtMs,
            mealType: entry.mealCategory.dbValue,
            foodId: Value(entry.foodId),
            foodName: entry.foodName.trim(),
            quantity: entry.quantity,
            unit: entry.unit.dbValue,
            estimatedGrams: Value(entry.estimatedGrams),
            caloriesKcal: entry.caloriesKcal,
            proteinGrams: entry.proteinGrams,
            carbsGrams: entry.carbsGrams,
            fatGrams: entry.fatGrams,
            fiberGrams: Value(entry.fiberGrams),
            source: Value(entry.source.dbValue),
            isEstimated: Value(entry.isEstimated),
            confidenceLevel: Value(entry.confidence?.dbValue),
            uncertaintyNote: Value(entry.uncertaintyNote),
            aiRequestKey: Value(entry.aiRequestKey),
            notes: Value(entry.notes.trim()),
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );

    final row = await (_db.select(
      _db.foodEntries,
    )..where((t) => t.id.equals(id))).getSingle();
    final created = _mapEntry(row);
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'food_entry',
      entityId: created.id,
      payload: SyncOutboxWriter.serializeFoodEntry(created),
      recordUpdatedAtMs: created.updatedAtMs,
    );
    return created;
  }

  @override
  Future<List<FoodEntryEntity>> addVisionEntriesBatch({
    required String requestId,
    required List<FoodEntryEntity> entries,
  }) async {
    if (entries.isEmpty) return const [];
    for (final e in entries) {
      _validateEntry(e);
    }

    return _db.transaction(() async {
      // Idempotency guard: prevent duplicate entries from repeated API retries or taps.
      final existing = await (_db.select(
        _db.foodEntries,
      )..where((t) => t.aiRequestKey.equals(requestId))).get();
      if (existing.isNotEmpty) {
        return existing.map(_mapEntry).toList();
      }

      final created = <FoodEntryEntity>[];
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (var i = 0; i < entries.length; i++) {
        final e = entries[i];
        final id = e.id.isEmpty ? _uuid.v4() : e.id;
        await _db
            .into(_db.foodEntries)
            .insert(
              FoodEntriesCompanion.insert(
                id: id,
                loggedDateKey: e.loggedDateKey,
                loggedAtMs: e.loggedAtMs + i,
                mealType: e.mealCategory.dbValue,
                foodId: Value(e.foodId),
                foodName: e.foodName.trim(),
                quantity: e.quantity,
                unit: e.unit.dbValue,
                estimatedGrams: Value(e.estimatedGrams),
                caloriesKcal: e.caloriesKcal,
                proteinGrams: e.proteinGrams,
                carbsGrams: e.carbsGrams,
                fatGrams: e.fatGrams,
                fiberGrams: Value(e.fiberGrams),
                source: Value(FoodEntrySource.aiVision.dbValue),
                isEstimated: const Value(true),
                confidenceLevel: Value(e.confidence?.dbValue),
                uncertaintyNote: Value(e.uncertaintyNote),
                aiRequestKey: Value(requestId),
                notes: Value(e.notes.trim()),
                createdAtMs: now,
                updatedAtMs: now,
              ),
            );
        final row = await (_db.select(
          _db.foodEntries,
        )..where((t) => t.id.equals(id))).getSingle();
        final mapped = _mapEntry(row);
        created.add(mapped);
        await SyncOutboxWriter(_db).enqueueUpsert(
          entityType: 'food_entry',
          entityId: mapped.id,
          payload: SyncOutboxWriter.serializeFoodEntry(mapped),
          recordUpdatedAtMs: mapped.updatedAtMs,
        );
      }
      return created;
    });
  }

  @override
  Future<FoodEntryEntity> updateFoodEntry(FoodEntryEntity entry) async {
    _validateEntry(entry);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(
      _db.foodEntries,
    )..where((t) => t.id.equals(entry.id))).write(
      FoodEntriesCompanion(
        loggedDateKey: Value(entry.loggedDateKey),
        loggedAtMs: Value(entry.loggedAtMs),
        mealType: Value(entry.mealCategory.dbValue),
        foodId: Value(entry.foodId),
        foodName: Value(entry.foodName.trim()),
        quantity: Value(entry.quantity),
        unit: Value(entry.unit.dbValue),
        estimatedGrams: Value(entry.estimatedGrams),
        caloriesKcal: Value(entry.caloriesKcal),
        proteinGrams: Value(entry.proteinGrams),
        carbsGrams: Value(entry.carbsGrams),
        fatGrams: Value(entry.fatGrams),
        fiberGrams: Value(entry.fiberGrams),
        source: Value(entry.source.dbValue),
        isEstimated: Value(entry.isEstimated),
        confidenceLevel: Value(entry.confidence?.dbValue),
        uncertaintyNote: Value(entry.uncertaintyNote),
        notes: Value(entry.notes.trim()),
        updatedAtMs: Value(now),
      ),
    );
    final row = await (_db.select(
      _db.foodEntries,
    )..where((t) => t.id.equals(entry.id))).getSingle();
    final updated = _mapEntry(row);
    await SyncOutboxWriter(_db).enqueueUpsert(
      entityType: 'food_entry',
      entityId: updated.id,
      payload: SyncOutboxWriter.serializeFoodEntry(updated),
      recordUpdatedAtMs: updated.updatedAtMs,
    );
    return updated;
  }

  @override
  Future<void> deleteFoodEntry(String entryId) async {
    await (_db.delete(
      _db.foodEntries,
    )..where((t) => t.id.equals(entryId))).go();
    await SyncOutboxWriter(_db).enqueueDelete(
      entityType: 'food_entry',
      entityId: entryId,
    );
  }
}
