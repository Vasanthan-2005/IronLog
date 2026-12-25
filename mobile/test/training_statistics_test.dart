import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_progress.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

var _next = 0;

TrainingSession _session(DateTime at, {int minutes = 60, List<SessionExercise> exercises = const []}) =>
    TrainingSession(
      id: 's${_next++}',
      name: 'Workout',
      startedAt: at,
      durationSeconds: minutes * 60,
      exercises: exercises,
    );

SessionExercise _exercise(
  String id,
  String muscle, {
  int sets = 3,
  int warmups = 0,
  int kg = 1000,
  Map<String, double>? also,
  EquipmentType equipment = EquipmentType.barbell,
}) => SessionExercise(
  exerciseId: id,
  name: id,
  equipment: equipment,
  primaryMuscleId: muscle,
  completedSets: sets + warmups,
  workingSets: sets,
  reps: sets * 10,
  volumeGramReps: kg * 1000,
  setsByMuscle: {if (sets > 0) muscle: sets.toDouble(), ...?also},
);

ActivityLogEntity _activity(DateTime at, {ActivityType type = ActivityType.running, int minutes = 30}) =>
    ActivityLogEntity(
      id: 'a${_next++}',
      type: type,
      name: type.label,
      startedAtMs: at.millisecondsSinceEpoch,
      dateKey: '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
      durationSeconds: minutes * 60,
      createdAtMs: at.millisecondsSinceEpoch,
    );

void main() {
  // A Thursday; weeks start on Sunday, so this one runs from the 20th to the 26th.
  final now = DateTime(2026, 12, 24, 17, 30);

  group('Periods', () {
    StatsPeriod of(StatsRange range, {int back = 0, int weekStartDay = DateTime.sunday}) =>
        StatsPeriod.of(range, now: now, back: back, weekStartDay: weekStartDay);

    test('are whole weeks, months and years', () {
      expect(of(StatsRange.week).start, DateTime(2026, 12, 20));
      expect(of(StatsRange.week).end, DateTime(2026, 12, 27));
      expect(of(StatsRange.week, weekStartDay: DateTime.monday).start, DateTime(2026, 12, 21));
      expect(of(StatsRange.month).start, DateTime(2026, 12));
      expect(of(StatsRange.month).end, DateTime(2027));
      expect(of(StatsRange.year).start, DateTime(2026));
      expect(of(StatsRange.year).end, DateTime(2027));
      // 13 and 26 full weeks, this one included
      expect(of(StatsRange.quarter).end, DateTime(2026, 12, 27));
      expect(daysBetween(of(StatsRange.quarter).start, of(StatsRange.quarter).end), 13 * 7);
      expect(daysBetween(of(StatsRange.halfYear).start, of(StatsRange.halfYear).end), 26 * 7);
    });

    test('step back without a gap or an overlap', () {
      for (final range in StatsRange.values.where((r) => r.canStep)) {
        for (var back = 1; back <= 14; back++) {
          expect(
            of(range, back: back).end,
            of(range, back: back - 1).start,
            reason: '$range $back',
          );
        }
      }
      expect(of(StatsRange.month, back: 12).start, DateTime(2025, 12));
    });

    test('have one chart column for each day, week or month', () {
      expect(of(StatsRange.week).columns, hasLength(7));
      expect(of(StatsRange.month).columns, hasLength(31));
      expect(of(StatsRange.month, back: 1).columns, hasLength(30));
      expect(of(StatsRange.quarter).columns, hasLength(13));
      expect(of(StatsRange.halfYear).columns, hasLength(26));
      expect(of(StatsRange.year).columns, hasLength(12));
      for (final range in StatsRange.values) {
        final columns = of(range).columns;
        expect(columns.first.start, of(range).start);
        expect(columns.last.end, of(range).end);
        for (var i = 1; i < columns.length; i++) {
          expect(columns[i].start, columns[i - 1].end);
        }
      }
    });

    test('a free range covers its first and last day and picks fitting columns', () {
      StatsPeriod custom(DateTime a, DateTime b) =>
          StatsPeriod.of(StatsRange.custom, now: now, customStart: a, customEnd: b);
      final week = custom(DateTime(2026, 12, 1, 9), DateTime(2026, 12, 7, 23));
      expect(week.start, DateTime(2026, 12));
      expect(week.end, DateTime(2026, 12, 8));
      expect(week.step, StatsStep.day);
      expect(custom(DateTime(2026, 12, 7), DateTime(2026, 12)), week); // picked the other way round
      expect(custom(DateTime(2026, 9), DateTime(2026, 12)).step, StatsStep.week);
      expect(custom(DateTime(2025, 1), DateTime(2026, 12)).step, StatsStep.month);
      expect(custom(DateTime(2015, 1), DateTime(2026, 12)).step, StatsStep.year);
      // Weeks cut off at both ends still add up to the range.
      final cut = custom(DateTime(2026, 9, 2), DateTime(2026, 11, 5)).columns;
      expect(cut.first.start, DateTime(2026, 9, 2));
      expect(cut.first.end, DateTime(2026, 9, 6));
      expect(cut.last.end, DateTime(2026, 11, 6));
    });

    test('are compared with as many days of the period before', () {
      final month = of(StatsRange.month).before(now)!;
      expect(month.start, DateTime(2026, 11));
      expect(month.end, DateTime(2026, 11, 25)); // the 1st to the 24th
      final week = of(StatsRange.week).before(now)!;
      expect(week.start, DateTime(2026, 12, 13));
      expect(week.end, DateTime(2026, 12, 18)); // Sunday to Thursday
      // A finished one is compared as a whole, also when the months differ in length.
      final november = of(StatsRange.month, back: 1).before(now)!;
      expect(november.start, DateTime(2026, 10));
      expect(november.end, DateTime(2026, 11));
      expect(of(StatsRange.all).before(now), isNull);
      // On the 31st the month before has no such day.
      final march = StatsPeriod.of(StatsRange.month, now: DateTime(2026, 3, 30)).before(DateTime(2026, 3, 30))!;
      expect(march.end, DateTime(2026, 3));
    });

    test('count calendar days, also across a clock change', () {
      expect(daysBetween(DateTime(2026, 3, 1), DateTime(2026, 4, 1)), 31);
      expect(daysBetween(DateTime(2026, 10, 1), DateTime(2026, 11, 1)), 31);
    });
  });

  group('Report', () {
    final chest = _exercise('bench', 'chest', kg: 3000, also: {'triceps': 1.5});
    final back = _exercise('row', 'back', kg: 1000);

    test('adds up only what lies in the period', () {
      final report = TrainingReport.of(
        sessions: [
          _session(DateTime(2026, 11, 30, 23, 59), exercises: [chest]),
          _session(DateTime(2026, 12, 1, 0, 0), minutes: 50, exercises: [chest, back]),
          _session(DateTime(2026, 12, 24, 17), minutes: 70, exercises: [chest]),
        ],
        period: StatsPeriod.of(StatsRange.month, now: now),
        now: now,
      );
      expect(report.totals.workouts, 2);
      expect(report.totals.volumeGramReps, 7000000);
      expect(report.totals.seconds, 120 * 60);
      expect(report.totals.averageSeconds, 60 * 60);
      expect(report.totals.exercises, 3);
      expect(report.totals.exerciseIds, {'bench', 'row'});
      expect(report.totals.muscleIds, {'chest', 'back'});
      expect(report.before, isNull); // the first workout was on the 30th of November
    });

    test('is not compared with a period in which the records only began', () {
      TrainingReport since(DateTime first) => TrainingReport.of(
        sessions: [_session(first), _session(DateTime(2026, 11, 20)), _session(DateTime(2026, 12, 2))],
        period: StatsPeriod.of(StatsRange.month, now: now),
        now: now,
      );
      expect(since(DateTime(2026, 11, 18)).before, isNull);
      expect(since(DateTime(2026, 11, 8)).before, isNull);
      expect(since(DateTime(2026, 11, 7)).before!.workouts, 2);
      expect(since(DateTime(2026, 3, 1)).before!.workouts, 1);
    });

    test('a workout without a duration does not lower the average', () {
      final totals = StrengthTotals.of([
        _session(DateTime(2026, 12, 1), minutes: 60),
        _session(DateTime(2026, 12, 2), minutes: 0),
      ]);
      expect(totals.workouts, 2);
      expect(totals.averageSeconds, 3600);
      expect(StrengthTotals.of([_session(DateTime(2026, 12, 2), minutes: 0)]).averageSeconds, isNull);
    });

    test('columns add up to the totals', () {
      final sessions = [
        for (var i = 0; i < 200; i += 3) _session(DateTime(2026, 12, 24 - i, 18), exercises: [chest, back]),
      ];
      for (final range in StatsRange.values) {
        final report = TrainingReport.of(
          sessions: sessions,
          period: StatsPeriod.of(
            range,
            now: now,
            first: sessions.last.day,
            customStart: DateTime(2026, 8, 5),
            customEnd: DateTime(2026, 11, 3),
          ),
          now: now,
        );
        expect(report.totals.workouts, greaterThan(0), reason: '$range');
        expect(report.columns.fold(0, (sum, c) => sum + c.strength.workouts), report.totals.workouts, reason: '$range');
        expect(
          report.columns.fold(0, (sum, c) => sum + c.strength.volumeGramReps),
          report.totals.volumeGramReps,
          reason: '$range',
        );
        for (final c in report.columns) {
          expect(c.strength.days.every((d) => !d.isBefore(c.start) && d.isBefore(c.end)), isTrue);
        }
      }
    });

    test('workouts per week counts from the first training and never less than a week', () {
      final start = DateTime(2026, 12, 11); // two weeks ago
      final report = TrainingReport.of(
        sessions: [
          for (final day in [11, 13, 16, 18, 21, 23]) _session(DateTime(2026, 12, day, 8)),
        ],
        period: StatsPeriod.of(StatsRange.year, now: now),
        now: now,
      );
      expect(daysBetween(start, now), 13);
      expect(report.workoutsPerWeek, closeTo(3, 0.001)); // 6 in 14 days, not 6 in 51 weeks

      final week = TrainingReport.of(
        sessions: [_session(DateTime(2026, 12, 21)), _session(DateTime(2026, 12, 23)), _session(DateTime(2026, 1, 5))],
        period: StatsPeriod.of(StatsRange.week, now: now),
        now: now,
      );
      expect(week.workoutsPerWeek, 2);
    });

    test('weeks trained leaves out the empty running week and time before the first training', () {
      TrainingReport of(List<TrainingSession> sessions) => TrainingReport.of(
        sessions: sessions,
        activities: [_activity(DateTime(2026, 12, 8))],
        period: StatsPeriod.of(StatsRange.quarter, now: now),
        now: now,
        weeklyGoal: 2,
      );
      // First training in the week of November 29; then a pause, a run, and two in the week after.
      final sessions = [
        _session(DateTime(2026, 11, 30)),
        _session(DateTime(2026, 12, 13)),
        _session(DateTime(2026, 12, 15)),
      ];
      final report = of(sessions);
      expect(report.weeks, 3);
      expect(report.weeksTrained, 3); // the run counts
      expect(report.weeksWithGoal, 1);
      expect(report.trainingDayCount, 4);
      expect(report.sessions, 4);
      expect(report.columns.fold(0, (sum, c) => sum + c.cardio.sessions), 1);
      expect(report.seconds, (3 * 60 + 30) * 60);
      expect(of([...sessions, _session(DateTime(2026, 12, 21))]).weeks, 4);
    });

    test('without any workout everything is zero and nothing fails', () {
      for (final range in StatsRange.values) {
        final report = TrainingReport.of(
          sessions: const [],
          period: StatsPeriod.of(range, now: now),
          now: now,
        );
        expect(report.totals.workouts, 0);
        expect(report.totals.averageSeconds, isNull);
        expect(report.workoutsPerWeek, 0);
        expect(report.weeksTrained, 0);
        expect(report.columns.every((c) => c.sessions == 0), isTrue);
      }
      expect(muscleShares(const []), isEmpty);
      expect(trainingDays(const [], const []), isEmpty);
    });

    test('change is a percentage only when there was something before', () {
      expect(changeInPercent(15, 10), 50);
      expect(changeInPercent(5, 10), -50);
      expect(changeInPercent(5, 0), isNull);
    });
  });

  group('Muscles', () {
    test('shares add up to one and use the main muscle for volume', () {
      final sessions = [
        _session(
          DateTime(2026, 12, 1),
          exercises: [
            _exercise('bench', 'chest', kg: 3000, also: {'triceps': 1.5}),
            _exercise('row', 'back', kg: 1000),
          ],
        ),
      ];
      final shares = muscleShares(sessions);
      expect(shares.map((m) => m.muscleId), ['chest', 'back', 'triceps']);
      expect(shares.first.volumeShare, 0.75);
      expect(shares.fold(0.0, (sum, m) => sum + m.volumeShare), closeTo(1, 1e-9));
      expect(shares.fold(0.0, (sum, m) => sum + m.setShare), closeTo(1, 1e-9));
      expect(shares.last.volumeGramReps, 0);
      expect(shares.last.sets, 1.5);
      expect(shares.last.workouts, 0);
    });

    test('warm-up sets alone are no training of a muscle', () {
      final sessions = [
        _session(DateTime(2026, 12, 1), exercises: [_exercise('bench', 'chest', sets: 0, warmups: 2)]),
      ];
      expect(muscleShares(sessions), isEmpty);
      expect(StrengthTotals.of(sessions).muscleIds, isEmpty);
    });

    test('a filter keeps only matching exercises and drops workouts without one', () {
      final session = _session(
        DateTime(2026, 12, 1),
        exercises: [
          _exercise('bench', 'chest', also: {'triceps': 1.5}),
          _exercise('curl', 'biceps', equipment: EquipmentType.dumbbell),
        ],
      );
      expect(session.only(), same(session));
      expect(session.only(muscleId: 'triceps')!.exercises.single.exerciseId, 'bench');
      expect(session.only(equipment: EquipmentType.dumbbell)!.exercises.single.exerciseId, 'curl');
      expect(session.only(muscleId: 'chest', equipment: EquipmentType.dumbbell), isNull);
    });
  });

  test('exercises are ranked by how often they were done', () {
    final ranking = exerciseTotals([
      _session(DateTime(2026, 12, 1), exercises: [_exercise('row', 'back'), _exercise('curl', 'biceps', sets: 5)]),
      _session(
        DateTime(2026, 12, 3),
        // the same exercise twice in one workout is still one workout
        exercises: [_exercise('row', 'back', warmups: 1), _exercise('row', 'back')],
      ),
    ]);
    expect(ranking.map((e) => e.exerciseId), ['row', 'curl']);
    expect(ranking.first.workouts, 2);
    expect(ranking.first.sets, 10);
    expect(ranking.first.volumeGramReps, 3000000);
    expect(ranking.first.lastDay, DateTime(2026, 12, 3));
    expect(exerciseTotals(const []), isEmpty);
  });

  group('Regularity', () {
    test('streaks count weeks in a row and allow the running week to be empty', () {
      DateTime weeksAgo(int n) => DateTime(2026, 12, 24 - 7 * n);
      ({int current, int longest}) of(List<int> ago) => weekStreaks([for (final n in ago) weeksAgo(n)], now: now);
      expect(of([]), (current: 0, longest: 0));
      expect(of([0]), (current: 1, longest: 1));
      expect(of([1, 2, 3]), (current: 3, longest: 3));
      expect(of([2, 3]), (current: 0, longest: 2));
      expect(of([0, 1, 5, 6, 7, 8]), (current: 2, longest: 4));
    });

    test('a year of weekly training is one streak whatever the clocks do', () {
      final days = [for (var i = 0; i < 60; i++) DateTime(2026, 12, 24 - 7 * i)];
      expect(weekStreaks(days, now: now), (current: 60, longest: 60));
    });

    test('is measured against the sessions per week the user aims for', () {
      final c = TrainingConsistency.of(
        trainingDays(
          [
            _session(DateTime(2026, 12, 21)),
            _session(DateTime(2026, 12, 23)),
            _session(DateTime(2026, 12, 2)),
            _session(DateTime(2026, 11, 30)),
            _session(DateTime(2026, 12, 30)), // entered for a day to come
          ],
          [_activity(DateTime(2026, 12, 23))], // on the same day as a workout
        ),
        now: now,
        weeklyGoal: 4,
      );
      expect(c.sessionsThisWeek, 3);
      expect(c.week, 0.75);
      expect(c.sessionsThisMonth, 4);
      expect(c.monthlyGoal, 18); // 4 a week for 31 days
      expect(c.month, closeTo(4 / 18, 1e-9));
      expect(c.currentStreak, 1);
    });

    test('more than the goal is not more than all', () {
      final c = TrainingConsistency.of(
        trainingDays([for (var d = 20; d <= 24; d++) _session(DateTime(2026, 12, d))], const []),
        now: now,
        weeklyGoal: 3,
      );
      expect(c.sessionsThisWeek, 5);
      expect(c.week, 1);
    });

    test('days gather gym, cardio and sports', () {
      final day = DateTime(2026, 12, 24);
      final days = trainingDays(
        [_session(DateTime(2026, 12, 24, 7), minutes: 40)],
        [_activity(DateTime(2026, 12, 24, 19)), _activity(DateTime(2026, 12, 23, 19), type: ActivityType.football)],
      );
      expect(days[day]!.gym, 1);
      expect(days[day]!.cardio, 1);
      expect(days[day]!.seconds, 70 * 60);
      expect(days[DateTime(2026, 12, 23)]!.sport, 1);
    });
  });

  group('Exercise progress', () {
    ExerciseHistoryEntry entry(DateTime at, List<(int kg, int reps, SetType type)> sets, {int volume = 0}) =>
        ExerciseHistoryEntry(
          workoutId: 'w${at.millisecondsSinceEpoch}',
          workoutName: 'Workout',
          performedAtMs: at.toUtc().millisecondsSinceEpoch,
          totalVolumeGramReps: volume,
          sets: [
            for (final (i, s) in sets.indexed)
              ExerciseHistorySetItem(setOrder: i, setType: s.$3, weightGrams: s.$1 * 1000, reps: s.$2),
          ],
        );
    const normal = SetType.normal;
    const warmup = SetType.warmup;
    final history = [
      entry(DateTime(2026, 12, 20), [(60, 10, warmup), (100, 5, normal), (90, 8, normal)], volume: 1820000),
      entry(DateTime(2026, 12, 10), [(100, 6, normal)], volume: 600000),
      entry(DateTime(2026, 11, 1), [(80, 12, normal)], volume: 960000),
    ];
    const type = ExerciseType.weightedReps;

    test('follows weight, repetitions and volume from the oldest to the latest workout', () {
      List<int> values(ProgressMetric m) => [for (final p in progressOf(m, history, type)) p.value];
      expect(values(ProgressMetric.weight), [80000, 100000, 100000]);
      expect(values(ProgressMetric.bestSetReps), [12, 6, 8]); // warm-up repetitions do not count
      expect(values(ProgressMetric.sessionReps), [12, 6, 13]);
      expect(values(ProgressMetric.sessionVolume), [960000, 600000, 1820000]);
      expect(values(ProgressMetric.bestSetVolume), [960000, 600000, 720000]);
      expect(values(ProgressMetric.longestDuration), isEmpty);
    });

    test('keeps to the days asked for', () {
      final points = progressOf(
        ProgressMetric.weight,
        history,
        type,
        start: DateTime(2026, 12, 10),
        end: DateTime(2026, 12, 20),
      );
      expect(points.single.entry.workoutId, history[1].workoutId);
    });

    test('a record belongs to the first workout that reached it', () {
      final best = bestOf(progressOf(ProgressMetric.weight, history, type))!;
      expect(best.value, 100000);
      expect(best.date, DateTime(2026, 12, 10));
      expect(bestOf(const []), isNull);
    });

    test('compares the latest workout with the one before', () {
      final rows = {for (final c in compareLatest(history, type)) c.metric: c.difference};
      expect(rows[ProgressMetric.weight], 0);
      expect(rows[ProgressMetric.bestSetReps], 2);
      expect(rows[ProgressMetric.sessionVolume], 1220000);
      expect(compareLatest([history.first], type).every((c) => c.previous == null), isTrue);
      expect(compareLatest(const [], type), isEmpty);
    });
  });
}
