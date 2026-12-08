import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';

/// 3D-shaded 2D anatomical écorché exercise painter rendered inside a crisp
/// white 260x200 studio stage with perspective benches, racks, cables, and weights.
class AnatomicalRigPainter extends CustomPainter {
  const AnatomicalRigPainter({
    required this.spec,
    required this.progress,
    required this.cyclePhase,
    required this.isDark,
    this.compact = false,
    this.accentColor,
    this.atlasVersion = 0,
  });

  final ExerciseAnimationSpec spec;
  final double progress;
  final double cyclePhase;
  final bool isDark;
  final bool compact;
  final Color? accentColor;
  final int atlasVersion;

  static const double stageW = 260.0;
  static const double stageH = 200.0;
  static const double floorY = 176.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / stageW, size.height / stageH);
    final ox = (size.width - stageW * scale) / 2.0;
    final oy = (size.height - stageH * scale) / 2.0;

    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(scale, scale);

    final pulse = (0.65 + 0.35 * cyclePhase).clamp(0.0, 1.0);
    final pal = _EcorchePalette(
      primarySlug: spec.primaryMuscleSlug,
      secondarySlugs: spec.secondaryMuscleSlugs,
      pulse: pulse,
      accentColor: accentColor,
    );

    if (!compact) {
      // Soft ambient studio floor reflection oval
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(130, floorY + 2.5),
          width: 148,
          height: 12,
        ),
        Paint()
          ..shader =
              const RadialGradient(
                colors: [Color(0x280F172A), Color(0x000F172A)],
              ).createShader(
                Rect.fromCenter(
                  center: const Offset(130, floorY + 2.5),
                  width: 148,
                  height: 12,
                ),
              ),
      );
    }

    final pose = _interpolatedPose();

    final isSupineBenchPress =
        spec.view == BodyView.side &&
        (spec.apparatus == ApparatusType.flatBench ||
            spec.apparatus == ApparatusType.inclineBench ||
            spec.apparatus == ApparatusType.declineBench ||
            spec.apparatus == ApparatusType.smithFrame) &&
        pose.torsoTiltDeg < -45 &&
        spec.implement != ImplementType.ezBar &&
        spec.implement != ImplementType.dumbbellSingle &&
        (spec.motionKey.contains('bench_press') ||
            spec.motionKey.contains('dumbbell_press') ||
            spec.motionKey.contains('chest_press') ||
            spec.motionKey.contains('smith_incline') ||
            spec.motionKey.contains('smith_machine_flat'));

    if (spec.motionKey == 'dumbbell_chest_fly') {
      _paintIsometricBenchFly(canvas, pal);
    } else if (spec.motionKey == 'side_plank') {
      _paintSidePlankPose(canvas, pal);
    } else if (isSupineBenchPress) {
      _paintIsometricBenchPress(canvas, pose, pal);
    } else if (spec.view == BodyView.benchBrace) {
      _paintIsometricBenchRow(canvas, pal);
    } else if (spec.view == BodyView.back &&
        (spec.apparatus == ApparatusType.pullUpRig ||
            spec.apparatus == ApparatusType.dipStation)) {
      _paintIsometricPullUp(canvas, pal);
    } else if (spec.view == BodyView.side) {
      _paintSideScene(canvas, pose, pal);
    } else {
      _paintFrontalScene(canvas, pose, pal, isBack: spec.view == BodyView.back);
    }

    canvas.restore();
  }

  KinematicPose _interpolatedPose() {
    switch (spec.cycleMode) {
      case CycleMode.smoothRep:
        if (spec.motionKey == 'rowing_ergometer') {
          // 4-phase rowing stroke: drive legs -> hinge+pull arms -> extend -> recover catch.
          final p = progress % 1.0;
          if (p < 0.40) {
            final legDrive = Curves.easeOutCubic.transform(p / 0.40);
            final armPull = Curves.easeInOutCubic.transform(
              ((p - 0.16) / 0.24).clamp(0.0, 1.0),
            );
            return KinematicPose(
              pelvisDx:
                  spec.startPose.pelvisDx +
                  (spec.endPose.pelvisDx - spec.startPose.pelvisDx) * legDrive,
              pelvisDy:
                  spec.startPose.pelvisDy +
                  (spec.endPose.pelvisDy - spec.startPose.pelvisDy) * legDrive,
              torsoTiltDeg:
                  spec.startPose.torsoTiltDeg +
                  (spec.endPose.torsoTiltDeg - spec.startPose.torsoTiltDeg) *
                      armPull,
              thighAngleDeg:
                  spec.startPose.thighAngleDeg +
                  (spec.endPose.thighAngleDeg - spec.startPose.thighAngleDeg) *
                      legDrive,
              shinAngleDeg:
                  spec.startPose.shinAngleDeg +
                  (spec.endPose.shinAngleDeg - spec.startPose.shinAngleDeg) *
                      legDrive,
              upperArmLDeg:
                  spec.startPose.upperArmLDeg +
                  (spec.endPose.upperArmLDeg - spec.startPose.upperArmLDeg) *
                      armPull,
              upperArmRDeg:
                  spec.startPose.upperArmRDeg +
                  (spec.endPose.upperArmRDeg - spec.startPose.upperArmRDeg) *
                      armPull,
              forearmLDeg:
                  spec.startPose.forearmLDeg +
                  (spec.endPose.forearmLDeg - spec.startPose.forearmLDeg) *
                      armPull,
              forearmRDeg:
                  spec.startPose.forearmRDeg +
                  (spec.endPose.forearmRDeg - spec.startPose.forearmRDeg) *
                      armPull,
            );
          } else if (p < 0.54) {
            return spec.endPose;
          } else {
            final rec = Curves.easeInOutCubic.transform((p - 0.54) / 0.46);
            final armsReach = (rec / 0.45).clamp(0.0, 1.0);
            final kneesTuck = ((rec - 0.30) / 0.70).clamp(0.0, 1.0);
            return KinematicPose(
              pelvisDx:
                  spec.endPose.pelvisDx +
                  (spec.startPose.pelvisDx - spec.endPose.pelvisDx) * kneesTuck,
              pelvisDy:
                  spec.endPose.pelvisDy +
                  (spec.startPose.pelvisDy - spec.startPose.pelvisDy) *
                      kneesTuck,
              torsoTiltDeg:
                  spec.endPose.torsoTiltDeg +
                  (spec.startPose.torsoTiltDeg - spec.endPose.torsoTiltDeg) *
                      armsReach,
              thighAngleDeg:
                  spec.endPose.thighAngleDeg +
                  (spec.startPose.thighAngleDeg - spec.endPose.thighAngleDeg) *
                      kneesTuck,
              shinAngleDeg:
                  spec.endPose.shinAngleDeg +
                  (spec.startPose.shinAngleDeg - spec.endPose.shinAngleDeg) *
                      kneesTuck,
              upperArmLDeg:
                  spec.endPose.upperArmLDeg +
                  (spec.startPose.upperArmLDeg - spec.endPose.upperArmLDeg) *
                      armsReach,
              upperArmRDeg:
                  spec.endPose.upperArmRDeg +
                  (spec.startPose.upperArmRDeg - spec.endPose.upperArmRDeg) *
                      armsReach,
              forearmLDeg:
                  spec.endPose.forearmLDeg +
                  (spec.startPose.forearmLDeg - spec.endPose.forearmLDeg) *
                      armsReach,
              forearmRDeg:
                  spec.endPose.forearmRDeg +
                  (spec.startPose.forearmRDeg - spec.endPose.forearmRDeg) *
                      armsReach,
            );
          }
        }
        if (spec.motionKey == 'arnold_press') {
          // Stage 1 (0 -> 0.42): rotate dumbbells from palms-in chest rack out to wide press stance.
          // Stage 2 (0.42 -> 1.0): press vertically overhead to near lockout.
          final p = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
          final double stage1 = Curves.easeInOutCubic.transform(
            (p / 0.42).clamp(0.0, 1.0),
          );
          final double stage2 = Curves.easeInOutCubic.transform(
            ((p - 0.42) / 0.58).clamp(0.0, 1.0),
          );
          final abd = stage1 * (88.0 - 26.0) + 26.0 + stage2 * (166.0 - 88.0);
          final flex = 0.90 - stage1 * 0.14 - stage2 * 0.71;
          final adduct = 0.78 - stage1 * 0.70 + stage2 * 0.08;
          return KinematicPose(
            pelvisDy: spec.startPose.pelvisDy,
            squatDepth: spec.startPose.squatDepth,
            upperArmLDeg: abd,
            upperArmRDeg: abd,
            elbowFlexL: flex,
            elbowFlexR: flex,
            adductL: adduct,
            adductR: adduct,
          );
        }
        final t = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
        return KinematicPose.lerp(spec.startPose, spec.endPose, t);
      case CycleMode.alternating:
        final isSymmetricArms =
            spec.startPose.elbowFlexL == spec.startPose.elbowFlexR &&
            spec.endPose.elbowFlexL == spec.endPose.elbowFlexR &&
            spec.startPose.upperArmLDeg == spec.startPose.upperArmRDeg &&
            spec.endPose.upperArmLDeg == spec.endPose.upperArmRDeg &&
            spec.startPose.forearmLDeg == spec.startPose.forearmRDeg &&
            spec.endPose.forearmLDeg == spec.endPose.forearmRDeg;
        if (isSymmetricArms) {
          // Left limb works first half of loop, right limb works second half cleanly.
          final p = progress % 1.0;
          final waveL = p < 0.5
              ? Curves.easeInOutSine.transform(
                  1.0 - (2.0 * (p / 0.5) - 1.0).abs(),
                )
              : 0.0;
          final waveR = p >= 0.5
              ? Curves.easeInOutSine.transform(
                  1.0 - (2.0 * ((p - 0.5) / 0.5) - 1.0).abs(),
                )
              : 0.0;
          final base = KinematicPose.lerp(
            spec.startPose,
            spec.endPose,
            math.max(waveL, waveR),
          );
          if (spec.motionKey.contains('lunge')) {
            // Alternate left/right stepping legs across half cycles cleanly.
            if (p >= 0.5) {
              return KinematicPose(
                pelvisDx: base.pelvisDx,
                pelvisDy: base.pelvisDy,
                torsoTiltDeg: base.torsoTiltDeg,
                thighAngleDeg: base.secondaryThighDeg,
                shinAngleDeg: base.secondaryShinDeg,
                secondaryLegSplit: 1.0,
                secondaryThighDeg: base.thighAngleDeg,
                secondaryShinDeg: base.shinAngleDeg,
                upperArmLDeg: base.upperArmLDeg,
                upperArmRDeg: base.upperArmRDeg,
                forearmLDeg: base.forearmLDeg,
                forearmRDeg: base.forearmRDeg,
              );
            }
            return base;
          }
          return KinematicPose(
            pelvisDx: spec.startPose.pelvisDx,
            pelvisDy: spec.startPose.pelvisDy,
            torsoTiltDeg: spec.startPose.torsoTiltDeg,
            stanceSpread: spec.startPose.stanceSpread,
            squatDepth: spec.startPose.squatDepth,
            torsoForeshorten: spec.startPose.torsoForeshorten,
            thighAngleDeg: spec.startPose.thighAngleDeg,
            shinAngleDeg: spec.startPose.shinAngleDeg,
            secondaryLegSplit: spec.startPose.secondaryLegSplit,
            secondaryThighDeg: spec.startPose.secondaryThighDeg,
            secondaryShinDeg: spec.startPose.secondaryShinDeg,
            upperArmLDeg:
                spec.startPose.upperArmLDeg +
                (spec.endPose.upperArmLDeg - spec.startPose.upperArmLDeg) *
                    waveL,
            upperArmRDeg:
                spec.startPose.upperArmRDeg +
                (spec.endPose.upperArmRDeg - spec.startPose.upperArmRDeg) *
                    waveR,
            forearmLDeg:
                spec.startPose.forearmLDeg +
                (spec.endPose.forearmLDeg - spec.startPose.forearmLDeg) * waveL,
            forearmRDeg:
                spec.startPose.forearmRDeg +
                (spec.endPose.forearmRDeg - spec.startPose.forearmRDeg) * waveR,
            elbowFlexL:
                spec.startPose.elbowFlexL +
                (spec.endPose.elbowFlexL - spec.startPose.elbowFlexL) * waveL,
            elbowFlexR:
                spec.startPose.elbowFlexR +
                (spec.endPose.elbowFlexR - spec.startPose.elbowFlexR) * waveR,
            adductL:
                spec.startPose.adductL +
                (spec.endPose.adductL - spec.startPose.adductL) * waveL,
            adductR:
                spec.startPose.adductR +
                (spec.endPose.adductR - spec.startPose.adductR) * waveR,
          );
        }
        final waveAlt = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, waveAlt);
      case CycleMode.circular:
      case CycleMode.isometricPulse:
        final wave = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, wave);
    }
  }

  void _paintIsometricBenchFly(Canvas canvas, _EcorchePalette pal) {
    final rep = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
    const benchFoot = Offset(66, 132);
    const benchHead = Offset(172, 86);
    _drawAluminumPost(
      canvas,
      const Offset(82, 132),
      const Offset(82, 168),
      5.0,
      pal,
    );
    _drawAluminumPost(
      canvas,
      const Offset(154, 102),
      const Offset(154, 154),
      5.0,
      pal,
    );
    _drawBenchPad3D(canvas, benchFoot, benchHead, 16.0, pal);

    const pelvis = Offset(104, 110);
    const kneeL = Offset(64, 128);
    const kneeR = Offset(88, 144);
    const ankleL = Offset(52, 166);
    const ankleR = Offset(78, 174);

    _drawBellyLimb(
      canvas,
      pelvis.translate(-6, -4),
      kneeL,
      9,
      10.5,
      6.5,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeL,
      ankleL,
      6.5,
      6.8,
      3.6,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleL, leftDir: true, pal: pal);

    const shoulderCenter = Offset(154, 78);
    _drawIsometricSupineTorso(canvas, pelvis, shoulderCenter, pal);
    _drawShorts3D(canvas, pelvis.translate(-2, 4), 15, 11, pal);

    _drawBellyLimb(
      canvas,
      pelvis.translate(4, 4),
      kneeR,
      10,
      11.5,
      7,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeR,
      ankleR,
      7,
      7.4,
      3.8,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleR, leftDir: true, pal: pal);
    _drawHead3D(canvas, shoulderCenter, shoulderCenter.translate(15, -8), pal);

    final shFar = shoulderCenter.translate(-14, -7);
    final shNear = shoulderCenter.translate(14, 7);

    final elbFar = Offset.lerp(
      shFar.translate(-22, 18),
      shFar.translate(-6, -24),
      rep,
    )!;
    final wristFar = Offset.lerp(
      elbFar.translate(-14, 10),
      Offset(shoulderCenter.dx - 11, shoulderCenter.dy - 46),
      rep,
    )!;

    final elbNear = Offset.lerp(
      shNear.translate(22, 20),
      shNear.translate(-8, -22),
      rep,
    )!;
    final wristNear = Offset.lerp(
      elbNear.translate(16, 10),
      Offset(shoulderCenter.dx - 2, shoulderCenter.dy - 42),
      rep,
    )!;

    _drawPerspectiveDumbbell(canvas, wristFar, 0.85, pal);
    _drawBellyLimb(
      canvas,
      shFar,
      elbFar,
      6.2,
      6.6,
      4.5,
      pal.shaderFor('chest'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbFar,
      wristFar,
      4.5,
      4.7,
      3.1,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      shFar,
      7.2,
      Paint()..shader = pal.circleShader(shFar, 7.2, 'shoulders'),
    );

    _drawBellyLimb(
      canvas,
      shNear,
      elbNear,
      6.8,
      7.2,
      4.8,
      pal.shaderFor('chest'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbNear,
      wristNear,
      4.8,
      5.0,
      3.3,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      shNear,
      8.0,
      Paint()..shader = pal.circleShader(shNear, 8.0, 'shoulders'),
    );
    _drawPerspectiveDumbbell(canvas, wristNear, 1.0, pal);
  }

  void _paintSidePlankPose(Canvas canvas, _EcorchePalette pal) {
    canvas.drawRRect(
      RRect.fromLTRBR(58, floorY - 5, 202, floorY, const Radius.circular(2)),
      Paint()..color = const Color(0xFFCBD5E1),
    );
    final pulse = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
    const ankle = Offset(74, floorY - 8);
    final knee = Offset(102, floorY - 21 - pulse * 1.5);
    final hip = Offset(128, floorY - 34 - pulse * 3.0);
    final shoulder = Offset(170, floorY - 50 - pulse * 2.0);
    final head = shoulder.translate(15, -7);

    // Stacked legs
    _drawBellyLimb(
      canvas,
      hip,
      knee,
      8.2,
      8.8,
      5.6,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      knee,
      ankle,
      5.4,
      5.8,
      3.2,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankle, leftDir: true, pal: pal);

    // Core & oblique torso
    _drawShorts3D(canvas, hip, 12, 10, pal);
    _drawSideTorso3D(canvas, hip, shoulder, 1.18, pal);
    _drawHead3D(canvas, shoulder, head, pal);

    // Bracing forearm flush on floor mat + top arm lifted skyward
    final elbowBase = Offset(shoulder.dx + 2, floorY - 7);
    final wristBase = Offset(shoulder.dx + 22, floorY - 7);
    _drawBellyLimb(
      canvas,
      shoulder,
      elbowBase,
      6.0,
      6.4,
      4.4,
      pal.shaderFor('shoulders'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbowBase,
      wristBase,
      4.4,
      4.6,
      3.0,
      pal.shaderFor('forearms'),
      pal,
    );

    final topElbow = shoulder.translate(-2, -23);
    final topWrist = topElbow.translate(0, -21);
    _drawBellyLimb(
      canvas,
      shoulder,
      topElbow,
      5.6,
      6.0,
      4.2,
      pal.shaderFor('shoulders'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      topElbow,
      topWrist,
      4.2,
      4.4,
      2.8,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      shoulder,
      7.2,
      Paint()..shader = pal.circleShader(shoulder, 7.2, 'shoulders'),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1. 3/4 ISOMETRIC BENCH PRESS (Matching Reference Bench Press Image 2!)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintIsometricBenchPress(
    Canvas canvas,
    KinematicPose pose,
    _EcorchePalette pal,
  ) {
    final rep = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
    final tiltBoost = spec.apparatus == ApparatusType.inclineBench
        ? -14.0
        : (spec.apparatus == ApparatusType.declineBench ? 8.0 : 0.0);

    // 3/4 Rack Uprights in back-right
    const rackL = Offset(164, 52);
    const rackR = Offset(202, 68);
    _drawAluminumPost(canvas, rackL, Offset(rackL.dx, 148), 5.0, pal);
    _drawAluminumPost(canvas, rackR, Offset(rackR.dx, 166), 5.0, pal);
    canvas.drawLine(
      Offset(rackL.dx, 134),
      Offset(rackR.dx, 152),
      pal.steelStroke,
    );

    // Angled 3/4 flat/incline bench pad + steel frame
    const benchFoot = Offset(66, 132);
    final benchHead = Offset(172, 86 + tiltBoost);
    _drawAluminumPost(
      canvas,
      const Offset(82, 132),
      const Offset(82, 168),
      5.0,
      pal,
    );
    _drawAluminumPost(
      canvas,
      Offset(154, 102 + tiltBoost),
      const Offset(154, 154),
      5.0,
      pal,
    );
    _drawBenchPad3D(canvas, benchFoot, benchHead, 16.0, pal);

    // Straddling knees + planted feet on floor either side of bench
    const pelvis = Offset(104, 110);
    const kneeL = Offset(64, 128);
    const kneeR = Offset(88, 144);
    const ankleL = Offset(52, 166);
    const ankleR = Offset(78, 174);

    // Rear straddle leg (left)
    _drawBellyLimb(
      canvas,
      pelvis.translate(-6, -4),
      kneeL,
      9,
      10.5,
      6.5,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeL,
      ankleL,
      6.5,
      6.8,
      3.6,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleL, leftDir: true, pal: pal);

    // Torso anchored diagonally along bench
    final shoulderCenter = Offset(154, 78 + tiltBoost);
    _drawIsometricSupineTorso(canvas, pelvis, shoulderCenter, pal);

    // Shorts over hips
    _drawShorts3D(canvas, pelvis.translate(-2, 4), 15, 11, pal);

    // Near straddle leg (right)
    _drawBellyLimb(
      canvas,
      pelvis.translate(4, 4),
      kneeR,
      10,
      11.5,
      7,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeR,
      ankleR,
      7,
      7.4,
      3.8,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleR, leftDir: true, pal: pal);

    // Head resting cleanly at bench top
    final head = shoulderCenter.translate(15, -8 + tiltBoost * 0.25);
    _drawHead3D(canvas, shoulderCenter, head, pal);

    // Arms & Barbell / Dumbbells in 3/4 diagonal perspective
    final shFar = shoulderCenter.translate(-14, -7);
    final shNear = shoulderCenter.translate(14, 7);

    final pressTravel = rep * 32.0;
    final barMid = Offset(
      shoulderCenter.dx - 8,
      shoulderCenter.dy - 14 - pressTravel,
    );
    final wristFar = barMid.translate(-22 * spec.gripWidthScale, -10);
    final wristNear = barMid.translate(22 * spec.gripWidthScale, 10);

    final elbFar = Offset.lerp(
      shFar.translate(-8, 4),
      Offset.lerp(shFar, wristFar, 0.52)!,
      rep,
    )!;
    final elbNear = Offset.lerp(
      shNear.translate(12, 12),
      Offset.lerp(shNear, wristNear, 0.52)!,
      rep,
    )!;

    // Far arm
    _drawBellyLimb(
      canvas,
      shFar,
      elbFar,
      6.4,
      6.8,
      4.6,
      pal.shaderFor('triceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbFar,
      wristFar,
      4.6,
      4.8,
      3.2,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      shFar,
      7.2,
      Paint()..shader = pal.circleShader(shFar, 7.2, 'shoulders'),
    );

    // Implement (3/4 perspective Barbell + Black Bumper Plates OR Pair of Dumbbells)
    if (spec.implement == ImplementType.dumbbellPair ||
        spec.implement == ImplementType.kettlebell) {
      _drawPerspectiveDumbbell(canvas, wristFar, 0.85, pal);
    } else {
      final farEnd = wristFar.translate(-24, -11);
      final nearEnd = wristNear.translate(24, 11);
      canvas.drawLine(farEnd, nearEnd, pal.barChrome);
      _drawPerspectivePlate(canvas, farEnd.translate(5, 2), 14, 18, pal);
    }

    // Near arm overlapping barbell center cleanly
    _drawBellyLimb(
      canvas,
      shNear,
      elbNear,
      7.2,
      7.5,
      5.0,
      pal.shaderFor('triceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbNear,
      wristNear,
      5.0,
      5.2,
      3.4,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      shNear,
      8.0,
      Paint()..shader = pal.circleShader(shNear, 8.0, 'shoulders'),
    );

    if (spec.implement == ImplementType.dumbbellPair ||
        spec.implement == ImplementType.kettlebell) {
      _drawPerspectiveDumbbell(canvas, wristNear, 1.0, pal);
    } else {
      final nearEnd = wristNear.translate(24, 11);
      _drawPerspectivePlate(canvas, nearEnd.translate(-5, -2), 18, 22, pal);
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 2. 3/4 REAR CHIN-UP / PULL-UP (Matching Reference Pull-Up Image 1!)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintIsometricPullUp(Canvas canvas, _EcorchePalette pal) {
    final rep = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));

    // Recessed dual steel pull-up uprights + crossbar
    _drawAluminumPost(
      canvas,
      const Offset(138, 26),
      const Offset(138, 152),
      5.0,
      pal,
    );
    _drawAluminumPost(
      canvas,
      const Offset(176, 18),
      const Offset(176, 174),
      6.0,
      pal,
    );
    canvas.drawLine(
      const Offset(104, 34),
      const Offset(176, 20),
      pal.barChrome,
    );
    canvas.drawLine(
      const Offset(108, 40),
      const Offset(152, 32),
      pal.steelStroke,
    );

    final gripW = 19.0 * spec.gripWidthScale;
    final wristL = Offset(119 - gripW * 0.4, 31);
    final wristR = Offset(139 + gripW * 0.5, 27);

    // Body elevates cleanly upward as rep progresses 0 -> 1!
    final lift = rep * 26.0;
    final shoulderL = Offset(104, 72 - lift);
    final shoulderR = Offset(134, 68 - lift);
    final shoulderMid = Offset.lerp(shoulderL, shoulderR, 0.5)!;
    final head = shoulderMid.translate(-2, -16);
    final hipMid = Offset(122, 116 - lift);

    // Upper arms + forearms connecting directly onto the overhead pull-up bar
    final elbL = Offset(
      86 - rep * 4,
      (shoulderL.dy + wristL.dy) * 0.5 + rep * 12,
    );
    final elbR = Offset(
      150 + rep * 4,
      (shoulderR.dy + wristR.dy) * 0.5 + rep * 12,
    );

    _drawBellyLimb(
      canvas,
      shoulderL,
      elbL,
      6.2,
      6.4,
      4.4,
      pal.shaderForAny(['triceps', 'biceps']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbL,
      wristL,
      4.4,
      4.6,
      3.0,
      pal.shaderFor('forearms'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      shoulderR,
      elbR,
      6.6,
      6.8,
      4.6,
      pal.shaderForAny(['triceps', 'biceps']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbR,
      wristR,
      4.6,
      4.8,
      3.2,
      pal.shaderFor('forearms'),
      pal,
    );

    // Crossed bent lower legs in 3/4 rear angle (signature Chin-Up pose!)
    final kneeL = hipMid.translate(-10, 26);
    final kneeR = hipMid.translate(10, 28);
    final ankleL = kneeL.translate(16, 20);
    final ankleR = kneeR.translate(-12, 22);

    _drawBellyLimb(
      canvas,
      hipMid.translate(6, 4),
      kneeR,
      8.5,
      9.2,
      5.8,
      pal.shaderForAny(['hamstrings', 'glutes']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeR,
      ankleR,
      5.8,
      6.2,
      3.4,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleR, leftDir: true, pal: pal);

    _drawBellyLimb(
      canvas,
      hipMid.translate(-6, 4),
      kneeL,
      8.8,
      9.5,
      6.0,
      pal.shaderForAny(['hamstrings', 'glutes']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeL,
      ankleL,
      6.0,
      6.4,
      3.4,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleL, leftDir: false, pal: pal);

    // Charcoal shorts + sculpted rear V-back (Lats, Traps, Spinal groove!)
    _drawShorts3D(canvas, hipMid, 14, 12, pal);
    _drawFrontalTorso3D(
      canvas,
      hipMid,
      shoulderL,
      shoulderR,
      pal,
      isBack: true,
    );

    canvas.drawCircle(
      shoulderL,
      7.2,
      Paint()..shader = pal.circleShader(shoulderL, 7.2, 'shoulders'),
    );
    canvas.drawCircle(
      shoulderR,
      7.6,
      Paint()..shader = pal.circleShader(shoulderR, 7.6, 'shoulders'),
    );
    _drawHead3D(canvas, shoulderMid, head, pal, isBack: true);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 3. 3/4 BENCH-BRACED DUMBBELL ROW (Matching Dumbbell Row Reference!)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintIsometricBenchRow(Canvas canvas, _EcorchePalette pal) {
    final rep = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
    const benchL = Offset(66, 134);
    const benchR = Offset(188, 120);
    _drawAluminumPost(
      canvas,
      const Offset(76, 136),
      const Offset(76, 170),
      5.0,
      pal,
    );
    _drawAluminumPost(
      canvas,
      const Offset(176, 124),
      const Offset(176, 166),
      5.0,
      pal,
    );
    _drawBenchPad3D(canvas, benchL, benchR, 14, pal);

    const hip = Offset(154, 100);
    const sh = Offset(104, 88);
    const head = Offset(86, 78);

    // Support arm & bench knee
    _drawBellyLimb(
      canvas,
      sh.translate(-4, 2),
      const Offset(96, 108),
      5.4,
      5.6,
      4.0,
      pal.shaderFor('shoulders'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      const Offset(96, 108),
      const Offset(92, 129),
      4.0,
      4.2,
      2.8,
      pal.shaderFor('forearms'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      hip.translate(-4, 4),
      const Offset(140, 122),
      7.8,
      8.2,
      5.6,
      pal.shaderFor('quadriceps'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      const Offset(140, 122),
      const Offset(164, 132),
      5.2,
      5.4,
      3.0,
      pal.shaderFor('calves'),
      pal,
    );

    // Planted tripod leg
    _drawBellyLimb(
      canvas,
      hip.translate(6, 4),
      const Offset(170, 138),
      8.6,
      9.2,
      6.2,
      pal.shaderFor('hamstrings'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      const Offset(170, 138),
      const Offset(180, 172),
      6.0,
      6.4,
      3.4,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, const Offset(180, 172), leftDir: false, pal: pal);

    _drawShorts3D(canvas, hip, 12, 10, pal);
    _drawSideTorso3D(canvas, hip, sh, 1.38, pal, emphasizeBack: true);
    _drawHead3D(canvas, sh, head, pal);

    final elb = Offset.lerp(
      const Offset(112, 114),
      const Offset(128, 70),
      rep,
    )!;
    final wrist = Offset(elb.dx - 4, elb.dy + 26);

    _drawPerspectiveDumbbell(canvas, wrist, 1.0, pal);
    _drawBellyLimb(
      canvas,
      sh,
      elb,
      6.6,
      7.0,
      4.8,
      pal.shaderForAny(['biceps', 'back']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elb,
      wrist,
      4.6,
      4.8,
      3.2,
      pal.shaderFor('forearms'),
      pal,
    );
    canvas.drawCircle(
      sh,
      7.6,
      Paint()..shader = pal.circleShader(sh, 7.6, 'shoulders'),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 4. GENERAL SAGITTAL PROFILE (Squat, Deadlift, Row, Pushdown, Skullcrusher)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintSideScene(Canvas canvas, KinematicPose pose, _EcorchePalette pal) {
    const double torsoLen = 44;
    const double upperArmLen = 25;
    const double forearmLen = 23;
    const double thighLen = 33;
    const double shinLen = 33;

    // Constant basePelvisY removes vertical pop discontinuities across 74 deg.
    final basePelvisY = spec.apparatus == ApparatusType.pullUpRig
        ? 120.0
        : 108.0;
    var hip = Offset(128.0 + pose.pelvisDx, basePelvisY + pose.pelvisDy);

    final isCycling = spec.apparatus == ApparatusType.bike;
    final isWalking =
        spec.motionKey == 'walking' ||
        spec.motionKey == 'incline_treadmill_walk' ||
        spec.motionKey == 'dumbbell_farmer_walk';
    final isRunning =
        spec.motionKey == 'jogging' ||
        spec.motionKey == 'treadmill_run' ||
        spec.motionKey == 'outdoor_run';
    final isStair = spec.motionKey == 'stair_climber';
    final isElliptical = spec.motionKey == 'elliptical_trainer';

    // 2-link geometric Knee IK solver (anatomical forward knee bend in +X side view).
    (Offset, Offset) solveLegIk(Offset hipPt, Offset targetAnkle) {
      final d = targetAnkle - hipPt;
      final dist = d.distance.clamp(14.0, thighLen + shinLen - 0.5);
      final baseAngle = math.atan2(d.dy, d.dx);
      final cosA =
          ((thighLen * thighLen + dist * dist - shinLen * shinLen) /
                  (2.0 * thighLen * dist))
              .clamp(-1.0, 1.0);
      final bend = math.acos(cosA);
      // Forward knee flexes counter-clockwise towards +X (negative angle offset).
      final kneeAngle = baseAngle - bend;
      final knee = Offset(
        hipPt.dx + math.cos(kneeAngle) * thighLen,
        hipPt.dy + math.sin(kneeAngle) * thighLen,
      );
      return (knee, targetAnkle);
    }

    Offset limbDown(Offset start, double len, double degFromDown) {
      final rad = degFromDown * math.pi / 180.0;
      return Offset(
        start.dx + math.sin(rad) * len,
        start.dy + math.cos(rad) * len,
      );
    }

    final theta = progress * math.pi * 2.0;
    if (isWalking || isRunning) {
      final bounce = isRunning
          ? (1.0 - math.cos(theta * 2.0)) * 2.5
          : (1.0 - math.cos(theta * 2.0)) * 0.8;
      hip = hip.translate(0, -bounce);
    } else if (isStair) {
      final climbPulse = (1.0 - math.cos(theta * 2.0)) * 4.5;
      hip = hip.translate(0, -climbPulse);
    }

    final torsoRad = pose.torsoTiltDeg * math.pi / 180.0;
    final shoulder = Offset(
      hip.dx + math.sin(torsoRad) * torsoLen,
      hip.dy - math.cos(torsoRad) * torsoLen,
    );
    final head = Offset(
      shoulder.dx + math.sin(torsoRad) * 15.5,
      shoulder.dy - math.cos(torsoRad) * 15.5,
    );

    late final Offset kneeFront;
    late final Offset ankleFront;
    late final Offset kneeBack;
    late final Offset ankleBack;

    if (isCycling) {
      const crankCenter = Offset(144, 150);
      const crankR = 12.5;
      final legF = solveLegIk(
        hip,
        Offset(
          crankCenter.dx + math.cos(theta) * crankR,
          crankCenter.dy + math.sin(theta) * crankR,
        ),
      );
      final legB = solveLegIk(
        hip,
        Offset(
          crankCenter.dx + math.cos(theta + math.pi) * crankR,
          crankCenter.dy + math.sin(theta + math.pi) * crankR,
        ),
      );
      kneeFront = legF.$1;
      ankleFront = legF.$2;
      kneeBack = legB.$1;
      ankleBack = legB.$2;
    } else if (isWalking || isRunning) {
      final strideX = isRunning ? 24.0 : 15.0;
      final swingLift = isRunning ? 19.0 : 6.5;
      const beltY = floorY - 5.0;
      Offset gaitFoot(double a) {
        final x = 126.0 + math.cos(a) * strideX;
        final lift = math.max(0.0, math.sin(a)) * swingLift;
        final inclineDy = spec.motionKey == 'incline_treadmill_walk'
            ? -(x - 126.0) * 0.16
            : 0.0;
        return Offset(x, beltY - lift + inclineDy);
      }

      final legF = solveLegIk(hip, gaitFoot(theta));
      final legB = solveLegIk(hip, gaitFoot(theta + math.pi));
      kneeFront = legF.$1;
      ankleFront = legF.$2;
      kneeBack = legB.$1;
      ankleBack = legB.$2;
    } else if (isStair) {
      Offset stairFoot(double a) {
        final stepProgress = 0.5 - 0.5 * math.cos(a);
        final lift = math.max(0.0, math.sin(a)) * 9.0;
        return Offset(
          124.0 + stepProgress * 22.0,
          164.0 - stepProgress * 24.0 - lift,
        );
      }

      final legF = solveLegIk(hip, stairFoot(theta));
      final legB = solveLegIk(hip, stairFoot(theta + math.pi));
      kneeFront = legF.$1;
      ankleFront = legF.$2;
      kneeBack = legB.$1;
      ankleBack = legB.$2;
    } else if (isElliptical) {
      const center = Offset(132, 154);
      final legF = solveLegIk(
        hip,
        Offset(
          center.dx + math.cos(theta) * 18.0,
          center.dy + math.sin(theta) * 9.0,
        ),
      );
      final legB = solveLegIk(
        hip,
        Offset(
          center.dx + math.cos(theta + math.pi) * 18.0,
          center.dy + math.sin(theta + math.pi) * 9.0,
        ),
      );
      kneeFront = legF.$1;
      ankleFront = legF.$2;
      kneeBack = legB.$1;
      ankleBack = legB.$2;
    } else {
      kneeFront = limbDown(hip, thighLen, pose.thighAngleDeg);
      ankleFront = limbDown(kneeFront, shinLen, pose.shinAngleDeg);

      final hasSplit = pose.secondaryLegSplit > 0.1;
      kneeBack = hasSplit
          ? limbDown(hip, thighLen, pose.secondaryThighDeg)
          : kneeFront.translate(-5, -2);
      ankleBack = hasSplit
          ? limbDown(kneeBack, shinLen, pose.secondaryShinDeg)
          : ankleFront.translate(-5, -2);
    }

    late final Offset elbowL;
    late final Offset wristL;
    late final Offset elbowR;
    late final Offset wristR;

    if (isWalking || isRunning) {
      final amp = isRunning ? 38.0 : 18.0;
      final foreBend = isRunning ? 88.0 : 20.0;
      // Arm opposes same-side leg: near arm (R) matches front leg's opposite phase.
      final armAngleL = math.cos(theta) * amp;
      final armAngleR = -math.cos(theta) * amp;
      elbowL = limbDown(shoulder, upperArmLen, armAngleL);
      wristL = limbDown(elbowL, forearmLen, armAngleL + foreBend);
      elbowR = limbDown(shoulder, upperArmLen, armAngleR);
      wristR = limbDown(elbowR, forearmLen, armAngleR + foreBend);
    } else if (isCycling) {
      final handlebar = Offset(
        spec.motionKey == 'outdoor_cycling' ? 174.0 : 168.0,
        92.0,
      );
      elbowR = Offset.lerp(shoulder, handlebar, 0.52)!.translate(-4, 6);
      wristR = handlebar;
      elbowL = elbowR.translate(-3, -2);
      wristL = handlebar.translate(-3, -2);
    } else if (isElliptical) {
      final handleL = Offset(164.0 + math.cos(theta) * 12.0, 74.0);
      final handleR = Offset(164.0 - math.cos(theta) * 12.0, 74.0);
      elbowL = Offset.lerp(shoulder, handleL, 0.5)!.translate(-3, 8);
      wristL = handleL;
      elbowR = Offset.lerp(shoulder, handleR, 0.5)!.translate(-3, 8);
      wristR = handleR;
    } else {
      elbowL = limbDown(shoulder, upperArmLen, pose.upperArmLDeg);
      wristL = limbDown(elbowL, forearmLen, pose.forearmLDeg);
      elbowR = limbDown(shoulder, upperArmLen, pose.upperArmRDeg);
      wristR = limbDown(elbowR, forearmLen, pose.forearmRDeg);
    }

    _paintSideApparatus(
      canvas,
      pal,
      hip,
      shoulder,
      kneeFront,
      ankleFront,
      ankleBack,
      wristL,
      wristR,
      pose,
    );

    // Far leg + Far arm (depth-shaded behind torso)
    _drawBellyLimb(
      canvas,
      hip,
      kneeBack,
      7.6,
      8.2,
      5.4,
      pal.shaderForAny(['quadriceps', 'hamstrings']),
      pal,
      isFar: true,
    );
    _drawBellyLimb(
      canvas,
      kneeBack,
      ankleBack,
      5.2,
      5.6,
      3.2,
      pal.shaderFor('calves'),
      pal,
      isFar: true,
    );
    _drawStudioFoot(canvas, ankleBack, leftDir: false, pal: pal);

    _drawBellyLimb(
      canvas,
      shoulder,
      elbowL,
      5.6,
      6.0,
      4.2,
      pal.shaderForAny(['biceps', 'triceps']),
      pal,
      isFar: true,
    );
    _drawBellyLimb(
      canvas,
      elbowL,
      wristL,
      4.2,
      4.4,
      2.8,
      pal.shaderFor('forearms'),
      pal,
      isFar: true,
    );

    _drawShorts3D(canvas, hip, 12, 10, pal);
    _drawSideTorso3D(canvas, hip, shoulder, torsoRad, pal);

    // Near leg
    _drawBellyLimb(
      canvas,
      hip,
      kneeFront,
      8.6,
      9.4,
      5.8,
      pal.shaderForAny(['quadriceps', 'hamstrings', 'glutes']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeFront,
      ankleFront,
      5.6,
      6.2,
      3.4,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleFront, leftDir: false, pal: pal);

    _drawHead3D(canvas, shoulder, head, pal);

    // Near arm + Deltoid cap
    _drawBellyLimb(
      canvas,
      shoulder,
      elbowR,
      6.4,
      6.8,
      4.6,
      pal.shaderForAny(['biceps', 'triceps']),
      pal,
    );
    _drawBellyLimb(
      canvas,
      elbowR,
      wristR,
      4.6,
      4.8,
      3.0,
      pal.shaderFor('forearms'),
      pal,
    );
    _drawDeltoidCap(canvas, shoulder, 7.6, pal);

    _paintSideImplement(canvas, pal, wristL, wristR, hip);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 5. FRONT / REAR 3D ANATOMICAL VIEW (Curls, Overhead Press, Lat Pulldown)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintFrontalScene(
    Canvas canvas,
    KinematicPose pose,
    _EcorchePalette pal, {
    required bool isBack,
  }) {
    const double cx = 130.0;
    final seatedSquish = pose.squatDepth * 14.0;
    final shrugLift = spec.motionKey.contains('shrug')
        ? (0.5 - 0.5 * math.cos(progress * math.pi * 2.0)) * 7.5
        : 0.0;
    final hip = Offset(
      cx + pose.pelvisDx,
      102.0 + pose.pelvisDy + seatedSquish,
    );

    final tiltRad = pose.torsoTiltDeg * math.pi / 180.0;
    final torsoLen = 44.0 * (1.0 - pose.torsoForeshorten * 0.45);
    final shoulderMid = Offset(
      hip.dx + math.sin(tiltRad) * torsoLen,
      hip.dy - math.cos(tiltRad) * torsoLen - shrugLift,
    );
    final head = Offset(
      shoulderMid.dx + math.sin(tiltRad) * 16,
      shoulderMid.dy - math.cos(tiltRad) * 16 + shrugLift * 0.85,
    );

    const shoulderHalfW = 19.0;
    final shoulderL = shoulderMid.translate(
      -shoulderHalfW * math.cos(tiltRad),
      -shoulderHalfW * math.sin(tiltRad),
    );
    final shoulderR = shoulderMid.translate(
      shoulderHalfW * math.cos(tiltRad),
      shoulderHalfW * math.sin(tiltRad),
    );

    final footHalfW = 11.5 * pose.stanceSpread;
    final kneeOut = 15.0 * pose.stanceSpread * (0.45 + pose.squatDepth);
    final squatKneeDrop = 32.0 * (1.0 - pose.squatDepth * 0.42);
    final footY = math.min(floorY, hip.dy + 66.0 - pose.squatDepth * 20.0);

    final hipL = hip.translate(-9.5, 0);
    final hipR = hip.translate(9.5, 0);
    final kneeL = Offset(hip.dx - kneeOut, hip.dy + squatKneeDrop);
    final kneeR = Offset(hip.dx + kneeOut, hip.dy + squatKneeDrop);
    final ankleL = Offset(cx + pose.pelvisDx * 0.4 - footHalfW, footY);
    final ankleR = Offset(cx + pose.pelvisDx * 0.4 + footHalfW, footY);

    (Offset, Offset) computeFrontalArm(
      Offset sh, {
      required bool isLeft,
      required double abdDeg,
      required double flex,
      required double adduct,
    }) {
      final dir = isLeft ? -1.0 : 1.0;
      final rad = abdDeg * math.pi / 180.0;
      final upperLen = 25.0 * (1.0 - 0.30 * adduct.clamp(0.0, 1.0));
      const foreLen = 23.0;
      final elbow = Offset(
        sh.dx + dir * math.sin(rad) * upperLen * (1.0 - adduct * 0.45),
        sh.dy + math.cos(rad) * upperLen,
      );
      if (spec.motionKey == 'upright_row_dumbbell') {
        // Upright row: high flared elbows with forearms angled inward/down toward collarbones.
        final rowAngle = rad * (1.0 - flex) + (-0.52) * flex;
        final wrist = Offset(
          elbow.dx + dir * math.sin(rowAngle) * foreLen * 0.9,
          elbow.dy + math.cos(rowAngle) * foreLen * 0.9,
        );
        return (elbow, wrist);
      }
      final curledForeAngle = spec.apparatus == ApparatusType.latMachine
          ? (math.pi * 0.98)
          : (rad * 0.25 + math.pi * 0.92 * flex);
      final angle = rad * (1 - flex) + curledForeAngle * flex;
      final wrist = Offset(
        elbow.dx +
            dir * math.sin(angle) * foreLen * (1 - adduct * 0.5) -
            dir * adduct * 14.0,
        elbow.dy + math.cos(angle) * foreLen,
      );
      return (elbow, wrist);
    }

    final armL = computeFrontalArm(
      shoulderL,
      isLeft: true,
      abdDeg: pose.upperArmLDeg,
      flex: pose.elbowFlexL,
      adduct: pose.adductL,
    );
    final armR = computeFrontalArm(
      shoulderR,
      isLeft: false,
      abdDeg: pose.upperArmRDeg,
      flex: pose.elbowFlexR,
      adduct: pose.adductR,
    );

    _paintFrontalApparatus(canvas, pal, hip, armL.$2, armR.$2);

    final legMuscle = isBack ? ['hamstrings', 'glutes'] : ['quadriceps'];
    _drawBellyLimb(
      canvas,
      hipL,
      kneeL,
      8.6,
      9.4,
      5.6,
      pal.shaderForAny(legMuscle),
      pal,
    );
    _drawBellyLimb(
      canvas,
      hipR,
      kneeR,
      8.6,
      9.4,
      5.6,
      pal.shaderForAny(legMuscle),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeL,
      ankleL,
      5.6,
      6.2,
      3.2,
      pal.shaderFor('calves'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      kneeR,
      ankleR,
      5.6,
      6.2,
      3.2,
      pal.shaderFor('calves'),
      pal,
    );
    _drawStudioFoot(canvas, ankleL, leftDir: true, pal: pal);
    _drawStudioFoot(canvas, ankleR, leftDir: false, pal: pal);

    _drawShorts3D(canvas, hip, 15, 12, pal);
    _drawFrontalTorso3D(canvas, hip, shoulderL, shoulderR, pal, isBack: isBack);
    _drawHead3D(canvas, shoulderMid, head, pal, isBack: isBack);

    final armMuscle = isBack ? ['triceps', 'biceps'] : ['biceps', 'triceps'];
    _drawBellyLimb(
      canvas,
      shoulderL,
      armL.$1,
      6.0,
      6.4,
      4.4,
      pal.shaderForAny(armMuscle),
      pal,
    );
    _drawBellyLimb(
      canvas,
      armL.$1,
      armL.$2,
      4.4,
      4.6,
      2.9,
      pal.shaderFor('forearms'),
      pal,
    );
    _drawBellyLimb(
      canvas,
      shoulderR,
      armR.$1,
      6.0,
      6.4,
      4.4,
      pal.shaderForAny(armMuscle),
      pal,
    );
    _drawBellyLimb(
      canvas,
      armR.$1,
      armR.$2,
      4.4,
      4.6,
      2.9,
      pal.shaderFor('forearms'),
      pal,
    );

    _drawDeltoidCap(canvas, shoulderL, 7.4, pal);
    _drawDeltoidCap(canvas, shoulderR, 7.4, pal);

    _paintFrontalImplement(canvas, pal, armL.$2, armR.$2);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 3D ÉCORCHÉ SCULPTING HELPERS
  // ───────────────────────────────────────────────────────────────────────────
  void _drawBellyLimb(
    Canvas canvas,
    Offset p1,
    Offset p2,
    double r1,
    double rMid,
    double r2,
    List<Color> colors,
    _EcorchePalette pal, {
    bool isFar = false,
  }) {
    final diff = p2 - p1;
    final len = diff.distance;
    if (len < 1.0) return;

    final dir = diff / len;
    final perp = Offset(-dir.dy, dir.dx);
    final mid = Offset.lerp(p1, p2, 0.42)!;

    final path = Path()
      ..moveTo(p1.dx + perp.dx * r1, p1.dy + perp.dy * r1)
      ..quadraticBezierTo(
        mid.dx + perp.dx * rMid,
        mid.dy + perp.dy * rMid,
        p2.dx + perp.dx * r2,
        p2.dy + perp.dy * r2,
      )
      ..arcToPoint(
        Offset(p2.dx - perp.dx * r2, p2.dy - perp.dy * r2),
        radius: Radius.circular(r2),
      )
      ..quadraticBezierTo(
        mid.dx - perp.dx * rMid,
        mid.dy - perp.dy * rMid,
        p1.dx - perp.dx * r1,
        p1.dy - perp.dy * r1,
      )
      ..arcToPoint(
        Offset(p1.dx + perp.dx * r1, p1.dy + perp.dy * r1),
        radius: Radius.circular(r1),
      )
      ..close();

    final effectiveColors = isFar
        ? colors
              .map((c) => Color.lerp(c, const Color(0xFF334155), 0.22)!)
              .toList()
        : colors;

    final shader = LinearGradient(
      begin: Alignment(-perp.dx, -perp.dy),
      end: Alignment(perp.dx, perp.dy),
      colors: effectiveColors,
    ).createShader(path.getBounds());

    if (!compact && !isFar) {
      canvas.drawPath(
        path.shift(const Offset(1.0, 1.4)),
        Paint()
          ..color = const Color(0x180F172A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
      );
    }

    canvas.drawPath(path, Paint()..shader = shader);

    if (!compact && rMid >= 4.0) {
      // Sculpted longitudinal muscle fiber striations & studio specular rim
      final rimPaint = Paint()
        ..color = Colors.white.withValues(alpha: isFar ? 0.14 : 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round;
      final s1 = p1 + dir * (len * 0.18) + perp * (r1 * 0.42);
      final sm = mid + perp * (rMid * 0.44);
      final s2 = p1 + dir * (len * 0.80) + perp * (r2 * 0.42);
      canvas.drawPath(
        Path()
          ..moveTo(s1.dx, s1.dy)
          ..quadraticBezierTo(sm.dx, sm.dy, s2.dx, s2.dy),
        rimPaint,
      );

      final striationPaint = Paint()
        ..color = const Color(0x280F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..strokeCap = StrokeCap.round;
      for (final offsetRatio in [-0.22, 0.12]) {
        final f1 = p1 + dir * (len * 0.20) + perp * (r1 * offsetRatio);
        final fm = mid + perp * (rMid * offsetRatio * 1.15);
        final f2 = p1 + dir * (len * 0.78) + perp * (r2 * offsetRatio);
        canvas.drawPath(
          Path()
            ..moveTo(f1.dx, f1.dy)
            ..quadraticBezierTo(fm.dx, fm.dy, f2.dx, f2.dy),
          striationPaint,
        );
      }
    }

    canvas.drawPath(path, pal.outline);
  }

  void _drawFrontalTorso3D(
    Canvas canvas,
    Offset hip,
    Offset shoulderL,
    Offset shoulderR,
    _EcorchePalette pal, {
    required bool isBack,
  }) {
    final shoulderMid = Offset.lerp(shoulderL, shoulderR, 0.5)!;
    final mid = Offset.lerp(shoulderMid, hip, 0.52)!;
    final waistL = mid.translate(-11.5, 0);
    final waistR = mid.translate(11.5, 0);
    final hipL = hip.translate(-11, -2);
    final hipR = hip.translate(11, -2);

    // Sculpted upper-trapezius collar slope rising gently into the neck
    final trapPath = Path()
      ..moveTo(shoulderL.dx + 4, shoulderL.dy + 1)
      ..lineTo(shoulderMid.dx - 4.5, shoulderMid.dy - 6)
      ..lineTo(shoulderMid.dx + 4.5, shoulderMid.dy - 6)
      ..lineTo(shoulderR.dx - 4, shoulderR.dy + 1)
      ..close();
    canvas.drawPath(
      trapPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pal.shaderFor('back'),
        ).createShader(trapPath.getBounds()),
    );
    canvas.drawPath(trapPath, pal.outline);

    if (isBack) {
      final path = Path()
        ..moveTo(shoulderL.dx - 2, shoulderL.dy)
        ..lineTo(shoulderR.dx + 2, shoulderR.dy)
        ..quadraticBezierTo(waistR.dx + 7, waistR.dy - 6, hipR.dx, hipR.dy)
        ..lineTo(hipL.dx, hipL.dy)
        ..quadraticBezierTo(
          waistL.dx - 7,
          waistL.dy - 6,
          shoulderL.dx - 2,
          shoulderL.dy,
        )
        ..close();

      final backColors = pal.shaderFor('back');
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: backColors,
          ).createShader(path.getBounds()),
      );
      canvas.drawPath(path, pal.outline);

      // Spine furrow, trapezius diamond, & lat V-taper striations
      canvas.drawLine(
        shoulderMid.translate(0, -4),
        hip.translate(0, -4),
        pal.groove,
      );
      for (final side in [-1.0, 1.0]) {
        final sx = shoulderMid.dx + side * 7.5;
        final wx = mid.dx + side * 7.0;
        canvas.drawLine(
          Offset(sx, shoulderMid.dy + 4),
          Offset(shoulderMid.dx + side * 2.0, mid.dy - 2),
          pal.groove,
        );
        canvas.drawPath(
          Path()
            ..moveTo(sx + side * 4.5, shoulderMid.dy + 9)
            ..quadraticBezierTo(
              wx + side * 4.0,
              mid.dy - 2,
              hip.dx + side * 4.5,
              hip.dy - 6,
            ),
          pal.groove,
        );
      }
    } else {
      // Lower abs & oblique base
      final corePath = Path()
        ..moveTo(waistL.dx - 1.5, waistL.dy - 4)
        ..lineTo(waistR.dx + 1.5, waistR.dy - 4)
        ..quadraticBezierTo(
          hipR.dx + 1,
          (waistR.dy + hipR.dy) / 2,
          hipR.dx,
          hipR.dy,
        )
        ..lineTo(hipL.dx, hipL.dy)
        ..quadraticBezierTo(
          hipL.dx - 1,
          (waistL.dy + hipL.dy) / 2,
          waistL.dx - 1.5,
          waistL.dy - 4,
        )
        ..close();
      canvas.drawPath(
        corePath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: pal.shaderFor('core'),
          ).createShader(corePath.getBounds()),
      );
      canvas.drawPath(corePath, pal.outline);

      // Linea alba, 6-pack abs relief, & external oblique V-cuts
      final abLinePaint = pal.groove;
      canvas.drawLine(mid.translate(0, -2), hip.translate(0, -3), abLinePaint);
      canvas.drawLine(
        mid.translate(-6.5, 4),
        mid.translate(6.5, 4),
        abLinePaint,
      );
      canvas.drawLine(
        mid.translate(-6.5, 10.5),
        mid.translate(6.5, 10.5),
        abLinePaint,
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(mid.dx + side * 10.5, mid.dy + 2),
          Offset(hip.dx + side * 6.5, hip.dy - 3),
          abLinePaint,
        );
      }

      // Sculpted pectoral fan lobes with curved lower sweep
      final chestPath = Path()
        ..moveTo(shoulderL.dx, shoulderL.dy)
        ..quadraticBezierTo(
          shoulderMid.dx,
          shoulderMid.dy + 2,
          shoulderR.dx,
          shoulderR.dy,
        )
        ..quadraticBezierTo(
          waistR.dx + 1.5,
          waistR.dy - 2,
          mid.dx + 1.2,
          mid.dy + 1,
        )
        ..lineTo(mid.dx - 1.2, mid.dy + 1)
        ..quadraticBezierTo(
          waistL.dx - 1.5,
          waistL.dy - 2,
          shoulderL.dx,
          shoulderL.dy,
        )
        ..close();
      canvas.drawPath(
        chestPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pal.shaderFor('chest'),
          ).createShader(chestPath.getBounds()),
      );
      canvas.drawPath(chestPath, pal.outline);
      canvas.drawLine(
        shoulderMid.translate(0, 2),
        mid.translate(0, 0),
        pal.groove,
      );
    }
  }

  void _drawIsometricSupineTorso(
    Canvas canvas,
    Offset pelvis,
    Offset shoulderCenter,
    _EcorchePalette pal,
  ) {
    final torsoPath = Path()
      ..moveTo(pelvis.dx - 8.5, pelvis.dy - 5)
      ..quadraticBezierTo(
        (pelvis.dx + shoulderCenter.dx) / 2 - 12,
        (pelvis.dy + shoulderCenter.dy) / 2 - 7,
        shoulderCenter.dx - 16.5,
        shoulderCenter.dy - 8,
      )
      ..lineTo(shoulderCenter.dx + 16.5, shoulderCenter.dy + 8)
      ..quadraticBezierTo(
        (pelvis.dx + shoulderCenter.dx) / 2 + 12,
        (pelvis.dy + shoulderCenter.dy) / 2 + 7,
        pelvis.dx + 9.5,
        pelvis.dy + 6,
      )
      ..close();
    canvas.drawPath(
      torsoPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pal.shaderFor('core'),
        ).createShader(torsoPath.getBounds()),
    );
    canvas.drawPath(torsoPath, pal.outline);

    // Rectus abdominis segmentation along torso midline
    for (final t in [0.50, 0.68, 0.84]) {
      final seg = Offset.lerp(shoulderCenter, pelvis, t)!;
      canvas.drawLine(
        seg.translate(-5.5, -2.5),
        seg.translate(5.5, 2.5),
        pal.groove,
      );
    }

    // Sculpted Left & Right Pectoral Lobes overlapping ribcage
    final pecCenter = Offset.lerp(shoulderCenter, pelvis, 0.27)!;
    for (final dx in [-9.0, 9.0]) {
      final pecRect = Rect.fromCenter(
        center: pecCenter.translate(dx, dx * 0.35),
        width: 17.5,
        height: 12.5,
      );
      canvas.drawOval(
        pecRect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.25, -0.3),
            colors: pal.shaderFor('chest'),
          ).createShader(pecRect),
      );
      canvas.drawOval(pecRect, pal.outline);
      if (!compact) {
        canvas.drawLine(
          pecRect.center.translate(-4, -1),
          pecRect.center.translate(4, 1.5),
          pal.groove,
        );
      }
    }
  }

  void _drawSideTorso3D(
    Canvas canvas,
    Offset hip,
    Offset shoulder,
    double torsoRad,
    _EcorchePalette pal, {
    bool emphasizeBack = false,
  }) {
    final perpX = math.cos(torsoRad);
    final perpY = math.sin(torsoRad);
    final backTop = Offset(
      shoulder.dx - perpX * 8.5,
      shoulder.dy - perpY * 8.5,
    );
    final frontTop = Offset(
      shoulder.dx + perpX * 10.2,
      shoulder.dy + perpY * 10.2,
    );
    final backMid =
        Offset.lerp(shoulder, hip, 0.50)! - Offset(perpX * 6.5, perpY * 6.5);
    final frontWaist =
        Offset.lerp(shoulder, hip, 0.65)! + Offset(perpX * 7.2, perpY * 7.2);
    final backHip = Offset(hip.dx - perpX * 7.2, hip.dy - perpY * 7.2);
    final frontHip = Offset(hip.dx + perpX * 7.5, hip.dy + perpY * 7.5);

    final backPath = Path()
      ..moveTo(backTop.dx, backTop.dy)
      ..lineTo(shoulder.dx, shoulder.dy)
      ..lineTo(hip.dx, hip.dy)
      ..lineTo(backHip.dx, backHip.dy)
      ..quadraticBezierTo(backMid.dx, backMid.dy, backTop.dx, backTop.dy)
      ..close();
    canvas.drawPath(
      backPath,
      Paint()
        ..shader = LinearGradient(colors: pal.shaderFor('back'))
            .createShader(backPath.getBounds()),
    );

    final frontMid = Offset.lerp(shoulder, hip, 0.45)!;
    final frontChestCtrl =
        Offset.lerp(shoulder, hip, 0.25)! + Offset(perpX * 11.4, perpY * 11.4);
    final frontPath = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..lineTo(frontTop.dx, frontTop.dy)
      ..quadraticBezierTo(
        frontChestCtrl.dx,
        frontChestCtrl.dy,
        frontWaist.dx,
        frontWaist.dy,
      )
      ..lineTo(frontHip.dx, frontHip.dy)
      ..lineTo(hip.dx, hip.dy)
      ..close();
    canvas.drawPath(
      frontPath,
      Paint()
        ..shader = LinearGradient(
          colors: emphasizeBack ? pal.neutralColors : pal.shaderFor('chest'),
        ).createShader(frontPath.getBounds()),
    );

    final outer = Path()
      ..moveTo(backTop.dx, backTop.dy)
      ..lineTo(frontTop.dx, frontTop.dy)
      ..quadraticBezierTo(
        frontChestCtrl.dx,
        frontChestCtrl.dy,
        frontWaist.dx,
        frontWaist.dy,
      )
      ..lineTo(frontHip.dx, frontHip.dy)
      ..lineTo(backHip.dx, backHip.dy)
      ..quadraticBezierTo(backMid.dx, backMid.dy, backTop.dx, backTop.dy)
      ..close();
    canvas.drawPath(outer, pal.outline);
    canvas.drawLine(
      frontMid,
      Offset.lerp(frontTop, frontHip, 0.45)!,
      pal.groove,
    );
  }

  void _drawShorts3D(
    Canvas canvas,
    Offset hip,
    double halfW,
    double halfH,
    _EcorchePalette pal,
  ) {
    final top = hip.dy - 6.0;
    final bot = hip.dy + halfH;
    final shortsPath = Path()
      ..moveTo(hip.dx - halfW * 0.92, top)
      ..lineTo(hip.dx + halfW * 0.92, top)
      ..quadraticBezierTo(hip.dx + halfW, (top + bot) / 2, hip.dx + halfW, bot)
      ..lineTo(hip.dx + 1.5, bot)
      ..lineTo(hip.dx, bot - 3.5)
      ..lineTo(hip.dx - 1.5, bot)
      ..lineTo(hip.dx - halfW, bot)
      ..quadraticBezierTo(
        hip.dx - halfW,
        (top + bot) / 2,
        hip.dx - halfW * 0.92,
        top,
      )
      ..close();
    canvas.drawPath(
      shortsPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(shortsPath.getBounds()),
    );
    // Waistband highlight strip
    canvas.drawLine(
      Offset(hip.dx - halfW * 0.88, top + 2.5),
      Offset(hip.dx + halfW * 0.88, top + 2.5),
      Paint()
        ..color = const Color(0x44CBD5E1)
        ..strokeWidth = 1.4,
    );
    canvas.drawPath(shortsPath, pal.outline);
  }

  void _drawDeltoidCap(
    Canvas canvas,
    Offset shoulder,
    double radius,
    _EcorchePalette pal,
  ) {
    canvas.drawCircle(
      shoulder,
      radius,
      Paint()..shader = pal.circleShader(shoulder, radius, 'shoulders'),
    );
    canvas.drawCircle(shoulder, radius, pal.outline);
    if (!compact) {
      canvas.drawArc(
        Rect.fromCircle(center: shoulder, radius: radius * 0.64),
        math.pi * 1.1,
        math.pi * 0.75,
        false,
        Paint()
          ..color = const Color(0x40FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawHead3D(
    Canvas canvas,
    Offset neckStart,
    Offset headCenter,
    _EcorchePalette pal, {
    bool isBack = false,
  }) {
    canvas.drawLine(neckStart, headCenter, pal.neckStroke);
    final neckMid = Offset.lerp(neckStart, headCenter, 0.45)!;
    if (!compact) {
      canvas.drawLine(
        neckStart.translate(-2.2, 0),
        neckMid.translate(-1.0, -1),
        pal.groove,
      );
      canvas.drawLine(
        neckStart.translate(2.2, 0),
        neckMid.translate(1.0, -1),
        pal.groove,
      );
    }

    // Sculpted anatomical cranium + tapered jaw contour
    final headPath = Path()
      ..moveTo(headCenter.dx, headCenter.dy - 9.4)
      ..cubicTo(
        headCenter.dx + 8.6,
        headCenter.dy - 9.2,
        headCenter.dx + 8.8,
        headCenter.dy - 1.0,
        headCenter.dx + 6.2,
        headCenter.dy + 4.5,
      )
      ..quadraticBezierTo(
        headCenter.dx + 3.0,
        headCenter.dy + 9.2,
        headCenter.dx,
        headCenter.dy + 9.4,
      )
      ..quadraticBezierTo(
        headCenter.dx - 3.0,
        headCenter.dy + 9.2,
        headCenter.dx - 6.2,
        headCenter.dy + 4.5,
      )
      ..cubicTo(
        headCenter.dx - 8.8,
        headCenter.dy - 1.0,
        headCenter.dx - 8.6,
        headCenter.dy - 9.2,
        headCenter.dx,
        headCenter.dy - 9.4,
      )
      ..close();

    canvas.drawPath(
      headPath,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.32, -0.34),
          colors: [Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF475569)],
        ).createShader(headPath.getBounds()),
    );
    canvas.drawPath(headPath, pal.outline);
    if (isBack) {
      canvas.drawArc(
        Rect.fromCircle(center: headCenter, radius: 8.6),
        math.pi * 0.94,
        math.pi * 1.12,
        false,
        Paint()
          ..color = const Color(0xFF475569)
          ..strokeWidth = 3.0
          ..style = PaintingStyle.stroke,
      );
    } else if (!compact) {
      // Subtle brow & cheekbone contour line
      canvas.drawLine(
        headCenter.translate(-3.8, -1.2),
        headCenter.translate(3.8, -1.2),
        pal.groove,
      );
    }
  }

  void _drawStudioFoot(
    Canvas canvas,
    Offset ankle, {
    required bool leftDir,
    required _EcorchePalette pal,
  }) {
    final footBot = math.min(floorY + 1, ankle.dy + 5.2);
    final dir = leftDir ? -1.0 : 1.0;
    final heelX = ankle.dx - dir * 4.0;
    final toeX = ankle.dx + dir * 11.5;
    final path = Path()
      ..moveTo(heelX, ankle.dy - 1.5)
      ..lineTo(ankle.dx + dir * 4.5, ankle.dy - 1.0)
      ..quadraticBezierTo(toeX + dir * 1.0, footBot - 2.2, toeX, footBot)
      ..lineTo(heelX, footBot)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCBD5E1), Color(0xFF64748B)],
        ).createShader(path.getBounds()),
    );
    canvas.drawPath(path, pal.outline);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // STUDIO EQUIPMENT & APPARATUS HELPERS
  // ───────────────────────────────────────────────────────────────────────────
  void _drawAluminumPost(
    Canvas canvas,
    Offset a,
    Offset b,
    double width,
    _EcorchePalette pal,
  ) {
    final bounds = Rect.fromPoints(a, b).inflate(width);
    canvas.drawLine(
      a,
      b,
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = width + 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      a,
      b,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFE2E8F0),
            Color(0xFF94A3B8),
            Color(0xFF64748B),
          ],
          stops: [0.0, 0.3, 0.72, 1.0],
        ).createShader(bounds)
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawBenchPad3D(
    Canvas canvas,
    Offset start,
    Offset end,
    double thickness,
    _EcorchePalette pal,
  ) {
    final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
    final length = (end - start).distance;
    canvas.save();
    canvas.translate(start.dx, start.dy);
    canvas.rotate(angle);
    final rect = RRect.fromLTRBR(
      0,
      -thickness / 2,
      length,
      thickness / 2,
      const Radius.circular(4),
    );
    // Undercarriage support rail
    canvas.drawLine(
      Offset(2, thickness * 0.42),
      Offset(math.max(2, length - 2), thickness * 0.42),
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = 2.2,
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF64748B), Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(rect.outerRect),
    );
    // Upholstery top sheen
    canvas.drawLine(
      Offset(3, -thickness * 0.30),
      Offset(math.max(3, length - 3), -thickness * 0.30),
      Paint()
        ..color = const Color(0x44FFFFFF)
        ..strokeWidth = 1.1,
    );
    canvas.drawRRect(rect, pal.outline);
    canvas.restore();
  }

  void _drawPerspectivePlate(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    _EcorchePalette pal,
  ) {
    final r = Rect.fromCenter(center: center, width: w, height: h);
    canvas.drawOval(
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFF64748B), Color(0xFF1E293B), Color(0xFF020617)],
        ).createShader(r),
    );
    canvas.drawOval(r, pal.outline);
    if (w >= 10 && h >= 10) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: w * 0.72, height: h * 0.72),
        Paint()
          ..color = const Color(0x38CBD5E1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
    }
    canvas.drawCircle(center, 2.8, Paint()..color = const Color(0xFFE2E8F0));
    canvas.drawCircle(center, 1.3, Paint()..color = const Color(0xFF475569));
  }

  void _drawPerspectiveDumbbell(
    Canvas canvas,
    Offset wrist,
    double scale,
    _EcorchePalette pal, {
    double rotationMix = 1.0,
  }) {
    final wMix = rotationMix.clamp(0.22, 1.0);
    canvas.drawLine(
      wrist.translate(-9 * scale * wMix, 0),
      wrist.translate(9 * scale * wMix, 0),
      pal.barChrome,
    );
    canvas.drawLine(
      wrist.translate(-3.5 * scale * wMix, -0.6),
      wrist.translate(3.5 * scale * wMix, -0.6),
      Paint()
        ..color = const Color(0x88E2E8F0)
        ..strokeWidth = 1.4 * scale,
    );
    _drawPerspectivePlate(
      canvas,
      wrist.translate(-8 * scale * wMix, 0),
      (7.2 + (1.0 - wMix) * 5.2) * scale,
      14.5 * scale,
      pal,
    );
    _drawPerspectivePlate(
      canvas,
      wrist.translate(8 * scale * wMix, 0),
      (7.2 + (1.0 - wMix) * 5.2) * scale,
      14.5 * scale,
      pal,
    );
  }

  void _paintSideApparatus(
    Canvas canvas,
    _EcorchePalette pal,
    Offset hip,
    Offset shoulder,
    Offset kneeFront,
    Offset ankleFront,
    Offset ankleBack,
    Offset wristL,
    Offset wristR,
    KinematicPose pose,
  ) {
    final wristMain = wristR;
    switch (spec.apparatus) {
      case ApparatusType.flatBench:
      case ApparatusType.inclineBench:
      case ApparatusType.declineBench:
        if (spec.motionKey.contains('bulgarian')) {
          final benchTop = (ankleBack.dy + 2.0).clamp(138.0, floorY - 12.0);
          final bx1 = ankleBack.dx - 16.0;
          final bx2 = ankleBack.dx + 14.0;
          _drawAluminumPost(
            canvas,
            Offset(bx1 + 4, benchTop + 4),
            Offset(bx1 + 4, floorY),
            4.2,
            pal,
          );
          _drawAluminumPost(
            canvas,
            Offset(bx2 - 4, benchTop + 4),
            Offset(bx2 - 4, floorY),
            4.2,
            pal,
          );
          _drawBenchPad3D(
            canvas,
            Offset(bx1, benchTop),
            Offset(bx2, benchTop),
            9,
            pal,
          );
        } else if (spec.motionKey.contains('bench_dip')) {
          final by = wristMain.dy;
          final bx1 = wristMain.dx - 24.0;
          final bx2 = wristMain.dx + 6.0;
          _drawAluminumPost(
            canvas,
            Offset(bx1 + 4, by + 4),
            Offset(bx1 + 4, floorY),
            4.5,
            pal,
          );
          _drawAluminumPost(
            canvas,
            Offset(bx2 - 4, by + 4),
            Offset(bx2 - 4, floorY),
            4.5,
            pal,
          );
          _drawBenchPad3D(canvas, Offset(bx1, by), Offset(bx2, by), 9, pal);
        } else if (spec.motionKey.contains('hip_thrust')) {
          final by = shoulder.dy + 6.0;
          _drawAluminumPost(
            canvas,
            Offset(shoulder.dx - 24, by + 4),
            Offset(shoulder.dx - 24, floorY),
            4.5,
            pal,
          );
          _drawAluminumPost(
            canvas,
            Offset(shoulder.dx, by + 4),
            Offset(shoulder.dx, floorY),
            4.5,
            pal,
          );
          _drawBenchPad3D(
            canvas,
            Offset(shoulder.dx - 28, by),
            Offset(shoulder.dx + 4, by),
            9,
            pal,
          );
        } else {
          _drawAluminumPost(
            canvas,
            shoulder.translate(-4, 8),
            Offset(shoulder.dx - 4, floorY),
            4.5,
            pal,
          );
          _drawAluminumPost(
            canvas,
            hip.translate(4, 8),
            Offset(hip.dx + 4, floorY),
            4.5,
            pal,
          );
          _drawBenchPad3D(
            canvas,
            shoulder.translate(-8, 7),
            hip.translate(8, 7),
            10,
            pal,
          );
        }
      case ApparatusType.uprightBench:
        _drawAluminumPost(
          canvas,
          hip.translate(0, 14),
          Offset(hip.dx, floorY),
          4.5,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          hip.translate(-10, 12),
          hip.translate(16, 12),
          9,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          shoulder.translate(-12, -2),
          hip.translate(-10, 6),
          8,
          pal,
        );
      case ApparatusType.preacherBench:
        _drawAluminumPost(
          canvas,
          hip.translate(0, 14),
          Offset(hip.dx, floorY),
          4.5,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          hip.translate(-14, 12),
          hip.translate(12, 12),
          9,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          hip.translate(18, -28),
          hip.translate(32, -8),
          9,
          pal,
        );
      case ApparatusType.hyperBench:
        _drawAluminumPost(
          canvas,
          const Offset(84, floorY),
          Offset(hip.dx, hip.dy + 6),
          4.5,
          pal,
        );
        _drawAluminumPost(
          canvas,
          const Offset(138, floorY),
          Offset(hip.dx + 4, hip.dy + 8),
          4.5,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          hip.translate(-8, 4),
          hip.translate(10, 6),
          9,
          pal,
        );
      case ApparatusType.dipStation:
        final barY = wristMain.dy.clamp(82.0, 126.0);
        final dipL = math.max(72.0, wristMain.dx - 24.0);
        final dipR = math.min(188.0, wristMain.dx + 28.0);
        _drawAluminumPost(
          canvas,
          Offset(dipL, barY),
          Offset(dipL, floorY),
          4.8,
          pal,
        );
        _drawAluminumPost(
          canvas,
          Offset(dipR, barY),
          Offset(dipR, floorY),
          4.8,
          pal,
        );
        canvas.drawLine(
          Offset(dipL - 6, barY),
          Offset(dipR + 6, barY),
          pal.barChrome,
        );
      case ApparatusType.squatRack:
      case ApparatusType.smithFrame:
      case ApparatusType.pullUpRig:
        final barY = spec.apparatus == ApparatusType.pullUpRig
            ? math.min(wristL.dy, wristR.dy).clamp(18.0, 34.0)
            : 26.0;
        _drawAluminumPost(
          canvas,
          Offset(86, barY),
          const Offset(86, floorY),
          5.0,
          pal,
        );
        _drawAluminumPost(
          canvas,
          Offset(174, barY),
          const Offset(174, floorY),
          5.0,
          pal,
        );
        canvas.drawLine(Offset(84, barY), Offset(176, barY), pal.barChrome);
      case ApparatusType.chestPressMachine:
        _drawBenchPad3D(
          canvas,
          hip.translate(-14, 10),
          hip.translate(16, 10),
          9,
          pal,
        );
        _drawAluminumPost(
          canvas,
          hip.translate(0, 14),
          Offset(hip.dx, floorY),
          4.8,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          shoulder.translate(-10, -2),
          hip.translate(-8, 6),
          9,
          pal,
        );
        _drawAluminumPost(
          canvas,
          const Offset(84, 52),
          const Offset(84, floorY),
          5.5,
          pal,
        );
        canvas.drawLine(const Offset(84, 62), wristMain, pal.steelStroke);
      case ApparatusType.cableHigh:
      case ApparatusType.cableMid:
      case ApparatusType.cableLow:
      case ApparatusType.latMachine:
      case ApparatusType.rowMachine:
      case ApparatusType.skiErg:
        // Overhead extensions face away from the pulley column on the left.
        final towerLeft = spec.motionKey.contains('overhead_cable');
        final tx = towerLeft ? 48.0 : 212.0;
        final pulleyX = towerLeft ? 53.0 : 207.0;
        _drawAluminumPost(
          canvas,
          Offset(tx, 24),
          Offset(tx, floorY),
          10.0,
          pal,
        );
        final py = switch (spec.apparatus) {
          ApparatusType.cableHigh ||
          ApparatusType.latMachine ||
          ApparatusType.skiErg => 32.0,
          ApparatusType.cableMid || ApparatusType.rowMachine => 96.0,
          _ => 152.0,
        };
        final cableTarget = spec.motionKey == 'cable_glute_kickback'
            ? ankleBack
            : wristMain;
        if (!(spec.apparatus == ApparatusType.rowMachine &&
            spec.implement == ImplementType.none)) {
          canvas.drawLine(Offset(pulleyX, py), cableTarget, pal.steelStroke);
        }
        if (spec.apparatus == ApparatusType.rowMachine ||
            spec.apparatus == ApparatusType.latMachine) {
          _drawBenchPad3D(
            canvas,
            hip.translate(-14, 10),
            hip.translate(14, 10),
            9,
            pal,
          );
          _drawAluminumPost(
            canvas,
            hip.translate(0, 14),
            Offset(hip.dx, floorY),
            4.5,
            pal,
          );
          if (spec.apparatus == ApparatusType.rowMachine &&
              spec.implement == ImplementType.none) {
            _drawBenchPad3D(
              canvas,
              shoulder.translate(10, 4),
              shoulder.translate(12, 22),
              7,
              pal,
            );
            canvas.drawLine(const Offset(182, 54), wristMain, pal.barChrome);
          } else if (spec.apparatus == ApparatusType.rowMachine) {
            canvas.drawLine(
              ankleFront.translate(4, -12),
              ankleFront.translate(8, 10),
              pal.barChrome,
            );
          }
        }
      case ApparatusType.legPressMachine:
        _drawAluminumPost(
          canvas,
          const Offset(84, floorY),
          const Offset(196, 72),
          6.0,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          shoulder.translate(-8, 6),
          hip.translate(4, 10),
          9,
          pal,
        );
        canvas.drawLine(
          ankleFront.translate(4, -14),
          ankleFront.translate(10, 12),
          pal.barChrome,
        );
      case ApparatusType.hackSquatMachine:
        _drawAluminumPost(
          canvas,
          Offset(shoulder.dx - 14, shoulder.dy - 10),
          Offset(hip.dx - 32, floorY),
          6.0,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          shoulder.translate(-10, 4),
          hip.translate(-10, 4),
          9,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          ankleFront.translate(-16, 4),
          ankleFront.translate(16, 4),
          6,
          pal,
        );
      case ApparatusType.legExtMachine:
      case ApparatusType.legCurlMachine:
        if (pose.torsoTiltDeg.abs() > 45) {
          // Prone lying leg curl: full bench under chest & hips + lever pivoting at knee.
          _drawBenchPad3D(
            canvas,
            hip.translate(-18, 8),
            shoulder.translate(6, 8),
            10,
            pal,
          );
          _drawAluminumPost(
            canvas,
            hip.translate(-10, 12),
            Offset(hip.dx - 10, floorY),
            4.5,
            pal,
          );
          _drawAluminumPost(
            canvas,
            shoulder.translate(0, 12),
            Offset(shoulder.dx, floorY),
            4.5,
            pal,
          );
        } else {
          _drawBenchPad3D(
            canvas,
            hip.translate(-20, 8),
            hip.translate(20, 8),
            9,
            pal,
          );
          _drawAluminumPost(
            canvas,
            hip.translate(0, 12),
            Offset(hip.dx, floorY),
            4.5,
            pal,
          );
        }
        canvas.drawLine(kneeFront, ankleFront, pal.steelStroke);
        canvas.drawCircle(
          ankleFront,
          5,
          Paint()..color = const Color(0xFF334155),
        );
      case ApparatusType.calfMachine:
        if (pose.thighAngleDeg.abs() < 40) {
          // Standing calf raise: foot block + vertical shoulder-pad tower.
          _drawBenchPad3D(
            canvas,
            const Offset(112, floorY - 5),
            const Offset(146, floorY - 5),
            6,
            pal,
          );
          _drawAluminumPost(
            canvas,
            Offset(shoulder.dx - 16, shoulder.dy),
            Offset(shoulder.dx - 16, floorY),
            5.0,
            pal,
          );
          _drawBenchPad3D(
            canvas,
            shoulder.translate(-18, -4),
            shoulder.translate(4, -4),
            8,
            pal,
          );
        } else {
          // Seated calf raise: low seat + thigh knee pad + foot block.
          _drawBenchPad3D(
            canvas,
            hip.translate(-16, 10),
            hip.translate(14, 10),
            9,
            pal,
          );
          _drawAluminumPost(
            canvas,
            hip.translate(0, 14),
            Offset(hip.dx, floorY),
            4.5,
            pal,
          );
          _drawAluminumPost(
            canvas,
            Offset(kneeFront.dx, kneeFront.dy - 8),
            Offset(kneeFront.dx, floorY),
            4.5,
            pal,
          );
          _drawBenchPad3D(
            canvas,
            kneeFront.translate(-8, -8),
            kneeFront.translate(10, -8),
            7,
            pal,
          );
        }
      case ApparatusType.treadmill:
        final isIncline = spec.motionKey == 'incline_treadmill_walk';
        canvas.drawLine(
          Offset(66, isIncline ? floorY + 2 : floorY - 4),
          Offset(188, isIncline ? floorY - 18 : floorY - 8),
          pal.barChrome,
        );
        _drawAluminumPost(
          canvas,
          Offset(172, isIncline ? floorY - 15 : floorY - 7),
          const Offset(186, 88),
          5.0,
          pal,
        );
      case ApparatusType.stairClimber:
        _drawAluminumPost(
          canvas,
          const Offset(174, floorY),
          const Offset(184, 78),
          5.0,
          pal,
        );
        canvas.drawLine(
          const Offset(112, 168),
          const Offset(158, 126),
          pal.barChrome,
        );
        canvas.drawLine(
          const Offset(140, 108),
          const Offset(184, 82),
          pal.steelStroke,
        );
      case ApparatusType.elliptical:
        _drawAluminumPost(
          canvas,
          const Offset(176, floorY),
          const Offset(180, 72),
          5.0,
          pal,
        );
        canvas.drawLine(wristR, const Offset(166, 134), pal.steelStroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: const Offset(132, 154),
            width: 38,
            height: 18,
          ),
          pal.steelStroke,
        );
      case ApparatusType.bike:
        canvas.drawCircle(const Offset(96, 150), 19, pal.steelStroke);
        canvas.drawCircle(const Offset(168, 150), 19, pal.steelStroke);
        canvas.drawCircle(const Offset(144, 150), 6, pal.barChrome);
        canvas.drawLine(const Offset(144, 150), ankleFront, pal.steelStroke);
        _drawAluminumPost(
          canvas,
          hip.translate(-4, 10),
          const Offset(168, 92),
          4.5,
          pal,
        );
      case ApparatusType.rower:
        canvas.drawLine(
          const Offset(66, 150),
          const Offset(202, 150),
          pal.barChrome,
        );
        canvas.drawCircle(
          const Offset(202, 134),
          15,
          Paint()..color = const Color(0xFF334155),
        );
        canvas.drawLine(const Offset(202, 134), wristMain, pal.steelStroke);
      case ApparatusType.plyoBox:
        _drawBenchPad3D(
          canvas,
          const Offset(138, 148),
          const Offset(188, 148),
          26,
          pal,
        );
      case ApparatusType.floorMat:
        canvas.drawRRect(
          RRect.fromLTRBR(
            58,
            floorY - 5,
            202,
            floorY,
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFCBD5E1),
        );
      default:
        break;
    }
  }

  void _paintFrontalApparatus(
    Canvas canvas,
    _EcorchePalette pal,
    Offset hip,
    Offset wristL,
    Offset wristR,
  ) {
    switch (spec.apparatus) {
      case ApparatusType.latMachine:
      case ApparatusType.cableCrossover:
      case ApparatusType.cableHigh:
      case ApparatusType.cableMid:
      case ApparatusType.cableLow:
        _drawAluminumPost(
          canvas,
          const Offset(48, 26),
          const Offset(48, floorY),
          6.0,
          pal,
        );
        _drawAluminumPost(
          canvas,
          const Offset(212, 26),
          const Offset(212, floorY),
          6.0,
          pal,
        );
        if (spec.apparatus == ApparatusType.latMachine) {
          canvas.drawLine(
            const Offset(46, 26),
            const Offset(214, 26),
            pal.barChrome,
          );
          canvas.drawLine(
            const Offset(130, 26),
            Offset.lerp(wristL, wristR, 0.5)!,
            pal.steelStroke,
          );
          _drawBenchPad3D(
            canvas,
            Offset(104, hip.dy + 10),
            Offset(156, hip.dy + 10),
            10,
            pal,
          );
        } else {
          final py = switch (spec.apparatus) {
            ApparatusType.cableLow => 160.0,
            ApparatusType.cableMid => 96.0,
            _ => 36.0,
          };
          if (spec.motionKey == 'cable_lateral_raise') {
            canvas.drawLine(Offset(48, py), wristR, pal.steelStroke);
          } else {
            canvas.drawLine(Offset(48, py), wristL, pal.steelStroke);
            canvas.drawLine(Offset(212, py), wristR, pal.steelStroke);
          }
        }
      case ApparatusType.pullUpRig:
        final barY = math.min(wristL.dy, wristR.dy).clamp(18.0, 34.0);
        _drawAluminumPost(
          canvas,
          Offset(66, barY),
          const Offset(66, floorY),
          5.5,
          pal,
        );
        _drawAluminumPost(
          canvas,
          Offset(194, barY),
          const Offset(194, floorY),
          5.5,
          pal,
        );
        canvas.drawLine(Offset(64, barY), Offset(196, barY), pal.barChrome);
      case ApparatusType.floorMat:
        canvas.drawRRect(
          RRect.fromLTRBR(
            58,
            floorY - 5,
            202,
            floorY,
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFCBD5E1),
        );
      case ApparatusType.uprightBench:
      case ApparatusType.pecDeckMachine:
      case ApparatusType.flatBench:
      case ApparatusType.inclineBench:
        _drawAluminumPost(
          canvas,
          Offset(130, hip.dy + 10),
          const Offset(130, floorY),
          5.0,
          pal,
        );
        _drawBenchPad3D(
          canvas,
          Offset(104, hip.dy + 10),
          Offset(156, hip.dy + 10),
          10,
          pal,
        );
        if (spec.apparatus == ApparatusType.uprightBench ||
            spec.apparatus == ApparatusType.pecDeckMachine) {
          _drawBenchPad3D(
            canvas,
            Offset(130, hip.dy - 42),
            Offset(130, hip.dy + 6),
            18,
            pal,
          );
        }
      case ApparatusType.squatRack:
      case ApparatusType.smithFrame:
        _drawAluminumPost(
          canvas,
          const Offset(76, 28),
          const Offset(76, floorY),
          5.5,
          pal,
        );
        _drawAluminumPost(
          canvas,
          const Offset(184, 28),
          const Offset(184, floorY),
          5.5,
          pal,
        );
      default:
        break;
    }
  }

  void _paintSideImplement(
    Canvas canvas,
    _EcorchePalette pal,
    Offset wristL,
    Offset wristR,
    Offset hip,
  ) {
    final handCenter = Offset.lerp(wristL, wristR, 0.5)!;
    switch (spec.implement) {
      case ImplementType.barbell:
      case ImplementType.ezBar:
      case ImplementType.smithBar:
      case ImplementType.trapBar:
        canvas.drawLine(
          handCenter.translate(-22, 0),
          handCenter.translate(22, 0),
          pal.barChrome,
        );
        _drawPerspectivePlate(canvas, handCenter, 22, 24, pal);
      case ImplementType.dumbbellPair:
        _drawPerspectiveDumbbell(canvas, wristL, 0.85, pal);
        _drawPerspectiveDumbbell(canvas, wristR, 1.0, pal);
      case ImplementType.dumbbellSingle:
        _drawPerspectiveDumbbell(canvas, wristR, 1.0, pal);
      case ImplementType.kettlebell:
        canvas.drawCircle(
          wristR.translate(0, 10),
          8,
          Paint()..color = const Color(0xFF1E293B),
        );
      case ImplementType.cableRope:
        canvas.drawLine(wristR, wristR.translate(-4, 10), pal.barChrome);
      case ImplementType.abWheel:
        _drawPerspectivePlate(canvas, wristR, 14, 14, pal);
      case ImplementType.weightPlate:
      case ImplementType.medicineBall:
        _drawPerspectivePlate(canvas, wristR, 18, 18, pal);
      default:
        break;
    }
  }

  void _paintFrontalImplement(
    Canvas canvas,
    _EcorchePalette pal,
    Offset wristL,
    Offset wristR,
  ) {
    switch (spec.implement) {
      case ImplementType.barbell:
      case ImplementType.ezBar:
      case ImplementType.smithBar:
        final dx = (wristR.dx - wristL.dx).abs() < 8 ? 28.0 : 18.0;
        final leftEnd = wristL.translate(-dx, 0);
        final rightEnd = wristR.translate(dx, 0);
        canvas.drawLine(leftEnd, rightEnd, pal.barChrome);
        _drawPerspectivePlate(canvas, leftEnd.translate(4, 0), 7, 26, pal);
        _drawPerspectivePlate(canvas, rightEnd.translate(-4, 0), 7, 26, pal);
      case ImplementType.dumbbellPair:
        final rotMix = spec.motionKey == 'arnold_press'
            ? Curves.easeInOutCubic.transform(
                (cyclePhase / 0.52).clamp(0.0, 1.0),
              )
            : 1.0;
        _drawPerspectiveDumbbell(
          canvas,
          wristL,
          0.92,
          pal,
          rotationMix: rotMix,
        );
        _drawPerspectiveDumbbell(
          canvas,
          wristR,
          0.92,
          pal,
          rotationMix: rotMix,
        );
      case ImplementType.dumbbellSingle:
        _drawPerspectiveDumbbell(canvas, wristR, 0.95, pal);
      case ImplementType.cableWideBar:
      case ImplementType.cableStraightBar:
        canvas.drawLine(
          wristL.translate(-8, 0),
          wristR.translate(8, 0),
          pal.barChrome,
        );
      case ImplementType.jumpRope:
        final ropeApexY =
            floorY +
            6.0 -
            (0.5 - 0.5 * math.cos(progress * math.pi * 2.0)) * 164.0;
        final ropePath = Path()
          ..moveTo(wristL.dx, wristL.dy)
          ..quadraticBezierTo(130.0, ropeApexY, wristR.dx, wristR.dy);
        canvas.drawPath(
          ropePath,
          Paint()
            ..color = const Color(0xFF475569)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      case ImplementType.weightPlate:
        _drawPerspectivePlate(
          canvas,
          Offset.lerp(wristL, wristR, 0.5)!,
          20,
          20,
          pal,
        );
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant AnatomicalRigPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.cyclePhase != cyclePhase ||
        oldDelegate.spec.exerciseId != spec.exerciseId ||
        oldDelegate.compact != compact ||
        oldDelegate.accentColor != accentColor;
  }
}

class _EcorchePalette {
  _EcorchePalette({
    required this.primarySlug,
    required this.secondarySlugs,
    required this.pulse,
    Color? accentColor,
  }) {
    final baseAccent = accentColor ?? const Color(0xFFEF4444);
    final activePeak = Color.lerp(baseAccent, Colors.white, 0.25 * pulse)!;
    final activeMid = baseAccent;
    final activeDeep = Color.lerp(baseAccent, Colors.black, 0.28)!;
    final secMid = Color.lerp(baseAccent, const Color(0xFFF59E0B), 0.58)!;
    primaryColors = [activePeak, activeMid, activeDeep];
    secondaryColors = [
      Color.lerp(secMid, Colors.white, 0.30)!,
      secMid,
      Color.lerp(secMid, Colors.black, 0.28)!,
    ];
    neutralColors = const [
      Color(0xFFF1F5F9),
      Color(0xFFCBD5E1),
      Color(0xFF64748B),
    ];

    outline = Paint()
      ..color = const Color(0xFF334155)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeJoin = StrokeJoin.round;

    groove = Paint()
      ..color = const Color(0x551E293B)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    neckStroke = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 7.2
      ..strokeCap = StrokeCap.round;

    steelStroke = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    barChrome = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
  }

  final String primarySlug;
  final List<String> secondarySlugs;
  final double pulse;

  late final List<Color> primaryColors;
  late final List<Color> secondaryColors;
  late final List<Color> neutralColors;
  late final Paint outline;
  late final Paint groove;
  late final Paint neckStroke;
  late final Paint steelStroke;
  late final Paint barChrome;

  List<Color> shaderFor(String slug) {
    if (slug == primarySlug) return primaryColors;
    if (secondarySlugs.contains(slug)) return secondaryColors;
    return neutralColors;
  }

  List<Color> shaderForAny(List<String> slugs) {
    if (slugs.contains(primarySlug)) return primaryColors;
    for (final s in slugs) {
      if (secondarySlugs.contains(s)) return secondaryColors;
    }
    return neutralColors;
  }

  Shader circleShader(Offset c, double r, String slug) {
    return RadialGradient(
      center: const Alignment(-0.3, -0.35),
      colors: shaderFor(slug),
    ).createShader(Rect.fromCircle(center: c, radius: r));
  }
}
