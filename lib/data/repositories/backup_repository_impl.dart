import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/repositories/repositories.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

class BackupRepositoryImpl implements BackupRepository {
  BackupRepositoryImpl(this._db, this._prRepository, this._analyticsService);

  final AppDatabase _db;
  final PersonalRecordRepository _prRepository;
  final AnalyticsService _analyticsService;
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
    final routines = await _db.select(_db.routines).get();
    final routineExercises = await _db.select(_db.routineExercises).get();
    final routineSets = await _db.select(_db.routineSets).get();
    final workouts = await _db.select(_db.workouts).get();
    final workoutExercises = await _db.select(_db.workoutExercises).get();
    final workoutSets = await _db.select(_db.workoutSets).get();
    final personalRecords = await _db.select(_db.personalRecords).get();
    final measurements = await _db.select(_db.bodyMeasurements).get();
    final progressPhotos = await _db.select(_db.progressPhotos).get();
    final workoutTags = await _db.select(_db.workoutTags).get();
    final workoutTagLinks = await _db.select(_db.workoutTagLinks).get();

    final exportedAtMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final counts = <String, int>{
      'userProfiles': profiles.length,
      'userSettings': settings.length,
      'exercises': exercises.length,
      'routines': routines.length,
      'workouts': workouts.length,
      'workoutSets': workoutSets.length,
      'personalRecords': personalRecords.length,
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
        'workoutTags': workoutTags.map((r) => r.toJson()).toList(),
        'workoutTagLinks': workoutTagLinks.map((r) => r.toJson()).toList(),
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
    final routines = readList('routines');
    final routineExercises = readList('routineExercises', required: false);
    final routineSets = readList('routineSets', required: false);
    final workouts = readList('workouts');
    final workoutExercises = readList('workoutExercises', required: false);
    final workoutSets = readList('workoutSets', required: false);
    final measurements = readList('bodyMeasurements', required: false);
    final progressPhotos = readList('progressPhotos', required: false);
    final workoutTags = readList('workoutTags', required: false);
    final workoutTagLinks = readList('workoutTagLinks', required: false);

    assertUniqueIds(profiles, 'userProfiles');
    assertUniqueIds(settings, 'userSettings');
    assertUniqueIds(muscleGroups, 'muscleGroups');
    assertUniqueIds(exercises, 'exercises');
    assertUniqueIds(exerciseMedia, 'exerciseMedia');
    assertUniqueIds(exerciseNotes, 'exerciseNotes');
    assertUniqueIds(routineFolders, 'routineFolders');
    assertUniqueIds(routines, 'routines');
    assertUniqueIds(routineExercises, 'routineExercises');
    assertUniqueIds(routineSets, 'routineSets');
    assertUniqueIds(workouts, 'workouts');
    assertUniqueIds(workoutExercises, 'workoutExercises');
    assertUniqueIds(workoutSets, 'workoutSets');
    assertUniqueIds(measurements, 'bodyMeasurements');
    assertUniqueIds(progressPhotos, 'progressPhotos');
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
      await _db.transaction(() async {
        // Delete in dependency-safe child-to-parent order.
        await _db.delete(_db.workoutTagLinks).go();
        await _db.delete(_db.workoutTags).go();
        await _db.delete(_db.workoutEvents).go();
        await _db.delete(_db.personalRecords).go();
        await _db.delete(_db.workoutSets).go();
        await _db.delete(_db.workoutExercises).go();
        await _db.delete(_db.workouts).go();
        await _db.delete(_db.routineSets).go();
        await _db.delete(_db.routineExercises).go();
        await _db.delete(_db.routines).go();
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

        for (final row in profiles) {
          await _db.into(_db.userProfiles).insert(UserProfile.fromJson(row));
        }
        for (final row in settings) {
          final normalized = <String, dynamic>{
            'includeWarmupsInPr': false,
            'restTimerEnabled': true,
            'themeVariant': 'obsidian_orange',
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
          await _db.into(_db.exercises).insert(Exercise.fromJson(row));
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
          await _db.into(_db.workouts).insert(Workout.fromJson(row));
        }
        for (final row in workoutExercises) {
          await _db
              .into(_db.workoutExercises)
              .insert(WorkoutExercise.fromJson(row));
        }
        for (final row in workoutSets) {
          await _db.into(_db.workoutSets).insert(WorkoutSet.fromJson(row));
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
            // Never restore untrusted paths from backups directly into storage.
            'filePath': 'progress_photos/$safeName',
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

        // Recompute derived personal records transactionally to guarantee consistency.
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
        'bodyMeasurements': measurements.length,
        'progressPhotos': progressPhotos.length,
      },
    );
  }

  @override
  Future<String> exportWorkoutsCsv() async {
    final rows = await _db.customSelect('''
      SELECT
        w.id,
        w.name,
        w.started_at_ms,
        w.duration_seconds,
        w.notes,
        COUNT(ws.id) AS set_count,
        COALESCE(SUM(CASE WHEN we.exercise_type_snapshot = 'weighted_reps' AND ws.is_completed = 1
          THEN COALESCE(ws.weight_grams, 0) * COALESCE(ws.reps, 0) ELSE 0 END), 0) AS volume_gram_reps
      FROM workouts w
      LEFT JOIN workout_exercises we ON we.workout_id = w.id
      LEFT JOIN workout_sets ws ON ws.workout_exercise_id = we.id AND ws.is_completed = 1
      WHERE w.status = 'completed'
      GROUP BY w.id
      ORDER BY w.started_at_ms DESC;
      ''').get();

    final buf = StringBuffer()
      ..writeln(
        'workout_id,name,started_utc,duration_seconds,completed_sets,volume_kg_reps,notes',
      );
    for (final r in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toIso8601String();
      final volKg = r.read<int>('volume_gram_reps') / UnitConverter.gramsPerKg;
      buf.writeln(
        [
          _csv(r.read<String>('id')),
          _csv(r.read<String>('name')),
          _csv(dt),
          r.read<int>('duration_seconds'),
          r.read<int>('set_count'),
          volKg.toStringAsFixed(2),
          _csv(r.read<String>('notes')),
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
        ws.distance_mm,
        ws.rpe_tenths
      FROM workout_sets ws
      INNER JOIN workout_exercises we ON we.id = ws.workout_exercise_id
      INNER JOIN workouts w ON w.id = we.workout_id
      WHERE w.status = 'completed' AND ws.is_completed = 1
      ORDER BY w.started_at_ms DESC, we.sort_order ASC, ws.sort_order ASC;
      ''').get();

    final buf = StringBuffer()
      ..writeln(
        'date_utc,workout_name,exercise_name,set_index,set_type,weight_kg,reps,duration_seconds,distance_m,rpe',
      );
    for (final r in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        r.read<int>('started_at_ms'),
        isUtc: true,
      ).toIso8601String();
      final wg = r.readNullable<int>('weight_grams');
      final dist = r.readNullable<int>('distance_mm');
      final rpe = r.readNullable<int>('rpe_tenths');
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
          rpe == null ? '' : (rpe / 10.0).toStringAsFixed(1),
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
  Future<String> exportMonthlyReportCsv({
    required int year,
    required int month,
  }) async {
    final report = await _analyticsService.getMonthlyReport(
      year: year,
      month: month,
    );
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
    return buf.toString();
  }

  String _csv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
