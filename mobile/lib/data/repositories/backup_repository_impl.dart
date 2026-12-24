import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/exercise_calculation_engine.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class BackupRepositoryImpl implements BackupRepository {
  BackupRepositoryImpl(
    this._db,
    this._prRepository,
    this._analyticsService, {
    this._documentsPath,
  });

  final AppDatabase _db;
  final PersonalRecordRepository _prRepository;
  final AnalyticsService _analyticsService;
  final Future<String> Function()? _documentsPath;
  static const int currentBackupVersion = 1;
  static const _uuid = Uuid();

  @override
  Future<String> exportFullJsonBackup() async {
    final profiles = await _db.select(_db.userProfiles).get();
    final settings = await _db.select(_db.userSettings).get();
    final muscleGroups = await _db.select(_db.muscleGroups).get();
    final exercises = await _db.select(_db.exercises).get();
    final exerciseMuscles = await _db.select(_db.exerciseMuscles).get();
    final exerciseMedia = await _db.select(_db.exerciseMedia).get();
    final exerciseNotes = await _db.select(_db.exerciseNotes).get();
    final routineFolders = await _db.select(_db.routineFolders).get();
    final workoutSplits = await _db.select(_db.workoutSplits).get();
    final routines = await _db.select(_db.routines).get();
    final routineExercises = await _db.select(_db.routineExercises).get();
    final routineSets = await _db.select(_db.routineSets).get();
    final workouts = await _db.select(_db.workouts).get();
    final workoutExercises = await _db.select(_db.workoutExercises).get();
    final workoutSets = await _db.select(_db.workoutSets).get();
    final personalRecords = await _db.select(_db.personalRecords).get();
    final measurements = await _db.select(_db.bodyMeasurements).get();
    final progressPhotos = await _db.select(_db.progressPhotos).get();
    final activityLogs = await _db.select(_db.activityLogs).get();
    final workoutTags = await _db.select(_db.workoutTags).get();
    final workoutTagLinks = await _db.select(_db.workoutTagLinks).get();
    final nutritionTargets = await _db.select(_db.nutritionTargets).get();
    final customFoods = await _db.select(_db.customFoods).get();
    final foodEntries = await _db.select(_db.foodEntries).get();

    final exportedAtMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final counts = <String, int>{
      'userProfiles': profiles.length,
      'userSettings': settings.length,
      'exercises': exercises.length,
      'routines': routines.length,
      'workouts': workouts.length,
      'workoutSets': workoutSets.length,
      'personalRecords': personalRecords.length,
      'activityLogs': activityLogs.length,
      'bodyMeasurements': measurements.length,
      'progressPhotos': progressPhotos.length,
    };

    await _db
        .into(_db.backupMetadata)
        .insert(
          BackupMetadataCompanion.insert(
            id: _uuid.v4(),
            backupVersion: currentBackupVersion,
            exportedAtMs: exportedAtMs,
            sourcePlatform: const Value('android'),
            recordCountsJson: Value(jsonEncode(counts)),
            notes: const Value('Full IRONLOG JSON backup'),
          ),
        );

    final payload = {
      'backupVersion': currentBackupVersion,
      'app': 'IRONLOG',
      'exportedAtMs': exportedAtMs,
      'photoPackagingStrategy': 'Progress photo metadata stores safe relative filenames; binary images remain in private app documents/progress_photos.',
      'data': {
        'userProfiles': profiles.map((r) => r.toJson()).toList(),
        'userSettings': settings.map((r) => r.toJson()).toList(),
        'muscleGroups': muscleGroups.map((r) => r.toJson()).toList(),
        'exercises': exercises.map((r) => r.toJson()).toList(),
        'exerciseMuscles': exerciseMuscles.map((r) => r.toJson()).toList(),
        'exerciseMedia': exerciseMedia.map((r) => r.toJson()).toList(),
        'exerciseNotes': exerciseNotes.map((r) => r.toJson()).toList(),
        'routineFolders': routineFolders.map((r) => r.toJson()).toList(),
        'workoutSplits': workoutSplits.map((r) => r.toJson()).toList(),
        'routines': routines.map((r) => r.toJson()).toList(),
        'routineExercises': routineExercises.map((r) => r.toJson()).toList(),
        'routineSets': routineSets.map((r) => r.toJson()).toList(),
        'workouts': workouts.map((r) => r.toJson()).toList(),
        'workoutExercises': workoutExercises.map((r) => r.toJson()).toList(),
        'workoutSets': workoutSets.map((r) => r.toJson()).toList(),
        'personalRecords': personalRecords.map((r) => r.toJson()).toList(),
        'bodyMeasurements': measurements.map((r) => r.toJson()).toList(),
        'progressPhotos': progressPhotos
            .map(
              (r) => {
                ...r.toJson(),
                // Never expose absolute local OS paths across devices; keep basename only.
                'fileName': p.basename(r.filePath),
              },
            )
            .toList(),
        'workoutPhaseActivities': (await _db.select(_db.workoutPhaseActivities).get()).map((r) => r.toJson()).toList(),
        'activityLogs': activityLogs.map((r) => r.toJson()).toList(),
        'workoutTags': workoutTags.map((r) => r.toJson()).toList(),
        'workoutTagLinks': workoutTagLinks.map((r) => r.toJson()).toList(),
        'nutritionTargets': nutritionTargets.map((r) => r.toJson()).toList(),
        'customFoods': customFoods.map((r) => r.toJson()).toList(),
        'foodEntries': foodEntries.map((r) => r.toJson()).toList(),
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  @override
  Future<BackupImportResult> importFullJsonBackup(
    String jsonContent, {
    required bool confirmedOverwrite,
  }) async {
    if (!confirmedOverwrite) {
      throw const BackupFailure(
        'Restore requires explicit confirmation before overwriting local data.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } catch (e) {
      throw BackupFailure('Corrupted JSON backup file: $e', cause: e);
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupFailure(
        'Invalid backup structure: root must be a JSON object.',
      );
    }

    final version = decoded['backupVersion'];
    if (version is! int || version != currentBackupVersion) {
      throw BackupFailure(
        'Unsupported backup version: $version (expected $currentBackupVersion).',
      );
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const BackupFailure('Backup is missing the "data" section.');
    }

    List<Map<String, dynamic>> readList(String key, {bool required = true}) {
      final raw = data[key];
      if (raw == null) {
        if (required) {
          throw BackupFailure('Backup is missing required section "$key".');
        }
        return const [];
      }
      if (raw is! List) {
        throw BackupFailure('Backup section "$key" must be a JSON array.');
      }
      return raw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw BackupFailure('Invalid row entry inside "$key".');
        }
        return item;
      }).toList();
    }

    void assertUniqueIds(List<Map<String, dynamic>> rows, String section) {
      final seen = <String>{};
      for (final row in rows) {
        final id = row['id'];
        if (id is! String || id.trim().isEmpty) {
          throw BackupFailure('Missing string id in "$section".');
        }
        if (!seen.add(id)) {
          throw BackupFailure('Duplicate UUID "$id" detected in "$section".');
        }
      }
    }

    final profiles = readList('userProfiles');
    final settings = readList('userSettings');
    final muscleGroups = readList('muscleGroups');
    final exercises = readList('exercises');
    final exerciseMuscles = readList('exerciseMuscles', required: false);
    final exerciseMedia = readList('exerciseMedia', required: false);
    final exerciseNotes = readList('exerciseNotes', required: false);
    final routineFolders = readList('routineFolders', required: false);
    final workoutSplits = readList('workoutSplits', required: false);
    final routines = readList('routines');
    final routineExercises = readList('routineExercises', required: false);
    final routineSets = readList('routineSets', required: false);
    final workouts = readList('workouts');
    final workoutExercises = readList('workoutExercises', required: false);
    final workoutSets = readList('workoutSets', required: false);
    final measurements = readList('bodyMeasurements', required: false);
    final progressPhotos = readList('progressPhotos', required: false);
    final phaseActivities = readList('workoutPhaseActivities', required: false);
    final activityLogs = readList('activityLogs', required: false);
    final workoutTags = readList('workoutTags', required: false);
    final workoutTagLinks = readList('workoutTagLinks', required: false);
    final nutritionTargets = readList('nutritionTargets', required: false);
    final customFoods = readList('customFoods', required: false);
    final foodEntries = readList('foodEntries', required: false);

    assertUniqueIds(profiles, 'userProfiles');
    assertUniqueIds(settings, 'userSettings');
    assertUniqueIds(muscleGroups, 'muscleGroups');
    assertUniqueIds(exercises, 'exercises');
    assertUniqueIds(exerciseMedia, 'exerciseMedia');
    assertUniqueIds(exerciseNotes, 'exerciseNotes');
    assertUniqueIds(routineFolders, 'routineFolders');
    assertUniqueIds(workoutSplits, 'workoutSplits');
    assertUniqueIds(routines, 'routines');
    assertUniqueIds(routineExercises, 'routineExercises');
    assertUniqueIds(routineSets, 'routineSets');
    assertUniqueIds(workouts, 'workouts');
    assertUniqueIds(workoutExercises, 'workoutExercises');
    assertUniqueIds(workoutSets, 'workoutSets');
    assertUniqueIds(measurements, 'bodyMeasurements');
    assertUniqueIds(progressPhotos, 'progressPhotos');
    assertUniqueIds(activityLogs, 'activityLogs');
    assertUniqueIds(workoutTags, 'workoutTags');

    // Referential integrity validation prior to modifying DB.
    final mgIds = muscleGroups.map((r) => r['id'] as String).toSet();
    final exIds = exercises.map((r) => r['id'] as String).toSet();
    final folderIds = routineFolders.map((r) => r['id'] as String).toSet();
    final routineIds = routines.map((r) => r['id'] as String).toSet();
    final reIds = routineExercises.map((r) => r['id'] as String).toSet();
    final workoutIds = workouts.map((r) => r['id'] as String).toSet();
    final weIds = workoutExercises.map((r) => r['id'] as String).toSet();
    final measurementIds = measurements.map((r) => r['id'] as String).toSet();
    final tagIds = workoutTags.map((r) => r['id'] as String).toSet();

    for (final ex in exercises) {
      if (!mgIds.contains(ex['primaryMuscleId'])) {
        throw BackupFailure(
          'Broken exercise muscle reference on exercise "${ex['id']}".',
        );
      }
    }
    for (final media in exerciseMedia) {
      if (!exIds.contains(media['exerciseId'])) {
        throw BackupFailure(
          'Broken exercise media reference on "${media['id']}".',
        );
      }
    }
    for (final r in routines) {
      final fid = r['folderId'];
      if (fid != null && !folderIds.contains(fid)) {
        throw BackupFailure('Broken routine folder reference on "${r['id']}".');
      }
    }
    for (final re in routineExercises) {
      if (!routineIds.contains(re['routineId']) ||
          !exIds.contains(re['exerciseId'])) {
        throw BackupFailure(
          'Broken routine exercise reference on "${re['id']}".',
        );
      }
    }
    for (final rs in routineSets) {
      if (!reIds.contains(rs['routineExerciseId'])) {
        throw BackupFailure('Broken routine set reference on "${rs['id']}".');
      }
    }
    for (final we in workoutExercises) {
      if (!workoutIds.contains(we['workoutId']) ||
          !exIds.contains(we['exerciseId'])) {
        throw BackupFailure(
          'Broken workout exercise reference on "${we['id']}".',
        );
      }
    }
    for (final ws in workoutSets) {
      if (!weIds.contains(ws['workoutExerciseId'])) {
        throw BackupFailure('Broken workout set reference on "${ws['id']}".');
      }
    }
    for (final link in workoutTagLinks) {
      if (!workoutIds.contains(link['workoutId']) ||
          !tagIds.contains(link['tagId'])) {
        throw const BackupFailure('Broken workout tag link reference.');
      }
    }

    try {
      final photosPath = progressPhotos.isEmpty
          ? ''
          : p.join(
              _documentsPath != null
                  ? await _documentsPath()
                  : (await getApplicationDocumentsDirectory()).path,
              'progress_photos',
            );
      await _db.transaction(() async {
        // Delete in dependency-safe child-to-parent order.
        await _db.delete(_db.workoutTagLinks).go();
        await _db.delete(_db.workoutTags).go();
        await _db.delete(_db.workoutEvents).go();
        await _db.delete(_db.personalRecords).go();
        await _db.delete(_db.workoutSets).go();
        await _db.delete(_db.workoutExercises).go();
        await _db.delete(_db.workouts).go();
        await _db.delete(_db.activityLogs).go();
        await _db.delete(_db.routineSets).go();
        await _db.delete(_db.routineExercises).go();
        await _db.delete(_db.routines).go();
        await _db.delete(_db.workoutSplits).go();
        await _db.delete(_db.routineFolders).go();
        await _db.delete(_db.progressPhotos).go();
        await _db.delete(_db.bodyMeasurements).go();
        await _db.delete(_db.exerciseNotes).go();
        await _db.delete(_db.exerciseMedia).go();
        await _db.delete(_db.exerciseMuscles).go();
        await _db.delete(_db.exercises).go();
        await _db.delete(_db.muscleGroups).go();
        await _db.delete(_db.userSettings).go();
        await _db.delete(_db.userProfiles).go();
        await _db.delete(_db.foodEntries).go();
        await _db.delete(_db.customFoods).go();
        await _db.delete(_db.nutritionTargets).go();

        for (final row in profiles) {
          final normalizedProfile = <String, dynamic>{
            'gender': 'male',
            'dobMs': null,
            'currentWeightGrams': null,
            ...row,
          };
          await _db
              .into(_db.userProfiles)
              .insert(UserProfile.fromJson(normalizedProfile));
        }
        for (final row in settings) {
          final normalized = <String, dynamic>{
            'includeWarmupsInPr': false,
            'restTimerEnabled': true,
            'betweenExercisesRestSeconds': 150,
            'themeVariant': 'obsidian_orange',
            'restTimerMode': 'auto',
            'bodyModel': 'male',
            'restCompletionNotification': true,
            'vibrationPattern': 'pulse',
            'prSoundKey': 'champion',
            'prSoundEnabled': true,
            'prSoundVolume': 85,
            ...row,
          };
          await _db
              .into(_db.userSettings)
              .insert(UserSetting.fromJson(normalized));
        }
        for (final row in muscleGroups) {
          await _db.into(_db.muscleGroups).insert(MuscleGroup.fromJson(row));
        }
        for (final row in exercises) {
          final normalizedExercise = <String, dynamic>{
            'resistanceMode': null,
            'bodyweightFactorBps': null,
            'resistanceRatioBps': null,
            'machineBaseWeightGrams': null,
            'isUnilateral': null,
            'supportsPerHandPair': null,
            'stabilizerMuscleIdsJson': '[]',
            ...row,
          };
          await _db
              .into(_db.exercises)
              .insert(Exercise.fromJson(normalizedExercise));
        }
        for (final row in exerciseMuscles) {
          await _db
              .into(_db.exerciseMuscles)
              .insert(ExerciseMuscle.fromJson(row));
        }
        if (exerciseMedia.isNotEmpty) {
          for (final row in exerciseMedia) {
            await _db
                .into(_db.exerciseMedia)
                .insert(ExerciseMediaData.fromJson(row));
          }
        } else {
          for (final ex in exercises) {
            final exId = ex['id'] as String;
            await _db
                .into(_db.exerciseMedia)
                .insert(
                  ExerciseMediaCompanion.insert(
                    id: 'media-$exId',
                    exerciseId: exId,
                    mediaType: 'anatomical_rig',
                    assetPath: ExerciseAnimationRegistry.rigUriForExercise(
                      exId,
                    ),
                    caption: Value('${ex['name'] ?? 'Exercise'} form guide'),
                    sortOrder: const Value(0),
                  ),
                );
          }
        }
        for (final row in exerciseNotes) {
          await _db.into(_db.exerciseNotes).insert(ExerciseNote.fromJson(row));
        }
        for (final row in routineFolders) {
          await _db
              .into(_db.routineFolders)
              .insert(RoutineFolder.fromJson(row));
        }
        for (final row in workoutSplits) {
          await _db
              .into(_db.workoutSplits)
              .insert(WorkoutSplit.fromJson(row));
        }
        for (final row in routines) {
          await _db.into(_db.routines).insert(Routine.fromJson(row));
        }
        for (final row in routineExercises) {
          await _db
              .into(_db.routineExercises)
              .insert(RoutineExercise.fromJson(row));
        }
        for (final row in routineSets) {
          await _db.into(_db.routineSets).insert(RoutineSet.fromJson(row));
        }
        for (final row in workouts) {
          final normalizedWorkout = <String, dynamic>{
            'bodyweightGramsSnapshot': null,
            'warmupMinutes': 0,
            'cooldownMinutes': 0,
            ...row,
          };
          await _db
              .into(_db.workouts)
              .insert(Workout.fromJson(normalizedWorkout));
        }
        for (final row in workoutExercises) {
          final normalizedWe = <String, dynamic>{
            'resistanceModeSnapshot': null,
            'bodyweightFactorBpsSnapshot': null,
            'resistanceRatioBpsSnapshot': null,
            'machineBaseWeightGramsSnapshot': null,
            'isUnilateralSnapshot': null,
            'loadInputMode': 'combined_total',
            ...row,
          };
          await _db
              .into(_db.workoutExercises)
              .insert(WorkoutExercise.fromJson(normalizedWe));
        }
        for (final row in workoutSets) {
          final normalizedSet = <String, dynamic>{
            'assistanceGrams': null,
            'manualEffectiveLoadGrams': null,
            ...row,
          };
          await _db
              .into(_db.workoutSets)
              .insert(WorkoutSet.fromJson(normalizedSet));
        }
        for (final row in measurements) {
          await _db
              .into(_db.bodyMeasurements)
              .insert(BodyMeasurement.fromJson(row));
        }
        for (final row in progressPhotos) {
          final safeName = p.basename(
            (row['fileName'] as String?) ??
                (row['filePath'] as String?) ??
                'photo.jpg',
          );
          final mid = row['measurementId'] as String?;
          final sanitizedRow = {
            ...row,
            'measurementId': mid != null && measurementIds.contains(mid)
                ? mid
                : null,
            // Never restore untrusted paths from backups directly into storage:
            // the name is looked up where this phone keeps its photos.
            'filePath': p.join(photosPath, safeName),
          };
          await _db
              .into(_db.progressPhotos)
              .insert(ProgressPhoto.fromJson(sanitizedRow));
        }
        for (final row in workoutTags) {
          await _db.into(_db.workoutTags).insert(WorkoutTag.fromJson(row));
        }
        for (final row in workoutTagLinks) {
          await _db
              .into(_db.workoutTagLinks)
              .insert(WorkoutTagLink.fromJson(row));
        }
        for (final row in nutritionTargets) {
          await _db
              .into(_db.nutritionTargets)
              .insert(NutritionTarget.fromJson(row));
        }
        for (final row in customFoods) {
          await _db.into(_db.customFoods).insert(CustomFood.fromJson(row));
        }
        for (final row in foodEntries) {
          await _db.into(_db.foodEntries).insert(FoodEntry.fromJson(row));
        }

        for (final row in phaseActivities) {
          await _db.into(_db.workoutPhaseActivities).insert(WorkoutPhaseActivityRow.fromJson(row));
        }
        for (final row in activityLogs) {
          await _db.into(_db.activityLogs).insert(ActivityLogRow.fromJson(row));
        }
        await _db.convertLegacyPhaseMinutes();
        await _db.seedInitialData();
        await _forgetSyncState();
        // Restoring is a decision made now, so it wins over older cloud versions.
        for (final table in const ['workouts', 'food_entries', 'body_measurements', 'user_profiles', 'user_settings', 'nutrition_targets', 'routines', 'routine_folders', 'workout_splits', 'exercise_notes', 'progress_photos', 'activity_logs']) {
          await _db.customStatement('UPDATE $table SET updated_at_ms = ?;', [DateTime.now().toUtc().millisecondsSinceEpoch]);
        }
        await _db.customStatement(
          'UPDATE exercises SET updated_at_ms = ? WHERE is_custom = 1 OR (${AppDatabase.builtInMarkedWhere});',
          [DateTime.now().toUtc().millisecondsSinceEpoch],
        );

        // Backfill any pre-v9 historical snapshots from restored data, then
        // recompute derived personal records transactionally to guarantee consistency.
        await _db.backfillHistoricalCalculationData();
        await _prRepository.recalculateAllRecords();
      });
    } on BackupFailure {
      rethrow;
    } catch (e) {
      throw BackupFailure('Failed to restore backup: $e', cause: e);
    }

    return BackupImportResult(
      backupVersion: version,
      importedRecords: {
        'exercises': exercises.length,
        'routines': routines.length,
        'workouts': workouts.length,
        'workoutSets': workoutSets.length,
        'activityLogs': activityLogs.length,
        'bodyMeasurements': measurements.length,
        'progressPhotos': progressPhotos.length,
      },
    );
  }

  @override
  Future<String> exportWorkoutsCsv() async {
    final completedWorkouts =
        await (_db.select(_db.workouts)
              ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue))
              ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs)]))
            .get();
    final weRows = await _db.select(_db.workoutExercises).get();
    final setRows = await _db.select(_db.workoutSets).get();
    final exRows = await _db.select(_db.exercises).get();
    final exById = {for (final e in exRows) e.id: e};

    final weByWorkout = <String, List<WorkoutExercise>>{};
    for (final we in weRows) {
      weByWorkout.putIfAbsent(we.workoutId, () => []).add(we);
    }
    final setsByWe = <String, List<WorkoutSet>>{};
    for (final s in setRows) {
      setsByWe.putIfAbsent(s.workoutExerciseId, () => []).add(s);
    }

    final buf = StringBuffer()
      ..writeln(
        'workout_id,name,started_utc,duration_seconds,completed_sets,volume_kg_reps,notes',
      );
    for (final w in completedWorkouts) {
      var setCount = 0;
      var volumeGramReps = 0;
      for (final we in weByWorkout[w.id] ?? const <WorkoutExercise>[]) {
        final rawSets = setsByWe[we.id] ?? const <WorkoutSet>[];
        final compEntities = rawSets
            .where((s) => s.isCompleted)
            .map(
              (s) => WorkoutSetEntity(
                id: s.id,
                workoutExerciseId: s.workoutExerciseId,
                sortOrder: s.sortOrder,
                setType: SetType.fromDb(s.setType),
                weightGrams: s.weightGrams,
                reps: s.reps,
                durationSeconds: s.durationSeconds,
                distanceMm: s.distanceMm,
                isCompleted: true,
                assistanceGrams: s.assistanceGrams,
                manualEffectiveLoadGrams: s.manualEffectiveLoadGrams,
              ),
            )
            .toList();
        setCount += compEntities.length;
        final meta = exById[we.exerciseId];
        final profile = ExerciseCalculationEngine.resolveProfile(
          exerciseId: we.exerciseId,
          exerciseName: we.exerciseNameSnapshot,
          equipment: EquipmentType.fromDb(we.equipmentSnapshot),
          exerciseType: ExerciseType.fromDb(we.exerciseTypeSnapshot),
          primaryMuscleId: we.primaryMuscleIdSnapshot,
          resistanceModeOverride:
              ResistanceCalculationMode.fromDbOrNull(we.resistanceModeSnapshot) ??
              ResistanceCalculationMode.fromDbOrNull(meta?.resistanceMode),
          bodyweightFactorOverride: we.bodyweightFactorBpsSnapshot != null
              ? we.bodyweightFactorBpsSnapshot! / 10000.0
              : (meta?.bodyweightFactorBps != null
                    ? meta!.bodyweightFactorBps! / 10000.0
                    : null),
          resistanceRatioOverride: we.resistanceRatioBpsSnapshot != null
              ? we.resistanceRatioBpsSnapshot! / 10000.0
              : (meta?.resistanceRatioBps != null
                    ? meta!.resistanceRatioBps! / 10000.0
                    : null),
          machineBaseWeightGramsOverride:
              we.machineBaseWeightGramsSnapshot ?? meta?.machineBaseWeightGrams,
          isUnilateralOverride: we.isUnilateralSnapshot ?? meta?.isUnilateral,
          supportsPerHandPairInputOverride: meta?.supportsPerHandPair,
        );
        final summary = ExerciseCalculationEngine.calculateWorkoutExercise(
          profile: profile,
          sets: compEntities,
          bodyweightGrams: w.bodyweightGramsSnapshot,
          loadInputMode: LoadInputMode.fromDb(we.loadInputMode),
          excludeWarmupsFromWorking: false,
        );
        final exType = ExerciseType.fromDb(we.exerciseTypeSnapshot);
        if (exType == ExerciseType.weightedReps ||
            profile.resistanceMode ==
                ResistanceCalculationMode.bodyweightPlusExternal) {
          volumeGramReps += summary.rawAllSetsExternalVolumeGramReps;
        }
      }

      final dt = DateTime.fromMillisecondsSinceEpoch(
        w.startedAtMs,
        isUtc: true,
      ).toIso8601String();
      final volKg = volumeGramReps / UnitConverter.gramsPerKg;
      buf.writeln(
        [
          _csv(w.id),
          _csv(w.name),
          _csv(dt),
          w.durationSeconds,
          setCount,
          volKg.toStringAsFixed(2),
          _csv(w.notes),
        ].join(','),
      );
    }
    return buf.toString();
  }

  @override
  Future<String> exportExerciseHistoryCsv() async {
    final rows = await _db.customSelect('''
      SELECT
        w.started_at_ms,
        w.name AS workout_name,
        we.exercise_name_snapshot,
        ws.sort_order,
        ws.set_type,
        ws.weight_grams,
        ws.reps,
        ws.duration_seconds,
        ws.distance_mm
      FROM workout_sets ws
      INNER JOIN workout_exercises we ON we.id = ws.workout_exercise_id
      INNER JOIN workouts w ON w.id = we.workout_id
      WHERE w.status = 'completed' AND ws.is_completed = 1
      ORDER BY w.started_at_ms DESC, we.sort_order ASC, ws.sort_order ASC;
      ''').get();

    final buf = StringBuffer()
      ..writeln(
        'date_utc,workout_name,exercise_name,set_index,set_type,weight_kg,reps,duration_seconds,distance_m',
      );
    for (final r in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toIso8601String();
      final wg = r.readNullable<int>('weight_grams');
      final dist = r.readNullable<int>('distance_mm');
      buf.writeln(
        [
          _csv(dt),
          _csv(r.read<String>('workout_name')),
          _csv(r.read<String>('exercise_name_snapshot')),
          r.read<int>('sort_order') + 1,
          _csv(r.read<String>('set_type')),
          wg == null ? '' : (wg / 1000.0).toStringAsFixed(2),
          r.readNullable<int>('reps') ?? '',
          r.readNullable<int>('duration_seconds') ?? '',
          dist == null ? '' : (dist / 1000.0).toStringAsFixed(1),
        ].join(','),
      );
    }
    return buf.toString();
  }

  @override
  Future<String> exportMeasurementsCsv() async {
    final rows = await (_db.select(
      _db.bodyMeasurements,
    )..orderBy([(t) => OrderingTerm.desc(t.measuredAtMs)])).get();
    final buf = StringBuffer()
      ..writeln(
        'date_utc,weight_kg,body_fat_pct,waist_cm,chest_cm,left_biceps_cm,right_biceps_cm,notes',
      );
    for (final m in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        m.measuredAtMs,
        isUtc: true,
      ).toIso8601String();
      buf.writeln(
        [
          _csv(dt),
          m.bodyWeightGrams == null
              ? ''
              : (m.bodyWeightGrams! / 1000.0).toStringAsFixed(2),
          m.bodyFatBasisPoints == null
              ? ''
              : (m.bodyFatBasisPoints! / 100.0).toStringAsFixed(2),
          m.waistMm == null ? '' : (m.waistMm! / 10.0).toStringAsFixed(1),
          m.chestMm == null ? '' : (m.chestMm! / 10.0).toStringAsFixed(1),
          m.leftBicepsMm == null
              ? ''
              : (m.leftBicepsMm! / 10.0).toStringAsFixed(1),
          m.rightBicepsMm == null
              ? ''
              : (m.rightBicepsMm! / 10.0).toStringAsFixed(1),
          _csv(m.notes),
        ].join(','),
      );
    }
    return buf.toString();
  }

  @override
  Future<String> exportActivitiesCsv() async {
    final buf = StringBuffer()
      ..writeln(
        'activity_id,kind,activity,name,date,start_time,duration_seconds,distance_km,avg_pace_seconds_per_km,'
        'avg_speed_kmh,elevation_gain_m,pool_length_m,laps,steps,cadence_per_minute,calories_kcal,'
        'avg_heart_rate_bpm,max_heart_rate_bpm,notes',
      );
    final rows = await (_db.select(_db.activityLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.startedAtMs), (t) => OrderingTerm.asc(t.id)]))
        .get();
    for (final row in rows) {
      final a = ActivityRepositoryImpl.entityOf(row);
      // The day and time as the user knows them; the time is empty when none was entered.
      final at = a.startedLocal.toIso8601String();
      final isRated = a.type.profile.rates.isNotEmpty;
      buf.writeln(
        [
          _csv(a.id),
          _csv(a.kind.dbValue),
          _csv(row.activityType),
          _csv(a.name),
          at.substring(0, 10),
          a.hasStartTime ? at.substring(11, 16) : '',
          a.durationSeconds,
          a.distanceMeters == null ? '' : (a.distanceMeters! / 1000.0).toStringAsFixed(3),
          if (isRated) a.paceSecondsPerKm ?? '' else '',
          if (isRated) a.speedKmh?.toStringAsFixed(2) ?? '' else '',
          a.elevationGainMm == null ? '' : (a.elevationGainMm! / 1000.0).toStringAsFixed(1),
          a.poolLengthMm == null ? '' : (a.poolLengthMm! / 1000.0).toStringAsFixed(2),
          a.laps ?? '',
          a.steps ?? '',
          a.cadencePerMinute ?? '',
          a.caloriesKcal ?? '',
          a.avgHeartRateBpm ?? '',
          a.maxHeartRateBpm ?? '',
          _csv(a.notes),
        ].join(','),
      );
    }
    return buf.toString();
  }

  @override
  Future<String> exportMonthlyReportCsv({
    required int year,
    required int month,
  }) async {
    final report = await _analyticsService.getMonthlyReport(
      year: year,
      month: month,
    );
    final activities = (await _db.select(_db.activityLogs).get())
        .map(ActivityRepositoryImpl.entityOf)
        .where((a) => a.day.year == year && a.day.month == month)
        .toList();
    final buf = StringBuffer()
      ..writeln('metric,value')
      ..writeln('year,${report.year}')
      ..writeln('month,${report.month}')
      ..writeln('workouts_completed,${report.workoutsCompleted}')
      ..writeln('total_duration_seconds,${report.totalDurationSeconds}')
      ..writeln(
        'total_volume_kg_reps,${(report.totalVolumeGramReps / 1000.0).toStringAsFixed(2)}',
      )
      ..writeln('completed_sets,${report.completedSets}')
      ..writeln('personal_records,${report.prCount}');
    for (final mg in report.muscleDistribution) {
      buf.writeln('muscle_${_csv(mg.muscleName)},${mg.setCount} sets');
    }
    for (final kind in ActivityKind.values) {
      final totals = ActivityTotals.of(activities.where((a) => a.kind == kind));
      buf
        ..writeln('${kind.dbValue}_activities,${totals.count}')
        ..writeln('${kind.dbValue}_duration_seconds,${totals.durationSeconds}')
        ..writeln('${kind.dbValue}_distance_km,${(totals.distanceMeters / 1000.0).toStringAsFixed(2)}');
    }
    return buf.toString();
  }

  /// The tables no longer match what was synced: compare them with the cloud afresh
  /// instead of reading replaced or emptied tables as deletions.
  Future<void> _forgetSyncState() async {
    await _db.delete(_db.syncQueue).go();
    await _db.customStatement('DELETE FROM sync_shadow;');
    await _db.customStatement('DELETE FROM deleted_tombstones;');
  }

  /// Empties this phone only. The cloud copy stays and returns with the next sign-in.
  @override
  Future<void> clearAllData() async {
    await _db.transaction(() async {
      await _forgetSyncState();
      await _db.resetBuiltInMarks();
      await _db.delete(_db.activityLogs).go();
      await _db.delete(_db.personalRecords).go();
      await _db.delete(_db.workoutEvents).go();
      await _db.delete(_db.workoutTagLinks).go();
      await _db.delete(_db.progressPhotos).go();
      await _db.delete(_db.bodyMeasurements).go();
      await _db.delete(_db.workoutSets).go();
      await _db.delete(_db.workoutExercises).go();
      await _db.delete(_db.workouts).go();
      await _db.delete(_db.routineSets).go();
      await _db.delete(_db.routineExercises).go();
      await _db.delete(_db.routines).go();
      await _db.delete(_db.workoutSplits).go();
      await _db.delete(_db.routineFolders).go();
      await _db.delete(_db.exerciseNotes).go();
      await _db.delete(_db.backupMetadata).go();
      await _db.delete(_db.foodEntries).go();
      await _db.delete(_db.customFoods).go();
      await _db.update(_db.nutritionTargets).write(
        NutritionTargetsCompanion(
          caloriesKcal: const Value(2200),
          proteinGrams: const Value(140.0),
          carbsGrams: const Value(240.0),
          fatGrams: const Value(70.0),
          fiberGrams: const Value(30.0),
          nutritionApiBaseUrl: const Value(null),
          updatedAtMs: const Value(0),
        ),
      );

      final customExercises = await (_db.select(
        _db.exercises,
      )..where((t) => t.isCustom.equals(true))).get();
      final customIds = customExercises.map((e) => e.id).toList();
      if (customIds.isNotEmpty) {
        await (_db.delete(
          _db.exerciseMuscles,
        )..where((t) => t.exerciseId.isIn(customIds))).go();
        await (_db.delete(
          _db.exerciseMedia,
        )..where((t) => t.exerciseId.isIn(customIds))).go();
        await (_db.delete(
          _db.exercises,
        )..where((t) => t.id.isIn(customIds))).go();
      }

      await (_db.update(
        _db.userProfiles,
      )..where((t) => t.id.equals(AppDatabase.defaultProfileId))).write(
        UserProfilesCompanion(
          displayName: const Value('Athlete'),
          gender: const Value('male'),
          dobMs: const Value(null),
          heightMm: const Value(null),
          currentWeightGrams: const Value(null),
          targetWeightGrams: const Value(null),
          weeklyWorkoutGoal: const Value(4),
          onboardingCompleted: const Value(true),
          updatedAtMs: const Value(0),
        ),
      );
      await (_db.update(
        _db.userSettings,
      )..where((t) => t.id.equals(AppDatabase.defaultSettingsId))).write(
        UserSettingsCompanion(
          themeMode: const Value('dark'),
          themeVariant: const Value('obsidian_orange'),
          weightUnit: const Value('kg'),
          distanceUnit: const Value('km'),
          measurementUnit: const Value('cm'),
          weekStartDay: const Value(7),
          defaultRestSeconds: const Value(90),
          betweenExercisesRestSeconds: const Value(150),
          timerSoundEnabled: const Value(true),
          timerSoundKey: const Value('cling'),
          timerVolume: const Value(85),
          showRpe: const Value(false),
          previousValueMode: const Value('all_routines'),
          keepScreenAwake: const Value(true),
          smartSupersetScrolling: const Value(true),
          hapticFeedback: const Value(true),
          prNotifications: const Value(true),
          prSoundKey: const Value('champion'),
          prSoundEnabled: const Value(true),
          prSoundVolume: const Value(85),
          includeWarmupsInPr: const Value(false),
          restTimerEnabled: const Value(true),
          restTimerMode: const Value('auto'),
          bodyModel: const Value('male'),
          restCompletionNotification: const Value(true),
          vibrationPattern: const Value('pulse'),
          activeSplitId: const Value(null),
          activeSplitFolderId: const Value(null),
          updatedAtMs: const Value(0),
        ),
      );
    });
  }

  String _csv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
