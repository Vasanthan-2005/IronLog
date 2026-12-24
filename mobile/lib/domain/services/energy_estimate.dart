import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// Calories burned, estimated from time and body weight.
///
/// How much an activity takes is given in MET: one MET is resting, about 1 kcal for every kilogram
/// of body weight in an hour. The values are those of the 2024 Adult Compendium of Physical
/// Activities (pacompendium.com), its codes stand behind them. A person can easily be a fifth
/// above or below, so the app always says that this is an estimate.
abstract final class EnergyEstimate {
  /// Weight training with several exercises of 8 to 15 repetitions, breaks included (02054).
  static const double gymMet = 3.5;

  static int gym({required int seconds, required int bodyWeightGrams}) => _kcal(gymMet, seconds, bodyWeightGrams);

  /// What the user entered counts, such as the number of a watch. Null for sports nobody can judge
  /// by their name.
  static int? activity(ActivityLogEntity a, {required int? bodyWeightGrams}) {
    if (a.caloriesKcal case final kcal? when kcal > 0) return kcal;
    final met = metOf(a);
    return met == null || bodyWeightGrams == null ? null : _kcal(met, a.durationSeconds, bodyWeightGrams);
  }

  /// All training of some days. Null without a body weight and without entered calories.
  /// [bodyWeightOn] is the weight at that time.
  static int? total({
    required Iterable<TrainingSession> sessions,
    required Iterable<ActivityLogEntity> activities,
    required int? Function(DateTime day) bodyWeightOn,
  }) {
    int? sum;
    for (final s in sessions) {
      final weight = bodyWeightOn(s.day);
      if (weight != null && s.durationSeconds > 0) {
        sum = (sum ?? 0) + gym(seconds: s.durationSeconds, bodyWeightGrams: weight);
      }
    }
    for (final a in activities) {
      final kcal = activity(a, bodyWeightGrams: bodyWeightOn(a.day));
      if (kcal != null) sum = (sum ?? 0) + kcal;
    }
    return sum;
  }

  static int _kcal(double met, int seconds, int grams) => (met * (grams / 1000) * (seconds / 3600)).round();

  /// By speed where the distance is known, otherwise the usual value of the activity.
  static double? metOf(ActivityLogEntity a) {
    final usual = _usual(a.type);
    final meters = a.distanceMeters ?? 0;
    if (usual == null || meters <= 0 || a.durationSeconds <= 0) return usual;
    final speed = meters / (a.durationSeconds / 60); // meters a minute
    // Oxygen for walking and running on level ground (American College of Sports Medicine).
    final oxygen = switch (a.type.group) {
      ActivityGroup.running => speed < 100 ? 0.1 * speed : 0.2 * speed,
      ActivityGroup.walking when a.type != ActivityType.hiking && speed < 130 => 0.1 * speed,
      _ => null,
    };
    return oxygen == null ? usual : ((oxygen + 3.5) / 3.5).clamp(2.0, 19.0);
  }

  static double? _usual(ActivityType type) => switch (type) {
    ActivityType.running || ActivityType.outdoorRunning || ActivityType.treadmillRunning => 8.0, // 12150
    ActivityType.trailRunning => 9.3, // 12140
    ActivityType.jogging => 7.5, // 12020
    ActivityType.walking || ActivityType.outdoorWalking || ActivityType.treadmillWalking => 3.8, // 17190
    ActivityType.hiking => 6.0, // 17080
    ActivityType.cycling || ActivityType.outdoorCycling => 7.0, // 01014
    ActivityType.indoorCycling => 6.8, // 01200
    ActivityType.mountainBiking => 8.5, // 01009
    ActivityType.swimming || ActivityType.poolSwimming => 5.8, // 18240
    ActivityType.openWaterSwimming => 6.0, // 18300
    ActivityType.elliptical => 5.0, // 02048
    ActivityType.stairClimbing => 9.3, // 02065
    ActivityType.rowing => 5.0, // 02071
    ActivityType.jumpRope => 8.3, // 15552
    ActivityType.hiit => 7.0, // 02210
    ActivityType.aerobics => 4.8, // 02005
    ActivityType.dancing => 4.5, // 03078
    ActivityType.skating => 7.0, // 15590
    ActivityType.otherCardio => 5.5, // 02060
    ActivityType.badminton => 5.5, // 15030
    ActivityType.football => 7.0, // 15610
    ActivityType.basketball => 7.5, // 15055
    ActivityType.tennis => 6.8, // 15675
    ActivityType.cricket => 4.8, // 15150
    ActivityType.volleyball => 3.0, // 15720
    ActivityType.tableTennis => 4.0, // 15660
    ActivityType.otherSport => null,
  };
}
