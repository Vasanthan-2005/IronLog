import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/muscle_engagement.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/analytics_service.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_effort.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

String _idOf(String name) => ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == name).id;

Map<String, double> _shares(String name) => MuscleEngagement.of(exerciseId: _idOf(name), name: name);

void main() {
  group('What an exercise trains', () {
    test('every built-in exercise has its own shares, led by the muscle of the catalogue', () {
      final groups = {for (final g in ExerciseSeedCatalog.muscleGroups) g.id: g.slug};
      for (final ex in ExerciseSeedCatalog.exercises) {
        final shares = MuscleEngagement.ofMovement('${int.parse(ex.id.split('-').last)}');
        expect(shares, isNotNull, reason: ex.name);
        expect(shares!.values.every((v) => v > 0 && v <= 1), isTrue, reason: ex.name);
        expect(shares.keys.every(AnatomyCatalog.subMuscleByKey.containsKey), isTrue, reason: ex.name);
        final slug = AnatomyCatalog.normalizeParentSlug(groups[ex.primaryMuscleId]!);
        final parts = AnatomyCatalog.subMusclesForParent(slug);
        if (parts.isEmpty) continue; // cardio
        final strongest = parts.map((s) => shares[s.subKey] ?? 0).reduce((a, b) => a > b ? a : b);
        // The inner thighs belong to the front of the legs here, but this one is listed with the hips.
        if (ex.name == 'Seated Hip Adduction Machine') {
          expect(shares['adductors'], 1);
          continue;
        }
        expect(strongest, 1, reason: '${ex.name} trains $slug first');
      }
    });

    test('every demonstrated movement has shares', () {
      final moves =
          (jsonDecode(File('assets/exercise3d/motions.json').readAsStringSync()) as Map)['moves'] as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in moves.entries) {
        final shares = MuscleEngagement.ofMovement(key);
        expect(shares, isNotNull, reason: '$key ${(value as Map)['name']}');
        final main = AnatomyCatalog.subMusclesForParent((value['mus'] as List).first as String);
        if (key == '119') continue; // see above
        expect(main.any((s) => (shares![s.subKey] ?? 0) >= 0.4), isTrue, reason: '$key ${value['name']}');
      }
    });

    test('supporting muscles get less than the main one, and not all the same', () {
      final bench = _shares('Barbell Bench Press');
      expect(bench['chest_mid'], 1);
      expect(bench['triceps'], inExclusiveRange(0.3, 0.75));
      expect(bench['anterior_deltoid'], inExclusiveRange(0.3, 0.75));
      expect(bench['biceps'], isNull);
      expect(_shares('Incline Barbell Bench Press')['chest_upper'], greaterThan(bench['chest_upper']!));
      // The same muscle, but another share in every exercise
      expect(_shares('Dumbbell Hammer Curl')['brachialis'], greaterThan(_shares('Barbell Biceps Curl')['brachialis']!));
      expect(_shares('Chin Up')['biceps'], greaterThan(_shares('Wide-Grip Lat Pulldown')['biceps']!));
      expect(_shares('Seated Calf Raise')['soleus'], 1);
      expect(_shares('Standing Machine Calf Raise')['gastrocnemius'], 1);
    });

    test('own exercises are recognized by their name, or follow the chosen muscles', () {
      Map<String, double> own(String name, String primary, [List<String> secondary = const []]) =>
          MuscleEngagement.of(
            exerciseId: 'my-own',
            name: name,
            primaryMuscleSlug: primary,
            secondaryMuscleSlugs: secondary,
          );
      expect(own('DB Incline Press', 'chest')['chest_upper'], 1);
      expect(own('Seated leg curls', 'hamstrings')['hamstrings'], 1);
      expect(own('Hammer curls', 'biceps')['brachialis'], 1);
      expect(own('Close grip bench', 'triceps')['triceps'], 1);
      expect(own('Cable lateral raises', 'shoulders')['lateral_deltoid'], 1);
      expect(own('Romanian deadlift (bands)', 'hamstrings')['hamstrings'], 1);
      // Someone who says that their dip is for the triceps is right about their own exercise.
      expect(own('Weighted dip', 'triceps')['triceps'], 1);
      expect(own('Weighted dip', 'chest')['chest_lower'], 1);
      // Nothing known: the chosen muscles, the supporting ones in part
      final unknown = own('Zercher thing', 'quadriceps', ['back']);
      expect(unknown['quadriceps'], 1);
      expect(unknown['lats'], inExclusiveRange(0.1, 0.5));
      expect(unknown['biceps'], isNull);
    });
  });

  group('The scale', () {
    test('is fixed, rises with the sets and has the documented steps', () {
      AnatomyActivationTier week(double sets) =>
          AnatomyActivationTier.fromScore(AnatomyCatalog.activationScore(sets, weeks: 1));
      expect(week(0), AnatomyActivationTier.inactive);
      expect(week(0.4), AnatomyActivationTier.inactive);
      expect(week(3), AnatomyActivationTier.low);
      expect(week(4), AnatomyActivationTier.moderate);
      expect(week(9.9), AnatomyActivationTier.moderate);
      expect(week(10), AnatomyActivationTier.high);
      expect(week(18), AnatomyActivationTier.veryHigh);
      var before = -1.0;
      for (var sets = 0.0; sets < 40; sets += 0.5) {
        final score = AnatomyCatalog.activationScore(sets, weeks: 1);
        expect(score, inInclusiveRange(0, 1));
        expect(score, greaterThanOrEqualTo(before));
        before = score;
      }
      // Four times the sets in four weeks is the same training.
      expect(
        AnatomyCatalog.activationScore(40, weeks: 4),
        closeTo(AnatomyCatalog.activationScore(10, weeks: 1), 1e-9),
      );
      // Six sets in one workout are a lot for one day, but not for a week.
      expect(AnatomyActivationTier.fromScore(AnatomyCatalog.activationScore(6)), AnatomyActivationTier.high);
      expect(week(6), AnatomyActivationTier.moderate);
    });
  });

  group('From logged workouts', () {
    late AppDatabase db;
    late WorkoutRepositoryImpl workouts;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      workouts = WorkoutRepositoryImpl(db, PersonalRecordRepositoryImpl(db));
    });
    tearDown(() => db.close());

    /// Logs a finished workout; every exercise with its sets as (type, kg, repetitions).
    Future<String> log(DateTime at, Map<String, List<(SetType, num, int)>> exercises) async {
      final w = await workouts.startEmptyWorkout(name: 'Test');
      for (final MapEntry(key: name, value: sets) in exercises.entries) {
        final we = await workouts.addExerciseToWorkout(workoutId: w.workout.id, exerciseId: _idOf(name));
        for (final (i, (type, kg, reps)) in sets.indexed) {
          final set = i < we.sets.length ? we.sets[i] : await workouts.addSet(we.id);
          await workouts.updateSet(
            set.copyWith(
              setType: type,
              weightGrams: () => (kg * 1000).round(),
              reps: () => reps,
              isCompleted: true,
            ),
          );
        }
      }
      await workouts.finishWorkout(w.workout.id);
      await (db.update(db.workouts)..where((t) => t.id.equals(w.workout.id))).write(
        WorkoutsCompanion(startedAtMs: Value(at.millisecondsSinceEpoch)),
      );
      return w.workout.id;
    }

    const n = SetType.normal;
    final day = DateTime(2026, 12, 14, 18);

    test('a bench workout: chest first, triceps and front delts in part, nothing else in full', () async {
      final id = await log(day, {
        'Barbell Bench Press': [(SetType.warmup, 40, 10), (n, 80, 8), (n, 80, 8), (n, 80, 7)],
      });
      final sessions = await AnalyticsService(db).loadTrainingSessions();
      final bench = sessions.single.exercises.single;
      expect(bench.workingSets, 3);
      expect(bench.hardSets, closeTo(3, 0.01)); // three hard sets, the warm-up does not count
      final map = muscleActivation(sessions);
      expect(map.hardSetsBySubKey['chest_mid'], closeTo(3, 0.01));
      expect(map.hardSetsBySubKey['triceps'], closeTo(3 * 0.55, 0.01));
      expect(map.hardSetsBySubKey['anterior_deltoid'], closeTo(3 * 0.5, 0.01));
      // A set is one set for the chest, not one for each of its three parts.
      expect(map.hardSetsByParent['chest'], closeTo(3, 0.01));
      expect(map.subMuscleScores['chest_mid'], greaterThan(map.subMuscleScores['triceps']!));
      expect(map.subMuscleScores['quadriceps'], isNull);

      // What the info panel says
      final triceps = map.contributionsBySubKey['triceps']!.single;
      expect(triceps.exerciseName, 'Barbell Bench Press');
      expect(triceps.role, MuscleInvolvementRole.secondary);
      expect(triceps.sets, 3);
      // The volume is the one shown everywhere, with the warm-up.
      expect(triceps.volumeGramReps, closeTo((80000 * 23 + 40000 * 10) * 0.55, 1));
      expect(DateTime.fromMillisecondsSinceEpoch(triceps.lastPerformedMs!), day);
      expect(
        AnatomyCatalog.reasonFor('triceps', [triceps]),
        'This exercise straightens the elbows against a load along the way, so this muscle helps without being the main one.',
      );
      expect(
        AnatomyCatalog.reasonFor('chest_mid', map.contributionsBySubKey['chest_mid']!),
        'This exercise brings the arms forward and together, which directly trains this muscle.',
      );

      // The page of the workout shows exactly the same.
      final summary = await workouts.getWorkoutSummary(id);
      expect(summary.anatomyProfile.subMuscleScores, map.subMuscleScores);
    });

    test('load and effort count: the same sets with half the load are worth less', () async {
      await log(day, {
        'Barbell Biceps Curl': [(n, 40, 8), (n, 40, 8), (n, 40, 8)],
      });
      await log(day.add(const Duration(days: 2)), {
        'Barbell Biceps Curl': [(n, 20, 8), (n, 20, 8), (n, 20, 8)],
      });
      final sessions = await AnalyticsService(db).loadTrainingSessions();
      final heavy = sessions.first.exercises.single, light = sessions.last.exercises.single;
      expect(heavy.hardSets, closeTo(3, 0.01));
      expect(light.hardSets, inExclusiveRange(1, 2));
      expect(heavy.intensity, greaterThan(light.intensity! * 1.9));
      // Light sets to the limit are hard again.
      await log(day.add(const Duration(days: 4)), {
        'Barbell Biceps Curl': [(SetType.failure, 20, 25)],
      });
      final last = (await AnalyticsService(db).loadTrainingSessions()).last.exercises.single;
      expect(last.hardSets, closeTo(1, 0.01));
    });

    test('squats train the thighs, and more sets give a stronger colour on the same scale', () async {
      await log(day, {
        'Barbell Back Squat': [for (var i = 0; i < 4; i++) (n, 100, 6)],
      });
      final four = muscleActivation(await AnalyticsService(db).loadTrainingSessions(), weeks: 1);
      expect(four.subMuscleScores.entries.reduce((a, b) => a.value > b.value ? a : b).key, 'quadriceps');
      expect(four.subMuscleScores['gluteus_maximus'], lessThan(four.subMuscleScores['quadriceps']!));

      await log(day.add(const Duration(days: 3)), {
        'Seated Leg Extension': [for (var i = 0; i < 4; i++) (n, 50, 12)],
        'Barbell Biceps Curl': [(n, 30, 10)],
      });
      final eight = muscleActivation(await AnalyticsService(db).loadTrainingSessions(), weeks: 1);
      expect(eight.subMuscleScores['quadriceps'], greaterThan(four.subMuscleScores['quadriceps']!));
      // More work for one muscle never makes another one paler, as a relative scale would.
      expect(eight.subMuscleScores['gluteus_maximus'], four.subMuscleScores['gluteus_maximus']);
      expect(eight.contributionsBySubKey['quadriceps']!.map((c) => c.exerciseName), [
        'Barbell Back Squat',
        'Seated Leg Extension',
      ]);
    });

    test('holds count by their time and cardio only a little', () async {
      final w = await workouts.startEmptyWorkout(name: 'Core');
      final plank = await workouts.addExerciseToWorkout(workoutId: w.workout.id, exerciseId: _idOf('Forearm Plank'));
      await workouts.updateSet(plank.sets.first.copyWith(durationSeconds: () => 60, isCompleted: true));
      final run = await workouts.addExerciseToWorkout(workoutId: w.workout.id, exerciseId: _idOf('Treadmill Run'));
      await workouts.updateSet(run.sets.first.copyWith(durationSeconds: () => 1800, isCompleted: true));
      await workouts.finishWorkout(w.workout.id);
      final map = muscleActivation(await AnalyticsService(db).loadTrainingSessions());
      expect(map.hardSetsBySubKey['rectus_abdominis'], closeTo(1, 0.01));
      expect(map.hardSetsBySubKey['gastrocnemius'], inExclusiveRange(0.5, 1.5));
    });

    test('bodyweight exercises count without a known body weight', () async {
      await log(day, {
        'Pull-Up': [(n, 0, 10), (n, 0, 9), (n, 0, 3)],
      });
      final pullUps = (await AnalyticsService(db).loadTrainingSessions()).single.exercises.single;
      expect(pullUps.hardSets, inExclusiveRange(2.2, 3));
    });
  });

  test('the best single lift is estimated from the repetitions', () {
    expect(StrengthHistory.oneRepMax(100000, 1), 100000);
    expect(StrengthHistory.oneRepMax(100000, 6), closeTo(120000, 1));
    expect(StrengthHistory.oneRepMax(100000, 40), StrengthHistory.oneRepMax(100000, 15));
  });
}
