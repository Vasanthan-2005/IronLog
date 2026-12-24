import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/activity_analytics.dart';

/// One colour per kind of day, used by every calendar, list and summary.
enum TrainingKind {
  gym('Gym', AppColors.gym, Icons.fitness_center_rounded),
  cardio('Cardio', AppColors.cardio, Icons.directions_run_rounded),
  sport('Sports', AppColors.sport, Icons.sports_tennis_rounded);

  const TrainingKind(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;

  static TrainingKind of(ActivityKind kind) => kind == ActivityKind.sport ? sport : cardio;
}

IconData activityIcon(ActivityType type) => switch (type) {
  ActivityType.running ||
  ActivityType.outdoorRunning ||
  ActivityType.treadmillRunning ||
  ActivityType.trailRunning ||
  ActivityType.jogging => Icons.directions_run_rounded,
  ActivityType.walking ||
  ActivityType.outdoorWalking ||
  ActivityType.treadmillWalking => Icons.directions_walk_rounded,
  ActivityType.hiking => Icons.hiking_rounded,
  ActivityType.cycling ||
  ActivityType.outdoorCycling ||
  ActivityType.indoorCycling ||
  ActivityType.mountainBiking => Icons.directions_bike_rounded,
  ActivityType.swimming ||
  ActivityType.poolSwimming ||
  ActivityType.openWaterSwimming => Icons.pool_rounded,
  ActivityType.elliptical => Icons.nordic_walking_rounded,
  ActivityType.stairClimbing => Icons.stairs_rounded,
  ActivityType.rowing => Icons.rowing_rounded,
  ActivityType.jumpRope => Icons.accessibility_new_rounded,
  ActivityType.hiit => Icons.bolt_rounded,
  ActivityType.aerobics => Icons.sports_gymnastics_rounded,
  ActivityType.dancing => Icons.music_note_rounded,
  ActivityType.skating => Icons.roller_skating_rounded,
  ActivityType.otherCardio => Icons.monitor_heart_outlined,
  ActivityType.football => Icons.sports_soccer_rounded,
  ActivityType.basketball => Icons.sports_basketball_rounded,
  ActivityType.cricket => Icons.sports_cricket_rounded,
  ActivityType.volleyball => Icons.sports_volleyball_rounded,
  ActivityType.badminton || ActivityType.tennis || ActivityType.tableTennis => Icons.sports_tennis_rounded,
  ActivityType.otherSport => Icons.sports_rounded,
};

/// The units distances are typed and shown in.
enum LengthUnit {
  km('km', 1000),
  mi('mi', 1609.344),
  m('m', 1),
  yd('yd', 0.9144);

  const LengthUnit(this.label, this.meters);
  final String label;
  final double meters;

  /// Metres and yards are counted in whole numbers.
  bool get isWhole => this == m || this == yd;
}

/// Distances follow the unit chosen in Settings (kilometres by default).
bool usesMiles(DistanceUnit? setting) => setting == DistanceUnit.mi;
LengthUnit roadUnit(DistanceUnit? setting) => usesMiles(setting) ? LengthUnit.mi : LengthUnit.km;

/// Swimmers and rowers count metres (or yards, in a pool measured in yards),
/// everyone else kilometres or miles.
LengthUnit lengthUnitOf(ActivityType type, DistanceUnit? setting, {int? poolLengthMm}) {
  if (type == ActivityType.rowing) return LengthUnit.m;
  if (type.group != ActivityGroup.swimming) return roadUnit(setting);
  final yards = poolLengthMm == null ? usesMiles(setting) : isYardPool(poolLengthMm);
  return yards ? LengthUnit.yd : LengthUnit.m;
}

/// 25 yd are exactly 22,860 mm.
bool isYardPool(int lengthMm) => lengthMm % 1000 != 0 && lengthMm * 10 % 9144 == 0;

/// What a pace or speed is counted in, next to a distance in [distance].
LengthUnit rateUnitOf(ActivityRate rate, LengthUnit distance, DistanceUnit? setting) => switch (rate) {
  ActivityRate.pace || ActivityRate.speed => distance.isWhole ? roadUnit(setting) : distance,
  ActivityRate.per100 => distance == LengthUnit.yd || distance == LengthUnit.mi ? LengthUnit.yd : LengthUnit.m,
  ActivityRate.per500 => LengthUnit.m,
};

/// How far one pace goes: a kilometre, a mile, 100 m, 100 yd or 500 m.
double rateMeters(ActivityRate rate, LengthUnit unit) => switch (rate) {
  ActivityRate.pace || ActivityRate.speed => unit.meters,
  ActivityRate.per100 => 100 * unit.meters,
  ActivityRate.per500 => 500 * unit.meters,
};

String rateLabel(ActivityRate rate, LengthUnit unit) => switch (rate) {
  ActivityRate.pace => 'min/${unit.label}',
  ActivityRate.speed => unit == LengthUnit.mi ? 'mph' : 'km/h',
  ActivityRate.per100 => 'min/100 ${unit.label}',
  ActivityRate.per500 => 'min/500 ${unit.label}',
};

String rateName(ActivityRate rate) => rate == ActivityRate.speed ? 'Average speed' : 'Average pace';

String formatRate(ActivityRate rate, double metersPerSecond, LengthUnit unit) {
  final value = rate == ActivityRate.speed
      ? NumberFormat('0.#').format(metersPerSecond * 3600 / unit.meters)
      : formatMinutes(rateMeters(rate, unit) / metersPerSecond);
  return '$value ${rateLabel(rate, unit)}';
}

/// "6:00", also above an hour ("75:30").
String formatMinutes(num seconds) {
  final s = seconds.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Whole metres are stored, so yards need their round number back: 914 m were 1,000 yd.
int yardsOf(num meters) {
  final near = (meters / LengthUnit.yd.meters).round();
  final same = [
    for (var yards = near - 1; yards <= near + 1; yards++)
      if ((yards * LengthUnit.yd.meters).round() == meters.round()) yards,
  ];
  return same.where((y) => y % 25 == 0).firstOrNull ?? (same.contains(near) ? near : same.firstOrNull ?? near);
}

String formatLength(num meters, LengthUnit unit) => switch (unit) {
  LengthUnit.m => '${NumberFormat('#,##0').format(meters.round())} m',
  LengthUnit.yd => '${NumberFormat('#,##0').format(yardsOf(meters))} yd',
  LengthUnit.km || LengthUnit.mi => '${NumberFormat('#,##0.##').format(meters / unit.meters)} ${unit.label}',
};

/// Totals and mixed activities, in kilometres or miles.
String formatActivityDistance(num meters, DistanceUnit? setting) => formatLength(meters, roadUnit(setting));

String formatElevation(int mm, DistanceUnit? setting) =>
    NumberFormat('#,##0').format(usesMiles(setting) ? mm / 304.8 : mm / 1000) + (usesMiles(setting) ? ' ft' : ' m');

String formatPoolLength(int mm) =>
    isYardPool(mm) ? '${(mm / 914.4).round()} yd' : '${NumberFormat('0.##').format(mm / 1000)} m';

/// "45 min" or "5h 30m", for sums of time.
String formatTrainingTime(int seconds) =>
    seconds < 3600 ? '${min(59, (seconds / 60).round())} min' : UnitConverter.formatDuration(seconds);

/// "Dec 23", with the year when it is not this one.
String formatActivityDay(DateTime day) =>
    (day.year == DateTime.now().year ? DateFormat.MMMd() : DateFormat.yMMMd()).format(day);

/// "5 km · 6:00 min/km". Lines break between two facts, never inside one.
String factLine(Iterable<String> facts) => facts.map((f) => f.replaceAll(' ', '\u00A0')).join('\u00A0· ');

/// How an entry is written wherever it is shown. Only what the user entered or
/// what follows from it: a value that is missing stays missing.
extension ActivityText on ActivityLogEntity {
  LengthUnit _unit(DistanceUnit? setting) => lengthUnitOf(type, setting, poolLengthMm: poolLengthMm);

  String? distanceText(DistanceUnit? setting) =>
      distanceMeters == null ? null : formatLength(distanceMeters!, _unit(setting));

  String? rateText(ActivityRate rate, DistanceUnit? setting) => metersPerSecond == null
      ? null
      : formatRate(rate, metersPerSecond!, rateUnitOf(rate, _unit(setting), setting));

  /// The pace or speed people use for this activity.
  String? mainRateText(DistanceUnit? setting) =>
      type.profile.rates.isEmpty ? null : rateText(type.profile.rates.first, setting);

  /// "Dec 23, 6:30 PM", or only the day when no start time was entered.
  String get whenText => [
    formatActivityDay(day),
    if (hasStartTime) DateFormat.jm().format(startedLocal),
  ].join(', ');
}

/// Says exactly what a record compares.
String recordLabel(ActivityRecord record, ActivityProfile profile) {
  if (record.kind != ActivityRecordKind.pace) {
    return switch (record.kind) {
      ActivityRecordKind.distance => 'Longest distance',
      ActivityRecordKind.duration => 'Longest time',
      _ => 'Most elevation gain',
    };
  }
  final rate = profile.rates.first;
  // Race distances are metric everywhere.
  final least = formatLength(
    record.minMeters!,
    rate == ActivityRate.per100 || rate == ActivityRate.per500 ? LengthUnit.m : LengthUnit.km,
  );
  // No line break between the number and its unit.
  return '${rate == ActivityRate.speed ? 'Highest average speed' : 'Fastest average pace'}, '
      '${least.replaceFirst(' ', '\u00A0')} or more';
}

/// The value as [recordLabel] calls it: a treadmill run shows its pace among all runs.
String recordValue(ActivityRecord record, ActivityProfile profile, DistanceUnit? setting) => switch (record.kind) {
  ActivityRecordKind.distance => record.entry.distanceText(setting)!,
  ActivityRecordKind.duration => UnitConverter.formatClockDuration(record.entry.durationSeconds),
  ActivityRecordKind.pace => record.entry.rateText(profile.rates.first, setting)!,
  ActivityRecordKind.elevation => formatElevation(record.entry.elevationGainMm!, setting),
};
