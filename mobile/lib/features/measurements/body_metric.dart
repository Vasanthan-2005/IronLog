import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Something about the body that can be measured.
enum BodyMetric {
  weight('Weight'),
  bodyFat('Body Fat'),
  neck('Neck'),
  shoulders('Shoulders'),
  chest('Chest'),
  waist('Waist'),
  abdomen('Abdomen'),
  hips('Hips'),
  leftBiceps('Left Biceps'),
  rightBiceps('Right Biceps'),
  leftForearm('Left Forearm'),
  rightForearm('Right Forearm'),
  leftThigh('Left Thigh'),
  rightThigh('Right Thigh'),
  leftCalf('Left Calf'),
  rightCalf('Right Calf');

  const BodyMetric(this.label);

  final String label;

  /// In grams, hundredths of a percent or millimetres, as it is saved.
  int? of(BodyMeasurementEntity m) => switch (this) {
    weight => m.bodyWeightGrams,
    bodyFat => m.bodyFatBasisPoints,
    neck => m.neckMm,
    shoulders => m.shouldersMm,
    chest => m.chestMm,
    waist => m.waistMm,
    abdomen => m.abdomenMm,
    hips => m.hipsMm,
    leftBiceps => m.leftBicepsMm,
    rightBiceps => m.rightBicepsMm,
    leftForearm => m.leftForearmMm,
    rightForearm => m.rightForearmMm,
    leftThigh => m.leftThighMm,
    rightThigh => m.rightThighMm,
    leftCalf => m.leftCalfMm,
    rightCalf => m.rightCalfMm,
  };

  /// All values, from the oldest to the latest. Entries without this metric are left out.
  List<({DateTime date, int value})> valuesIn(Iterable<BodyMeasurementEntity> entries) => [
    for (final entry in entries)
      if (of(entry) case final value?) (date: entry.measuredLocal, value: value),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// Shows body measurements in the units of the settings, and reads them.
class BodyUnits {
  const BodyUnits(this.weight, this.length);

  final WeightUnit weight;
  final BodyMeasurementUnit length;

  String unitOf(BodyMetric metric) => switch (metric) {
    BodyMetric.weight => weight.label,
    BodyMetric.bodyFat => '%',
    _ => length.label,
  };

  double toShown(BodyMetric metric, int value) => switch (metric) {
    BodyMetric.weight => UnitConverter.gramsToWeight(value, weight),
    BodyMetric.bodyFat => UnitConverter.basisPointsToBodyFatPercent(value),
    _ => UnitConverter.mmToBodyLength(value, length),
  };

  int toSaved(BodyMetric metric, double shown) => switch (metric) {
    BodyMetric.weight => UnitConverter.weightToGrams(shown, weight),
    BodyMetric.bodyFat => UnitConverter.bodyFatPercentToBasisPoints(shown),
    _ => UnitConverter.bodyLengthToMm(shown, length),
  };

  /// Without the unit, as it stands in the form.
  String numberOf(BodyMetric metric, int value) => switch (metric) {
    BodyMetric.weight => UnitConverter.formatWeight(value, weight, includeUnit: false),
    BodyMetric.bodyFat => _short(value / 100),
    _ => UnitConverter.formatBodyLength(value, length, includeUnit: false),
  };

  String textOf(BodyMetric metric, int value) =>
      '${numberOf(metric, value)}${metric == BodyMetric.bodyFat ? '%' : ' ${unitOf(metric)}'}';

  /// "+1.2 kg" or "−0.5 cm"; null when it did not change.
  String? changeOf(BodyMetric metric, int from, int to) {
    final change = (toShown(metric, to) - toShown(metric, from)) * 10;
    final tenths = change.round();
    if (tenths == 0) return null;
    final unit = metric == BodyMetric.bodyFat ? '%' : ' ${unitOf(metric)}';
    return '${tenths > 0 ? '+' : '−'}${_short(tenths.abs() / 10)}$unit';
  }

  static String _short(double value) {
    final text = value.toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
}

extension MeasuredLocal on BodyMeasurementEntity {
  DateTime get measuredLocal => DateTime.fromMillisecondsSinceEpoch(measuredAtMs, isUtc: true).toLocal();
}
