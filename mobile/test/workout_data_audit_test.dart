import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/backup_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/measurement_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/data/services/cloud_record_sync.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/workouts/active_workout_controller.dart';
import 'package:path/path.dart' as p;

class _SelectCounter extends QueryInterceptor {
  int selects = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return executor.runSelect(statement, args);
  }
}

/// Ids by property, so the tests do not depend on catalogue wording.
final _bench = ExerciseSeedCatalog.exercises[0].id;
final _row = ExerciseSeedCatalog.exercises[16].id;
final _dumbbellPress = ExerciseSeedCatalog.exercises
    .firstWhere((e) => e.id.endsWith('0004'))
    .id;

void main() {
  late _SelectCounter counter;
  late AppDatabase db;
  late PersonalRecordRepositoryImpl records;
  late WorkoutRepositoryImpl workouts;
  late RoutineRepositoryImpl routines;

  setUp(() {
    counter = _SelectCounter();
    db = AppDatabase(NativeDatabase.memory().interceptWith(counter));
    records = PersonalRecordRepositoryImpl(db);
    workouts = WorkoutRepositoryImpl(db, records);
    routines = RoutineRepositoryImpl(db);
  });
  tearDown(() => db.close());
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A finished workout with one exercise; every set given is ticked.
  Future<String> finished(
    String exerciseId,
    List<(int grams, int reps)> sets, {
    bool ticked = true,
    int? daysAgo,
    LoadInputMode? mode,
  }) async {
    final w = await workouts.startEmptyWorkout();
    final we = await workouts.addExerciseToWorkout(
      workoutId: w.workout.id,
      exerciseId: exerciseId,
    );
    if (mode != null) {
      await workouts.updateWorkoutExerciseLoadInputMode(we.id, mode);
    }
    for (final s in we.sets.skip(sets.length)) {
      await workouts.deleteSet(s.id);
    }
    for (final (i, s) in sets.indexed) {
      await workouts.updateSet(
        we.sets[i].copyWith(
          weightGrams: () => s.$1,
          reps: () => s.$2,
          isCompleted: ticked,
        ),
      );
    }
    if (daysAgo != null) {
      await workouts.updateWorkoutMeta(
        workoutId: w.workout.id,
        startedAtMs: DateTime.now()
            .subtract(Duration(days: daysAgo))
            .millisecondsSinceEpoch,
      );
    }
    await workouts.finishWorkout(w.workout.id);
    return w.workout.id;
  }

  Future<String> routineWith(
    String exerciseId,
    List<RoutineSetEntity> sets,
  ) async {
    final ex = await ExerciseRepositoryImpl(db).getExerciseDetail(exerciseId);
    final r = await routines.createRoutine(name: 'R');
    await routines.saveRoutineStructure(
      routineId: r.id,
      name: 'R',
      notes: '',
      exercises: [
        RoutineExerciseEntity(
          id: 're-1',
          routineId: r.id,
          exerciseId: exerciseId,
          exercise: ex.exercise,
          sortOrder: 0,
          sets: sets,
        ),
      ],
    );
    return r.id;
  }

  Future<List<PersonalRecord>> heaviest(String exerciseId) async =>
      (await db.select(db.personalRecords).get())
          .where(
            (p) =>
                p.exerciseId == exerciseId &&
                p.recordType == PersonalRecordType.heaviestWeight.dbValue,
          )
          .toList();

  group('starting', () {
    test('a double tap on start leaves one active workout', () async {
      final routineId = await routineWith(_bench, const []);
      final previous = await finished(_bench, [(50000, 5)]);
      for (final start in [
        () => workouts.startEmptyWorkout(),
        () => workouts.startRoutineWorkout(routineId),
        () => workouts.startFromPreviousWorkout(previous),
      ]) {
        Future<bool> attempt() async {
          try {
            await start();
            return true;
          } catch (_) {
            return false;
          }
        }

        final results = await Future.wait([attempt(), attempt()]);
        final active = (await db.select(db.workouts).get())
            .where((w) => w.status == 'in_progress')
            .toList();
        expect(active, hasLength(1));
        expect(results.where((r) => r), hasLength(1));
        await workouts.discardWorkout(active.single.id);
      }
    });

    test('warm-up rows do not take the first working weight', () async {
      await finished(_bench, [(100000, 5), (90000, 6)]);
      final routineId = await routineWith(_bench, const [
        RoutineSetEntity(
          id: 'a',
          routineExerciseId: 're-1',
          sortOrder: 0,
          setType: SetType.warmup,
          targetReps: 10,
        ),
        RoutineSetEntity(
          id: 'b',
          routineExerciseId: 're-1',
          sortOrder: 1,
          targetReps: 5,
        ),
        RoutineSetEntity(
          id: 'c',
          routineExerciseId: 're-1',
          sortOrder: 2,
          targetReps: 5,
        ),
      ]);
      final w = await workouts.startRoutineWorkout(routineId);
      expect(w.exercises.single.sets.map((s) => s.weightGrams), [
        null,
        100000,
        90000,
      ]);
    });

    test('PREV lines up when a warm-up is added this time', () async {
      await finished(_bench, [(100000, 5), (90000, 6)]);
      final w = await workouts.startEmptyWorkout();
      final we = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      await workouts.updateSet(we.sets[0].copyWith(setType: SetType.warmup));
      final sets = (await workouts.getWorkoutDetail(
        w.workout.id,
      )).exercises.single.sets;
      expect(sets.map((s) => s.previous?.weightGrams), [null, 100000, 90000]);
    });

    test('a session where the exercise was skipped does not hide the last real one', () async {
      await finished(_bench, [(80000, 5)], daysAgo: 7);
      await finished(_bench, [(20000, 5)], ticked: false, daysAgo: 1);

      final w = await workouts.startEmptyWorkout();
      await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      final set = (await workouts.getWorkoutDetail(
        w.workout.id,
      )).exercises.single.sets.first;
      expect(set.weightGrams, 80000, reason: 'autofill');
      expect(set.previous?.weightGrams, 80000, reason: 'PREV column');
    });
  });

  group('inside a workout', () {
    test('taking one exercise out of a pair dissolves the superset', () async {
      final w = await workouts.startEmptyWorkout();
      final a = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      final b = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _row,
      );
      await workouts.setWorkoutExerciseSuperset(
        workoutExerciseIds: [a.id, b.id],
        supersetGroupId: 'g',
      );
      await workouts.setWorkoutExerciseSuperset(
        workoutExerciseIds: [a.id],
        supersetGroupId: null,
      );
      final d = await workouts.getWorkoutDetail(w.workout.id);
      expect(d.exercises.map((e) => e.supersetGroupId), [null, null]);
    });

    test('replacing an exercise does not keep the old exercise\'s load', () async {
      await finished(_row, [(40000, 10)]);
      final w = await workouts.startEmptyWorkout();
      final a = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      await workouts.updateSetAndCascadeWeight(
        editedSet: a.sets.first,
        weightGrams: 120000,
      );
      await workouts.replaceWorkoutExercise(
        workoutExerciseId: a.id,
        newExerciseId: _row,
      );
      final sets = (await workouts.getWorkoutDetail(
        w.workout.id,
      )).exercises.single.sets;
      expect(sets.first.weightGrams, 40000);
      expect(sets.map((s) => s.weightGrams), isNot(contains(120000)));
    });

    test('per-hand dumbbell PR is celebrated live, with the summary key', () async {
      await finished(
        _dumbbellPress,
        [(20000, 8)],
        mode: LoadInputMode.perHand,
      );
      final w = await workouts.startEmptyWorkout();
      final we = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _dumbbellPress,
      );
      await workouts.updateWorkoutExerciseLoadInputMode(
        we.id,
        LoadInputMode.perHand,
      );
      await workouts.updateSet(
        we.sets.first.copyWith(weightGrams: () => 24000, reps: () => 8),
      );
      final d = await workouts.getWorkoutDetail(w.workout.id);
      final feedback = WorkoutFeedbackService();
      final result = await WorkoutInteractionCoordinator(
        workoutRepository: workouts,
        feedbackService: feedback,
        prRepository: records,
      ).toggleSetCompletion(
        detail: d,
        exercise: d.exercises.single,
        set: d.exercises.single.sets.first,
        smartSupersetScrolling: true,
        hapticEnabled: false,
        restTimerEnabled: false,
        defaultRestSeconds: 90,
      );
      expect(result.prAchieved, isNotNull);
      final stored = await workouts.finishWorkout(w.workout.id);
      final pr = stored.newRecords.firstWhere(
        (r) => r.recordType == PersonalRecordType.heaviestWeight,
      );
      expect(
        result.prAchieved!.dedupKey,
        '${w.workout.id}:$_dumbbellPress:heaviest_weight:${pr.valuePrimary}',
      );
    });
  });

  test('in auto mode, a rest time the user set on the card is used', () async {
    final w = await workouts.startEmptyWorkout();
    final we = await workouts.addExerciseToWorkout(
      workoutId: w.workout.id,
      exerciseId: _bench,
    );
    await workouts.updateWorkoutExerciseRest(we.id, 45);
    final d = await workouts.getWorkoutDetail(w.workout.id);
    await WorkoutInteractionCoordinator(
      workoutRepository: workouts,
      feedbackService: WorkoutFeedbackService(),
    ).toggleSetCompletion(
      detail: d,
      exercise: d.exercises.single,
      set: d.exercises.single.sets.first,
      smartSupersetScrolling: true,
      hapticEnabled: false,
      restTimerEnabled: true,
      defaultRestSeconds: 90,
    );
    expect(
      (await workouts.getActiveWorkout())!.workout.activeTimerDurationSeconds,
      45,
    );
  });

  test('a pause of more than a day does not count as training time', () async {
    final id = (await workouts.startEmptyWorkout()).workout.id;
    await workouts.togglePauseWorkout(id);
    // Started 30 hours and 10 minutes ago, paused after 10 minutes.
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.customStatement(
      'UPDATE workouts SET started_at_ms = ?, paused_at_ms = ? WHERE id = ?',
      [now - 30 * 3600000 - 600000, now - 30 * 3600000, id],
    );
    await workouts.togglePauseWorkout(id);
    final w = (await workouts.getActiveWorkout())!.workout;
    expect(
      w.computeElapsedSeconds(DateTime.now().millisecondsSinceEpoch),
      inInclusiveRange(600, 610),
    );
  });

  group('finishing and records', () {
    test('finishing twice keeps the first result', () async {
      final id = await finished(_bench, [(80000, 5)]);
      final before = (await workouts.getWorkoutDetail(id)).workout;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await workouts.finishWorkout(id);
      final after = (await workouts.getWorkoutDetail(id)).workout;
      expect(after.endedAtMs, before.endedAtMs);
      expect(after.updatedAtMs, before.updatedAtMs);
    });

    test('the same exercise twice in a workout keeps the better record', () async {
      final w = await workouts.startEmptyWorkout();
      for (final grams in [100000, 60000]) {
        final we = await workouts.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: _bench,
        );
        await workouts.updateSet(
          we.sets.first.copyWith(
            weightGrams: () => grams,
            reps: () => 5,
            isCompleted: true,
          ),
        );
      }
      final summary = await workouts.finishWorkout(w.workout.id);
      expect((await heaviest(_bench)).map((p) => p.valuePrimary), [100000]);
      expect(
        summary.newRecords
            .where((r) => r.recordType == PersonalRecordType.heaviestWeight)
            .map((r) => r.valuePrimary),
        [100000],
      );
    });

    test('records in a workout carry the exercise name', () async {
      final id = await finished(_bench, [(80000, 5)]);
      final detail = await workouts.getWorkoutDetail(id);
      expect(detail.personalRecords, isNotEmpty);
      expect(
        detail.personalRecords.map((r) => r.exerciseName).toSet(),
        {detail.exercises.single.exerciseName},
      );
    });

    test('counting warm-ups or not applies to workouts already done', () async {
      final w = await workouts.startEmptyWorkout();
      final we = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      await workouts.updateSet(
        we.sets[0].copyWith(
          setType: SetType.warmup,
          weightGrams: () => 100000,
          reps: () => 1,
          isCompleted: true,
        ),
      );
      await workouts.updateSet(
        we.sets[1].copyWith(
          weightGrams: () => 80000,
          reps: () => 5,
          isCompleted: true,
        ),
      );
      await workouts.finishWorkout(w.workout.id);
      Future<Iterable<int>> best() async =>
          (await heaviest(_bench)).map((p) => p.valuePrimary);
      expect(await best(), [80000]);

      final settings = SettingsRepositoryImpl(db);
      final before = await settings.getSettings();
      await settings.saveSettings(before.copyWith(includeWarmupsInPr: true));
      expect(await best(), [100000]);

      // Changed back on another phone.
      final later = DateTime.now().millisecondsSinceEpoch + 60000;
      await CloudRecordSync(db).applySnapshot(
        {
          'settings': {'includeWarmupsInPr': false},
          'syncClock': {'user_settings': later},
        },
        userId: 'u',
        restoring: false,
        documentsPath: '.',
      );
      expect((await settings.getSettings()).includeWarmupsInPr, isFalse);
      expect(await best(), [80000]);
    });

    test('editing and duplicating keep RPE', () async {
      final id = await finished(_bench, [(80000, 5)]);
      await db.customStatement('UPDATE workout_sets SET rpe_tenths = 85');
      await workouts.saveEditedCompletedWorkout(
        await workouts.getWorkoutDetail(id),
      );
      final copy = await workouts.duplicateCompletedWorkout(id);
      for (final w in [id, copy.id]) {
        final d = await workouts.getWorkoutDetail(w);
        expect(d.exercises.single.sets.first.rpeTenths, 85);
      }
    });
  });

  group('splits', () {
    test('editing or activating a split keeps what the user set in its routines', () async {
      final split = await routines.createCustomSplit(
        name: 'Mine',
        description: '',
        goal: '',
        days: [
          SplitDayTemplate(
            dayName: 'A',
            notes: '',
            exercises: [SplitExercisePreset(exerciseId: _bench)],
          ),
          SplitDayTemplate(
            dayName: 'B',
            notes: '',
            exercises: [SplitExercisePreset(exerciseId: _row)],
          ),
        ],
      );
      final active = await routines.activateSplit(split.id);
      final a = active.days[0].linkedRoutineId!;
      final b = active.days[1].linkedRoutineId!;
      for (final id in [a, b]) {
        final d = await routines.getRoutineDetail(id);
        await routines.saveRoutineStructure(
          routineId: id,
          name: 'My ${d.routine.name}',
          notes: d.routine.notes,
          exercises: [
            d.exercises.single.copyWith(
              notes: 'slow',
              sets: [
                for (final s in d.exercises.single.sets)
                  s.copyWith(targetWeightGrams: () => 70000),
              ],
            ),
          ],
        );
      }

      // Renaming the split and changing only day B leaves day A alone.
      await routines.saveSplit(
        active.copyWith(
          name: 'Renamed',
          days: [
            active.days[0],
            active.days[1].copyWith(
              exercises: [SplitExercisePreset(exerciseId: _dumbbellPress)],
            ),
          ],
        ),
      );
      await routines.activateSplit(split.id);
      final kept = await routines.getRoutineDetail(a);
      expect(kept.routine.name, 'My A');
      expect(kept.exercises.single.notes, 'slow');
      expect(kept.exercises.single.sets.map((s) => s.targetWeightGrams).toSet(), {70000});
      final changed = await routines.getRoutineDetail(b);
      expect(changed.exercises.single.exerciseId, _dumbbellPress);
    });
  });

  group('exercises', () {
    test('a name can only be used once, also when renaming', () async {
      final exercises = ExerciseRepositoryImpl(db);
      Future<String> create(String name) async =>
          (await exercises.createCustomExercise(
            name: name,
            description: '',
            equipment: EquipmentType.cable,
            primaryMuscleId: ExerciseSeedCatalog.mgChest,
            secondaryMuscleIds: const [],
            exerciseType: ExerciseType.weightedReps,
            instructions: '',
          )).id;
      Future<void> rename(String id, String name) =>
          exercises.updateCustomExercise(
            exerciseId: id,
            name: name,
            description: '',
            equipment: EquipmentType.cable,
            primaryMuscleId: ExerciseSeedCatalog.mgChest,
            secondaryMuscleIds: const [],
            exerciseType: ExerciseType.weightedReps,
            instructions: '',
          );
      final nameTaken = throwsA(isA<ValidationFailure>());

      await create('Cable Twist');
      final second = await create('Rope Twist');
      await expectLater(rename(second, 'cable twist'), nameTaken);

      // Two phones that each created it leave the same name twice.
      await db.customStatement(
        "UPDATE exercises SET name = 'Cable Twist' WHERE id = ?",
        [second],
      );
      await expectLater(create('Cable Twist'), nameTaken);
      await rename(second, 'Cable Twist');
    });

    test('done twice in a workout, its history keeps the sets in order', () async {
      final w = await workouts.startEmptyWorkout();
      final done = <int>[];
      for (final grams in [100000, 60000]) {
        final we = await workouts.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: _bench,
        );
        expect(we.sets.length, greaterThan(1));
        for (final (i, s) in we.sets.indexed) {
          done.add(grams + i * 1000);
          await workouts.updateSet(
            s.copyWith(
              weightGrams: () => done.last,
              reps: () => 5,
              isCompleted: true,
            ),
          );
        }
      }
      await workouts.finishWorkout(w.workout.id);
      final detail = await ExerciseRepositoryImpl(db).getExerciseDetail(_bench);
      expect(detail.history.single.sets.map((s) => s.weightGrams), done);
    });
  });

  test('a backup made by the first version can still be restored', () async {
    final id = await finished(_bench, [(80000, 5)]);
    final backup = BackupRepositoryImpl(db, records, AnalyticsService(db));
    final json =
        jsonDecode(await backup.exportFullJsonBackup()) as Map<String, dynamic>;
    final data = json['data'] as Map<String, dynamic>;
    // What later versions added to the database.
    const added = {
      'userProfiles': ['gender', 'dobMs', 'currentWeightGrams'],
      'userSettings': [
        'includeWarmupsInPr',
        'restTimerEnabled',
        'themeVariant',
        'betweenExercisesRestSeconds',
        'restTimerMode',
        'bodyModel',
        'restCompletionNotification',
        'vibrationPattern',
        'activeSplitId',
        'activeSplitFolderId',
        'prSoundKey',
        'prSoundEnabled',
        'prSoundVolume',
      ],
      'exercises': [
        'resistanceMode',
        'bodyweightFactorBps',
        'resistanceRatioBps',
        'machineBaseWeightGrams',
        'isUnilateral',
        'supportsPerHandPair',
        'stabilizerMuscleIdsJson',
      ],
      'workouts': [
        'activeTimerExerciseId',
        'activeTimerTargetAtMs',
        'bodyweightGramsSnapshot',
        'warmupMinutes',
        'cooldownMinutes',
      ],
      'workoutExercises': [
        'resistanceModeSnapshot',
        'bodyweightFactorBpsSnapshot',
        'resistanceRatioBpsSnapshot',
        'machineBaseWeightGramsSnapshot',
        'isUnilateralSnapshot',
        'loadInputMode',
      ],
      'workoutSets': ['assistanceGrams', 'manualEffectiveLoadGrams'],
    };
    for (final MapEntry(key: section, value: columns) in added.entries) {
      for (final row in (data[section] as List).cast<Map<String, dynamic>>()) {
        for (final column in columns) {
          expect(row.containsKey(column), isTrue, reason: '$section.$column');
          row.remove(column);
        }
      }
    }
    for (final section in [
      'workoutSplits',
      'nutritionTargets',
      'customFoods',
      'foodEntries',
      'workoutPhaseActivities',
      'activityLogs',
    ]) {
      expect(data.remove(section), isNotNull, reason: section);
    }

    await workouts.deleteCompletedWorkout(id);
    await backup.importFullJsonBackup(
      jsonEncode(json),
      confirmedOverwrite: true,
    );
    final restored = await workouts.getWorkoutDetail(id);
    expect(restored.exercises.single.sets.first.weightGrams, 80000);
    expect((await heaviest(_bench)).map((r) => r.valuePrimary), [80000]);
  });

  test('restoring a backup on the same phone keeps the progress photos visible', () async {
    final documents = Directory.systemTemp.createTempSync('ironlog_backup_');
    addTearDown(() => documents.deleteSync(recursive: true));
    final photo = File(p.join(documents.path, 'progress_photos', 'front.jpg'))
      ..createSync(recursive: true);
    final body = MeasurementRepositoryImpl(db);
    await body.savePhoto(
      ProgressPhotoEntity(
        id: '',
        takenAtMs: 1,
        filePath: photo.path,
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
    );
    final backup = BackupRepositoryImpl(
      db,
      records,
      AnalyticsService(db),
      documentsPath: () async => documents.path,
    );
    await backup.importFullJsonBackup(
      await backup.exportFullJsonBackup(),
      confirmedOverwrite: true,
    );
    final restored = (await body.watchPhotos().first).single;
    expect(restored.filePath, photo.path);
  });

  group('query counts', () {
    test('ticking a set does not make the history load everything again', () async {
      await finished(_bench, [(80000, 5)]);
      var emissions = 0;
      final sub = workouts
          .watchCompletedWorkouts(const WorkoutHistoryFilter())
          .listen((_) => emissions++);
      await pumpEventQueue();
      final w = await workouts.startEmptyWorkout();
      final we = await workouts.addExerciseToWorkout(
        workoutId: w.workout.id,
        exerciseId: _bench,
      );
      for (final rest in [30, 60, 90, 120]) {
        await workouts.updateWorkoutExerciseRest(we.id, rest);
        await pumpEventQueue();
      }
      expect(emissions, 1);
      await workouts.finishWorkout(w.workout.id);
      await pumpEventQueue();
      expect(emissions, 2);
      await sub.cancel();
    });

    test('active workout detail', () async {
      for (var i = 0; i < 6; i++) {
        await finished(ExerciseSeedCatalog.exercises[i].id, [(50000, 5)]);
      }
      final w = await workouts.startEmptyWorkout();
      for (var i = 0; i < 6; i++) {
        await workouts.addExerciseToWorkout(
          workoutId: w.workout.id,
          exerciseId: ExerciseSeedCatalog.exercises[i].id,
        );
      }
      counter.selects = 0;
      await workouts.getActiveWorkout();
      printOnFailure('active detail, 6 exercises: ${counter.selects} selects');
      expect(counter.selects, lessThanOrEqualTo(17));
    });

    test('recalculating all records', () async {
      for (var i = 0; i < 20; i++) {
        await finished(_bench, [(50000 + i * 1000, 5)], daysAgo: 30 - i);
      }
      final before = [
        for (final p in await db.select(db.personalRecords).get())
          (p.exerciseId, p.workoutId, p.recordType, p.valuePrimary, p.valueSecondary, p.workoutSetId),
      ]..sort((a, b) => '$a'.compareTo('$b'));
      counter.selects = 0;
      await records.recalculateAllRecords();
      final selects = counter.selects;
      final after = [
        for (final p in await db.select(db.personalRecords).get())
          (p.exerciseId, p.workoutId, p.recordType, p.valuePrimary, p.valueSecondary, p.workoutSetId),
      ]..sort((a, b) => '$a'.compareTo('$b'));
      expect(after, before);
      printOnFailure('recalculate, 20 workouts: $selects selects');
      expect(selects, lessThanOrEqualTo(8));
    });
  });
}
