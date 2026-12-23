import 'package:flutter/foundation.dart';

/// Warm-up and cool-down are parts of a workout, not exercises.
enum WorkoutPhase {
  warmup('warmup', 'Warm-up', [
    'Treadmill walk', 'Cycling', 'Rowing machine', 'Elliptical', 'Jump rope',
    'Dynamic stretching', 'Arm circles', 'Mobility drills', 'Foam rolling', 'Light sets',
  ]),
  cooldown('cooldown', 'Cool-down', [
    'Slow walk', 'Easy cycling', 'Static stretching', 'Hamstring stretch', 'Chest stretch',
    'Shoulder stretch', "Child's pose", 'Foam rolling', 'Deep breathing',
  ]);

  const WorkoutPhase(this.dbValue, this.label, this.suggestions);
  final String dbValue;
  final String label;
  final List<String> suggestions;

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
enum ActivityField { distance, pace, speed, steps, calories, heartRate }

enum ActivityType {
  running('running', 'Running', ActivityKind.cardio, _run),
  jogging('jogging', 'Jogging', ActivityKind.cardio, _run),
  walking('walking', 'Walking', ActivityKind.cardio, _walk),
  treadmillRunning('treadmill_running', 'Treadmill Running', ActivityKind.cardio, _run),
  treadmillWalking('treadmill_walking', 'Treadmill Walking', ActivityKind.cardio, _walk),
  cycling('cycling', 'Cycling', ActivityKind.cardio,
      {ActivityField.distance, ActivityField.speed, ActivityField.calories, ActivityField.heartRate}),
  swimming('swimming', 'Swimming', ActivityKind.cardio, {ActivityField.distance, ActivityField.calories}),
  rowing('rowing', 'Rowing', ActivityKind.cardio,
      {ActivityField.distance, ActivityField.speed, ActivityField.calories, ActivityField.heartRate}),
  elliptical('elliptical', 'Elliptical', ActivityKind.cardio,
      {ActivityField.distance, ActivityField.calories, ActivityField.heartRate}),
  stairClimbing('stair_climbing', 'Stair Climbing', ActivityKind.cardio,
      {ActivityField.steps, ActivityField.calories, ActivityField.heartRate}),
  jumpRope('jump_rope', 'Jump Rope', ActivityKind.cardio, {ActivityField.calories, ActivityField.heartRate}),
  hiking('hiking', 'Hiking', ActivityKind.cardio, _walk),
  otherCardio('other_cardio', 'Other Cardio', ActivityKind.cardio, {
    ActivityField.distance, ActivityField.speed, ActivityField.steps, ActivityField.calories, ActivityField.heartRate,
  }),
  badminton('badminton', 'Badminton', ActivityKind.sport, _game),
  football('football', 'Football', ActivityKind.sport, _fieldGame),
  basketball('basketball', 'Basketball', ActivityKind.sport, _game),
  tennis('tennis', 'Tennis', ActivityKind.sport, _game),
  cricket('cricket', 'Cricket', ActivityKind.sport, _game),
  volleyball('volleyball', 'Volleyball', ActivityKind.sport, _game),
  tableTennis('table_tennis', 'Table Tennis', ActivityKind.sport, _game),
  otherSport('other_sport', 'Other Sport', ActivityKind.sport, _fieldGame);

  const ActivityType(this.dbValue, this.label, this.kind, this.fields);

  static const _run = {ActivityField.distance, ActivityField.pace, ActivityField.calories, ActivityField.heartRate};
  static const _walk = {ActivityField.distance, ActivityField.steps, ActivityField.calories};
  static const _game = {ActivityField.calories, ActivityField.heartRate};
  static const _fieldGame = {ActivityField.distance, ActivityField.calories, ActivityField.heartRate};

  final String dbValue;
  final String label;
  final ActivityKind kind;
  final Set<ActivityField> fields;

  /// "Other" entries are named by the user.
  bool get isCustom => this == otherCardio || this == otherSport;

  static List<ActivityType> ofKind(ActivityKind kind) => values.where((t) => t.kind == kind).toList();

  static ActivityType fromDb(String value, ActivityKind kind) => values.firstWhere(
    (t) => t.dbValue == value,
    orElse: () => kind == ActivityKind.sport ? otherSport : otherCardio,
  );
}

@immutable
class ActivityLogEntity {
  const ActivityLogEntity({
    required this.id,
    required this.type,
    required this.name,
    required this.startedAtMs,
    required this.durationSeconds,
    this.distanceMeters,
    this.caloriesKcal,
    this.avgHeartRateBpm,
    this.steps,
    this.notes = '',
  });

  /// Empty until it is saved for the first time.
  final String id;
  final ActivityType type;
  final String name;
  final int startedAtMs;
  final int durationSeconds;
  final int? distanceMeters;
  final int? caloriesKcal;
  final int? avgHeartRateBpm;
  final int? steps;
  final String notes;

  ActivityKind get kind => type.kind;
  DateTime get startedLocal => DateTime.fromMillisecondsSinceEpoch(startedAtMs, isUtc: true).toLocal();

  int? get paceSecondsPerKm => (distanceMeters ?? 0) > 0 && durationSeconds > 0
      ? (durationSeconds * 1000 / distanceMeters!).round()
      : null;
  double? get speedKmh => (distanceMeters ?? 0) > 0 && durationSeconds > 0
      ? distanceMeters! * 3.6 / durationSeconds
      : null;
}
