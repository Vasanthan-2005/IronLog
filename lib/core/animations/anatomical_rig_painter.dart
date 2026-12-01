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
  });

  final ExerciseAnimationSpec spec;
  final double progress;
  final double cyclePhase;
  final bool isDark;
  final bool compact;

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
    );

    if (!compact) {
      // Soft studio floor reflection oval
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(130, floorY + 2),
          width: 136,
          height: 10,
        ),
        Paint()..color = const Color(0x140F172A),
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
        !spec.motionKey.contains('hip_thrust') &&
        !spec.motionKey.contains('skullcrusher') &&
        !spec.motionKey.contains('jm_press');

    if (isSupineBenchPress) {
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
        final t = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
        return KinematicPose.lerp(spec.startPose, spec.endPose, t);
      case CycleMode.alternating:
      case CycleMode.circular:
      case CycleMode.isometricPulse:
        final wave = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, wave);
    }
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

    final isSupineOrProne = pose.torsoTiltDeg.abs() > 74;
    final basePelvisY = isSupineOrProne ? 114.0 : 106.0;
    final hip = Offset(128.0 + pose.pelvisDx, basePelvisY + pose.pelvisDy);

    final torsoRad = pose.torsoTiltDeg * math.pi / 180.0;
    final shoulder = Offset(
      hip.dx + math.sin(torsoRad) * torsoLen,
      hip.dy - math.cos(torsoRad) * torsoLen,
    );
    final head = Offset(
      shoulder.dx + math.sin(torsoRad) * 15.5,
      shoulder.dy - math.cos(torsoRad) * 15.5,
    );

    Offset limbDown(Offset start, double len, double degFromDown) {
      final rad = degFromDown * math.pi / 180.0;
      return Offset(
        start.dx + math.sin(rad) * len,
        start.dy + math.cos(rad) * len,
      );
    }

    final kneeFront = limbDown(hip, thighLen, pose.thighAngleDeg);
    final ankleFront = limbDown(kneeFront, shinLen, pose.shinAngleDeg);

    final hasSplit = pose.secondaryLegSplit > 0.1;
    final kneeBack = hasSplit
        ? limbDown(hip, thighLen, pose.secondaryThighDeg)
        : kneeFront.translate(-5, -2);
    final ankleBack = hasSplit
        ? limbDown(kneeBack, shinLen, pose.secondaryShinDeg)
        : ankleFront.translate(-5, -2);

    final elbowL = limbDown(shoulder, upperArmLen, pose.upperArmLDeg);
    final wristL = limbDown(elbowL, forearmLen, pose.forearmLDeg);
    final elbowR = limbDown(shoulder, upperArmLen, pose.upperArmRDeg);
    final wristR = limbDown(elbowR, forearmLen, pose.forearmRDeg);

    _paintSideApparatus(canvas, pal, hip, shoulder, ankleFront, wristR);

    // Far leg + Far arm
    _drawBellyLimb(
      canvas,
      hip,
      kneeBack,
      7.6,
      8.2,
      5.4,
      pal.shaderForAny(['quadriceps', 'hamstrings']),
      pal,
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
    canvas.drawCircle(
      shoulder,
      7.4,
      Paint()..shader = pal.circleShader(shoulder, 7.4, 'shoulders'),
    );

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
    final hip = Offset(
      cx + pose.pelvisDx,
      102.0 + pose.pelvisDy + seatedSquish,
    );

    final tiltRad = pose.torsoTiltDeg * math.pi / 180.0;
    final torsoLen = 44.0 * (1.0 - pose.torsoForeshorten * 0.45);
    final shoulderMid = Offset(
      hip.dx + math.sin(tiltRad) * torsoLen,
      hip.dy - math.cos(tiltRad) * torsoLen,
    );
    final head = Offset(
      shoulderMid.dx + math.sin(tiltRad) * 16,
      shoulderMid.dy - math.cos(tiltRad) * 16,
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

    canvas.drawCircle(
      shoulderL,
      7.2,
      Paint()..shader = pal.circleShader(shoulderL, 7.2, 'shoulders'),
    );
    canvas.drawCircle(
      shoulderR,
      7.2,
      Paint()..shader = pal.circleShader(shoulderR, 7.2, 'shoulders'),
    );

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
    _EcorchePalette pal,
  ) {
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
      ..lineTo(p2.dx - perp.dx * r2, p2.dy - perp.dy * r2)
      ..quadraticBezierTo(
        mid.dx - perp.dx * rMid,
        mid.dy - perp.dy * rMid,
        p1.dx - perp.dx * r1,
        p1.dy - perp.dy * r1,
      )
      ..close();

    final shader = LinearGradient(
      begin: Alignment(-perp.dx, -perp.dy),
      end: Alignment(perp.dx, perp.dy),
      colors: colors,
    ).createShader(path.getBounds());

    canvas.drawPath(path, Paint()..shader = shader);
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
    final waistL = mid.translate(-12, 0);
    final waistR = mid.translate(12, 0);
    final hipL = hip.translate(-11, -2);
    final hipR = hip.translate(11, -2);

    if (isBack) {
      final path = Path()
        ..moveTo(shoulderL.dx - 2, shoulderL.dy)
        ..lineTo(shoulderR.dx + 2, shoulderR.dy)
        ..quadraticBezierTo(waistR.dx + 5, waistR.dy - 4, hipR.dx, hipR.dy)
        ..lineTo(hipL.dx, hipL.dy)
        ..quadraticBezierTo(
          waistL.dx - 5,
          waistL.dy - 4,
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

      // Spine furrow + scapular striation ridges
      canvas.drawLine(
        shoulderMid.translate(0, 2),
        hip.translate(0, -4),
        pal.groove,
      );
      canvas.drawLine(
        shoulderL.translate(8, 12),
        waistL.translate(6, 4),
        pal.groove,
      );
      canvas.drawLine(
        shoulderR.translate(-8, 12),
        waistR.translate(-6, 4),
        pal.groove,
      );
    } else {
      // Lower abs base
      final corePath = Path()
        ..moveTo(waistL.dx, waistL.dy - 2)
        ..lineTo(waistR.dx, waistR.dy - 2)
        ..lineTo(hipR.dx, hipR.dy)
        ..lineTo(hipL.dx, hipL.dy)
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

      // 6-pack abs relief grooves
      final abLinePaint = pal.groove;
      canvas.drawLine(mid.translate(0, -2), hip.translate(0, -3), abLinePaint);
      canvas.drawLine(mid.translate(-7, 4), mid.translate(7, 4), abLinePaint);
      canvas.drawLine(mid.translate(-7, 11), mid.translate(7, 11), abLinePaint);

      // Sculpted pectoral fan lobes
      final chestPath = Path()
        ..moveTo(shoulderL.dx, shoulderL.dy)
        ..lineTo(shoulderR.dx, shoulderR.dy)
        ..lineTo(waistR.dx, waistR.dy)
        ..lineTo(waistL.dx, waistL.dy)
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
        shoulderMid.translate(0, 3),
        mid.translate(0, -1),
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
      ..moveTo(pelvis.dx - 8, pelvis.dy - 5)
      ..lineTo(shoulderCenter.dx - 16, shoulderCenter.dy - 8)
      ..lineTo(shoulderCenter.dx + 16, shoulderCenter.dy + 8)
      ..lineTo(pelvis.dx + 9, pelvis.dy + 6)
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

    // Sculpted Left & Right Pectoral Lobes overlapping ribcage
    final pecCenter = Offset.lerp(shoulderCenter, pelvis, 0.28)!;
    for (final dx in [-9.0, 9.0]) {
      final pecRect = Rect.fromCenter(
        center: pecCenter.translate(dx, dx * 0.35),
        width: 17,
        height: 12,
      );
      canvas.drawOval(
        pecRect,
        Paint()
          ..shader = RadialGradient(colors: pal.shaderFor('chest'))
              .createShader(pecRect),
      );
      canvas.drawOval(pecRect, pal.outline);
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
      shoulder.dx + perpX * 9.5,
      shoulder.dy + perpY * 9.5,
    );
    final backHip = Offset(hip.dx - perpX * 7.0, hip.dy - perpY * 7.0);
    final frontHip = Offset(hip.dx + perpX * 7.5, hip.dy + perpY * 7.5);

    final backPath = Path()
      ..moveTo(backTop.dx, backTop.dy)
      ..lineTo(shoulder.dx, shoulder.dy)
      ..lineTo(hip.dx, hip.dy)
      ..lineTo(backHip.dx, backHip.dy)
      ..close();
    canvas.drawPath(
      backPath,
      Paint()
        ..shader = LinearGradient(colors: pal.shaderFor('back'))
            .createShader(backPath.getBounds()),
    );

    final frontMid = Offset.lerp(shoulder, hip, 0.45)!;
    final frontPath = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..lineTo(frontTop.dx, frontTop.dy)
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
      ..lineTo(frontHip.dx, frontHip.dy)
      ..lineTo(backHip.dx, backHip.dy)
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
    final rect = RRect.fromLTRBR(
      hip.dx - halfW,
      hip.dy - 6,
      hip.dx + halfW,
      hip.dy + halfH,
      const Radius.circular(5),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF334155), Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(rect.outerRect),
    );
    canvas.drawRRect(rect, pal.outline);
  }

  void _drawHead3D(
    Canvas canvas,
    Offset neckStart,
    Offset headCenter,
    _EcorchePalette pal, {
    bool isBack = false,
  }) {
    canvas.drawLine(neckStart, headCenter, pal.neckStroke);
    final r = Rect.fromCircle(center: headCenter, radius: 9.0);
    canvas.drawOval(
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFF1F5F9), Color(0xFFCBD5E1), Color(0xFF64748B)],
        ).createShader(r),
    );
    canvas.drawOval(r, pal.outline);
    if (isBack) {
      canvas.drawArc(
        r,
        math.pi * 0.92,
        math.pi * 1.16,
        false,
        Paint()
          ..color = const Color(0xFF475569)
          ..strokeWidth = 3.2
          ..style = PaintingStyle.stroke,
      );
    }
  }

  void _drawStudioFoot(
    Canvas canvas,
    Offset ankle, {
    required bool leftDir,
    required _EcorchePalette pal,
  }) {
    final r = RRect.fromLTRBR(
      leftDir ? ankle.dx - 11 : ankle.dx - 4,
      ankle.dy - 2,
      leftDir ? ankle.dx + 4 : ankle.dx + 11,
      math.min(floorY + 1, ankle.dy + 5),
      const Radius.circular(3),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF94A3B8));
    canvas.drawRRect(r, pal.outline);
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
        ..shader = const LinearGradient(
          colors: [Color(0xFFF1F5F9), Color(0xFFCBD5E1), Color(0xFF94A3B8)],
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
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(rect.outerRect),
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
          colors: [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)],
        ).createShader(r),
    );
    canvas.drawOval(r, pal.outline);
    canvas.drawCircle(center, 2.8, Paint()..color = const Color(0xFFCBD5E1));
  }

  void _drawPerspectiveDumbbell(
    Canvas canvas,
    Offset wrist,
    double scale,
    _EcorchePalette pal,
  ) {
    canvas.drawLine(
      wrist.translate(-9 * scale, 0),
      wrist.translate(9 * scale, 0),
      pal.barChrome,
    );
    _drawPerspectivePlate(
      canvas,
      wrist.translate(-8 * scale, 0),
      7 * scale,
      14 * scale,
      pal,
    );
    _drawPerspectivePlate(
      canvas,
      wrist.translate(8 * scale, 0),
      7 * scale,
      14 * scale,
      pal,
    );
  }

  void _paintSideApparatus(
    Canvas canvas,
    _EcorchePalette pal,
    Offset hip,
    Offset shoulder,
    Offset ankleFront,
    Offset wristMain,
  ) {
    switch (spec.apparatus) {
      case ApparatusType.flatBench:
      case ApparatusType.inclineBench:
      case ApparatusType.declineBench:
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
      case ApparatusType.squatRack:
      case ApparatusType.smithFrame:
      case ApparatusType.pullUpRig:
      case ApparatusType.dipStation:
        _drawAluminumPost(
          canvas,
          const Offset(86, 26),
          const Offset(86, floorY),
          5.0,
          pal,
        );
        _drawAluminumPost(
          canvas,
          const Offset(174, 26),
          const Offset(174, floorY),
          5.0,
          pal,
        );
        canvas.drawLine(
          const Offset(84, 26),
          const Offset(176, 26),
          pal.barChrome,
        );
      case ApparatusType.cableHigh:
      case ApparatusType.cableMid:
      case ApparatusType.cableLow:
      case ApparatusType.latMachine:
      case ApparatusType.rowMachine:
      case ApparatusType.skiErg:
        _drawAluminumPost(
          canvas,
          const Offset(212, 24),
          const Offset(212, floorY),
          10.0,
          pal,
        );
        final py = switch (spec.apparatus) {
          ApparatusType.cableHigh ||
          ApparatusType.latMachine ||
          ApparatusType.skiErg => 32.0,
          ApparatusType.cableMid => 96.0,
          _ => 152.0,
        };
        canvas.drawLine(Offset(207, py), wristMain, pal.steelStroke);
        if (spec.apparatus == ApparatusType.rowMachine ||
            spec.apparatus == ApparatusType.latMachine) {
          _drawBenchPad3D(
            canvas,
            hip.translate(-14, 10),
            hip.translate(14, 10),
            9,
            pal,
          );
        }
      case ApparatusType.legPressMachine:
      case ApparatusType.hackSquatMachine:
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
      case ApparatusType.legExtMachine:
      case ApparatusType.legCurlMachine:
      case ApparatusType.calfMachine:
        _drawBenchPad3D(
          canvas,
          hip.translate(-20, 8),
          hip.translate(20, 8),
          9,
          pal,
        );
        canvas.drawLine(hip.translate(28, 8), ankleFront, pal.steelStroke);
        canvas.drawCircle(
          ankleFront,
          5,
          Paint()..color = const Color(0xFF334155),
        );
      case ApparatusType.treadmill:
        canvas.drawLine(
          const Offset(66, floorY - 4),
          const Offset(188, floorY - 10),
          pal.barChrome,
        );
        _drawAluminumPost(
          canvas,
          const Offset(172, floorY - 8),
          const Offset(186, 90),
          5.0,
          pal,
        );
      case ApparatusType.bike:
        canvas.drawCircle(const Offset(96, 148), 20, pal.steelStroke);
        canvas.drawCircle(const Offset(168, 148), 20, pal.steelStroke);
        _drawAluminumPost(
          canvas,
          hip.translate(-4, 10),
          const Offset(164, 98),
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
          final py = spec.apparatus == ApparatusType.cableLow ? 160.0 : 36.0;
          canvas.drawLine(Offset(48, py), wristL, pal.steelStroke);
          canvas.drawLine(Offset(212, py), wristR, pal.steelStroke);
        }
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
      case ImplementType.weightPlate:
      case ImplementType.medicineBall:
      case ImplementType.abWheel:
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
        _drawPerspectiveDumbbell(canvas, wristL, 0.92, pal);
        _drawPerspectiveDumbbell(canvas, wristR, 0.92, pal);
      case ImplementType.dumbbellSingle:
        _drawPerspectiveDumbbell(canvas, wristR, 0.95, pal);
      case ImplementType.cableWideBar:
      case ImplementType.cableStraightBar:
        canvas.drawLine(
          wristL.translate(-8, 0),
          wristR.translate(8, 0),
          pal.barChrome,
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
        oldDelegate.compact != compact;
  }
}

class _EcorchePalette {
  _EcorchePalette({
    required this.primarySlug,
    required this.secondarySlugs,
    required this.pulse,
  }) {
    final activePeak = Color.lerp(
      const Color(0xFFFF7854),
      const Color(0xFFFF8F6B),
      pulse,
    )!;
    final activeMid = Color.lerp(
      const Color(0xFFEF4444),
      const Color(0xFFE03E1F),
      pulse,
    )!;
    primaryColors = [activePeak, activeMid, const Color(0xFFB91C1C)];
    secondaryColors = const [
      Color(0xFFFDBA74),
      Color(0xFFF97316),
      Color(0xFFC2410C),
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
