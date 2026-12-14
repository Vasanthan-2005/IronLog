import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Supported backing render/file formats for [ExerciseAnimation].
enum ExerciseAnimationFormat {
  anatomicalRig,
  lottieJson,
  gif,
  webp,
  staticImage,
}

/// Camera perspective of the anatomical demonstration rig.
enum BodyView {
  /// Sagittal/profile view facing right (bench press, squat, deadlift, plank, row).
  side,

  /// Front three-quarter view (curls, overhead/shoulder presses, lateral raises, flies, squats).
  front,

  /// Rear three-quarter view highlighting lats, traps, rear delts, glutes, hamstrings.
  back,

  /// One-arm bench-supported tripod row stance (Dumbbell Row).
  benchBrace,
}

/// Gym apparatus/station rendered around the animated lifter.
enum ApparatusType {
  none,
  flatBench,
  inclineBench,
  declineBench,
  uprightBench,
  preacherBench,
  hyperBench,
  pullUpRig,
  dipStation,
  squatRack,
  smithFrame,
  cableHigh,
  cableMid,
  cableLow,
  cableCrossover,
  latMachine,
  rowMachine,
  chestPressMachine,
  pecDeckMachine,
  legPressMachine,
  hackSquatMachine,
  legExtMachine,
  legCurlMachine,
  calfMachine,
  floorMat,
  swissBall,
  plyoBox,
  treadmill,
  rower,
  bike,
  stairClimber,
  elliptical,
  sled,
  skiErg,
}

/// Held or moving implement attached to the lifter's hands/shoulders/hips.
enum ImplementType {
  none,
  barbell,
  ezBar,
  trapBar,
  smithBar,
  dumbbellPair,
  dumbbellSingle,
  kettlebell,
  cableStraightBar,
  cableWideBar,
  cableRope,
  cableHandle,
  weightPlate,
  abWheel,
  jumpRope,
  battleRopes,
  medicineBall,
  band,
}

/// Timing & symmetry profile for the continuous movement loop.
enum CycleMode {
  /// Standard eccentric-concentric repetition curve with brief top/bottom dwell.
  smoothRep,

  /// Alternates left and right sides across each half-cycle (e.g. alternating curls, walking lunges).
  alternating,

  /// Continuous rotary/locomotion cycle (bike, elliptical, jumping/warm-up).
  circular,

  /// Controlled isometric brace with rhythmic breathing & muscle-activation pulse.
  isometricPulse,
}

/// Forward-kinematic joint pose definition for one endpoint of an exercise movement.
@immutable
class KinematicPose {
  const KinematicPose({
    this.pelvisDx = 0,
    this.pelvisDy = 0,
    this.torsoTiltDeg = 0,
    this.torsoForeshorten = 0,
    this.thighAngleDeg = 0,
    this.shinAngleDeg = 0,
    this.secondaryLegSplit = 0,
    this.secondaryThighDeg = 0,
    this.secondaryShinDeg = 0,
    this.stanceSpread = 1.0,
    this.squatDepth = 0,
    this.upperArmLDeg = 8,
    this.upperArmRDeg = 8,
    this.forearmLDeg = 12,
    this.forearmRDeg = 12,
    this.elbowFlexL = 0.08,
    this.elbowFlexR = 0.08,
    this.adductL = 0,
    this.adductR = 0,
    this.barTiltDeg = 0,
  });

  final double pelvisDx;
  final double pelvisDy;
  final double torsoTiltDeg;
  final double torsoForeshorten;
  final double thighAngleDeg;
  final double shinAngleDeg;
  final double secondaryLegSplit;
  final double secondaryThighDeg;
  final double secondaryShinDeg;
  final double stanceSpread;
  final double squatDepth;
  final double upperArmLDeg;
  final double upperArmRDeg;
  final double forearmLDeg;
  final double forearmRDeg;
  final double elbowFlexL;
  final double elbowFlexR;
  final double adductL;
  final double adductR;
  final double barTiltDeg;

  /// Smoothly interpolates every joint angle and root offset cleanly from [a] to [b].
  static KinematicPose lerp(KinematicPose a, KinematicPose b, double t) {
    return KinematicPose(
      pelvisDx: ui.lerpDouble(a.pelvisDx, b.pelvisDx, t)!,
      pelvisDy: ui.lerpDouble(a.pelvisDy, b.pelvisDy, t)!,
      torsoTiltDeg: ui.lerpDouble(a.torsoTiltDeg, b.torsoTiltDeg, t)!,
      torsoForeshorten: ui.lerpDouble(
        a.torsoForeshorten,
        b.torsoForeshorten,
        t,
      )!,
      thighAngleDeg: ui.lerpDouble(a.thighAngleDeg, b.thighAngleDeg, t)!,
      shinAngleDeg: ui.lerpDouble(a.shinAngleDeg, b.shinAngleDeg, t)!,
      secondaryLegSplit: ui.lerpDouble(
        a.secondaryLegSplit,
        b.secondaryLegSplit,
        t,
      )!,
      secondaryThighDeg: ui.lerpDouble(
        a.secondaryThighDeg,
        b.secondaryThighDeg,
        t,
      )!,
      secondaryShinDeg: ui.lerpDouble(
        a.secondaryShinDeg,
        b.secondaryShinDeg,
        t,
      )!,
      stanceSpread: ui.lerpDouble(a.stanceSpread, b.stanceSpread, t)!,
      squatDepth: ui.lerpDouble(a.squatDepth, b.squatDepth, t)!,
      upperArmLDeg: ui.lerpDouble(a.upperArmLDeg, b.upperArmLDeg, t)!,
      upperArmRDeg: ui.lerpDouble(a.upperArmRDeg, b.upperArmRDeg, t)!,
      forearmLDeg: ui.lerpDouble(a.forearmLDeg, b.forearmLDeg, t)!,
      forearmRDeg: ui.lerpDouble(a.forearmRDeg, b.forearmRDeg, t)!,
      elbowFlexL: ui.lerpDouble(a.elbowFlexL, b.elbowFlexL, t)!,
      elbowFlexR: ui.lerpDouble(a.elbowFlexR, b.elbowFlexR, t)!,
      adductL: ui.lerpDouble(a.adductL, b.adductL, t)!,
      adductR: ui.lerpDouble(a.adductR, b.adductR, t)!,
      barTiltDeg: ui.lerpDouble(a.barTiltDeg, b.barTiltDeg, t)!,
    );
  }
}

/// Complete specification binding an exercise ID to its dedicated animation & biomechanics.
@immutable
class ExerciseAnimationSpec {
  const ExerciseAnimationSpec({
    required this.exerciseId,
    required this.motionKey,
    required this.view,
    required this.apparatus,
    required this.implement,
    required this.startPose,
    required this.endPose,
    required this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    this.cycleMode = CycleMode.smoothRep,
    this.tempoMs = 1900,
    this.gripWidthScale = 1.0,
    this.apparatusAngleDeg = 0,
    this.assetPath,
    this.formCue = '',
  });

  final String exerciseId;

  /// Unique semantic key identifying this exercise's specific movement pattern.
  final String motionKey;

  final BodyView view;
  final ApparatusType apparatus;
  final ImplementType implement;
  final KinematicPose startPose;
  final KinematicPose endPose;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final CycleMode cycleMode;
  final int tempoMs;
  final double gripWidthScale;
  final double apparatusAngleDeg;

  /// Optional external animation asset (`.json` Lottie, `.gif`, `.webp`, `.png`, or `rig://...`).
  final String? assetPath;

  /// Concise movement cue shown in accessibility metadata.
  final String formCue;

  String get canonicalRigUri => 'rig://exercise/$exerciseId';
}

/// Resolved asset source and spec returned by `ExerciseAnimationRegistry`.
@immutable
class ExerciseAnimationResolution {
  const ExerciseAnimationResolution({
    required this.format,
    required this.assetPath,
    required this.isLocalFile,
    this.spec,
    this.fallbackEquipment = EquipmentType.barbell,
    this.fallbackPrimaryMuscleSlug = 'chest',
    this.fallbackSecondaryMuscleSlugs = const [],
  });

  final ExerciseAnimationFormat format;
  final String assetPath;
  final bool isLocalFile;
  final ExerciseAnimationSpec? spec;
  final EquipmentType fallbackEquipment;
  final String fallbackPrimaryMuscleSlug;
  final List<String> fallbackSecondaryMuscleSlugs;
}
