import 'package:ironlog/domain/entities/activity_models.dart';

/// Where a problem belongs, so that a form can show it next to the right field.
enum ActivityPart {
  name,
  day,
  startTime,
  duration,
  distance,
  poolLength,
  laps,
  elevation,
  steps,
  cadence,
  heartRate,
  maxHeartRate,
  calories,
  notes,
}

/// The first day an activity can be logged for.
final DateTime firstActivityDay = DateTime(2000);

/// Clocks and rounded start times are never exact to the minute.
const _clockTolerance = Duration(minutes: 5);

/// 20 m in an hour: 1 m entered instead of 1 km.
const _minKmh = 0.02;

/// Checks an entry before it is saved. The limits are far beyond what people do:
/// they catch typing mistakes, not good days. Empty when everything is fine.
Map<ActivityPart, String> activityProblems(ActivityLogEntity a, {required DateTime now}) {
  final problems = <ActivityPart, String>{};
  void range(ActivityPart part, num? value, num min, num max, String message) {
    if (value != null && (value < min || value > max)) problems[part] = message;
  }

  if (a.type.isCustom && a.name.trim().isEmpty) problems[ActivityPart.name] = 'Give the activity a name.';
  if (a.name.trim().length > 80) problems[ActivityPart.name] = 'Use at most 80 characters.';
  if (a.notes.trim().length > 2000) problems[ActivityPart.notes] = 'Use at most 2,000 characters.';

  if (a.durationSeconds <= 0) {
    problems[ActivityPart.duration] = 'Enter how long it took.';
  } else if (a.durationSeconds > 24 * 3600) {
    problems[ActivityPart.duration] = 'An activity can last at most 24 hours.';
  }

  final started = a.startedLocal;
  if (a.day.isAfter(now)) {
    problems[ActivityPart.day] = 'This day is still to come. Log activities after doing them.';
  } else if (a.day.isBefore(firstActivityDay)) {
    problems[ActivityPart.day] = 'Choose a day from ${firstActivityDay.year} on.';
  } else if (a.hasStartTime && started.isAfter(now)) {
    problems[ActivityPart.startTime] = 'This start time is still to come.';
  } else if (a.hasStartTime && started.add(Duration(seconds: a.durationSeconds)).isAfter(now.add(_clockTolerance))) {
    problems[ActivityPart.startTime] = 'It would end in the future. Check start time and duration.';
  }

  final distance = a.distanceMeters;
  if (distance != null && distance <= 0) {
    problems[ActivityPart.distance] = 'Enter more than 0, or leave it empty.';
  } else if ((a.speedKmh ?? 0) > a.type.profile.maxKmh) {
    problems[ActivityPart.distance] = 'Too fast to be true. Check distance and duration.';
  } else if ((a.speedKmh ?? 1) < _minKmh) {
    problems[ActivityPart.distance] = 'Too slow to be true. Check distance, unit and duration.';
  }

  range(ActivityPart.poolLength, a.poolLengthMm, 5000, 200000, 'A pool is between 5 and 200 m long.');
  range(ActivityPart.laps, a.laps, 1, 10000, 'Enter 1 to 10,000 laps, or leave it empty.');
  range(ActivityPart.elevation, a.elevationGainMm, 0, 30000 * 1000, 'At most 30,000 m (98,425 ft).');
  range(ActivityPart.steps, a.steps, 1, 300000, 'Enter 1 to 300,000 steps, or leave it empty.');
  range(ActivityPart.cadence, a.cadencePerMinute, 1, 300, 'Enter 1 to 300, or leave it empty.');
  range(ActivityPart.calories, a.caloriesKcal, 1, 30000, 'Enter 1 to 30,000 kcal, or leave it empty.');
  const pulse = 'A heart rate is between 30 and 250 bpm.';
  range(ActivityPart.heartRate, a.avgHeartRateBpm, 30, 250, pulse);
  range(ActivityPart.maxHeartRate, a.maxHeartRateBpm, 30, 250, pulse);
  if (!problems.containsKey(ActivityPart.maxHeartRate) &&
      a.avgHeartRateBpm != null &&
      a.maxHeartRateBpm != null &&
      a.maxHeartRateBpm! < a.avgHeartRateBpm!) {
    problems[ActivityPart.maxHeartRate] = 'The maximum cannot be lower than the average.';
  }
  return problems;
}
