import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';

/// Offline-first outbox writer that coalesces mutations into SQLite `sync_queue`
/// transactionally and emits event notifications for immediate background sync.
class SyncOutboxWriter {
  const SyncOutboxWriter(this._db);

  final AppDatabase _db;

  static final StreamController<String> _mutationController =
      StreamController<String>.broadcast();

  static Stream<String> get mutationStream => _mutationController.stream;

  static void notifyMutation(String entityKey) {
    if (!_mutationController.isClosed) {
      _mutationController.add(entityKey);
    }
  }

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
    String? ownerUserId,
  }) async {
    await _enqueue(
      entityType: entityType,
      entityId: entityId,
      operation: 'delete',
      payload: payload,
      recordUpdatedAtMs: recordUpdatedAtMs,
      mappedUserIdOverride: ownerUserId,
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
      if (session != null && session.userId.isNotEmpty) {
        ownerUserId = session.userId;
      } else {
        // Signed out: the data on this device still belongs to the last account
        // that used it. Queue (and tombstone) the change for that account so it
        // is pushed when they sign back in, instead of being lost or later
        // undone by the next login's pull. Never-signed-in devices are covered
        // by the full baseline upload on first login.
        final lastOwner = await _db.getLastActiveUserId();
        if (lastOwner == null || lastOwner.isEmpty) return;
        ownerUserId = lastOwner;
      }
    }
    var now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final key = '$entityType::$entityId';
    // createdAtMs doubles as the row's version: it must strictly increase on
    // every re-queue so an acknowledgement for an older send (an edit made while
    // that push was in flight) can never delete the newer change.
    final existing = await (_db.select(_db.syncQueue)..where((t) => t.id.equals(key))).getSingleOrNull();
    if (existing != null && existing.createdAtMs >= now) now = existing.createdAtMs + 1;
    if (operation == 'delete') {
      await _db.recordDeletedTombstone(
        entityType: entityType,
        entityId: entityId,
        userId: ownerUserId,
        deletedAtMs: recordUpdatedAtMs ?? now,
      );
    } else {
      // The record exists again: an earlier deletion no longer applies.
      await _db.customStatement(
        'DELETE FROM deleted_tombstones WHERE id = ? AND deleted_at_ms < ?;',
        [key, recordUpdatedAtMs ?? now],
      );
    }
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
    notifyMutation(key);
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

  static const Map<String, String> _muscleSlugById = {
    '00000000-0000-4000-8000-000000000001': 'chest',
    '00000000-0000-4000-8000-000000000002': 'back',
    '00000000-0000-4000-8000-000000000003': 'shoulders',
    '00000000-0000-4000-8000-000000000004': 'biceps',
    '00000000-0000-4000-8000-000000000005': 'triceps',
    '00000000-0000-4000-8000-000000000006': 'forearms',
    '00000000-0000-4000-8000-000000000007': 'quadriceps',
    '00000000-0000-4000-8000-000000000008': 'hamstrings',
    '00000000-0000-4000-8000-000000000009': 'glutes',
    '00000000-0000-4000-8000-000000000010': 'calves',
    '00000000-0000-4000-8000-000000000011': 'core',
    '00000000-0000-4000-8000-000000000012': 'cardio',
  };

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
      'warmupMinutes': d.workout.warmupMinutes,
      'cooldownMinutes': d.workout.cooldownMinutes,
      for (final (name, activities) in [
        ('warmupActivities', d.warmupActivities),
        ('cooldownActivities', d.cooldownActivities),
      ])
        name: [
          for (final a in activities)
            {
              'id': a.id,
              'name': a.name,
              'durationSeconds': a.durationSeconds,
              'distanceMm': a.distanceMeters == null ? null : a.distanceMeters! * 1000,
              'notes': a.notes,
              'sortOrder': a.sortOrder,
            },
        ],
      'tagIds': d.tagIds,
      'bodyweightGramsSnapshot': d.workout.bodyweightGramsSnapshot,
      'localDateKey': localDateKey,
      'routineId': d.workout.routineId,
      'createdAtMs': d.workout.createdAtMs,
      'exercises': [
        for (final ex in d.exercises)
          {
            'id': ex.id,
            'exerciseId': ex.exerciseId,
            'exerciseName': ex.exerciseName,
            'exerciseType': ex.exerciseType.dbValue,
            'equipment': ex.equipment.dbValue,
            'primaryMuscleId': ex.primaryMuscleId,
            'primaryMuscleSlug':
                ex.primaryMuscleSlug ?? _muscleSlugById[ex.primaryMuscleId],
            'secondaryMuscleIds': ex.secondaryMuscleIds,
            'secondaryMuscleSlugs': [
              for (final sid in ex.secondaryMuscleIds)
                if (_muscleSlugById.containsKey(sid)) _muscleSlugById[sid]!,
            ],
            'sortOrder': ex.sortOrder,
            'restSeconds': ex.restSeconds,
            'notes': ex.notes,
            'supersetGroupId': ex.supersetGroupId,
            'supersetOrder': ex.supersetOrder,
            'loadInputMode': ex.loadInputMode.dbValue,
            // How this workout was calculated, so history reads the same elsewhere.
            'calculation': {
              'resistanceMode': ex.resistanceModeSnapshot?.dbValue,
              'bodyweightFactorBps': ex.bodyweightFactorBpsSnapshot,
              'resistanceRatioBps': ex.resistanceRatioBpsSnapshot,
              'machineBaseWeightGrams': ex.machineBaseWeightGramsSnapshot,
              'isUnilateral': ex.isUnilateralSnapshot,
            },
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
                  'rpeTenths': s.rpeTenths,
                  'notes': s.notes,
                  'assistanceGrams': s.assistanceGrams,
                  'manualEffectiveLoadGrams': s.manualEffectiveLoadGrams,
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

  static Map<String, dynamic> serializeBodyMeasurement(
    BodyMeasurementEntity m,
  ) => {
    'id': m.id,
    'measuredAtMs': m.measuredAtMs,
    'bodyWeightGrams': m.bodyWeightGrams,
    'bodyFatBasisPoints': m.bodyFatBasisPoints,
    'neckMm': m.neckMm,
    'shouldersMm': m.shouldersMm,
    'chestMm': m.chestMm,
    'leftBicepsMm': m.leftBicepsMm,
    'rightBicepsMm': m.rightBicepsMm,
    'leftForearmMm': m.leftForearmMm,
    'rightForearmMm': m.rightForearmMm,
    'waistMm': m.waistMm,
    'abdomenMm': m.abdomenMm,
    'hipsMm': m.hipsMm,
    'leftThighMm': m.leftThighMm,
    'rightThighMm': m.rightThighMm,
    'leftCalfMm': m.leftCalfMm,
    'rightCalfMm': m.rightCalfMm,
    'notes': m.notes,
    'createdAtMs': m.createdAtMs,
    'updatedAtMs': m.updatedAtMs,
  };

  static Map<String, dynamic> serializeUserSettings(
    UserSettingsEntity s,
  ) => {
    'id': s.id,
    'themeMode': s.themeMode.dbValue,
    'themeVariant': s.themeVariant.dbValue,
    'weightUnit': s.weightUnit.dbValue,
    'distanceUnit': s.distanceUnit.dbValue,
    'measurementUnit': s.measurementUnit.dbValue,
    'weekStartDay': s.weekStartDay,
    'defaultRestSeconds': s.defaultRestSeconds,
    'betweenExercisesRestSeconds': s.betweenExercisesRestSeconds,
    'timerSoundEnabled': s.timerSoundEnabled,
    'timerSoundKey': s.timerSoundKey,
    'timerVolume': s.timerVolume,
    'previousValueMode': s.previousValueMode.dbValue,
    'keepScreenAwake': s.keepScreenAwake,
    'smartSupersetScrolling': s.smartSupersetScrolling,
    'hapticFeedback': s.hapticFeedback,
    'prNotifications': s.prNotifications,
    'prSoundKey': s.prSoundKey,
    'prSoundEnabled': s.prSoundEnabled,
    'prSoundVolume': s.prSoundVolume,
    'includeWarmupsInPr': s.includeWarmupsInPr,
    'restTimerEnabled': s.restTimerEnabled,
    'restTimerMode': s.restTimerMode.dbValue,
    'bodyModel': s.bodyModel.dbValue,
    'restCompletionNotification': s.restCompletionNotification,
    'vibrationPattern': s.vibrationPattern.dbValue,
    'activeSplitId': s.activeSplitId,
    'activeSplitFolderId': s.activeSplitFolderId,
    'updatedAtMs': s.updatedAtMs,
  };
}
