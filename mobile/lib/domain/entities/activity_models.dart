import 'package:flutter/foundation.dart';

/// Warm-up and warm-down are parts of a workout, not exercises. Only their time is logged.
enum WorkoutPhase {
  warmup('warmup', 'Warm-up'),
  cooldown('cooldown', 'Warm-down');

  const WorkoutPhase(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static WorkoutPhase fromDb(String value) => values.firstWhere((p) => p.dbValue == value, orElse: () => warmup);
}

@immutable
class WorkoutPhaseActivityEntity {
  const WorkoutPhaseActivityEntity({
    required this.id,
    required this.workoutId,
    required this.phase,
    required this.name,
    this.durationSeconds,
    this.distanceMeters,
    this.notes = '',
    this.sortOrder = 0,
  });

  /// Empty until it is saved for the first time.
  final String id;
  final String workoutId;
  final WorkoutPhase phase;
  final String name;
  final int? durationSeconds;
  final int? distanceMeters;
  final String notes;
  final int sortOrder;

  /// The entry for [minutes] of a phase, or null for none. It takes the place of the entries
  /// [before] it. Older workouts have them with names, such as "Rowing"; those stay in the notes.
  static WorkoutPhaseActivityEntity? ofMinutes(
    WorkoutPhase phase,
    int minutes, {
    required String workoutId,
    List<WorkoutPhaseActivityEntity> before = const [],
  }) => minutes <= 0
      ? null
      : WorkoutPhaseActivityEntity(
          id: before.firstOrNull?.id ?? '',
          workoutId: workoutId,
          phase: phase,
          name: phase.label,
          durationSeconds: minutes * 60,
          notes: namesOf(before),
        );

  /// The time of a phase in whole minutes, a part of a minute counting as one.
  static int minutesOf(List<WorkoutPhaseActivityEntity> activities) =>
      (activities.fold(0, (sum, a) => sum + (a.durationSeconds ?? 0)) + 59) ~/ 60;

  /// What an older workout says about its phase, besides the time.
  static String namesOf(List<WorkoutPhaseActivityEntity> activities) => {
    for (final a in activities) ...[
      if (!const {'Warm-up', 'Cool-down', 'Warm-down'}.contains(a.name)) a.name,
      if (a.notes.isNotEmpty) a.notes,
    ],
  }.join(', ');

  WorkoutPhaseActivityEntity copyWith({String? id, String? workoutId, int? sortOrder}) => WorkoutPhaseActivityEntity(
    id: id ?? this.id,
    workoutId: workoutId ?? this.workoutId,
    phase: phase,
    name: name,
    durationSeconds: durationSeconds,
    distanceMeters: distanceMeters,
    notes: notes,
    sortOrder: sortOrder ?? this.sortOrder,
  );
}

enum ActivityKind {
  cardio('cardio', 'Cardio'),
  sport('sport', 'Sports');

  const ActivityKind(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ActivityKind fromDb(String value) => value == sport.dbValue ? sport : cardio;
}

/// Optional measurements; duration, date and notes are always available.
enum ActivityField { distance, poolLength, laps, elevation, steps, cadence, heartRate, maxHeartRate, calories }

/// The usual ways to say how fast an activity was. None of them is stored: they
/// follow from distance and duration.
enum ActivityRate {
  /// Time per kilometre or mile.
  pace,

  /// Kilometres or miles per hour.
  speed,

  /// Time per 100 m (or 100 yd), as swimmers count.
  per100,

  /// Time per 500 m, as rowers count.
  per500,
}

/// Activities that belong together in the picker, the filters and the records.
enum ActivityGroup {
  running('Running'),
  walking('Walking & Hiking'),
  cycling('Cycling'),
  swimming('Swimming'),
  machines('Cardio Machines'),
  other('More Cardio'),
  sport('Sports');

  const ActivityGroup(this.label);
  final String label;

  /// Whether distance and pace of its activities can be compared with each other:
  /// a run with a treadmill run, but not rowing with stair climbing.
  bool get isComparable => switch (this) {
    running || walking || cycling || swimming => true,
    machines || other || sport => false,
  };
}

/// What makes sense to record for an activity.
@immutable
class ActivityProfile {
  const ActivityProfile({
    this.essential = const [],
    this.more = _body,
    this.rates = const [],
    this.maxKmh = 100,
    this.paceDistances = const [1000],
    this.cadenceUnit = '',
  });

  static const _body = [ActivityField.heartRate, ActivityField.maxHeartRate, ActivityField.calories];

  /// Always on the form.
  final List<ActivityField> essential;

  /// Offered under "More details".
  final List<ActivityField> more;

  /// Pace or speed, the most common one first. Empty: distance says nothing here.
  final List<ActivityRate> rates;

  /// Nobody averages more than this: a higher value is a typing mistake.
  final double maxKmh;

  /// "Fastest average pace" is kept for entries of at least these distances (m).
  final List<int> paceDistances;
  final String cadenceUnit;

  static const run = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.elevation, ..._body, ActivityField.cadence],
    rates: [ActivityRate.pace, ActivityRate.speed],
    maxKmh: 45,
    paceDistances: [1000, 5000, 10000, 21000, 42000],
    cadenceUnit: 'steps/min',
  );
  static const trailRun = ActivityProfile(
    essential: [ActivityField.distance, ActivityField.elevation],
    more: [..._body, ActivityField.cadence],
    rates: [ActivityRate.pace, ActivityRate.speed],
    maxKmh: 45,
    paceDistances: [1000, 5000, 10000, 21000, 42000],
    cadenceUnit: 'steps/min',
  );
  static const treadmillRun = ActivityProfile(
    essential: [ActivityField.distance],
    more: [..._body, ActivityField.cadence],
    rates: [ActivityRate.speed, ActivityRate.pace],
    maxKmh: 45,
    paceDistances: [1000, 5000, 10000, 21000, 42000],
    cadenceUnit: 'steps/min',
  );
  static const walk = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.steps, ActivityField.elevation, ..._body],
    rates: [ActivityRate.pace, ActivityRate.speed],
    maxKmh: 20,
    paceDistances: [1000, 5000, 10000],
  );
  static const treadmillWalk = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.steps, ..._body],
    rates: [ActivityRate.speed, ActivityRate.pace],
    maxKmh: 20,
    paceDistances: [1000, 5000, 10000],
  );
  static const hike = ActivityProfile(
    essential: [ActivityField.distance, ActivityField.elevation],
    more: [ActivityField.steps, ..._body],
    rates: [ActivityRate.pace, ActivityRate.speed],
    maxKmh: 20,
    paceDistances: [1000, 5000, 10000],
  );
  static const ride = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.elevation, ..._body, ActivityField.cadence],
    rates: [ActivityRate.speed],
    paceDistances: [5000, 20000, 50000, 100000],
    cadenceUnit: 'rpm',
  );
  static const mountainRide = ActivityProfile(
    essential: [ActivityField.distance, ActivityField.elevation],
    more: [..._body, ActivityField.cadence],
    rates: [ActivityRate.speed],
    paceDistances: [5000, 20000, 50000, 100000],
    cadenceUnit: 'rpm',
  );
  static const indoorRide = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.cadence, ..._body],
    rates: [ActivityRate.speed],
    paceDistances: [5000, 20000, 50000, 100000],
    cadenceUnit: 'rpm',
  );
  static const poolSwim = ActivityProfile(
    essential: [ActivityField.distance, ActivityField.poolLength, ActivityField.laps],
    rates: [ActivityRate.per100],
    maxKmh: 12,
    paceDistances: [100, 400, 1000],
  );
  static const openSwim = ActivityProfile(
    essential: [ActivityField.distance],
    rates: [ActivityRate.per100],
    maxKmh: 12,
    paceDistances: [100, 400, 1000],
  );
  static const row = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.cadence, ..._body],
    rates: [ActivityRate.per500, ActivityRate.speed],
    maxKmh: 30,
    paceDistances: [500, 2000, 5000],
    cadenceUnit: 'strokes/min',
  );
  static const ellipse = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.cadence, ..._body],
    rates: [ActivityRate.speed, ActivityRate.pace],
    maxKmh: 60,
    cadenceUnit: 'strides/min',
  );
  static const stairs = ActivityProfile(essential: [ActivityField.steps], more: [ActivityField.elevation, ..._body]);
  static const skate = ActivityProfile(essential: [ActivityField.distance], rates: [ActivityRate.speed], maxKmh: 60);
  static const anyCardio = ActivityProfile(
    essential: [ActivityField.distance],
    more: [ActivityField.elevation, ActivityField.steps, ..._body],
    rates: [ActivityRate.speed, ActivityRate.pace],
    maxKmh: 200,
  );
  static const timed = ActivityProfile();
  static const fieldGame = ActivityProfile(more: [ActivityField.distance, ..._body], maxKmh: 45);
  static const anySport = ActivityProfile(more: [ActivityField.distance, ..._body], maxKmh: 200);
}

/// The ids are stored and synced: they never change, new ones are only added.
enum ActivityType {
  running('running', 'Running', ActivityGroup.running, ActivityProfile.run, 'run'),
  outdoorRunning(
    'outdoor_running',
    'Outdoor Running',
    ActivityGroup.running,
    ActivityProfile.run,
    'run road street park',
  ),
  treadmillRunning(
    'treadmill_running',
    'Treadmill Running',
    ActivityGroup.running,
    ActivityProfile.treadmillRun,
    'run indoor machine',
  ),
  trailRunning('trail_running', 'Trail Running', ActivityGroup.running, ActivityProfile.trailRun, 'run mountain hill'),
  jogging('jogging', 'Jogging', ActivityGroup.running, ActivityProfile.run, 'run jog'),
  walking('walking', 'Walking', ActivityGroup.walking, ActivityProfile.walk, 'walk stroll'),
  outdoorWalking('outdoor_walking', 'Outdoor Walking', ActivityGroup.walking, ActivityProfile.walk, 'walk stroll park'),
  treadmillWalking(
    'treadmill_walking',
    'Treadmill Walking',
    ActivityGroup.walking,
    ActivityProfile.treadmillWalk,
    'walk indoor machine',
  ),
  hiking('hiking', 'Hiking', ActivityGroup.walking, ActivityProfile.hike, 'hike trek trekking mountain'),
  cycling('cycling', 'Cycling', ActivityGroup.cycling, ActivityProfile.ride, 'bike bicycle ride cycle'),
  outdoorCycling(
    'outdoor_cycling',
    'Outdoor Cycling',
    ActivityGroup.cycling,
    ActivityProfile.ride,
    'bike bicycle ride cycle road',
  ),
  indoorCycling(
    'indoor_cycling',
    'Indoor Cycling',
    ActivityGroup.cycling,
    ActivityProfile.indoorRide,
    'bike bicycle spinning spin cycle stationary exercise machine',
  ),
  mountainBiking(
    'mountain_biking',
    'Mountain Biking',
    ActivityGroup.cycling,
    ActivityProfile.mountainRide,
    'bike bicycle ride mtb trail cycle',
  ),
  swimming('swimming', 'Swimming', ActivityGroup.swimming, ActivityProfile.poolSwim, 'swim'),
  poolSwimming('pool_swimming', 'Pool Swimming', ActivityGroup.swimming, ActivityProfile.poolSwim, 'swim laps lengths'),
  openWaterSwimming(
    'open_water_swimming',
    'Open Water Swimming',
    ActivityGroup.swimming,
    ActivityProfile.openSwim,
    'swim sea lake river ocean',
  ),
  elliptical('elliptical', 'Elliptical', ActivityGroup.machines, ActivityProfile.ellipse, 'cross trainer machine'),
  stairClimbing(
    'stair_climbing',
    'Stair Climbing',
    ActivityGroup.machines,
    ActivityProfile.stairs,
    'stairs stepper stairmaster climber machine',
  ),
  rowing('rowing', 'Rowing', ActivityGroup.machines, ActivityProfile.row, 'row rower erg machine boat'),
  jumpRope('jump_rope', 'Jump Rope', ActivityGroup.other, ActivityProfile.timed, 'skipping skip'),
  hiit('hiit', 'HIIT', ActivityGroup.other, ActivityProfile.timed, 'interval training circuit tabata'),
  aerobics('aerobics', 'Aerobics', ActivityGroup.other, ActivityProfile.timed, 'step class zumba'),
  dancing('dancing', 'Dancing', ActivityGroup.other, ActivityProfile.timed, 'dance zumba'),
  skating('skating', 'Skating', ActivityGroup.other, ActivityProfile.skate, 'skate inline ice roller'),
  otherCardio('other_cardio', 'Other Cardio', ActivityGroup.other, ActivityProfile.anyCardio, 'custom'),
  badminton('badminton', 'Badminton', ActivityGroup.sport, ActivityProfile.timed, 'racket shuttle'),
  football('football', 'Football', ActivityGroup.sport, ActivityProfile.fieldGame, 'soccer'),
  basketball('basketball', 'Basketball', ActivityGroup.sport, ActivityProfile.timed, ''),
  tennis('tennis', 'Tennis', ActivityGroup.sport, ActivityProfile.timed, 'racket'),
  cricket('cricket', 'Cricket', ActivityGroup.sport, ActivityProfile.timed, ''),
  volleyball('volleyball', 'Volleyball', ActivityGroup.sport, ActivityProfile.timed, 'beach'),
  tableTennis('table_tennis', 'Table Tennis', ActivityGroup.sport, ActivityProfile.timed, 'ping pong racket'),
  otherSport('other_sport', 'Other Sport', ActivityGroup.sport, ActivityProfile.anySport, 'custom');

  const ActivityType(this.dbValue, this.label, this.group, this.profile, this.keywords);

  final String dbValue;
  final String label;
  final ActivityGroup group;
  final ActivityProfile profile;

  /// Other words people search for.
  final String keywords;

  ActivityKind get kind => group == ActivityGroup.sport ? ActivityKind.sport : ActivityKind.cardio;

  /// "Other" entries are named by the user.
  bool get isCustom => this == otherCardio || this == otherSport;

  bool has(ActivityField field) => profile.essential.contains(field) || profile.more.contains(field);

  static List<ActivityType> ofKind(ActivityKind kind) => values.where((t) => t.kind == kind).toList();
  static List<ActivityType> ofGroup(ActivityGroup group) => values.where((t) => t.group == group).toList();

  static ActivityType? byId(String value) {
    for (final t in values) {
      if (t.dbValue == value) return t;
    }
    return null;
  }

  static ActivityType fromDb(String value, ActivityKind kind) =>
      byId(value) ?? (kind == ActivityKind.sport ? otherSport : otherCardio);
}

@immutable
class ActivityLogEntity {
  const ActivityLogEntity({
    required this.id,
    required this.type,
    required this.name,
    required this.startedAtMs,
    required this.durationSeconds,
    this.hasStartTime = true,
    this.dateKey = '',
    this.distanceMeters,
    this.elevationGainMm,
    this.poolLengthMm,
    this.laps,
    this.steps,
    this.cadencePerMinute,
    this.caloriesKcal,
    this.avgHeartRateBpm,
    this.maxHeartRateBpm,
    this.notes = '',
    this.createdAtMs = 0,
  });

  /// Empty until it is saved for the first time.
  final String id;
  final ActivityType type;
  final String name;

  /// Without a start time only the day counts; this is then a moment on that day,
  /// used for sorting and never shown.
  final int startedAtMs;
  final bool hasStartTime;

  /// The day it was done, as `YYYY-MM-DD`. Required without a start time.
  final String dateKey;
  final int durationSeconds;
  final int? distanceMeters;
  final int? elevationGainMm;
  final int? poolLengthMm;

  /// Pool lengths swum.
  final int? laps;
  final int? steps;
  final int? cadencePerMinute;
  final int? caloriesKcal;
  final int? avgHeartRateBpm;
  final int? maxHeartRateBpm;
  final String notes;
  final int createdAtMs;

  ActivityKind get kind => type.kind;

  /// Without a start time this is noon of the chosen day, whatever the time zone
  /// the phone is in now.
  DateTime get startedLocal {
    final day = hasStartTime ? null : DateTime.tryParse(dateKey);
    if (day != null) return DateTime(day.year, day.month, day.day, 12);
    return DateTime.fromMillisecondsSinceEpoch(startedAtMs, isUtc: true).toLocal();
  }

  DateTime get day {
    final at = startedLocal;
    return DateTime(at.year, at.month, at.day);
  }

  /// The entry as it is stored: a value that does not belong to the activity (after
  /// changing its type) is not kept.
  ActivityLogEntity get fitted {
    T? only<T>(ActivityField field, T? value) => type.has(field) ? value : null;
    return ActivityLogEntity(
      id: id,
      type: type,
      name: name.trim().isEmpty && !type.isCustom ? type.label : name.trim(),
      startedAtMs: startedAtMs,
      hasStartTime: hasStartTime,
      dateKey: dateKey,
      durationSeconds: durationSeconds,
      distanceMeters: only(ActivityField.distance, distanceMeters),
      elevationGainMm: only(ActivityField.elevation, elevationGainMm),
      poolLengthMm: only(ActivityField.poolLength, poolLengthMm),
      laps: only(ActivityField.laps, laps),
      steps: only(ActivityField.steps, steps),
      cadencePerMinute: only(ActivityField.cadence, cadencePerMinute),
      caloriesKcal: only(ActivityField.calories, caloriesKcal),
      avgHeartRateBpm: only(ActivityField.heartRate, avgHeartRateBpm),
      maxHeartRateBpm: only(ActivityField.maxHeartRate, maxHeartRateBpm),
      notes: notes.trim(),
      createdAtMs: createdAtMs,
    );
  }

  double? get metersPerSecond =>
      (distanceMeters ?? 0) > 0 && durationSeconds > 0 ? distanceMeters! / durationSeconds : null;
  int? get paceSecondsPerKm => metersPerSecond == null ? null : (1000 / metersPerSecond!).round();
  double? get speedKmh => metersPerSecond == null ? null : metersPerSecond! * 3.6;
}
