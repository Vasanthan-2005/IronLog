import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';

/// Offline-first outbox writer that coalesces mutations into SQLite `sync_queue`
/// transactionally without blocking UI or triggering immediate cloud calls.
class SyncOutboxWriter {
  const SyncOutboxWriter(this._db);

  final AppDatabase _db;

  Future<void> enqueueUpsert({
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    int? recordUpdatedAtMs,
  }) async {
    await _enqueue(
      entityType: entityType,
      entityId: entityId,
      operation: 'upsert',
      payload: payload,
      recordUpdatedAtMs: recordUpdatedAtMs,
    );
  }

  Future<void> enqueueDelete({
    required String entityType,
    required String entityId,
    Map<String, dynamic> payload = const {},
    int? recordUpdatedAtMs,
  }) async {
    await _enqueue(
      entityType: entityType,
      entityId: entityId,
      operation: 'delete',
      payload: payload,
      recordUpdatedAtMs: recordUpdatedAtMs,
    );
  }

  Future<void> _enqueue({
    required String entityType,
    required String entityId,
    required String operation,
    required Map<String, dynamic> payload,
    int? recordUpdatedAtMs,
    String? mappedUserIdOverride,
  }) async {
    var ownerUserId = mappedUserIdOverride;
    if (ownerUserId == null || ownerUserId.isEmpty) {
      final session = await (_db.select(
        _db.authSessions,
      )..where((t) => t.id.equals(AppDatabase.currentSessionId))).getSingleOrNull();
      // Strict pre-account gate: do not queue or push data before user creates/logs into an account.
      if (session == null || session.userId.isEmpty) {
        return;
      }
      ownerUserId = session.userId;
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final key = '$entityType::$entityId';
    final mappedPayload = <String, dynamic>{
      ...payload,
      'mappedUserId': ownerUserId,
    };
    await _db
        .into(_db.syncQueue)
        .insertOnConflictUpdate(
          SyncQueueCompanion.insert(
            id: key,
            entityType: entityType,
            entityId: entityId,
            operation: operation,
            payloadJson: Value(jsonEncode(mappedPayload)),
            recordUpdatedAtMs: recordUpdatedAtMs ?? now,
            createdAtMs: now,
            attemptCount: const Value(0),
            nextRetryAtMs: const Value(0),
            lastError: const Value(null),
            status: const Value('pending'),
          ),
        );
  }

  Future<void> enqueueMapped({
    required String userId,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    int? recordUpdatedAtMs,
  }) async {
    await _enqueue(
      entityType: entityType,
      entityId: entityId,
      operation: 'upsert',
      payload: payload,
      recordUpdatedAtMs: recordUpdatedAtMs,
      mappedUserIdOverride: userId,
    );
  }

  static Map<String, dynamic> serializeWorkoutDetail(WorkoutDetailEntity d) {
    final startLocal = DateTime.fromMillisecondsSinceEpoch(
      d.workout.startedAtMs,
      isUtc: true,
    ).toLocal();
    final localDateKey = nutritionDateKey(startLocal);
    return {
      'id': d.workout.id,
      'name': d.workout.name,
      'notes': d.workout.notes,
      'status': d.workout.status.dbValue,
      'startedAtMs': d.workout.startedAtMs,
      'endedAtMs': d.workout.endedAtMs,
      'durationSeconds': d.workout.durationSeconds,
      'bodyweightGramsSnapshot': d.workout.bodyweightGramsSnapshot,
      'localDateKey': localDateKey,
      'exercises': [
        for (final ex in d.exercises)
          {
            'id': ex.id,
            'exerciseId': ex.exerciseId,
            'exerciseName': ex.exerciseName,
            'exerciseType': ex.exerciseType.dbValue,
            'sortOrder': ex.sortOrder,
            'sets': [
              for (final s in ex.sets)
                {
                  'id': s.id,
                  'workoutExerciseId': s.workoutExerciseId,
                  'sortOrder': s.sortOrder,
                  'setType': s.setType.dbValue,
                  'weightGrams': s.weightGrams,
                  'effectiveLoadGrams': (() {
                    final calc = ExerciseCalculationEngine.calculateSet(
                      profile: ex.calculationProfile,
                      set: s,
                      bodyweightGrams: d.workout.bodyweightGramsSnapshot,
                      loadInputMode: ex.loadInputMode,
                      excludeWarmupsFromWorking: false,
                    );
                    return calc.estimatedEffectiveLoadGrams ??
                        calc.externalLoadGrams;
                  })(),
                  'reps': s.reps,
                  'durationSeconds': s.durationSeconds,
                  'distanceMm': s.distanceMm,
                  'isCompleted': s.isCompleted,
                  'completedAtMs': s.completedAtMs,
                },
            ],
          },
      ],
    };
  }

  static Map<String, dynamic> serializeFoodEntry(FoodEntryEntity e) => {
    'id': e.id,
    'loggedDateKey': e.loggedDateKey,
    'loggedAtMs': e.loggedAtMs,
    'mealCategory': e.mealCategory.dbValue,
    'foodId': e.foodId,
    'foodName': e.foodName,
    'quantity': e.quantity,
    'unit': e.unit.dbValue,
    'estimatedGrams': e.estimatedGrams,
    'caloriesKcal': e.caloriesKcal,
    'proteinGrams': e.proteinGrams,
    'carbsGrams': e.carbsGrams,
    'fatGrams': e.fatGrams,
    'fiberGrams': e.fiberGrams,
    'source': e.source.dbValue,
    'isEstimated': e.isEstimated,
    'notes': e.notes,
  };

  static Map<String, dynamic> serializeProfile(UserProfileEntity p) => {
    'displayName': p.displayName,
    'gender': p.gender.dbValue,
    'dobMs': p.dobMs,
    'heightMm': p.heightMm,
    'currentWeightGrams': p.currentWeightGrams,
    'targetWeightGrams': p.targetWeightGrams,
    'weeklyWorkoutGoal': p.weeklyWorkoutGoal,
  };

  static Map<String, dynamic> serializeNutritionTargets(
    NutritionTargetsEntity t,
  ) => {
    'caloriesKcal': t.caloriesKcal,
    'proteinGrams': t.proteinGrams,
    'carbsGrams': t.carbsGrams,
    'fatGrams': t.fatGrams,
    'fiberGrams': t.fiberGrams,
  };
}
