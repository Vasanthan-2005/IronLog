import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';

/// 3D-sculpted anatomical écorché exercise painter rendered inside a matte
/// grey 260x200 studio stage with perspective benches, racks, cables, and weights.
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

    _paintStudioBackdrop(canvas);

    final pulse = (0.65 + 0.35 * cyclePhase).clamp(0.0, 1.0);
    final pal = _EcorchePalette(
      primarySlug: spec.primaryMuscleSlug,
      secondarySlugs: spec.secondaryMuscleSlugs,
      pulse: pulse,
      accentColor: accentColor,
    );

    if (!compact) {
      // Soft studio floor reflection oval
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(130, floorY + 2),
          width: 136,
          height: 10,
        ),
        Paint()..color = const Color(0x1E0F172A),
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

  void _paintStudioBackdrop(Canvas canvas) {
    const wallRect = Rect.fromLTRB(-220, -120, stageW + 220, floorY - 6);
    canvas.drawRect(
      wallRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB3B8C0), Color(0xFFCFD4DB)],
        ).createShader(wallRect),
    );

    // Architectural studio baseboard
    const baseboard = Rect.fromLTRB(-220, floorY - 6, stageW + 220, floorY - 1);
    canvas.drawRect(baseboard, Paint()..color = const Color(0xFFDBE0E6));
    canvas.drawLine(
      const Offset(-220, floorY - 6),
      const Offset(stageW + 220, floorY - 6),
      Paint()
        ..color = const Color(0xFFE7EBEF)
        ..strokeWidth = 0.8,
    );
    canvas.drawLine(
      const Offset(-220, floorY - 1),
      const Offset(stageW + 220, floorY - 1),
      Paint()
        ..color = const Color(0xFF9EA5AF)
        ..strokeWidth = 0.8,
    );

    const floorRect = Rect.fromLTRB(
      -220,
      floorY - 1,
      stageW + 220,
      stageH + 140,
    );
    canvas.drawRect(
      floorRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC2C8D0), Color(0xFFAAB2BC)],
        ).createShader(floorRect),
    );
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
    _drawLimbSegment(
      canvas,
      pelvis.translate(-6, -4),
      kneeL,
      9,
      10.5,
      6.5,
      ['quadriceps'],
      pal,
      spriteKey: 'f_thigh',
      farDim: 0.16,
    );
    _drawLimbSegment(
      canvas,
      kneeL,
      ankleL,
      6.5,
      6.8,
      3.6,
      ['calves'],
      pal,
      spriteKey: 'f_calf',
      farDim: 0.16,
    );
    _drawStudioFoot(
      canvas,
      ankleL,
      leftDir: true,
      pal: pal,
      calfSpriteKey: 'f_calf',
    );

    // Torso anchored diagonally along bench
    final shoulderCenter = Offset(154, 78 + tiltBoost);
    _drawIsometricSupineTorso(canvas, pelvis, shoulderCenter, pal);

    // Near straddle leg (right)
    _drawLimbSegment(
      canvas,
      pelvis.translate(4, 4),
      kneeR,
      10,
      11.5,
      7,
      ['quadriceps'],
      pal,
      spriteKey: 'f_thigh',
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      kneeR,
      ankleR,
      7,
      7.4,
      3.8,
      ['calves'],
      pal,
      spriteKey: 'f_calf',
      flipX: true,
    );
    _drawStudioFoot(
      canvas,
      ankleR,
      leftDir: true,
      pal: pal,
      calfSpriteKey: 'f_calf',
    );

    // Shorts over hips & waist seam
    final diagAngle =
        math.atan2(
          shoulderCenter.dy - pelvis.dy,
          shoulderCenter.dx - pelvis.dx,
        ) +
        math.pi / 2;
    _drawShorts3D(
      canvas,
      pelvis.translate(-2, 4),
      15,
      11,
      pal,
      angle: diagAngle,
    );

    // Head resting cleanly at bench top
    final head = shoulderCenter.translate(15, -8 + tiltBoost * 0.25);
    _drawHead3D(canvas, shoulderCenter, head, pal, isSide: true, flipX: true);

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
    _drawLimbSegment(
      canvas,
      shFar,
      elbFar,
      6.4,
      6.8,
      4.6,
      ['triceps', 'shoulders'],
      pal,
      spriteKey: 's_upper_arm',
      isUpperArm: true,
      farDim: 0.14,
    );
    _drawLimbSegment(
      canvas,
      elbFar,
      wristFar,
      4.6,
      4.8,
      3.2,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
      farDim: 0.14,
    );
    _drawShoulderCap(canvas, shFar, 7.2, pal, upperArmSpriteKey: 's_upper_arm');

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
    _drawLimbSegment(
      canvas,
      shNear,
      elbNear,
      7.2,
      7.5,
      5.0,
      ['triceps', 'shoulders'],
      pal,
      spriteKey: 's_upper_arm',
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      elbNear,
      wristNear,
      5.0,
      5.2,
      3.4,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
    );
    _drawShoulderCap(
      canvas,
      shNear,
      8.0,
      pal,
      upperArmSpriteKey: 's_upper_arm',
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

    _drawLimbSegment(
      canvas,
      shoulderL,
      elbL,
      6.2,
      6.4,
      4.4,
      ['triceps', 'biceps'],
      pal,
      spriteKey: 'b_upper_arm',
      flipX: true,
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      elbL,
      wristL,
      4.4,
      4.6,
      3.0,
      ['forearms'],
      pal,
      spriteKey: 'b_forearm',
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      shoulderR,
      elbR,
      6.6,
      6.8,
      4.6,
      ['triceps', 'biceps'],
      pal,
      spriteKey: 'b_upper_arm',
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      elbR,
      wristR,
      4.6,
      4.8,
      3.2,
      ['forearms'],
      pal,
      spriteKey: 'b_forearm',
    );

    // Crossed bent lower legs in 3/4 rear angle (signature Chin-Up pose!)
    final kneeL = hipMid.translate(-10, 26);
    final kneeR = hipMid.translate(10, 28);
    final ankleL = kneeL.translate(16, 20);
    final ankleR = kneeR.translate(-12, 22);

    _drawLimbSegment(
      canvas,
      hipMid.translate(6, 4),
      kneeR,
      8.5,
      9.2,
      5.8,
      ['hamstrings', 'glutes'],
      pal,
      spriteKey: 'b_thigh',
      farDim: 0.14,
    );
    _drawLimbSegment(
      canvas,
      kneeR,
      ankleR,
      5.8,
      6.2,
      3.4,
      ['calves'],
      pal,
      spriteKey: 'b_calf',
      farDim: 0.14,
    );
    _drawStudioFoot(
      canvas,
      ankleR,
      leftDir: true,
      pal: pal,
      calfSpriteKey: 'b_calf',
    );

    _drawLimbSegment(
      canvas,
      hipMid.translate(-6, 4),
      kneeL,
      8.8,
      9.5,
      6.0,
      ['hamstrings', 'glutes'],
      pal,
      spriteKey: 'b_thigh',
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      kneeL,
      ankleL,
      6.0,
      6.4,
      3.4,
      ['calves'],
      pal,
      spriteKey: 'b_calf',
      flipX: true,
    );
    _drawStudioFoot(
      canvas,
      ankleL,
      leftDir: false,
      pal: pal,
      calfSpriteKey: 'b_calf',
    );

    // Sculpted rear V-back + charcoal shorts overlapping lumbar waist seam
    _drawFrontalTorso3D(
      canvas,
      hipMid,
      shoulderL,
      shoulderR,
      pal,
      isBack: true,
    );
    _drawShorts3D(canvas, hipMid, 14, 12, pal, isBack: true);

    _drawShoulderCap(
      canvas,
      shoulderL,
      7.2,
      pal,
      upperArmSpriteKey: 'b_upper_arm',
    );
    _drawShoulderCap(
      canvas,
      shoulderR,
      7.6,
      pal,
      upperArmSpriteKey: 'b_upper_arm',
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
    _drawLimbSegment(
      canvas,
      sh.translate(-4, 2),
      const Offset(96, 108),
      5.4,
      5.6,
      4.0,
      ['shoulders'],
      pal,
      spriteKey: 's_upper_arm',
      flipX: true,
      isUpperArm: true,
      farDim: 0.14,
    );
    _drawLimbSegment(
      canvas,
      const Offset(96, 108),
      const Offset(92, 129),
      4.0,
      4.2,
      2.8,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
      flipX: true,
      farDim: 0.14,
    );
    _drawLimbSegment(
      canvas,
      hip.translate(-4, 4),
      const Offset(140, 122),
      7.8,
      8.2,
      5.6,
      ['quadriceps'],
      pal,
      spriteKey: 's_thigh',
      flipX: true,
      farDim: 0.14,
    );
    _drawLimbSegment(
      canvas,
      const Offset(140, 122),
      const Offset(164, 132),
      5.2,
      5.4,
      3.0,
      ['calves'],
      pal,
      spriteKey: 's_calf',
      flipX: true,
      farDim: 0.14,
    );

    // Planted tripod leg
    _drawLimbSegment(
      canvas,
      hip.translate(6, 4),
      const Offset(170, 138),
      8.6,
      9.2,
      6.2,
      ['hamstrings'],
      pal,
      spriteKey: 's_thigh',
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      const Offset(170, 138),
      const Offset(180, 172),
      6.0,
      6.4,
      3.4,
      ['calves'],
      pal,
      spriteKey: 's_calf',
      flipX: true,
    );
    _drawStudioFoot(
      canvas,
      const Offset(180, 172),
      leftDir: false,
      pal: pal,
      calfSpriteKey: 's_calf',
    );

    _drawSideTorso3D(canvas, hip, sh, 1.38, pal, emphasizeBack: true);
    final rowAngle = math.atan2(sh.dy - hip.dy, sh.dx - hip.dx) + math.pi / 2;
    _drawShorts3D(
      canvas,
      hip,
      12,
      10,
      pal,
      isSide: true,
      angle: rowAngle,
      flipX: true,
    );
    _drawHead3D(canvas, sh, head, pal, isSide: true, flipX: true);

    final elb = Offset.lerp(
      const Offset(112, 114),
      const Offset(128, 70),
      rep,
    )!;
    final wrist = Offset(elb.dx - 4, elb.dy + 26);

    _drawPerspectiveDumbbell(canvas, wrist, 1.0, pal);
    _drawLimbSegment(
      canvas,
      sh,
      elb,
      6.6,
      7.0,
      4.8,
      ['biceps', 'back'],
      pal,
      spriteKey: 's_upper_arm',
      flipX: true,
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      elb,
      wrist,
      4.6,
      4.8,
      3.2,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
      flipX: true,
    );
    _drawShoulderCap(canvas, sh, 7.6, pal, upperArmSpriteKey: 's_upper_arm');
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
    _drawLimbSegment(
      canvas,
      hip,
      kneeBack,
      7.6,
      8.2,
      5.4,
      ['quadriceps', 'hamstrings'],
      pal,
      spriteKey: 's_thigh',
      farDim: 0.16,
    );
    _drawLimbSegment(
      canvas,
      kneeBack,
      ankleBack,
      5.2,
      5.6,
      3.2,
      ['calves'],
      pal,
      spriteKey: 's_calf',
      farDim: 0.16,
    );
    _drawStudioFoot(
      canvas,
      ankleBack,
      leftDir: false,
      pal: pal,
      calfSpriteKey: 's_calf',
    );

    _drawLimbSegment(
      canvas,
      shoulder,
      elbowL,
      5.6,
      6.0,
      4.2,
      ['biceps', 'triceps', 'shoulders'],
      pal,
      spriteKey: 's_upper_arm',
      isUpperArm: true,
      farDim: 0.16,
    );
    _drawLimbSegment(
      canvas,
      elbowL,
      wristL,
      4.2,
      4.4,
      2.8,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
      farDim: 0.16,
    );

    // Near leg drawn before shorts so compression hem cleanly anchors hips
    _drawLimbSegment(
      canvas,
      hip,
      kneeFront,
      8.6,
      9.4,
      5.8,
      ['quadriceps', 'hamstrings', 'glutes'],
      pal,
      spriteKey: 's_thigh',
    );
    _drawLimbSegment(
      canvas,
      kneeFront,
      ankleFront,
      5.6,
      6.2,
      3.4,
      ['calves'],
      pal,
      spriteKey: 's_calf',
    );
    _drawStudioFoot(
      canvas,
      ankleFront,
      leftDir: false,
      pal: pal,
      calfSpriteKey: 's_calf',
    );

    _drawSideTorso3D(canvas, hip, shoulder, torsoRad, pal);
    _drawShorts3D(canvas, hip, 12, 10, pal, isSide: true, angle: torsoRad);
    _drawHead3D(canvas, shoulder, head, pal, isSide: true);

    // Near arm + Deltoid cap
    _drawLimbSegment(
      canvas,
      shoulder,
      elbowR,
      6.4,
      6.8,
      4.6,
      ['biceps', 'triceps', 'shoulders'],
      pal,
      spriteKey: 's_upper_arm',
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      elbowR,
      wristR,
      4.6,
      4.8,
      3.0,
      ['forearms'],
      pal,
      spriteKey: 's_forearm',
    );
    _drawShoulderCap(
      canvas,
      shoulder,
      7.4,
      pal,
      upperArmSpriteKey: 's_upper_arm',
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

    final thighSprite = isBack ? 'b_thigh' : 'f_thigh';
    final calfSprite = isBack ? 'b_calf' : 'f_calf';
    final upperSprite = isBack ? 'b_upper_arm' : 'f_upper_arm';
    final forearmSprite = isBack ? 'b_forearm' : 'f_forearm';

    final legMuscle = isBack ? ['hamstrings', 'glutes'] : ['quadriceps'];
    _drawLimbSegment(
      canvas,
      hipL,
      kneeL,
      8.6,
      9.4,
      5.6,
      legMuscle,
      pal,
      spriteKey: thighSprite,
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      hipR,
      kneeR,
      8.6,
      9.4,
      5.6,
      legMuscle,
      pal,
      spriteKey: thighSprite,
    );
    _drawLimbSegment(
      canvas,
      kneeL,
      ankleL,
      5.6,
      6.2,
      3.2,
      ['calves'],
      pal,
      spriteKey: calfSprite,
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      kneeR,
      ankleR,
      5.6,
      6.2,
      3.2,
      ['calves'],
      pal,
      spriteKey: calfSprite,
    );
    _drawStudioFoot(
      canvas,
      ankleL,
      leftDir: true,
      pal: pal,
      calfSpriteKey: calfSprite,
    );
    _drawStudioFoot(
      canvas,
      ankleR,
      leftDir: false,
      pal: pal,
      calfSpriteKey: calfSprite,
    );

    _drawFrontalTorso3D(canvas, hip, shoulderL, shoulderR, pal, isBack: isBack);
    _drawShorts3D(canvas, hip, 15, 12, pal, isBack: isBack, angle: tiltRad);
    _drawHead3D(canvas, shoulderMid, head, pal, isBack: isBack);

    final armMuscle = isBack
        ? ['triceps', 'biceps', 'shoulders']
        : ['biceps', 'triceps', 'shoulders'];
    _drawLimbSegment(
      canvas,
      shoulderL,
      armL.$1,
      6.0,
      6.4,
      4.4,
      armMuscle,
      pal,
      spriteKey: upperSprite,
      flipX: true,
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      armL.$1,
      armL.$2,
      4.4,
      4.6,
      2.9,
      ['forearms'],
      pal,
      spriteKey: forearmSprite,
      flipX: true,
    );
    _drawLimbSegment(
      canvas,
      shoulderR,
      armR.$1,
      6.0,
      6.4,
      4.4,
      armMuscle,
      pal,
      spriteKey: upperSprite,
      isUpperArm: true,
    );
    _drawLimbSegment(
      canvas,
      armR.$1,
      armR.$2,
      4.4,
      4.6,
      2.9,
      ['forearms'],
      pal,
      spriteKey: forearmSprite,
    );

    _drawShoulderCap(
      canvas,
      shoulderL,
      7.2,
      pal,
      upperArmSpriteKey: upperSprite,
    );
    _drawShoulderCap(
      canvas,
      shoulderR,
      7.2,
      pal,
      upperArmSpriteKey: upperSprite,
    );

    _paintFrontalImplement(canvas, pal, armL.$2, armR.$2);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 3D ÉCORCHÉ SCULPTING & ZBRUSH SPRITE HELPERS
  // ───────────────────────────────────────────────────────────────────────────
  static const Map<String, ({double topFrac, double bodyFrac})> _limbMetrics = {
    'f_upper_arm': (topFrac: 0.2000, bodyFrac: 0.6667),
    'f_forearm': (topFrac: 0.1078, bodyFrac: 0.4902),
    'f_thigh': (topFrac: 0.0317, bodyFrac: 0.7937),
    'f_calf': (topFrac: 0.1139, bodyFrac: 0.6329),
    'b_upper_arm': (topFrac: 0.1892, bodyFrac: 0.6757),
    'b_forearm': (topFrac: 0.1146, bodyFrac: 0.5208),
    'b_thigh': (topFrac: 0.0394, bodyFrac: 0.7874),
    'b_calf': (topFrac: 0.1184, bodyFrac: 0.6579),
    's_upper_arm': (topFrac: 0.1892, bodyFrac: 0.6757),
    's_forearm': (topFrac: 0.0976, bodyFrac: 0.4878),
    's_thigh': (topFrac: 0.0394, bodyFrac: 0.7874),
    's_calf': (topFrac: 0.1039, bodyFrac: 0.6494),
  };

  void _paintTintedSprite(
    Canvas canvas,
    ui.Image img,
    Rect dst,
    List<({Rect fracRect, Color color, double overlayAlpha})> masks, {
    double farDim = 0.0,
  }) {
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    final imgPaint = Paint()..filterQuality = FilterQuality.medium;

    if (masks.isEmpty && farDim <= 0.0) {
      canvas.drawImageRect(img, src, dst, imgPaint);
      return;
    }

    canvas.saveLayer(dst.inflate(2), Paint());
    canvas.drawImageRect(img, src, dst, imgPaint);

    for (final m in masks) {
      final zone = Rect.fromLTWH(
        dst.left + dst.width * m.fracRect.left,
        dst.top + dst.height * m.fracRect.top,
        dst.width * m.fracRect.width,
        dst.height * m.fracRect.height,
      );
      canvas.drawOval(
        zone,
        Paint()
          ..blendMode = BlendMode.color
          ..shader = RadialGradient(
            colors: [m.color, m.color.withValues(alpha: 0.0)],
            stops: const [0.45, 1.0],
          ).createShader(zone),
      );
      canvas.drawOval(
        zone,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = RadialGradient(
            colors: [
              m.color.withValues(alpha: m.overlayAlpha),
              m.color.withValues(alpha: 0.0),
            ],
            stops: const [0.35, 1.0],
          ).createShader(zone),
      );
    }

    if (farDim > 0.0) {
      canvas.drawRect(
        dst,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..color = const Color(0xFF334155).withValues(alpha: farDim),
      );
    }

    // Clip glow strictly back inside the ZBrush alpha silhouette.
    canvas.drawImageRect(img, src, dst, Paint()..blendMode = BlendMode.dstIn);
    canvas.restore();
  }

  List<({Rect fracRect, Color color, double overlayAlpha})> _limbMasksFor(
    String spriteKey,
    List<String> slugs,
    _EcorchePalette pal, {
    bool isUpperArm = false,
  }) {
    final masks = <({Rect fracRect, Color color, double overlayAlpha})>[];
    void addTint(Rect rect, Color? tint, {required bool primary}) {
      if (tint == null) return;
      masks.add((
        fracRect: rect,
        color: tint,
        overlayAlpha: primary ? 0.25 : 0.14,
      ));
    }

    if (isUpperArm) {
      final deltoid = pal.tintFor('shoulders');
      if (deltoid != null) {
        addTint(
          const Rect.fromLTWH(0.08, 0.02, 0.84, 0.36),
          deltoid,
          primary: pal.isPrimarySlug('shoulders'),
        );
      }
      if (spriteKey == 's_upper_arm') {
        final tri = pal.tintFor('triceps');
        if (tri != null) {
          addTint(
            const Rect.fromLTWH(0.04, 0.28, 0.54, 0.56),
            tri,
            primary: pal.isPrimarySlug('triceps'),
          );
        }
        final bi = pal.tintFor('biceps');
        if (bi != null) {
          addTint(
            const Rect.fromLTWH(0.42, 0.26, 0.54, 0.56),
            bi,
            primary: pal.isPrimarySlug('biceps'),
          );
        }
      } else {
        final armTint = pal.tintForAny(slugs);
        if (armTint != null) {
          addTint(
            const Rect.fromLTWH(0.08, 0.28, 0.84, 0.56),
            armTint,
            primary: slugs.contains(pal.primarySlug),
          );
        }
      }
      return masks;
    }

    final tint = pal.tintForAny(slugs);
    if (tint == null) return masks;
    final isPrimary = slugs.contains(pal.primarySlug);

    if (spriteKey.endsWith('_calf')) {
      // Keep tendons & sculpted foot clean neutral bone grey.
      addTint(
        const Rect.fromLTWH(0.08, 0.14, 0.84, 0.48),
        tint,
        primary: isPrimary,
      );
    } else if (spriteKey.endsWith('_forearm')) {
      // Highlight forearm belly while preserving wrist tendons and fingers.
      addTint(
        const Rect.fromLTWH(0.10, 0.10, 0.80, 0.46),
        tint,
        primary: isPrimary,
      );
    } else if (spriteKey.endsWith('_thigh')) {
      if (pal.tintFor('glutes') != null && slugs.contains('glutes')) {
        addTint(
          const Rect.fromLTWH(0.06, 0.0, 0.88, 0.38),
          pal.tintFor('glutes'),
          primary: pal.isPrimarySlug('glutes'),
        );
      }
      final quadOrHam = pal.tintForAny(
        slugs.where((s) => s != 'glutes').toList(),
      );
      if (quadOrHam != null) {
        addTint(
          const Rect.fromLTWH(0.06, 0.08, 0.88, 0.72),
          quadOrHam,
          primary: slugs.where((s) => s != 'glutes').contains(pal.primarySlug),
        );
      }
    }
    return masks;
  }

  bool _tryDrawSpriteLimb(
    Canvas canvas, {
    required String spriteKey,
    required Offset pA,
    required Offset pB,
    required List<String> slugs,
    required _EcorchePalette pal,
    double widthMultiplier = 1.0,
    bool flipX = false,
    bool isUpperArm = false,
    double farDim = 0.0,
  }) {
    final img = ExerciseSpriteAtlas.get(spriteKey);
    final metrics = _limbMetrics[spriteKey];
    if (img == null || metrics == null) return false;

    final diff = pB - pA;
    final len = diff.distance;
    if (len < 1.0) return true;

    final totalDrawH = len / metrics.bodyFrac;
    final topOffset = totalDrawH * metrics.topFrac;
    final drawW = totalDrawH * (img.width / img.height) * widthMultiplier;
    final angle = math.atan2(diff.dy, diff.dx) - math.pi / 2;

    canvas.save();
    canvas.translate(pA.dx, pA.dy);
    canvas.rotate(angle);
    if (flipX) {
      canvas.scale(-1.0, 1.0);
    }
    final dst = Rect.fromLTWH(-drawW / 2.0, -topOffset, drawW, totalDrawH);
    final masks = _limbMasksFor(spriteKey, slugs, pal, isUpperArm: isUpperArm);
    _paintTintedSprite(canvas, img, dst, masks, farDim: farDim);
    canvas.restore();
    return true;
  }

  void _drawLimbSegment(
    Canvas canvas,
    Offset p1,
    Offset p2,
    double r1,
    double rMid,
    double r2,
    List<String> slugs,
    _EcorchePalette pal, {
    required String spriteKey,
    double widthMultiplier = 1.0,
    bool flipX = false,
    bool isUpperArm = false,
    double farDim = 0.0,
  }) {
    if (_tryDrawSpriteLimb(
      canvas,
      spriteKey: spriteKey,
      pA: p1,
      pB: p2,
      slugs: slugs,
      pal: pal,
      widthMultiplier: widthMultiplier,
      flipX: flipX,
      isUpperArm: isUpperArm,
      farDim: farDim,
    )) {
      return;
    }
    _drawBellyLimb(canvas, p1, p2, r1, rMid, r2, pal.shaderForAny(slugs), pal);
  }

  void _drawShoulderCap(
    Canvas canvas,
    Offset shoulder,
    double radius,
    _EcorchePalette pal, {
    required String upperArmSpriteKey,
  }) {
    if (ExerciseSpriteAtlas.get(upperArmSpriteKey) != null) {
      return;
    }
    canvas.drawCircle(
      shoulder,
      radius,
      Paint()..shader = pal.circleShader(shoulder, radius, 'shoulders'),
    );
  }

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
    final spriteKey = isBack ? 'b_torso' : 'f_torso';
    final img = ExerciseSpriteAtlas.get(spriteKey);
    if (img != null) {
      final shoulderMid = Offset.lerp(shoulderL, shoulderR, 0.5)!;
      final vec = shoulderMid - hip;
      final torsoLen = math.max(16.0, vec.distance);
      final shoulderSpan = math.max(24.0, (shoulderR - shoulderL).distance);
      final drawW = shoulderSpan * 1.18;
      final drawH = torsoLen * 1.18;
      final angle = math.atan2(vec.dy, vec.dx) + math.pi / 2;

      final masks = <({Rect fracRect, Color color, double overlayAlpha})>[];
      void add(Rect r, String slug) {
        final t = pal.tintFor(slug);
        if (t != null) {
          masks.add((
            fracRect: r,
            color: t,
            overlayAlpha: pal.isPrimarySlug(slug) ? 0.26 : 0.15,
          ));
        }
      }

      if (isBack) {
        add(const Rect.fromLTWH(0.16, 0.04, 0.68, 0.44), 'traps');
        add(const Rect.fromLTWH(0.06, 0.24, 0.88, 0.52), 'back');
        add(const Rect.fromLTWH(0.06, 0.34, 0.88, 0.44), 'lats');
        add(const Rect.fromLTWH(0.28, 0.64, 0.44, 0.32), 'lower_back');
      } else {
        add(const Rect.fromLTWH(0.06, 0.14, 0.44, 0.34), 'chest');
        add(const Rect.fromLTWH(0.50, 0.14, 0.44, 0.34), 'chest');
        add(const Rect.fromLTWH(0.20, 0.44, 0.60, 0.50), 'core');
        add(const Rect.fromLTWH(0.14, 0.01, 0.72, 0.16), 'traps');
      }

      canvas.save();
      canvas.translate(hip.dx, hip.dy);
      canvas.rotate(angle);
      final dst = Rect.fromLTRB(
        -drawW / 2.0,
        -drawH * 0.94,
        drawW / 2.0,
        drawH * 0.06,
      );
      _paintTintedSprite(canvas, img, dst, masks);
      canvas.restore();
      return;
    }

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
    final img = ExerciseSpriteAtlas.get('f_torso');
    if (img != null) {
      final vec = shoulderCenter - pelvis;
      final torsoLen = math.max(20.0, vec.distance);
      final angle = math.atan2(vec.dy, vec.dx) + math.pi / 2;
      final drawH = torsoLen * 1.15;
      final drawW = drawH * (img.width / img.height);
      final masks = <({Rect fracRect, Color color, double overlayAlpha})>[];
      final chestTint = pal.tintFor('chest');
      if (chestTint != null) {
        masks.add((
          fracRect: const Rect.fromLTWH(0.06, 0.14, 0.44, 0.34),
          color: chestTint,
          overlayAlpha: pal.isPrimarySlug('chest') ? 0.28 : 0.16,
        ));
        masks.add((
          fracRect: const Rect.fromLTWH(0.50, 0.14, 0.44, 0.34),
          color: chestTint,
          overlayAlpha: pal.isPrimarySlug('chest') ? 0.28 : 0.16,
        ));
      }
      final coreTint = pal.tintFor('core');
      if (coreTint != null) {
        masks.add((
          fracRect: const Rect.fromLTWH(0.20, 0.44, 0.60, 0.50),
          color: coreTint,
          overlayAlpha: pal.isPrimarySlug('core') ? 0.24 : 0.14,
        ));
      }

      canvas.save();
      canvas.translate(pelvis.dx, pelvis.dy);
      canvas.rotate(angle);
      final dst = Rect.fromLTRB(
        -drawW / 2.0,
        -drawH * 0.94,
        drawW / 2.0,
        drawH * 0.06,
      );
      _paintTintedSprite(canvas, img, dst, masks);
      canvas.restore();
      return;
    }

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
    final img = ExerciseSpriteAtlas.get('s_torso');
    if (img != null) {
      final vec = shoulder - hip;
      final torsoLen = math.max(20.0, vec.distance);
      final drawH = torsoLen * 1.18;
      final drawW = drawH * (img.width / img.height);
      final flipX = emphasizeBack && shoulder.dx < hip.dx;
      final angle = math.atan2(vec.dy, vec.dx) + math.pi / 2;

      final masks = <({Rect fracRect, Color color, double overlayAlpha})>[];
      void add(Rect r, String slug) {
        final t = pal.tintFor(slug);
        if (t != null) {
          masks.add((
            fracRect: r,
            color: t,
            overlayAlpha: pal.isPrimarySlug(slug) ? 0.26 : 0.15,
          ));
        }
      }

      add(const Rect.fromLTWH(0.06, 0.14, 0.50, 0.66), 'back');
      add(const Rect.fromLTWH(0.08, 0.28, 0.46, 0.52), 'lats');
      add(const Rect.fromLTWH(0.14, 0.04, 0.42, 0.24), 'traps');
      add(const Rect.fromLTWH(0.12, 0.58, 0.40, 0.36), 'lower_back');
      if (!emphasizeBack) {
        add(const Rect.fromLTWH(0.52, 0.20, 0.46, 0.30), 'chest');
        add(const Rect.fromLTWH(0.46, 0.46, 0.50, 0.50), 'core');
      }

      canvas.save();
      canvas.translate(hip.dx, hip.dy);
      canvas.rotate(angle);
      if (flipX) {
        canvas.scale(-1.0, 1.0);
      }
      final dst = Rect.fromLTRB(
        -drawW / 2.0,
        -drawH * 0.94,
        drawW / 2.0,
        drawH * 0.06,
      );
      _paintTintedSprite(canvas, img, dst, masks);
      canvas.restore();
      return;
    }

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
    _EcorchePalette pal, {
    bool isBack = false,
    bool isSide = false,
    double angle = 0.0,
    bool flipX = false,
  }) {
    final key = isSide ? 's_shorts' : (isBack ? 'b_shorts' : 'f_shorts');
    final img = ExerciseSpriteAtlas.get(key);
    if (img != null) {
      final w = halfW * 2.15;
      final h = w * (img.height / img.width);
      canvas.save();
      canvas.translate(hip.dx, hip.dy + halfH * 0.25);
      canvas.rotate(angle);
      if (flipX) {
        canvas.scale(-1.0, 1.0);
      }
      final dst = Rect.fromCenter(center: Offset.zero, width: w, height: h);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      return;
    }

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
    bool isSide = false,
    bool flipX = false,
  }) {
    final key = isSide ? 's_head' : (isBack ? 'b_head' : 'f_head');
    final img = ExerciseSpriteAtlas.get(key);
    if (img != null) {
      final vec = headCenter - neckStart;
      final angle = math.atan2(vec.dy, vec.dx) + math.pi / 2;
      const double drawH = 24.5;
      final drawW = drawH * (img.width / img.height);
      canvas.save();
      canvas.translate(neckStart.dx, neckStart.dy);
      canvas.rotate(angle);
      if (flipX) {
        canvas.scale(-1.0, 1.0);
      }
      final dst = Rect.fromLTWH(-drawW / 2.0, -drawH * 0.90, drawW, drawH);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      canvas.restore();
      return;
    }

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
    String? calfSpriteKey,
  }) {
    if (calfSpriteKey != null &&
        ExerciseSpriteAtlas.get(calfSpriteKey) != null) {
      return;
    }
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
        oldDelegate.compact != compact ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.atlasVersion != atlasVersion;
  }
}

class _EcorchePalette {
  _EcorchePalette({
    required this.primarySlug,
    required this.secondarySlugs,
    required this.pulse,
    Color? accentColor,
  }) {
    final baseAccent = accentColor ?? const Color(0xFFE85D3F);
    final activePeak = Color.lerp(baseAccent, Colors.white, 0.22 * pulse)!;
    final activeMid = baseAccent;
    final activeDeep = Color.lerp(baseAccent, Colors.black, 0.28)!;
    primaryTint = Color.lerp(baseAccent, Colors.white, 0.08 * pulse)!;
    secondaryTint = Color.lerp(baseAccent, const Color(0xFFF59E0B), 0.56)!;

    primaryColors = [activePeak, activeMid, activeDeep];
    secondaryColors = [
      Color.lerp(secondaryTint, Colors.white, 0.28)!,
      secondaryTint,
      Color.lerp(secondaryTint, Colors.black, 0.28)!,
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

  late final Color primaryTint;
  late final Color secondaryTint;
  late final List<Color> primaryColors;
  late final List<Color> secondaryColors;
  late final List<Color> neutralColors;
  late final Paint outline;
  late final Paint groove;
  late final Paint neckStroke;
  late final Paint steelStroke;
  late final Paint barChrome;

  bool isPrimarySlug(String slug) => slug == primarySlug;

  Color? tintFor(String slug) {
    if (slug == primarySlug) return primaryTint;
    if (secondarySlugs.contains(slug)) return secondaryTint;
    return null;
  }

  Color? tintForAny(List<String> slugs) {
    if (slugs.contains(primarySlug)) return primaryTint;
    for (final s in slugs) {
      if (secondarySlugs.contains(s)) return secondaryTint;
    }
    return null;
  }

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
