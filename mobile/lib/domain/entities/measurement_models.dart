import 'package:flutter/foundation.dart';

@immutable
class BodyMeasurementEntity {
  const BodyMeasurementEntity({
    required this.id,
    required this.measuredAtMs,
    this.bodyWeightGrams,
    this.bodyFatBasisPoints,
    this.neckMm,
    this.shouldersMm,
    this.chestMm,
    this.leftBicepsMm,
    this.rightBicepsMm,
    this.leftForearmMm,
    this.rightForearmMm,
    this.waistMm,
    this.abdomenMm,
    this.hipsMm,
    this.leftThighMm,
    this.rightThighMm,
    this.leftCalfMm,
    this.rightCalfMm,
    this.notes = '',
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final int measuredAtMs;
  final int? bodyWeightGrams;
  final int? bodyFatBasisPoints;
  final int? neckMm;
  final int? shouldersMm;
  final int? chestMm;
  final int? leftBicepsMm;
  final int? rightBicepsMm;
  final int? leftForearmMm;
  final int? rightForearmMm;
  final int? waistMm;
  final int? abdomenMm;
  final int? hipsMm;
  final int? leftThighMm;
  final int? rightThighMm;
  final int? leftCalfMm;
  final int? rightCalfMm;
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;

  bool get hasAnyMetric =>
      bodyWeightGrams != null ||
      bodyFatBasisPoints != null ||
      neckMm != null ||
      shouldersMm != null ||
      chestMm != null ||
      leftBicepsMm != null ||
      rightBicepsMm != null ||
      leftForearmMm != null ||
      rightForearmMm != null ||
      waistMm != null ||
      abdomenMm != null ||
      hipsMm != null ||
      leftThighMm != null ||
      rightThighMm != null ||
      leftCalfMm != null ||
      rightCalfMm != null;
}

@immutable
class ProgressPhotoEntity {
  const ProgressPhotoEntity({
    required this.id,
    this.measurementId,
    required this.takenAtMs,
    this.poseCategory = 'front',
    required this.filePath,
    this.notes = '',
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String? measurementId;
  final int takenAtMs;
  final String poseCategory;
  final String filePath;
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;
}
