import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/services/energy_estimate.dart';
import 'package:ironlog/domain/services/training_insights.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

var _next = 0;

SessionExercise _lift(String name, String muscle, {double? kg, int sets = 3, int reps = 8}) => SessionExercise(
  exerciseId: name,
  name: name,
  primaryMuscleId: muscle,
  primaryMuscleSlug: muscle,
  completedSets: sets,
  workingSets: sets,
  reps: sets * reps,
  hardSets: sets.toDouble(),
  bestOneRepMaxGrams: kg == null ? null : (kg * 1000).round(),
  volumeGramReps: ((kg ?? 0) * 1000 * sets * reps).round(),
);

TrainingSession _session(DateTime day, List<SessionExercise> exercises, {int minutes = 60}) => TrainingSession(
  id: 's${_next++}',
  name: 'Workout',
  startedAt: day,
  durationSeconds: minutes * 60,
  exercises: exercises,
);

ActivityLogEntity _activity(ActivityType type, {int minutes = 30, int? meters, int? kcal}) => ActivityLogEntity(
  id: 'a${_next++}',
  type: type,
  name: type.label,
  startedAtMs: DateTime(2026, 12, 20).millisecondsSinceEpoch,
  dateKey: '2026-12-20',
  durationSeconds: minutes * 60,
  distanceMeters: meters,
  caloriesKcal: kcal,
);

void main() {
  final until = DateTime(2026, 12, 25); // the first day that does not count
  DateTime ago(int days) => DateTime(until.year, until.month, until.day - 1 - days);
  TrainingInsights of(List<TrainingSession> sessions) =>
      TrainingInsights.of(sessions, days: trainingDays(sessions, const []), until: until);

  group('Progress', () {
    test('compares the best of four weeks with the best of the four before', () {
      final insights = of([
        _session(ago(50), [_lift('Bench', 'chest', kg: 100), _lift('Squat', 'quadriceps', kg: 150)]),
        _session(ago(40), [_lift('Bench', 'chest', kg: 98), _lift('Pull-Up', 'back', reps: 8)]),
        _session(ago(20), [_lift('Bench', 'chest', kg: 104), _lift('Squat', 'quadriceps', kg: 141)]),
        _session(ago(3), [_lift('Bench', 'chest', kg: 110), _lift('Pull-Up', 'back', reps: 10)]),
        // Only now: nothing to compare with.
        _session(ago(2), [_lift('Curl', 'biceps', kg: 40)]),
      ]);
      expect(
        {for (final t in insights.trends) t.name: (t.change * 100).round()},
        {'Pull-Up': 25, 'Bench': 10, 'Squat': -6},
      );
      expect(insights.up.map((t) => t.name), ['Pull-Up', 'Bench']);
      expect(insights.down.map((t) => t.name), ['Squat']);
      expect({for (final m in insights.improving) m.name: (m.change * 100).round()}, {'Back': 25, 'Chest': 10});
    });

    test('older training does not count as progress', () {
      final insights = of([
        _session(ago(80), [_lift('Bench', 'chest', kg: 60)]),
        _session(ago(5), [_lift('Bench', 'chest', kg: 100)]),
      ]);
      expect(insights.trends, isEmpty);
      expect(insights.improving, isEmpty);
    });

    test('the same load is neither a gain nor a loss', () {
      final insights = of([
        _session(ago(35), [_lift('Bench', 'chest', kg: 100)]),
        _session(ago(5), [_lift('Bench', 'chest', kg: 100.4)]),
      ]);
      expect(insights.trends, hasLength(1));
      expect(insights.up, isEmpty);
      expect(insights.down, isEmpty);
    });
  });

  group('Neglected muscles', () {
    test('are those with less than three hard sets a week', () {
      final insights = of([
        for (final d in [1, 4, 8, 11, 15, 18, 22, 25])
          _session(ago(d), [
            _lift('Barbell Bench Press', 'chest', kg: 100, sets: 4),
            _lift('Barbell Row', 'back', kg: 80, sets: 4),
          ]),
      ]);
      expect(insights.hasHabit, isTrue);
      final names = insights.neglected.map((m) => m.name);
      expect(names, containsAll(['Calves', 'Hamstrings', 'Quadriceps']));
      expect(names, isNot(contains('Chest')));
      expect(names, isNot(contains('Back')));
      expect(insights.neglected.first.hardSetsPerWeek, lessThan(0.25));
    });

    test('are not named to someone who has only begun', () {
      final insights = of([
        for (final d in [0, 2, 4, 6]) _session(ago(d), [_lift('Barbell Bench Press', 'chest', kg: 60)]),
      ]);
      expect(insights.hasHabit, isFalse);
      expect(insights.neglected, isEmpty);
    });
  });

  group('Regularity', () {
    test('compares sessions a week', () {
      final insights = of([
        for (final d in [1, 3, 5, 8, 10, 12, 15, 17, 19, 22, 24, 26]) _session(ago(d), const []),
        for (final d in [30, 35, 42, 50, 55]) _session(ago(d), const []),
      ]);
      expect(insights.sessionsPerWeek, 3);
      expect(insights.sessionsPerWeekBefore, 1.25);
    });

    test('has nothing to compare with in the first weeks', () {
      final insights = of([
        for (final d in [1, 3, 5, 8, 10, 13]) _session(ago(d), const []),
      ]);
      expect(insights.sessionsPerWeek, 3);
      expect(insights.sessionsPerWeekBefore, isNull);
    });
  });

  test('the shares of the exercises are those of their hard sets', () {
    final shares = exerciseShares([
      _session(ago(1), [_lift('Bench', 'chest', kg: 100, sets: 5), _lift('Row', 'back', kg: 80)]),
      _session(ago(2), [_lift('Curl', 'biceps', kg: 30, sets: 2)]),
    ]);
    expect({for (final s in shares) s.name: s.share}, {'Bench': 0.5, 'Row': 0.3, 'Curl': 0.2});
  });

  group('Goal of a period', () {
    final now = DateTime(2026, 12, 24, 18); // a Thursday
    final days = {
      for (final d in [2, 5, 9, 12, 16, 21, 23, 24]) DateTime(2026, 12, d): const TrainingDay(gym: 1),
      DateTime(2026, 12, 25): const TrainingDay(gym: 1), // not in question today
    };
    ({int done, int goal}) of(StatsRange range, {int back = 0}) => goalOf(
      StatsPeriod.of(range, now: now, back: back),
      days,
      now: now,
      weeklyGoal: 4,
    );

    test('is that of the whole week, also for a day in it', () {
      expect(of(StatsRange.week), (done: 4, goal: 4));
      expect(of(StatsRange.today), (done: 4, goal: 4));
      expect(of(StatsRange.week, back: 1), (done: 1, goal: 4));
    });

    test('is that of the days so far in a running month', () {
      expect(of(StatsRange.month).goal, 14); // 24 days of 4 in 7
      expect(of(StatsRange.month, back: 1), (done: 0, goal: 17));
    });

    test('weeks before the first training are not held against anyone', () {
      final weeks = sessionsPerWeek(days, last: now, count: 8);
      expect(weeks.map((w) => w.sessions), [2, 2, 1, 4]);
      expect(weeks.first.start, DateTime(2026, 11, 29));
    });
  });

  group('Calories', () {
    test('of a workout follow from time and body weight', () {
      // 3.5 MET × 80 kg × 1 h
      expect(EnergyEstimate.gym(seconds: 3600, bodyWeightGrams: 80000), 280);
    });

    test('of an activity: what was entered comes first, then speed, then the usual value', () {
      int? kcal(ActivityLogEntity a) => EnergyEstimate.activity(a, bodyWeightGrams: 70000);
      expect(kcal(_activity(ActivityType.running, kcal: 333)), 333);
      // 10 km/h is 9.5 + 1 MET by the running formula.
      expect(EnergyEstimate.metOf(_activity(ActivityType.running, meters: 5000)), closeTo(10.5, 0.05));
      // 5 km/h
      expect(EnergyEstimate.metOf(_activity(ActivityType.walking, meters: 2500)), closeTo(3.4, 0.05));
      expect(kcal(_activity(ActivityType.badminton, minutes: 60)), 385);
      expect(kcal(_activity(ActivityType.otherSport)), isNull);
    });

    test('are not made up without a body weight', () {
      final sessions = [_session(ago(1), const [])];
      expect(EnergyEstimate.total(sessions: sessions, activities: const [], bodyWeightOn: (_) => null), isNull);
      expect(
        EnergyEstimate.total(
          sessions: sessions,
          activities: [_activity(ActivityType.running, kcal: 100)],
          bodyWeightOn: (_) => 80000,
        ),
        380,
      );
    });
  });
}
