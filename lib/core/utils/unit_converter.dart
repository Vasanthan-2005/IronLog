import 'package:ironlog/domain/enums/workout_enums.dart';

/// Fixed-precision canonical unit conversions.
///
/// Mass is stored internally in grams (1 kg = 1000 g).
/// Distance is stored internally in millimeters (1 m = 1000 mm).
/// Body fat is stored in basis points (100 bps = 1.00%).
/// RPE is stored in tenths (85 = 8.5 RPE).
abstract final class UnitConverter {
  static const double gramsPerKg = 1000.0;
  static const double gramsPerLb = 453.59237;
  static const double mmPerMeter = 1000.0;
  static const double mmPerKm = 1000000.0;
  static const double mmPerMile = 1609344.0;
  static const double mmPerCm = 10.0;
  static const double mmPerInch = 25.4;

  static int weightToGrams(double value, WeightUnit unit) {
    if (value <= 0) return 0;
    final grams = switch (unit) {
      WeightUnit.kg => value * gramsPerKg,
      WeightUnit.lb => value * gramsPerLb,
    };
    return grams.round();
  }

  static double gramsToWeight(int grams, WeightUnit unit) {
    return switch (unit) {
      WeightUnit.kg => grams / gramsPerKg,
      WeightUnit.lb => grams / gramsPerLb,
    };
  }

  static String formatWeight(
    int grams,
    WeightUnit unit, {
    bool includeUnit = true,
  }) {
    final val = gramsToWeight(grams, unit);
    final rounded = (val * 100).round() / 100;
    final text = _trimTrailingZeros(rounded, maxDecimals: 2);
    return includeUnit ? '$text ${unit.label}' : text;
  }

  static int distanceToMm(double value, DistanceUnit unit) {
    if (value <= 0) return 0;
    final mm = switch (unit) {
      DistanceUnit.km => value * mmPerKm,
      DistanceUnit.mi => value * mmPerMile,
      DistanceUnit.m => value * mmPerMeter,
    };
    return mm.round();
  }

  static double mmToDistance(int mm, DistanceUnit unit) {
    return switch (unit) {
      DistanceUnit.km => mm / mmPerKm,
      DistanceUnit.mi => mm / mmPerMile,
      DistanceUnit.m => mm / mmPerMeter,
    };
  }

  static String formatDistance(
    int mm,
    DistanceUnit unit, {
    bool includeUnit = true,
  }) {
    final val = mmToDistance(mm, unit);
    final text = _trimTrailingZeros(
      val,
      maxDecimals: unit == DistanceUnit.m ? 0 : 2,
    );
    return includeUnit ? '$text ${unit.label}' : text;
  }

  static int bodyLengthToMm(double value, BodyMeasurementUnit unit) {
    if (value <= 0) return 0;
    final mm = switch (unit) {
      BodyMeasurementUnit.cm => value * mmPerCm,
      BodyMeasurementUnit.inch => value * mmPerInch,
    };
    return mm.round();
  }

  static double mmToBodyLength(int mm, BodyMeasurementUnit unit) {
    return switch (unit) {
      BodyMeasurementUnit.cm => mm / mmPerCm,
      BodyMeasurementUnit.inch => mm / mmPerInch,
    };
  }

  static String formatBodyLength(
    int mm,
    BodyMeasurementUnit unit, {
    bool includeUnit = true,
  }) {
    final val = mmToBodyLength(mm, unit);
    final text = _trimTrailingZeros(val, maxDecimals: 1);
    return includeUnit ? '$text ${unit.label}' : text;
  }

  static int bodyFatPercentToBasisPoints(double percent) {
    if (percent <= 0) return 0;
    return (percent * 100).round();
  }

  static double basisPointsToBodyFatPercent(int bps) => bps / 100.0;

  static int rpeToTenths(double rpe) => (rpe * 10).round().clamp(10, 100);

  static double tenthsToRpe(int tenths) => tenths / 10.0;

  static String formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '0:00';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  static String formatClockDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = clamped ~/ 3600;
    final minutes = (clamped % 3600) ~/ 60;
    final seconds = clamped % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// Calculates canonical set volume in gram-reps (massGrams * reps).
  ///
  /// Only weighted repetition sets contribute external load volume.
  /// Bodyweight, duration, distance, and cardio sets return 0 so incompatible
  /// modalities are never silently mixed into tonnage totals.
  static int calculateSetVolumeGramReps({
    required ExerciseType exerciseType,
    required int? weightGrams,
    required int? reps,
  }) {
    if (exerciseType != ExerciseType.weightedReps) return 0;
    if (weightGrams == null || weightGrams <= 0) return 0;
    if (reps == null || reps <= 0) return 0;
    return weightGrams * reps;
  }

  /// Clamps nullable gram inputs cleanly to non-negative integers.
  static int nonNegativeGrams(int? grams) {
    if (grams == null || grams <= 0) return 0;
    return grams;
  }

  /// Epley estimated 1RM formula: w * (1 + r / 30), valid for reps 1..15.
  /// Returns grams (fixed precision) or null when ineligible.
  static int? calculateEstimated1RmGrams({
    required ExerciseType exerciseType,
    required int? weightGrams,
    required int? reps,
  }) {
    if (exerciseType != ExerciseType.weightedReps) return null;
    if (weightGrams == null || weightGrams <= 0) return null;
    if (reps == null || reps < 1 || reps > 15) return null;
    if (reps == 1) return weightGrams;
    return (weightGrams * (1.0 + (reps / 30.0))).round();
  }

  /// Modality-safe estimated 1RM that also supports weighted bodyweight
  /// total load (e.g. weighted pull-up/dip with valid effective load).
  static int? calculateEffective1RmGrams({
    required int? effectiveLoadGrams,
    required int? reps,
    required bool isIsometricOrCardio,
  }) {
    if (isIsometricOrCardio) return null;
    if (effectiveLoadGrams == null || effectiveLoadGrams <= 0) return null;
    if (reps == null || reps < 1 || reps > 15) return null;
    if (reps == 1) return effectiveLoadGrams;
    return (effectiveLoadGrams * (1.0 + (reps / 30.0))).round();
  }

  static String _trimTrailingZeros(double value, {required int maxDecimals}) {
    final fixed = value.toStringAsFixed(maxDecimals);
    if (!fixed.contains('.')) return fixed;
    return fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}
