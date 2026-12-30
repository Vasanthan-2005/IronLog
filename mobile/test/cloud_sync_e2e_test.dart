// The app's real sync code against the real backend and a real local MongoDB.
// Needs TEST_MONGODB_URI (a mongod on this computer) and node; see backend/test/support.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/activity_repository_impl.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/measurement_repository_impl.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;

class _Direct extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => super.createHttpClient(context)..findProxy = (_) => 'DIRECT';
}

const _password = 'Password#123';
late String _url;
var _users = 0;
String _email() => 'e2e${_users++}@example.com';

/// An activity with details that version 15 of the app's database does not have.
ActivityLogEntity _hill({String notes = 'Mud'}) => ActivityLogEntity(
  id: '',
  type: ActivityType.trailRunning,
  name: 'Hill',
  startedAtMs: DateTime(2026, 6, 10, 7).millisecondsSinceEpoch,
  durationSeconds: 5400,
  distanceMeters: 12000,
  elevationGainMm: 640000,
  cadencePerMinute: 168,
  caloriesKcal: 820,
  avgHeartRateBpm: 151,
  maxHeartRateBpm: 178,
  notes: notes,
);

Future<Map<String, dynamic>> _control(String method, String path) async {
  final client = HttpClient()..findProxy = (_) => 'DIRECT';
  try {
    final req = await client.openUrl(method, Uri.parse('$_url/__test/$path'));
    return jsonDecode(await utf8.decodeStream(await req.close())) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}

/// One phone: its own database and photo folder.
class _Phone {
  _Phone() : db = AppDatabase(NativeDatabase.memory()), dir = Directory.systemTemp.createTempSync('ironlog_e2e_') {
    sync = CloudAuthSyncService(
      db,
      connectivityProbe: () async => online,
      documentsPath: () async => dir.path,
      enableBackgroundTimers: false,
    );
    addTearDown(() async {
      sync.dispose();
      await db.close();
      dir.deleteSync(recursive: true);
    });
  }

  final AppDatabase db;
  final Directory dir;
  late final CloudAuthSyncService sync;
  bool online = true;
  late String userId;

  late final records = PersonalRecordRepositoryImpl(db);
  late final workouts = WorkoutRepositoryImpl(db, records);
  late final exercises = ExerciseRepositoryImpl(db);
  late final routines = RoutineRepositoryImpl(db);
  late final activities = ActivityRepositoryImpl(db);
  late final nutrition = NutritionRepositoryImpl(db);
  late final body = MeasurementRepositoryImpl(db);
  late final settings = SettingsRepositoryImpl(db);

  Future<void> register(String email) async => userId = (await sync.registerAccount(
    email: email,
    password: _password,
    displayName: 'E2E',
    customBackendUrl: _url,
  )).session.userId;

  Future<void> signIn(String email) async => userId = (await sync.signInWithEmailPassword(
    email: email,
    password: _password,
    customBackendUrl: _url,
  )).session.userId;

  Future<void> syncOk() async {
    final r = await sync.syncNow(customBackendUrl: _url);
    expect(r.success, isTrue, reason: r.message);
    expect(r.remainingPendingCount, 0);
  }

  Future<Map<String, dynamic>> stored() => _control('GET', 'records?userId=$userId');

  Future<ActivityLogEntity> logBadminton({int daysAgo = 0}) => activities.saveActivity(
    ActivityLogEntity(
      id: '',
      type: ActivityType.badminton,
      name: '',
      startedAtMs: DateTime.now().subtract(Duration(days: daysAgo, hours: 2)).millisecondsSinceEpoch,
      durationSeconds: 3600,
      caloriesKcal: 420,
    ),
  );

  Future<String> finishWorkout({String name = 'Push day', String? exerciseId}) async {
    final w = await workouts.startEmptyWorkout(name: name);
    final id = w.workout.id;
    for (final (phase, activity) in [
      (WorkoutPhase.warmup, 'Rowing'),
      (WorkoutPhase.warmup, 'Arm circles'),
      (WorkoutPhase.cooldown, 'Stretching'),
    ]) {
      await workouts.savePhaseActivity(
        WorkoutPhaseActivityEntity(id: '', workoutId: id, phase: phase, name: activity, durationSeconds: 300),
      );
    }
    final we = await workouts.addExerciseToWorkout(
      workoutId: id,
      exerciseId: exerciseId ?? ExerciseSeedCatalog.exercises.first.id,
    );
    await workouts.updateSet(we.sets.first.copyWith(weightGrams: () => 60000, reps: () => 10, isCompleted: true));
    await workouts.finishWorkout(id);
    return id;
  }

  /// One or more of every kind of record a user can create.
  Future<({String workoutId, String routine, File photo, File image})> createOneOfEach() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await body.saveMeasurement(
      BodyMeasurementEntity(
        id: '',
        measuredAtMs: now,
        bodyWeightGrams: 80500,
        waistMm: 850,
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
    const muscle = ExerciseSeedCatalog.mgForearms;
    final photo = File(p.join(dir.path, 'one.jpg'))..writeAsBytesSync(List.generate(5000, (i) => i % 251));
    final image = File(p.join(dir.path, 'curl.jpg'))..writeAsBytesSync(List.generate(3000, (i) => i % 241));
    final custom = await exercises.createCustomExercise(
      name: 'Garage Wrist Curl',
      description: 'Mine',
      equipment: EquipmentType.machine,
      primaryMuscleId: muscle,
      secondaryMuscleIds: [ExerciseSeedCatalog.mgBiceps],
      exerciseType: ExerciseType.weightedReps,
      instructions: 'Slowly',
      imagePath: image.path,
    );
    final workoutId = await finishWorkout(exerciseId: custom.id);
    await finishWorkout(name: 'Pull day');
    await logBadminton();
    await activities.saveActivity(
      ActivityLogEntity(
        id: '',
        type: ActivityType.running,
        name: 'Morning run',
        startedAtMs: now - 3600000,
        durationSeconds: 1800,
        distanceMeters: 5000,
        avgHeartRateBpm: 150,
        notes: 'Wet',
      ),
    );
    await activities.saveActivity(_hill());
    await activities.saveActivity(
      const ActivityLogEntity(
        id: '',
        type: ActivityType.poolSwimming,
        name: '',
        startedAtMs: 0,
        hasStartTime: false,
        dateKey: '2026-06-09',
        durationSeconds: 2400,
        distanceMeters: 1000,
        poolLengthMm: 25000,
        laps: 40,
      ),
    );
    final folder = await routines.createFolder('My folder');
    final routine = await routines.createRoutineFrom(this, workoutId, folder.id);
    await routines.createCustomSplit(
      name: 'My split',
      description: '',
      goal: 'Strength',
      days: const [SplitDayTemplate(dayName: 'Day 1', notes: '', exercises: [])],
    );
    await exercises.addExerciseNote(exerciseId: custom.id, note: 'Elbows still', isPinned: true);
    await exercises.toggleFavorite(ExerciseSeedCatalog.exercises[5].id);
    await body.savePhoto(
      ProgressPhotoEntity(
        id: '',
        takenAtMs: now,
        filePath: photo.path,
        notes: 'Front',
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
    await nutrition.saveCustomFood(
      const FoodCatalogItem(
        id: '',
        name: 'Family dal',
        category: 'Custom',
        defaultUnit: FoodMeasurementUnit.grams,
        gramsPerUnit: {FoodMeasurementUnit.grams: 1},
        caloriesPer100: 120,
        proteinPer100: 7,
        carbsPer100: 18,
        fatPer100: 3,
        isCustom: true,
      ),
    );
    await nutrition.addFoodEntry(
      FoodEntryEntity(
        id: '',
        loggedDateKey: nutritionDateKey(DateTime.now()),
        loggedAtMs: now,
        mealSlot: MealSlot.first,
        foodName: 'Family dal',
        quantity: 1,
        unit: FoodMeasurementUnit.grams,
        caloriesKcal: 120,
        proteinGrams: 7,
        carbsGrams: 18,
        fatGrams: 3,
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
    await settings.saveSettings((await settings.getSettings()).copyWith(weightUnit: WeightUnit.lb));
    await settings.saveProfile((await settings.ensureProfile()).copyWith(displayName: 'Vee'));
    return (workoutId: workoutId, routine: routine, photo: photo, image: image);
  }

  /// Everything the user can see, for comparing two phones.
  Future<Map<String, Object?>> everything() async {
    final out = <String, Object?>{};
    for (final table in [
      'workouts',
      'workout_exercises',
      'workout_sets',
      'workout_phase_activities',
      'activity_logs',
      'routines',
      'routine_folders',
      'routine_exercises',
      'routine_sets',
      'exercise_notes',
      'custom_foods',
      'food_entries',
      'body_measurements',
      'personal_records',
    ]) {
      final rows = await db.customSelect('SELECT * FROM $table').get();
      const local = {'updated_at_ms', 'created_at_ms', 'achieved_at_ms'};
      final clean = [
        for (final r in rows)
          (Map.of(
            r.data,
          )..removeWhere((k, _) => local.contains(k) || (table == 'personal_records' && k == 'id'))).toString(),
      ]..sort();
      out[table] = clean;
    }
    out['custom exercises'] = [
      for (final r
          in await db
              .customSelect(
                'SELECT name, description, instructions, equipment, exercise_type, primary_muscle_id FROM exercises WHERE is_custom = 1 ORDER BY name',
              )
              .get())
        r.data.toString(),
    ];
    out['favourites'] = [
      for (final r in await db.customSelect('SELECT id FROM exercises WHERE is_favorite = 1 ORDER BY id').get())
        r.data['id'],
    ];
    out['splits'] = [
      for (final r in await db.customSelect('SELECT id, name FROM workout_splits WHERE is_built_in = 0').get())
        r.data.toString(),
    ];
    return out;
  }
}

void main() {
  final mongo = Platform.environment['TEST_MONGODB_URI'] ?? '';
  final skip = mongo.isEmpty ? 'Set TEST_MONGODB_URI to a local MongoDB to run these.' : null;
  Process? server;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    if (skip != null) return;
    HttpOverrides.global = _Direct();
    server = await Process.start(
      'node',
      ['test/support/local_server.mjs'],
      workingDirectory: '../backend',
      environment: {'TEST_MONGODB_URI': mongo, 'NODE_ENV': 'test'},
    );
    final errors = StringBuffer();
    server!.stderr.transform(utf8.decoder).listen(errors.write);
    final ready = await server!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .firstWhere((l) => l.startsWith('READY'), orElse: () => throw StateError('$errors'));
    _url = 'http://127.0.0.1:${ready.split(' ').last}';
  });
  tearDownAll(() async {
    await server?.stdin.close();
    await server?.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        server!.kill();
        return -1;
      },
    );
  });

  group('cloud sync', skip: skip, () {
    test('everything reaches MongoDB and comes back on an empty phone', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      final (:workoutId, :routine, :photo, :image) = await a.createOneOfEach();
      await a.syncOk();

      final db = await a.stored();
      expect(db['workouts'], hasLength(2));
      expect(db['exercises'], isNotEmpty);
      expect(db['food_entries'], hasLength(1));
      expect(db['body_measurements'], hasLength(1));
      expect(db['progress_photo_files'], hasLength(2));
      expect(
        {for (final r in db['user_records'] as List) r['entityType']},
        {
          'activity',
          'custom_food',
          'exercise_note',
          'exercise_pref',
          'progress_photo',
          'routine',
          'routine_folder',
          'workout_split',
        },
      );

      final b = _Phone();
      await b.signIn(email);
      await b.syncOk();
      final before = await a.everything();
      final after = await b.everything();
      for (final table in before.keys) {
        expect(after[table], before[table], reason: table);
      }
      expect((await b.settings.getSettings()).weightUnit, WeightUnit.lb);
      expect((await b.settings.ensureProfile()).displayName, 'Vee');
      expect((await b.routines.getRoutineDetail(routine)).exercises.single.exercise.name, 'Garage Wrist Curl');
      final detail = await b.workouts.getWorkoutDetail(workoutId);
      expect(detail.warmupActivities.map((x) => x.name), ['Rowing', 'Arm circles']);
      expect(detail.cooldownActivities.single.name, 'Stretching');
      final restoredPhoto = (await b.body.watchPhotos().first).single;
      expect(File(restoredPhoto.filePath).readAsBytesSync(), photo.readAsBytesSync());
      expect(p.isWithin(b.dir.path, restoredPhoto.filePath), isTrue);
      final restoredImage = await b.db
          .customSelect("SELECT asset_path FROM exercise_media WHERE media_type = 'custom_image'")
          .getSingle();
      expect(File('${restoredImage.data['asset_path']}').readAsBytesSync(), image.readAsBytesSync());

      // Looking and syncing again changes and duplicates nothing.
      final cloud = jsonEncode(await a.stored());
      await b.syncOk();
      await a.syncOk();
      expect(jsonEncode(await a.stored()), cloud);
      expect(await b.everything(), after);
    });

    test('edits and deletions reach the database and the other phone', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      final workoutId = await a.finishWorkout();
      final gone = await a.finishWorkout(name: 'Delete me');
      final kept = await a.logBadminton();
      final removed = await a.logBadminton(daysAgo: 1);
      await a.syncOk();
      final b = _Phone();
      await b.signIn(email);
      expect(await b.activities.watchActivities().first, hasLength(2));

      await a.activities.saveActivity(
        ActivityLogEntity(
          id: kept.id,
          type: ActivityType.cricket,
          name: 'Match',
          startedAtMs: kept.startedAtMs,
          durationSeconds: 5400,
        ),
      );
      await a.activities.deleteActivity(removed.id);
      await a.workouts.deleteCompletedWorkout(gone);
      final detail = await a.workouts.getWorkoutDetail(workoutId);
      await a.workouts.savePhaseActivity(
        WorkoutPhaseActivityEntity(
          id: detail.warmupActivities.first.id,
          workoutId: workoutId,
          phase: WorkoutPhase.warmup,
          name: 'Cycling',
          durationSeconds: 600,
        ),
      );
      await a.workouts.setPhaseMinutes(workoutId, WorkoutPhase.cooldown, 0);
      await a.syncOk();

      final db = await a.stored();
      expect((db['workouts'] as List).single['cooldownActivities'], isEmpty);
      expect([
        for (final w in (db['workouts'] as List).single['warmupActivities'] as List) w['name'],
      ], contains('Cycling'));
      expect((db['user_records'] as List).where((r) => r['entityType'] == 'activity'), hasLength(1));

      await b.syncOk();
      final there = (await b.activities.watchActivities().first).single;
      expect((there.type, there.name, there.durationSeconds), (ActivityType.cricket, 'Match', 5400));
      final bDetail = await b.workouts.getWorkoutDetail(workoutId);
      expect(bDetail.warmupActivities.map((x) => x.name), containsAll(['Cycling', 'Arm circles']));
      expect(bDetail.cooldownActivities, isEmpty);
      expect(await b.workouts.watchCompletedWorkouts(const WorkoutHistoryFilter()).first, hasLength(1));
    });

    test('deleting every kind of record empties its collection in MongoDB and the other phone', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      await a.createOneOfEach();
      await a.syncOk();
      final b = _Phone();
      await b.signIn(email);
      final deletions = <String, Future<void> Function(String)>{
        'activity_logs': a.activities.deleteActivity,
        'workouts': a.workouts.deleteCompletedWorkout,
        'routines': a.routines.deleteRoutine,
        'routine_folders': a.routines.deleteFolder,
        'workout_splits WHERE is_built_in = 0': a.routines.deleteSplit,
        'exercise_notes': a.exercises.deleteExerciseNote,
        'exercises WHERE is_favorite = 1': a.exercises.toggleFavorite,
        'progress_photos': a.body.deletePhoto,
        'body_measurements': a.body.deleteMeasurement,
        'custom_foods': a.nutrition.deleteCustomFood,
        'food_entries': a.nutrition.deleteFoodEntry,
      };
      for (final MapEntry(key: rows, value: delete) in deletions.entries) {
        final ids = await a.db.customSelect('SELECT id FROM $rows').get();
        expect(ids, isNotEmpty, reason: rows);
        for (final r in ids) {
          await delete('${r.data['id']}');
        }
      }
      await a.syncOk();

      final db = await a.stored();
      for (final name in ['workouts', 'workout_sets', 'food_entries', 'body_measurements', 'user_records']) {
        expect(db[name], isEmpty, reason: name);
      }
      // A custom exercise can only be archived, so it stays with its picture.
      expect(db['exercises'], hasLength(1));
      expect((db['progress_photo_files'] as List).single['id'], startsWith('exercise_'));

      await b.syncOk();
      expect(await b.everything(), await a.everything());
      await a.syncOk();
      expect((await a.stored())['user_records'], isEmpty, reason: 'the other phone brought nothing back');
    });

    test('sign-out empties the phone, keeps the cloud, and hides it from the next account', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      await a.finishWorkout();
      await a.logBadminton();
      await a.settings.saveSettings((await a.settings.getSettings()).copyWith(weightUnit: WeightUnit.lb));
      final photo = File(p.join(a.dir.path, 'p.jpg'))..writeAsBytesSync([1, 2, 3]);
      final now = DateTime.now().millisecondsSinceEpoch;
      await a.body.savePhoto(
        ProgressPhotoEntity(id: '', takenAtMs: now, filePath: photo.path, createdAtMs: now, updatedAtMs: now),
      );
      final before = await a.everything();

      // Not synced yet: signing out uploads it first.
      final out = await a.sync.attemptSignOutSafely(customBackendUrl: _url);
      expect(out.signedOut, isTrue, reason: out.message);
      expect(out.pendingPreservedCount, 0);
      final cloud = await a.stored();
      expect(cloud['workouts'], hasLength(1));
      for (final MapEntry(:key, :value) in (await a.everything()).entries) {
        expect(value, isEmpty, reason: '$key is still on the phone');
      }
      expect(await a.db.customSelect('SELECT * FROM local_user_vaults').get(), isEmpty);
      expect(await a.db.customSelect('SELECT * FROM sync_shadow').get(), isEmpty);
      expect(await a.db.select(a.db.syncQueue).get(), isEmpty);
      expect(await a.db.select(a.db.authSessions).get(), isEmpty);
      expect(photo.existsSync(), isFalse);
      expect((await a.settings.getSettings()).weightUnit, WeightUnit.kg);

      final first = a.userId;
      await a.register(_email());
      expect(a.userId, isNot(first));
      await a.syncOk();
      expect((await a.stored())['workouts'], isEmpty);
      expect(await a.activities.watchActivities().first, isEmpty);
      expect((await _control('GET', 'records?userId=$first'))['workouts'], hasLength(1));

      await a.sync.attemptSignOutSafely(customBackendUrl: _url);
      await a.signIn(email);
      await a.syncOk();
      expect(await a.everything(), before);
      expect((await a.settings.getSettings()).weightUnit, WeightUnit.lb);
      expect((await a.body.watchPhotos().first).single.filePath, isNotEmpty);
    });

    test('offline changes wait, block sign-out, and sync after reconnecting', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      a.online = false;
      await a.finishWorkout();
      await a.logBadminton();
      final offline = await a.sync.syncNow(customBackendUrl: _url);
      expect(offline.success, isFalse);
      expect((await a.sync.getSyncStatus()).visualState.label, 'Pending');
      expect((await a.stored())['workouts'], isEmpty);
      final blocked = await a.sync.attemptSignOutSafely(customBackendUrl: _url);
      expect(blocked.signedOut, isFalse);
      expect(await a.activities.watchActivities().first, hasLength(1));

      // Signing out anyway: hidden from others, back for this account.
      final forced = await a.sync.attemptSignOutSafely(forceOfflinePreserve: true, customBackendUrl: _url);
      expect(forced.pendingPreservedCount, greaterThan(0));
      expect(await a.activities.watchActivities().first, isEmpty);
      a.online = true;
      await a.register(_email());
      expect(await a.activities.watchActivities().first, isEmpty);
      await a.syncOk();
      expect((await a.stored())['workouts'], isEmpty);
      await a.sync.attemptSignOutSafely(customBackendUrl: _url);
      await a.signIn(email);
      await a.syncOk();
      final db = await a.stored();
      expect(db['workouts'], hasLength(1));
      expect((db['user_records'] as List).where((r) => r['entityType'] == 'activity'), hasLength(1));
      expect((await a.sync.getSyncStatus()).visualState.label, 'Synced');
    });

    test('a failing server is reported as failed, then retried without duplicates', () async {
      final a = _Phone();
      await a.register(_email());
      await a.logBadminton();
      await _control('POST', 'fail?count=1000');
      final failed = await a.sync.syncNow(customBackendUrl: _url);
      expect(failed.success, isFalse);
      expect((await a.sync.getSyncStatus()).visualState.label, isIn(['Failed', 'Pending']));
      expect((await a.sync.getSyncStatus()).totalPendingOrFailed, greaterThan(0));
      await _control('POST', 'fail?count=0');
      await a.syncOk();
      await a.syncOk();
      expect((await a.stored())['user_records'], hasLength(1));
    });

    test('a restore that fails never uploads defaults over real settings', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      await a.logBadminton();
      await a.settings.saveSettings((await a.settings.getSettings()).copyWith(weightUnit: WeightUnit.lb));
      await a.syncOk();

      final b = _Phone();
      final login = b.sync.signInWithEmailPassword(email: email, password: _password, customBackendUrl: _url);
      // Only the requests after the login itself fail.
      while (await b.sync.getCurrentSession() == null) {
        await Future<void>.delayed(Duration.zero);
      }
      await _control('POST', 'fail?count=1000');
      b.userId = (await login).session.userId;
      await b.sync.syncNow(customBackendUrl: _url);
      await _control('POST', 'fail?count=0');
      await b.syncOk();
      expect((await b.settings.getSettings()).weightUnit, WeightUnit.lb);
      expect(await b.activities.watchActivities().first, hasLength(1));
      await a.syncOk();
      expect((await a.settings.getSettings()).weightUnit, WeightUnit.lb);
    });

    test('achievements of an app this one does not know stay in the cloud and disturb nothing', () async {
      final email = _email();
      final old = _Phone();
      await old.register(email);
      final workout = await old.finishWorkout();
      await old.syncOk();
      final token = (await old.sync.getCurrentSession())!.accessToken;
      Future<void> push(String id, String operation, int at) async {
        final client = HttpClient()..findProxy = (_) => 'DIRECT';
        final request = await client.postUrl(Uri.parse('$_url/api/v1/sync/push'));
        request.headers
          ..contentType = ContentType.json
          ..set('Authorization', 'Bearer $token');
        request.write(
          jsonEncode({
            'syncBatchId': '$id-$operation',
            'records': [
              {
                'queueId': 'achievement::$id',
                'entityType': 'achievement',
                'entityId': id,
                'operation': operation,
                'updatedAtMs': at,
                'payload': {'id': id, 'title': 'First Workout'},
              },
            ],
          }),
        );
        final answer = jsonDecode(await utf8.decodeStream(await request.close())) as Map<String, dynamic>;
        client.close();
        expect(answer['ackedIds'], ['achievement::$id']);
      }

      await push('first_workout', 'upsert', 1000);
      await push('streak', 'upsert', 1000);
      await push('streak', 'delete', 2000);

      final fresh = _Phone();
      await fresh.signIn(email);
      await fresh.syncOk();
      expect((await fresh.workouts.getWorkoutDetail(workout)).workout.name, 'Push day');
      await fresh.finishWorkout(name: 'Pull day');
      await fresh.syncOk();
      await old.syncOk();
      final cloud = await fresh.stored();
      expect(cloud['workouts'], hasLength(2));
      expect([for (final r in cloud['user_records'] as List) r['entityId']], ['first_workout']);
    });

    test('records the cloud lost are noticed and sent again', () async {
      final a = _Phone();
      await a.register(_email());
      await a.logBadminton();
      await a.logBadminton(daysAgo: 2);
      await a.syncOk();
      expect((await _control('POST', 'lose?userId=${a.userId}&type=activity'))['deleted'], 2);
      await a.syncOk();
      expect((await a.stored())['user_records'], hasLength(2));
    });

    test('the newest edit wins when two phones changed the same record', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      final log = await a.logBadminton();
      await a.syncOk();
      final b = _Phone();
      await b.signIn(email);
      ActivityLogEntity named(String name) => ActivityLogEntity(
        id: log.id,
        type: ActivityType.badminton,
        name: name,
        startedAtMs: log.startedAtMs,
        durationSeconds: 60,
      );
      await a.activities.saveActivity(named('Older'));
      await a.sync.enqueueExistingBaselineIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await b.activities.saveActivity(named('Newer'));
      await b.syncOk();
      await a.syncOk();
      await b.syncOk();
      expect((await a.activities.watchActivities().first).single.name, 'Newer');
      expect((await b.activities.watchActivities().first).single.name, 'Newer');

      // The same for an unsent edit that is older than a deletion, and the reverse.
      await a.activities.saveActivity(named('Too late'));
      await a.sync.enqueueExistingBaselineIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await b.activities.deleteActivity(log.id);
      await b.syncOk();
      await a.syncOk();
      expect(await a.activities.watchActivities().first, isEmpty);
      expect((await a.stored())['user_records'], isEmpty);
    });

    test('an older app version edits an activity without losing what it does not know', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      final hill = await a.activities.saveActivity(_hill());
      await a.syncOk();

      // Its table lacks these columns, and it saves an activity it does not know as "Other".
      final old = _Phone();
      await old.db.customSelect('SELECT 1').get();
      for (final column in [
        'date_only',
        'elevation_gain_mm',
        'pool_length_mm',
        'laps',
        'cadence_per_minute',
        'max_heart_rate_bpm',
      ]) {
        await old.db.customStatement('ALTER TABLE activity_logs DROP COLUMN $column;');
      }
      await old.signIn(email);
      await old.syncOk();
      await old.db.customStatement(
        "UPDATE activity_logs SET activity_type = 'other_cardio', duration_seconds = 6000, notes = 'Windy', "
        'updated_at_ms = ?;',
        [DateTime.now().millisecondsSinceEpoch],
      );
      await old.syncOk();

      await a.syncOk();
      final there = (await a.activities.watchActivities().first).single;
      expect(
        (there.id, there.type, there.durationSeconds, there.notes),
        (hill.id, ActivityType.trailRunning, 6000, 'Windy'),
      );
      expect((there.elevationGainMm, there.cadencePerMinute, there.maxHeartRateBpm), (640000, 168, 178));
      expect((there.hasStartTime, there.startedAtMs, there.distanceMeters), (true, hill.startedAtMs, 12000));

      // Nobody sends anything again.
      final cloud = jsonEncode(await a.stored());
      await old.syncOk();
      await a.syncOk();
      expect(jsonEncode(await a.stored()), cloud);
    });

    test('two phones editing their settings and one workout end up the same', () async {
      final email = _email();
      final a = _Phone();
      await a.register(email);
      final id = await a.finishWorkout();
      await a.syncOk();
      final b = _Phone();
      await b.signIn(email);
      WorkoutPhaseActivityEntity cooldown(String name) => WorkoutPhaseActivityEntity(
        id: '',
        workoutId: id,
        phase: WorkoutPhase.cooldown,
        name: name,
        durationSeconds: 60,
      );
      await a.workouts.savePhaseActivity(cooldown('Older'));
      await a.settings.saveSettings((await a.settings.getSettings()).copyWith(weightUnit: WeightUnit.lb));
      await a.sync.enqueueExistingBaselineIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await b.workouts.savePhaseActivity(cooldown('Newer'));
      await b.settings.saveSettings((await b.settings.getSettings()).copyWith(distanceUnit: DistanceUnit.mi));
      await b.syncOk();
      await a.syncOk();
      await b.syncOk();
      expect(await a.everything(), await b.everything());
      expect((await a.workouts.getWorkoutDetail(id)).cooldownActivities.map((x) => x.name), contains('Newer'));
      expect((await a.settings.getSettings()).weightUnit, (await b.settings.getSettings()).weightUnit);
      expect((await a.settings.getSettings()).distanceUnit, (await b.settings.getSettings()).distanceUnit);
    });
  });
}

extension on RoutineRepositoryImpl {
  Future<String> createRoutineFrom(_Phone phone, String workoutId, String folderId) async {
    final r = await phone.workouts.createRoutineFromWorkout(workoutId: workoutId, name: 'My routine');
    await moveRoutineToFolder(r.id, folderId);
    return r.id;
  }
}
