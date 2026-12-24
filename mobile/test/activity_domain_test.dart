// Cardio and sports without a database or screen: types, two-of-three calculation,
// validation, totals, records, the summary of all training, and how it is written.
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';
import 'package:ironlog/domain/services/activity_calculator.dart';
import 'package:ironlog/domain/services/activity_validation.dart';
import 'package:ironlog/features/activities/activity_charts.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

var _id = 0;

ActivityLogEntity _entry(
  ActivityType type,
  DateTime at, {
  int minutes = 30,
  int? meters,
  int? climb,
  int? kcal,
  int? hr,
  int? maxHr,
  int? laps,
  int? pool,
  String? name,
  bool time = true,
}) => ActivityLogEntity(
  id: '${_id++}',
  type: type,
  name: name ?? type.label,
  startedAtMs: at.millisecondsSinceEpoch,
  hasStartTime: time,
  dateKey: time ? '' : at.toIso8601String().substring(0, 10),
  durationSeconds: minutes * 60,
  distanceMeters: meters,
  elevationGainMm: climb,
  poolLengthMm: pool,
  laps: laps,
  caloriesKcal: kcal,
  avgHeartRateBpm: hr,
  maxHeartRateBpm: maxHr,
);

WorkoutEntity _workout(DateTime at, {int minutes = 60}) => WorkoutEntity(
  id: 'w${_id++}',
  name: 'Gym',
  startedAtMs: at.millisecondsSinceEpoch,
  durationSeconds: minutes * 60,
  status: WorkoutStatus.completed,
  createdAtMs: 0,
  updatedAtMs: 0,
);

void main() {
  group('activity types', () {
    test('ids are unique and those of the first version still exist', () {
      expect({for (final t in ActivityType.values) t.dbValue}, hasLength(ActivityType.values.length));
      for (final id in [
        'running',
        'jogging',
        'walking',
        'treadmill_running',
        'treadmill_walking',
        'cycling',
        'swimming',
        'rowing',
        'elliptical',
        'stair_climbing',
        'jump_rope',
        'hiking',
        'other_cardio',
        'badminton',
        'football',
        'basketball',
        'tennis',
        'cricket',
        'volleyball',
        'table_tennis',
        'other_sport',
      ]) {
        expect(ActivityType.byId(id), isNotNull, reason: id);
      }
    });

    test('an id from a newer app version is shown as "Other" of its kind', () {
      expect(ActivityType.fromDb('parkour', ActivityKind.cardio), ActivityType.otherCardio);
      expect(ActivityType.fromDb('padel', ActivityKind.sport), ActivityType.otherSport);
    });

    test('each activity only has what fits it', () {
      expect(ActivityType.running.has(ActivityField.elevation), isTrue);
      expect(ActivityType.treadmillRunning.has(ActivityField.elevation), isFalse);
      expect(ActivityType.poolSwimming.profile.essential, contains(ActivityField.laps));
      expect(ActivityType.openWaterSwimming.has(ActivityField.poolLength), isFalse);
      expect(ActivityType.badminton.has(ActivityField.distance), isFalse);
      expect(ActivityType.cycling.profile.rates, [ActivityRate.speed]);
      for (final t in ActivityType.values) {
        expect(t.has(ActivityField.calories) && t.has(ActivityField.heartRate), isTrue, reason: t.label);
        if (t.profile.rates.isNotEmpty) expect(t.has(ActivityField.distance), isTrue, reason: t.label);
        if (t.has(ActivityField.cadence)) expect(t.profile.cadenceUnit, isNotEmpty, reason: t.label);
      }
      // What the first version could store for an activity must survive the next edit.
      const firstVersion = {
        ActivityField.distance: [
          'running',
          'jogging',
          'walking',
          'treadmill_running',
          'treadmill_walking',
          'hiking',
          'cycling',
          'swimming',
          'rowing',
          'elliptical',
          'other_cardio',
          'football',
          'other_sport',
        ],
        ActivityField.steps: ['walking', 'treadmill_walking', 'hiking', 'stair_climbing', 'other_cardio'],
      };
      for (final MapEntry(key: field, value: ids) in firstVersion.entries) {
        for (final id in ids) {
          expect(ActivityType.byId(id)!.has(field), isTrue, reason: '$id keeps its ${field.name}');
        }
      }
    });
  });

  group('calculator', () {
    ActivityCalculator calc([ActivityType type = ActivityType.running]) => ActivityCalculator(type);
    const paceSix = 1000 / 360; // 6:00 min/km

    test('any two of duration, distance and pace give the third', () {
      final c = calc()
        ..enter(ActivityInput.duration, 1800)
        ..enter(ActivityInput.distance, 5000);
      expect(1000 / c.metersPerSecond!, closeTo(360, 1e-9));
      expect(c.isCalculated(ActivityInput.rate), isTrue);
      expect(c.isCalculated(ActivityInput.distance), isFalse);

      final d = calc()
        ..enter(ActivityInput.duration, 1800)
        ..enter(ActivityInput.rate, paceSix);
      expect(d.meters, closeTo(5000, 1e-6));
      expect(d.isCalculated(ActivityInput.distance), isTrue);

      final t = calc()
        ..enter(ActivityInput.distance, 20000)
        ..enter(ActivityInput.rate, 20 / 3.6);
      expect(t.seconds, closeTo(3600, 1e-6));
      expect(t.isCalculated(ActivityInput.duration), isTrue);
    });

    test('one value alone gives nothing', () {
      final c = calc()..enter(ActivityInput.distance, 5000);
      expect((c.seconds, c.metersPerSecond, c.laps), (null, null, null));
      c.enter(ActivityInput.distance, null);
      expect(c.meters, isNull);
    });

    test('with all three typed the oldest gives way, and comes back when another is cleared', () {
      final c = calc()
        ..enter(ActivityInput.duration, 1800)
        ..enter(ActivityInput.distance, 5000)
        ..enter(ActivityInput.rate, 1000 / 330);
      expect(c.seconds, closeTo(1650, 1e-6));
      expect(c.isCalculated(ActivityInput.duration), isTrue);
      c.enter(ActivityInput.rate, null);
      expect(c.seconds, 1800, reason: 'what was typed is not lost');
      expect(c.isCalculated(ActivityInput.rate), isTrue);
    });

    test('pool lengths give the distance, whichever is entered first', () {
      final c = calc(ActivityType.poolSwimming)
        ..enter(ActivityInput.laps, 40)
        ..enter(ActivityInput.duration, 2400);
      expect(c.meters, isNull, reason: 'the pool is not known yet');
      c.changePool(25);
      expect(c.meters, 1000);
      expect(c.isDistanceFromLaps, isTrue);
      expect(100 / c.metersPerSecond!, closeTo(240, 1e-9));
      c.changePool(50);
      expect(c.meters, 2000);
    });

    test('a typed distance gives the laps, but only when they come out even', () {
      final c = calc(ActivityType.swimming)
        ..changePool(25)
        ..enter(ActivityInput.distance, 1000);
      expect((c.laps, c.isCalculated(ActivityInput.laps)), (40, true));
      c.enter(ActivityInput.distance, 1010);
      expect(c.laps, isNull);
      // 40 lengths of 25 yards, stored as whole metres.
      c
        ..changePool(22.86)
        ..enter(ActivityInput.distance, 914);
      expect(c.laps, 40);
    });

    test('counted lengths win over an older distance and are never replaced by a pace', () {
      final c = calc(ActivityType.poolSwimming)
        ..changePool(25)
        ..enter(ActivityInput.distance, 1500)
        ..enter(ActivityInput.laps, 40)
        ..enter(ActivityInput.duration, 2400);
      expect(c.meters, 1000);
      c.enter(ActivityInput.rate, 100 / 210);
      expect((c.laps, c.meters), (40, 1000));
      expect(c.seconds, closeTo(2100, 1e-6));
    });

    test('without a pool length laps and distance are independent', () {
      final c = calc(ActivityType.poolSwimming)
        ..enter(ActivityInput.laps, 30)
        ..enter(ActivityInput.distance, 1000);
      expect((c.laps, c.meters), (30, 1000));
    });

    test('values that do not fit the activity are ignored until it is changed back', () {
      final c = calc()
        ..enter(ActivityInput.duration, 1800)
        ..enter(ActivityInput.rate, paceSix)
        ..changeType(ActivityType.badminton);
      expect((c.seconds, c.meters, c.metersPerSecond), (1800, null, null));
      c.changeType(ActivityType.walking);
      expect(c.meters, closeTo(5000, 1e-6));
    });
  });

  group('validation', () {
    final now = DateTime(2026, 12, 24, 18);
    final morning = DateTime(2026, 12, 24, 7);
    Map<ActivityPart, String> check(ActivityLogEntity a) => activityProblems(a.fitted, now: now);

    test('accepts the examples of the specification', () {
      final yesterday = DateTime(2026, 12, 23);
      expect(check(_entry(ActivityType.running, yesterday, meters: 5000, time: false)), isEmpty);
      expect(
        check(_entry(ActivityType.swimming, yesterday, minutes: 40, meters: 1000, pool: 25000, laps: 40, time: false)),
        isEmpty,
      );
      expect(check(_entry(ActivityType.cycling, yesterday, minutes: 60, meters: 20000, time: false)), isEmpty);
    });

    test('refuses the future, by day, by start time and by end', () {
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 25), time: false)).keys, [ActivityPart.day]);
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 25, 6))).keys, [ActivityPart.day]);
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 24, 19))).keys, [ActivityPart.startTime]);
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 24, 17, 45), minutes: 60)).keys, [
        ActivityPart.startTime,
      ]);
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 24, 17, 28), minutes: 32)), isEmpty);
      expect(check(_entry(ActivityType.running, now, time: false)), isEmpty, reason: 'today without a time');
      expect(check(_entry(ActivityType.running, DateTime(1999, 12, 31), time: false)).keys, [ActivityPart.day]);
    });

    test('needs a duration of at most a day, and a name for "Other"', () {
      expect(
        check(_entry(ActivityType.running, morning, minutes: 0))[ActivityPart.duration],
        'Enter how long it took.',
      );
      expect(check(_entry(ActivityType.running, DateTime(2026, 12, 20), minutes: 1441)).keys, [ActivityPart.duration]);
      expect(check(_entry(ActivityType.otherCardio, morning, name: '  ')).keys, [ActivityPart.name]);
      expect(check(_entry(ActivityType.otherCardio, morning, name: 'Rucking')), isEmpty);
    });

    test('catches impossible values and explains them', () {
      final maxBelowAverage = check(_entry(ActivityType.running, morning, hr: 160, maxHr: 150));
      expect(maxBelowAverage, {ActivityPart.maxHeartRate: 'The maximum cannot be lower than the average.'});
      expect(check(_entry(ActivityType.running, morning, hr: 150, maxHr: 150)), isEmpty);
      expect(check(_entry(ActivityType.running, morning, hr: 400)).keys, [ActivityPart.heartRate]);
      expect(check(_entry(ActivityType.running, morning, meters: 0)).keys, [ActivityPart.distance]);
      expect(check(_entry(ActivityType.running, morning, meters: 50000)).keys, [
        ActivityPart.distance,
      ], reason: '100 km/h');
      expect(check(_entry(ActivityType.running, morning, meters: 5)), {
        ActivityPart.distance: 'Too slow to be true. Check distance, unit and duration.',
      }, reason: '5 m in half an hour: metres instead of kilometres');
      expect(check(_entry(ActivityType.openWaterSwimming, morning, meters: 50)), isEmpty, reason: 'a first swim');
      expect(check(_entry(ActivityType.cycling, morning, minutes: 60, meters: 45000)), isEmpty);
      expect(check(_entry(ActivityType.poolSwimming, morning, pool: 2000)).keys, [ActivityPart.poolLength]);
      expect(check(_entry(ActivityType.poolSwimming, morning, laps: 0)).keys, [ActivityPart.laps]);
      expect(check(_entry(ActivityType.hiking, morning, climb: 40000 * 1000)).keys, [ActivityPart.elevation]);
      expect(check(_entry(ActivityType.hiking, morning, climb: 0)), isEmpty, reason: 'a flat walk');
      expect(check(_entry(ActivityType.running, morning, kcal: 100000)).keys, [ActivityPart.calories]);
    });

    test('a value that does not fit the activity is dropped, not complained about', () {
      final a = _entry(ActivityType.badminton, morning, meters: 0, laps: -4, pool: 1).fitted;
      expect((a.distanceMeters, a.laps, a.poolLengthMm), (null, null, null));
      expect(activityProblems(a, now: now), isEmpty);
    });
  });

  test('an entry without a start time belongs to its day in every time zone', () {
    // Stored as noon somewhere far away: the date counts, not the moment.
    for (final offset in [-11, 0, 14]) {
      final a = ActivityLogEntity(
        id: 'x',
        type: ActivityType.running,
        name: 'Running',
        durationSeconds: 60,
        hasStartTime: false,
        dateKey: '2026-12-23',
        startedAtMs: DateTime.utc(2026, 12, 23, 12).subtract(Duration(hours: offset)).millisecondsSinceEpoch,
      );
      expect(a.day, DateTime(2026, 12, 23));
    }
  });

  group('totals and periods', () {
    final now = DateTime(2026, 12, 24, 18); // A Thursday.

    test('weeks start on the chosen day and empty ones count as zero', () {
      expect(startOfPeriod(TrainingPeriod.week, now), DateTime(2026, 12, 20));
      expect(startOfPeriod(TrainingPeriod.week, now, weekStartDay: DateTime.monday), DateTime(2026, 12, 21));
      final entries = [
        _entry(ActivityType.running, DateTime(2026, 12, 20, 8), meters: 5000),
        _entry(ActivityType.cycling, DateTime(2026, 12, 22, 8), minutes: 60, meters: 20000, kcal: 400),
        _entry(ActivityType.running, DateTime(2026, 12, 8, 8), minutes: 20),
      ];
      final sunday = activityBuckets(entries, period: TrainingPeriod.week, count: 3, now: now);
      expect(sunday.map((b) => b.totals.count), [1, 0, 2]);
      expect(sunday.last.totals.durationSeconds, 5400);
      expect(sunday.last.totals.distanceMeters, 25000);
      expect(sunday.last.totals.caloriesKcal, 400, reason: 'only what was entered');
      expect((sunday.last.start, sunday.last.end), (DateTime(2026, 12, 20), DateTime(2026, 12, 27)));
      final monday = activityBuckets(entries, period: TrainingPeriod.week, count: 3, now: now, weekStartDay: 1);
      expect(monday.map((b) => b.totals.count), [1, 1, 1]);
      final months = activityBuckets(entries, period: TrainingPeriod.month, count: 2, now: now);
      expect(months.map((b) => (b.start.month, b.totals.count)), [(11, 0), (12, 3)]);
    });

    test('frequency covers the last weeks, from the first entry on', () {
      expect(activityFrequency(const [], now: now).perWeek, 0);
      final started = activityFrequency([
        _entry(ActivityType.running, DateTime(2026, 12, 15)),
        _entry(ActivityType.running, DateTime(2026, 12, 16)),
        _entry(ActivityType.running, DateTime(2026, 12, 21)),
      ], now: now);
      expect((started.perWeek, started.weeks, started.currentStreak, started.longestStreak), (1.5, 2, 2, 2));
      // Nothing this week yet: the streak is not over. An old streak was longer.
      final older = activityFrequency([
        for (final day in [1, 8, 15]) _entry(ActivityType.running, DateTime(2026, 9, day)),
        _entry(ActivityType.running, DateTime(2026, 12, 18)),
      ], now: now);
      expect((older.weeks, older.perWeek, older.currentStreak, older.longestStreak), (8, 1 / 8, 1, 3));
    });

    test('gym, cardio and sports stay apart and add up', () {
      final day = DateTime(2026, 12, 22, 7);
      final workouts = [_workout(day), _workout(DateTime(2026, 12, 19, 23, 30)), _workout(DateTime(2026, 11, 1))];
      final activities = [
        _entry(ActivityType.running, day),
        _entry(ActivityType.badminton, DateTime(2026, 12, 23), minutes: 90, time: false),
        _entry(ActivityType.running, DateTime(2026, 12, 6)),
      ];
      final weeks = trainingBuckets(
        workouts: workouts,
        activities: activities,
        period: TrainingPeriod.week,
        count: 4,
        now: now,
      );
      expect(weeks.map((w) => (w.start.day, w.summary.sessions)), [(29, 0), (6, 1), (13, 1), (20, 3)]);
      final s = weeks.last.summary;
      expect((s.gym.sessions, s.cardio.sessions, s.sport.sessions), (1, 1, 1));
      expect((s.gym.seconds, s.cardio.seconds, s.sport.seconds, s.seconds), (3600, 1800, 5400, 10800));
      expect(s.activeDays, 2, reason: 'gym and a run on the same day are one day');
      final months = trainingBuckets(
        workouts: workouts,
        activities: activities,
        period: TrainingPeriod.month,
        count: 2,
        now: now,
      );
      expect(months.map((m) => (m.summary.gym.sessions, m.summary.cardio.sessions)), [(1, 0), (2, 2)]);
    });
  });

  group('subjects and records', () {
    test('a group appears once two of its activities were used; "Other" goes by name', () {
      final day = DateTime(2026, 12, 1);
      final subjects = activitySubjects([
        _entry(ActivityType.rowing, day),
        _entry(ActivityType.outdoorRunning, day),
        _entry(ActivityType.outdoorRunning, day),
        _entry(ActivityType.treadmillRunning, day),
        _entry(ActivityType.otherCardio, day, name: 'Rucking'),
        _entry(ActivityType.otherCardio, day, name: 'rucking '),
        _entry(ActivityType.otherCardio, day, name: 'Climbing wall'),
      ]);
      expect(subjects.map((s) => (s.subject.label, s.count)), [
        ('All Running', 3),
        ('Outdoor Running', 2),
        ('Treadmill Running', 1),
        ('Rucking', 2),
        ('Rowing', 1),
        ('Climbing wall', 1),
      ]);
    });

    test('the activities logged last come first, each once', () {
      ActivityLogEntity logged(ActivityType type, int at, [String name = '']) =>
          ActivityLogEntity(id: '$at', type: type, name: name, startedAtMs: 0, durationSeconds: 60, createdAtMs: at);
      // A run from last month that was only entered today is the latest.
      expect(
        recentSubjects([
          logged(ActivityType.cycling, 1),
          logged(ActivityType.running, 4),
          logged(ActivityType.otherSport, 3, 'Squash'),
          logged(ActivityType.running, 2),
          logged(ActivityType.otherSport, 1, 'squash'),
        ]).map((s) => s.label),
        ['Running', 'Squash', 'Cycling'],
      );
    });

    test('workouts and activities are sorted together, a day without a time in its middle', () {
      final gym = _workout(DateTime(2026, 12, 22, 18));
      final early = _entry(ActivityType.running, DateTime(2026, 12, 22, 7));
      final day = _entry(ActivityType.walking, DateTime(2026, 12, 22), time: false);
      final later = _entry(ActivityType.badminton, DateTime(2026, 12, 23), time: false);
      expect(latestFirst([gym], [early, day, later]), [later, gym, day, early]);
    });

    final short = _entry(ActivityType.running, DateTime(2026, 12, 1), minutes: 4, meters: 1000); // 4:00
    final sprint = _entry(ActivityType.running, DateTime(2026, 12, 2), minutes: 1, meters: 400); // 2:30, too short
    final five = _entry(ActivityType.running, DateTime(2026, 12, 3), minutes: 25, meters: 5000); // 5:00
    final ten = _entry(ActivityType.running, DateTime(2026, 12, 4), minutes: 60, meters: 10000, climb: 90000); // 6:00
    final slow = _entry(ActivityType.running, DateTime(2026, 12, 5), minutes: 90);

    List<(ActivityRecordKind, String, int?)> held(List<ActivityLogEntity> list) => [
      for (final r in activityRecords(list, ActivityProfile.run)) (r.kind, r.entry.id, r.minMeters),
    ];

    test('records follow their definitions', () {
      expect(held([ten, slow, sprint, five, short]), [
        (ActivityRecordKind.distance, ten.id, null),
        (ActivityRecordKind.duration, slow.id, null),
        (ActivityRecordKind.pace, short.id, 1000),
        (ActivityRecordKind.pace, five.id, 5000),
        (ActivityRecordKind.pace, ten.id, 10000),
        (ActivityRecordKind.elevation, ten.id, null),
      ]);
      // One entry that is the fastest over several minimum distances is listed once.
      expect(held([ten]).where((r) => r.$1 == ActivityRecordKind.pace), [(ActivityRecordKind.pace, ten.id, 10000)]);
      expect(held([sprint]).map((r) => r.$1), [ActivityRecordKind.distance, ActivityRecordKind.duration]);
      expect(
        activityRecords([
          _entry(ActivityType.badminton, DateTime(2026)),
        ], ActivityType.badminton.profile).map((r) => r.kind),
        [ActivityRecordKind.duration],
      );
    });

    test('they follow when an entry is changed or deleted, and equals keep the older one', () {
      expect(held([five, short]).first, (ActivityRecordKind.distance, five.id, null));
      expect(held([short]).first, (ActivityRecordKind.distance, short.id, null));
      final again = _entry(ActivityType.running, DateTime(2026, 12, 6), minutes: 25, meters: 5000);
      expect(held([again, five]).first, (ActivityRecordKind.distance, five.id, null));
    });

    test('an entry shows the records it holds, once there is something to compare with', () {
      expect(recordsHeldBy(ten, [ten]), isEmpty);
      expect(recordsHeldBy(ten, [ten, five]).map((r) => r.kind), [
        ActivityRecordKind.distance,
        ActivityRecordKind.duration,
        ActivityRecordKind.pace,
        ActivityRecordKind.elevation,
      ]);
      final ride = _entry(ActivityType.cycling, DateTime(2026, 12, 7), minutes: 60, meters: 30000);
      expect(recordsHeldBy(ten, [ten, ride]), isEmpty, reason: 'a ride says nothing about a run');
    });
  });

  group('how it is written', () {
    final run = _entry(ActivityType.running, DateTime(DateTime.now().year, 1, 1, 0, 30), meters: 5000);
    const km = DistanceUnit.km, mi = DistanceUnit.mi;

    test('distance and pace follow the chosen unit, swimmers and rowers count metres', () {
      expect((run.distanceText(km), run.mainRateText(km)), ('5 km', '6:00 min/km'));
      expect((run.distanceText(mi), run.mainRateText(mi)), ('3.11 mi', '9:39 min/mi'));
      expect(run.rateText(ActivityRate.speed, km), '10 km/h');
      final swim = _entry(ActivityType.swimming, DateTime(2026, 12, 1), minutes: 40, meters: 1000, pool: 25000);
      expect((swim.distanceText(km), swim.mainRateText(km)), ('1,000 m', '4:00 min/100 m'));
      expect(swim.distanceText(mi), '1,000 m', reason: 'the pool is measured in metres');
      final yards = _entry(ActivityType.swimming, DateTime(2026, 12, 1), minutes: 20, meters: 914, pool: 22860);
      expect((yards.distanceText(km), yards.mainRateText(km)), ('1,000 yd', '2:00 min/100 yd'));
      final row = _entry(ActivityType.rowing, DateTime(2026, 12, 1), minutes: 8, meters: 2000);
      expect((row.distanceText(mi), row.mainRateText(mi)), ('2,000 m', '2:00 min/500 m'));
      expect(
        _entry(ActivityType.cycling, DateTime(2026, 12, 1), minutes: 60, meters: 20000).mainRateText(km),
        '20 km/h',
      );
      expect(_entry(ActivityType.football, DateTime(2026, 12, 1), meters: 7000).mainRateText(km), isNull);
      expect(_entry(ActivityType.running, DateTime(2026, 12, 1)).distanceText(km), isNull, reason: 'nothing invented');
    });

    test('round yards stay round, although whole metres are stored', () {
      for (final yards in [25, 50, 100, 1000, 1650, 3300]) {
        expect(yardsOf((yards * 0.9144).round()), yards);
      }
      expect((formatPoolLength(25000), formatPoolLength(22860), formatPoolLength(33330)), ('25 m', '25 yd', '33.33 m'));
      expect((formatElevation(120000, km), formatElevation(121920, mi)), ('120 m', '400 ft'));
    });

    test('a start time that was not entered is not shown', () {
      expect(run.whenText, matches(RegExp(r'^Jan 1, 12:30\sAM$')));
      final day = DateTime(DateTime.now().year, 1, 1);
      expect(_entry(ActivityType.running, day, time: false).whenText, 'Jan 1');
      expect(_entry(ActivityType.running, DateTime(2020, 2, 3), time: false).whenText, 'Feb 3, 2020');
    });

    test('times of a chart and of a sum are round', () {
      expect(
        (formatTrainingTime(59), formatTrainingTime(3599), formatTrainingTime(3600)),
        ('1 min', '59 min', '1h 00m'),
      );
      expect(axisStep(3 * 3600, isTime: true, parts: 3), 3600);
      expect(axisStep(500, isTime: true), 300);
      expect(axisStep(45, isTime: true), 15);
      expect((axisStep(38), axisStep(4), axisStep(0.9), axisStep(0)), (10, 1, 0.5, 0.005));
    });

    test('facts are only separated between each other', () {
      expect(factLine(['5 km', '6:00 min/km']), '5\u00A0km\u00A0· 6:00\u00A0min/km');
    });

    test('a record names what it compares', () {
      String label(ActivityType type, ActivityRecordKind kind, [int? least]) =>
          recordLabel(ActivityRecord(kind: kind, entry: run, minMeters: least), type.profile);
      expect(label(ActivityType.running, ActivityRecordKind.pace, 5000), 'Fastest average pace, 5\u00A0km or more');
      expect(label(ActivityType.cycling, ActivityRecordKind.pace, 20000), 'Highest average speed, 20\u00A0km or more');
      expect(label(ActivityType.swimming, ActivityRecordKind.pace, 400), 'Fastest average pace, 400\u00A0m or more');
      expect(label(ActivityType.running, ActivityRecordKind.distance), 'Longest distance');
      expect(
        recordValue(ActivityRecord(kind: ActivityRecordKind.duration, entry: run), ActivityProfile.run, km),
        '30:00',
      );
      final treadmill = _entry(ActivityType.treadmillRunning, DateTime(2026, 12, 1), meters: 5000);
      expect(treadmill.mainRateText(km), '10 km/h');
      expect(
        recordValue(
          ActivityRecord(kind: ActivityRecordKind.pace, entry: treadmill, minMeters: 5000),
          ActivityProfile.run,
          km,
        ),
        '6:00 min/km',
        reason: 'the label says pace',
      );
    });
  });
}
