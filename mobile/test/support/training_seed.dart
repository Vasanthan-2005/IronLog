import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';

/// One set of a workout in a test.
class SeedSet {
  const SeedSet(this.kg, this.reps, {this.type = 'normal', this.seconds, this.isCompleted = true});

  final double? kg;
  final int? reps;
  final String type;
  final int? seconds;
  final bool isCompleted;
}

/// Puts a finished workout into the database, with the same snapshots that logging it leaves.
Future<void> insertWorkout(
  AppDatabase db, {
  required String id,
  required DateTime start,
  String name = 'Workout',
  int minutes = 60,
  String status = 'completed',
  required Map<String, List<SeedSet>> exercises,
}) async {
  final ms = start.millisecondsSinceEpoch;
  await db
      .into(db.workouts)
      .insert(
        WorkoutsCompanion.insert(
          id: id,
          name: name,
          startedAtMs: ms,
          endedAtMs: Value(ms + minutes * 60000),
          durationSeconds: Value(minutes * 60),
          status: Value(status),
          createdAtMs: ms,
          updatedAtMs: ms,
        ),
      );
  var order = 0;
  for (final MapEntry(key: exerciseId, value: sets) in exercises.entries) {
    final ex = await (db.select(db.exercises)..where((t) => t.id.equals(exerciseId))).getSingle();
    final entryId = '$id-$order';
    await db
        .into(db.workoutExercises)
        .insert(
          WorkoutExercisesCompanion.insert(
            id: entryId,
            workoutId: id,
            exerciseId: exerciseId,
            exerciseNameSnapshot: ex.name,
            exerciseTypeSnapshot: ex.exerciseType,
            equipmentSnapshot: ex.equipment,
            primaryMuscleIdSnapshot: ex.primaryMuscleId,
            sortOrder: order++,
            resistanceModeSnapshot: Value(ex.resistanceMode),
            bodyweightFactorBpsSnapshot: Value(ex.bodyweightFactorBps),
            resistanceRatioBpsSnapshot: Value(ex.resistanceRatioBps),
            machineBaseWeightGramsSnapshot: Value(ex.machineBaseWeightGrams),
            isUnilateralSnapshot: Value(ex.isUnilateral),
          ),
        );
    await db.batch((batch) {
      for (final (i, set) in sets.indexed) {
        batch.insert(
          db.workoutSets,
          WorkoutSetsCompanion.insert(
            id: '$entryId-$i',
            workoutExerciseId: entryId,
            sortOrder: i,
            setType: Value(set.type),
            weightGrams: Value(set.kg == null ? null : (set.kg! * 1000).round()),
            reps: Value(set.reps),
            durationSeconds: Value(set.seconds),
            isCompleted: Value(set.isCompleted),
            completedAtMs: Value(set.isCompleted ? ms + (i + 1) * 180000 : null),
          ),
        );
      }
    });
  }
}

/// The id of a built-in exercise by its name.
Future<String> exerciseIdOf(AppDatabase db, String name) async =>
    (await (db.select(db.exercises)..where((t) => t.name.equals(name))).getSingle()).id;

/// About [weeks] weeks of push, pull and leg days up to [now], with weights that slowly rise, a
/// lighter week now and then, and a holiday. Always the same.
Future<int> seedTraining(AppDatabase db, {required DateTime now, int weeks = 30}) async {
  final ids = {
    for (final name in const [
      'Barbell Bench Press',
      'Incline Dumbbell Press',
      'Barbell Overhead Press',
      'Triceps Pushdown',
      'Cable Lateral Raise',
      'Conventional Deadlift',
      'Barbell Bent-Over Row',
      'Pull-Up',
      'Barbell Biceps Curl',
      'Barbell Back Squat',
      '45-Degree Leg Press',
      'Lying Leg Curl',
      'Standing Machine Calf Raise',
      'Forearm Plank',
    ])
      name: (await (db.select(db.exercises)..where((t) => t.name.equals(name))).getSingle()).id,
  };
  var count = 0;
  await db.transaction(() async {
    for (var back = weeks; back >= 0; back--) {
      if (back == 11) continue; // a holiday
      final week = weeks - back;
      final plan = [('Push Day', 1), ('Pull Day', 3), ('Leg Day', 5), if (week % 3 == 1) ('Push Day', 6)];
      for (final (name, weekday) in plan) {
        final day = DateTime(now.year, now.month, now.day - now.weekday % 7 + weekday - back * 7, 18, 10 + week);
        if (day.isAfter(now) || (week % 5 == 3 && weekday == 5)) continue;
        List<SeedSet> sets(double from, double perWeek, int reps, {int count = 3, double step = 2.5}) {
          final kg = ((from + perWeek * week) / step).floor() * step * (week % 8 == 7 ? 0.9 : 1);
          return [
            SeedSet((kg * 0.5 / step).round() * step, 10, type: 'warmup'),
            for (var i = 0; i < count; i++) SeedSet((kg / step).round() * step, reps + (week + i) % 3 - i),
          ];
        }

        final exercises = switch (name) {
          'Push Day' => {
            'Barbell Bench Press': sets(60, 0.85, 8),
            'Incline Dumbbell Press': sets(22, 0.25, 10, step: 2),
            'Barbell Overhead Press': sets(35, 0.4, 8),
            'Cable Lateral Raise': sets(8, 0.12, 14, step: 1),
            'Triceps Pushdown': sets(25, 0.35, 12),
          },
          'Pull Day' => {
            'Conventional Deadlift': sets(90, 1.6, 5, step: 5),
            'Pull-Up': [for (var i = 0; i < 3; i++) SeedSet(null, 6 + week ~/ 6 - i)],
            'Barbell Bent-Over Row': sets(50, 0.7, 9),
            'Barbell Biceps Curl': sets(25, 0.3, 10),
          },
          _ => {
            'Barbell Back Squat': sets(75, 1.25, 7),
            '45-Degree Leg Press': sets(120, 2, 11, step: 5),
            'Lying Leg Curl': sets(30, 0.4, 12),
            'Standing Machine Calf Raise': sets(45, 0.6, 14, step: 5),
            'Forearm Plank': [for (var i = 0; i < 2; i++) SeedSet(null, null, seconds: 45 + week * 2 - i * 10)],
          },
        };
        await insertWorkout(
          db,
          id: 'seed-${count++}',
          name: name,
          start: day,
          minutes: 52 + (week * 7 + weekday * 5) % 23,
          exercises: {
            for (final MapEntry(key: exercise, value: sets) in exercises.entries)
              ids[exercise]!: sets,
          },
        );
      }
    }
  });
  await PersonalRecordRepositoryImpl(db).recalculateAllRecords();
  return count;
}
