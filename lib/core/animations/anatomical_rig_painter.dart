import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// High-craft articulated 2D anatomical figure, muscle highlighter,
/// gym apparatus, and implement painter rendering inside a canonical 260x200 stage.
class AnatomicalRigPainter extends CustomPainter {
  const AnatomicalRigPainter({
    required this.spec,
    required this.progress,
    required this.cyclePhase,
    required this.isDark,
    this.compact = false,
  });

  final ExerciseAnimationSpec spec;

  /// Linear loop phase `0.0 -> 1.0`.
  final double progress;

  /// Normalized movement phase after easing (`0.0` = startPose, `1.0` = endPose).
  final double cyclePhase;
  final bool isDark;
  final bool compact;

  static const double stageW = 260.0;
  static const double stageH = 200.0;
  static const double floorY = 174.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / stageW, size.height / stageH);
    final ox = (size.width - stageW * scale) / 2.0;
    final oy = (size.height - stageH * scale) / 2.0;

    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(scale, scale);

    final palette = _StudioPalette(
      isDark: isDark,
      primarySlug: spec.primaryMuscleSlug,
      secondarySlugs: spec.secondaryMuscleSlugs,
      pulse: (0.65 + 0.35 * cyclePhase).clamp(0.0, 1.0),
    );

    // Subtle studio floor horizon & grounding shadow.
    if (!compact) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(130, floorY + 2),
          width: 128,
          height: 12,
        ),
        Paint()..color = palette.floorShadow,
      );
      canvas.drawLine(
        const Offset(26, floorY + 2),
        const Offset(234, floorY + 2),
        Paint()
          ..color = palette.floorLine
          ..strokeWidth = 1.2,
      );
    }

    final pose = _interpolatedPose();

    switch (spec.view) {
      case BodyView.side:
        _paintSideScene(canvas, pose, palette);
      case BodyView.benchBrace:
        _paintBenchBraceRow(canvas, palette);
      case BodyView.front:
      case BodyView.back:
        _paintFrontalScene(
          canvas,
          pose,
          palette,
          isBack: spec.view == BodyView.back,
        );
    }

    canvas.restore();
  }

  KinematicPose _interpolatedPose() {
    switch (spec.cycleMode) {
      case CycleMode.smoothRep:
        final eased = Curves.easeInOutCubic.transform(
          cyclePhase.clamp(0.0, 1.0),
        );
        return KinematicPose.lerp(spec.startPose, spec.endPose, eased);
      case CycleMode.alternating:
        final wave = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, wave);
      case CycleMode.circular:
        final wave = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, wave);
      case CycleMode.isometricPulse:
        final breath = 0.5 - 0.5 * math.cos(progress * math.pi * 2.0);
        return KinematicPose.lerp(spec.startPose, spec.endPose, breath);
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 1. SAGITTAL SIDE VIEW (Bench, Squat, Deadlift, Row, Pushdown, Skullcrusher)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintSideScene(
    Canvas canvas,
    KinematicPose pose,
    _StudioPalette palette,
  ) {
    const double torsoLen = 44;
    const double upperArmLen = 25;
    const double forearmLen = 23;
    const double thighLen = 33;
    const double shinLen = 33;

    // Ground pelvis cleanly based on posture.
    final isSupineOrProne = pose.torsoTiltDeg.abs() > 74;
    final basePelvisY = isSupineOrProne ? 114.0 : 106.0;
    final hip = Offset(128.0 + pose.pelvisDx, basePelvisY + pose.pelvisDy);

    final torsoRad = pose.torsoTiltDeg * math.pi / 180.0;
    final shoulder = Offset(
      hip.dx + math.sin(torsoRad) * torsoLen,
      hip.dy - math.cos(torsoRad) * torsoLen,
    );
    final neckEnd = Offset(
      shoulder.dx + math.sin(torsoRad) * 7,
      shoulder.dy - math.cos(torsoRad) * 7,
    );
    final headCenter = Offset(
      neckEnd.dx + math.sin(torsoRad) * 9.5,
      neckEnd.dy - math.cos(torsoRad) * 9.5,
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
        : kneeFront.translate(-4, -2);
    final ankleBack = hasSplit
        ? limbDown(kneeBack, shinLen, pose.secondaryShinDeg)
        : ankleFront.translate(-4, -2);

    final elbowL = limbDown(shoulder, upperArmLen, pose.upperArmLDeg);
    final wristL = limbDown(elbowL, forearmLen, pose.forearmLDeg);

    final elbowR = limbDown(shoulder, upperArmLen, pose.upperArmRDeg);
    final wristR = limbDown(elbowR, forearmLen, pose.forearmRDeg);

    // Draw background apparatus first.
    _paintSideApparatus(
      canvas: canvas,
      palette: palette,
      hip: hip,
      shoulder: shoulder,
      ankleFront: ankleFront,
      wristMain: wristR,
      handAnchors: [wristL, wristR],
    );

    // Far limb layer (back leg + far arm) slightly shaded for depth clarity.
    _drawSculptedLimb(
      canvas,
      hip,
      kneeBack,
      7.2,
      6.4,
      5.0,
      palette.paintForAny(['quadriceps', 'hamstrings'], dim: true),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      kneeBack,
      ankleBack,
      5.0,
      4.8,
      3.0,
      palette.paintFor('calves', dim: true),
      palette.outline,
    );
    _drawFoot(
      canvas,
      ankleBack,
      facingRight: true,
      paint: palette.shoeDim,
      outline: palette.outline,
    );

    _drawSculptedLimb(
      canvas,
      shoulder,
      elbowL,
      5.4,
      5.2,
      4.0,
      palette.paintForAny(['biceps', 'triceps'], dim: true),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      elbowL,
      wristL,
      4.0,
      3.8,
      2.6,
      palette.paintFor('forearms', dim: true),
      palette.outline,
    );

    // Athletic shorts at pelvis.
    _drawPelvisShorts(canvas, hip, 11.5, palette);

    // Sculpted side torso (showing back contour vs front chest & abs!).
    _drawSideTorso(canvas, hip, shoulder, torsoRad, palette);

    // Near leg (quads/hams highlighted cleanly).
    _drawSculptedLimb(
      canvas,
      hip,
      kneeFront,
      8.0,
      7.2,
      5.4,
      palette.paintForAny(['quadriceps', 'hamstrings', 'glutes']),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      kneeFront,
      ankleFront,
      5.4,
      5.2,
      3.2,
      palette.paintFor('calves'),
      palette.outline,
    );
    _drawFoot(
      canvas,
      ankleFront,
      facingRight: true,
      paint: palette.shoe,
      outline: palette.outline,
    );

    // Neck & Head.
    _drawHeadAndNeck(
      canvas,
      shoulder,
      headCenter,
      torsoRad,
      palette,
      sideFacing: true,
    );

    // Near arm + sculpted shoulder deltoid cap.
    _drawSculptedLimb(
      canvas,
      shoulder,
      elbowR,
      5.8,
      5.6,
      4.2,
      palette.paintForAny(['biceps', 'triceps']),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      elbowR,
      wristR,
      4.2,
      4.0,
      2.8,
      palette.paintFor('forearms'),
      palette.outline,
    );
    canvas.drawCircle(shoulder, 7.0, palette.paintFor('shoulders'));
    canvas.drawCircle(shoulder, 7.0, palette.outline);
    canvas.drawCircle(wristR, 3.0, palette.handFill);

    // Foreground implement (Barbell / Dumbbells / Kettlebell / Cable Handle / Rope).
    _paintSideImplement(
      canvas: canvas,
      palette: palette,
      wristL: wristL,
      wristR: wristR,
      shoulder: shoulder,
      hip: hip,
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 2. ONE-ARM BENCH BRACE VIEW (Dumbbell Row — matching Reference Screenshot)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintBenchBraceRow(Canvas canvas, _StudioPalette palette) {
    final rep = Curves.easeInOutCubic.transform(cyclePhase.clamp(0.0, 1.0));
    // Padded flat bench rendered at a crisp 3/4 diagonal angle.
    const benchLeft = Offset(72, 128);
    const benchRight = Offset(188, 120);

    _drawBenchStructure(canvas, benchLeft, benchRight, 8, palette);

    // Braced posture: left knee planted on bench seat, left arm straight down to bench edge.
    const hip = Offset(158, 102);
    const shoulder = Offset(112, 92);
    const head = Offset(94, 84);
    const braceHand = Offset(102, 123);
    const benchKnee = Offset(146, 121);
    const benchAnkle = Offset(174, 134);
    const floorKnee = Offset(172, 136);
    const floorAnkle = Offset(180, 170);

    // Rear support leg (knee on bench).
    _drawSculptedLimb(
      canvas,
      hip,
      benchKnee,
      7.5,
      6.8,
      5.0,
      palette.neutralMuscleDim,
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      benchKnee,
      benchAnkle,
      5.0,
      4.6,
      3.0,
      palette.neutralMuscleDim,
      palette.outline,
    );
    // Support arm braced on bench pad.
    _drawSculptedLimb(
      canvas,
      shoulder,
      const Offset(106, 108),
      5.0,
      4.8,
      3.8,
      palette.paintFor('shoulders', dim: true),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      const Offset(106, 108),
      braceHand,
      3.8,
      3.6,
      2.6,
      palette.paintFor('forearms', dim: true),
      palette.outline,
    );

    // Tripod planted floor leg.
    _drawPelvisShorts(canvas, hip, 11.5, palette);
    _drawSculptedLimb(
      canvas,
      hip,
      floorKnee,
      8.0,
      7.2,
      5.2,
      palette.neutralMuscle,
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      floorKnee,
      floorAnkle,
      5.4,
      5.0,
      3.2,
      palette.neutralMuscle,
      palette.outline,
    );
    _drawFoot(
      canvas,
      floorAnkle,
      facingRight: true,
      paint: palette.shoe,
      outline: palette.outline,
    );

    // Horizontal braced torso highlighting Upper Back / Lats cleanly.
    _drawSideTorso(canvas, hip, shoulder, 1.38, palette, emphasizeBack: true);
    _drawHeadAndNeck(canvas, shoulder, head, 1.38, palette, sideFacing: false);

    // Working rowing arm driving elbow UP-BACK smoothly along ribcage.
    final elbow = Offset.lerp(
      const Offset(115, 118),
      const Offset(132, 74),
      rep,
    )!;
    final wrist = Offset(elbow.dx - 4, elbow.dy + 24);

    // Dumbbell right under wrist.
    _drawSideDumbbell(canvas, wrist, palette);

    _drawSculptedLimb(
      canvas,
      shoulder,
      elbow,
      6.0,
      5.8,
      4.4,
      palette.paintForAny(['biceps', 'back']),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      elbow,
      wrist,
      4.2,
      4.0,
      2.8,
      palette.paintFor('forearms'),
      palette.outline,
    );
    canvas.drawCircle(shoulder, 7.2, palette.paintFor('shoulders'));
    canvas.drawCircle(shoulder, 7.2, palette.outline);
    canvas.drawCircle(wrist, 3.0, palette.handFill);
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 3. FRONT / BACK VIEW (Pull-Up, Chin-Up, Lat Pulldown, Curl, Lateral Raise)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintFrontalScene(
    Canvas canvas,
    KinematicPose pose,
    _StudioPalette palette, {
    required bool isBack,
  }) {
    const double cx = 130.0;

    // Grounding vs fixed overhead pull-up bar kinematics.
    final isBarHang =
        spec.apparatus == ApparatusType.pullUpRig ||
        spec.apparatus == ApparatusType.dipStation;
    final seatedSquish = pose.squatDepth * 14.0;
    final pelvisY = isBarHang
        ? 100.0 + pose.pelvisDy
        : 102.0 + pose.pelvisDy + seatedSquish;
    final hip = Offset(cx + pose.pelvisDx, pelvisY);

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

    // Legs (with squat knee flare & athletic stance spread).
    const hipHalfW = 9.5;
    final footHalfW = 11.5 * pose.stanceSpread;
    final kneeOut = 15.0 * pose.stanceSpread * (0.45 + pose.squatDepth);
    final squatKneeDrop = 32.0 * (1.0 - pose.squatDepth * 0.42);
    final footY = math.min(floorY, hip.dy + 66.0 - pose.squatDepth * 20.0);

    final hipL = hip.translate(-hipHalfW, 0);
    final hipR = hip.translate(hipHalfW, 0);
    final kneeL = Offset(hip.dx - kneeOut, hip.dy + squatKneeDrop);
    final kneeR = Offset(hip.dx + kneeOut, hip.dy + squatKneeDrop);
    final ankleL = Offset(cx + pose.pelvisDx * 0.4 - footHalfW, footY);
    final ankleR = Offset(cx + pose.pelvisDx * 0.4 + footHalfW, footY);

    // Arms articulated cleanly in 2D frontal plane using abduction + elbow flex + adduction.
    (Offset, Offset) computeFrontalArm(
      Offset shoulderPos, {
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
        shoulderPos.dx + dir * math.sin(rad) * upperLen * (1.0 - adduct * 0.45),
        shoulderPos.dy + math.cos(rad) * upperLen,
      );

      // Elbow flexion curls forearm upward/inward toward shoulder/chin/overhead grip!
      final baseForeRad = rad;
      final curledForeAngle =
          isBarHang || spec.apparatus == ApparatusType.latMachine
          ? (math.pi * 0.98) // Pointing straight up to overhead bar!
          : (rad * 0.25 + math.pi * 0.92 * flex);
      final foreX =
          elbow.dx +
          dir *
              math.sin(baseForeRad * (1 - flex) + curledForeAngle * flex) *
              foreLen *
              (1 - adduct * 0.5);
      final foreY =
          elbow.dy +
          math.cos(baseForeRad * (1 - flex) + curledForeAngle * flex) * foreLen;
      final wrist = Offset(foreX - dir * adduct * 14.0, foreY);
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

    // Pin hands to stationary Pull-Up / Lat bar when appropriate!
    var wristL = armL.$2;
    var wristR = armR.$2;
    var elbowL = armL.$1;
    var elbowR = armR.$1;

    if (spec.apparatus == ApparatusType.pullUpRig) {
      const fixedBarY = 30.0;
      final gripW = 24.0 * spec.gripWidthScale;
      wristL = Offset(cx - gripW, fixedBarY);
      wristR = Offset(cx + gripW, fixedBarY);
      elbowL = Offset(
        (shoulderL.dx + wristL.dx) / 2 - 7,
        (shoulderL.dy + wristL.dy) / 2 + 4,
      );
      elbowR = Offset(
        (shoulderR.dx + wristR.dx) / 2 + 7,
        (shoulderR.dy + wristR.dy) / 2 + 4,
      );
    }

    // Background apparatus (Pull-up rack, Lat station, Cable towers, Upright bench, Squat rack).
    _paintFrontalApparatus(
      canvas: canvas,
      palette: palette,
      hip: hip,
      wristL: wristL,
      wristR: wristR,
      fixedBarY: 30.0,
    );

    // Legs & Shoes.
    final legMuscle = isBack ? ['hamstrings', 'glutes'] : ['quadriceps'];
    _drawSculptedLimb(
      canvas,
      hipL,
      kneeL,
      8.0,
      7.2,
      5.2,
      palette.paintForAny(legMuscle),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      hipR,
      kneeR,
      8.0,
      7.2,
      5.2,
      palette.paintForAny(legMuscle),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      kneeL,
      ankleL,
      5.4,
      5.2,
      3.0,
      palette.paintFor('calves'),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      kneeR,
      ankleR,
      5.4,
      5.2,
      3.0,
      palette.paintFor('calves'),
      palette.outline,
    );
    _drawFoot(
      canvas,
      ankleL,
      facingRight: false,
      paint: palette.shoe,
      outline: palette.outline,
    );
    _drawFoot(
      canvas,
      ankleR,
      facingRight: true,
      paint: palette.shoe,
      outline: palette.outline,
    );

    // Glutes / Athletic Shorts + Anatomical Torso (Front pecs/abs vs Back lats/traps!).
    _drawPelvisShorts(canvas, hip, 14.5, palette, frontal: true);
    _drawFrontalTorso(
      canvas,
      hip,
      shoulderL,
      shoulderR,
      palette,
      isBack: isBack,
    );

    // Head & Neck.
    _drawHeadAndNeck(
      canvas,
      shoulderMid,
      head,
      tiltRad,
      palette,
      sideFacing: false,
      isBack: isBack,
    );

    // Left & Right Arms + Deltoid Caps.
    final upperArmMuscle = isBack
        ? ['triceps', 'biceps']
        : ['biceps', 'triceps'];
    _drawSculptedLimb(
      canvas,
      shoulderL,
      elbowL,
      5.6,
      5.4,
      4.0,
      palette.paintForAny(upperArmMuscle),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      elbowL,
      wristL,
      4.0,
      3.8,
      2.7,
      palette.paintFor('forearms'),
      palette.outline,
    );

    _drawSculptedLimb(
      canvas,
      shoulderR,
      elbowR,
      5.6,
      5.4,
      4.0,
      palette.paintForAny(upperArmMuscle),
      palette.outline,
    );
    _drawSculptedLimb(
      canvas,
      elbowR,
      wristR,
      4.0,
      3.8,
      2.7,
      palette.paintFor('forearms'),
      palette.outline,
    );

    canvas.drawCircle(shoulderL, 6.8, palette.paintFor('shoulders'));
    canvas.drawCircle(shoulderL, 6.8, palette.outline);
    canvas.drawCircle(shoulderR, 6.8, palette.paintFor('shoulders'));
    canvas.drawCircle(shoulderR, 6.8, palette.outline);

    canvas.drawCircle(wristL, 3.0, palette.handFill);
    canvas.drawCircle(wristR, 3.0, palette.handFill);

    // Foreground implements (Barbell, EZ Bar, Dumbbells, Kettlebell, Lat Bar, Rope, Plate).
    _paintFrontalImplement(
      canvas,
      palette,
      wristL,
      wristR,
      shoulderL,
      shoulderR,
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // APPARATUS PAINTERS
  // ───────────────────────────────────────────────────────────────────────────
  void _paintSideApparatus({
    required Canvas canvas,
    required _StudioPalette palette,
    required Offset hip,
    required Offset shoulder,
    required Offset ankleFront,
    required Offset wristMain,
    required List<Offset> handAnchors,
  }) {
    switch (spec.apparatus) {
      case ApparatusType.flatBench:
      case ApparatusType.inclineBench:
      case ApparatusType.declineBench:
        final backEnd = shoulder.translate(-8, 7);
        final seatEnd = hip.translate(8, 7);
        _drawBenchStructure(canvas, backEnd, seatEnd, 8, palette);
      case ApparatusType.uprightBench:
        _drawBenchStructure(
          canvas,
          hip.translate(-8, 12),
          hip.translate(16, 12),
          7,
          palette,
        );
        // Upright backrest pad.
        _drawBenchStructure(
          canvas,
          shoulder.translate(-12, -2),
          hip.translate(-10, 6),
          6,
          palette,
          drawLegs: false,
        );
      case ApparatusType.preacherBench:
        _drawBenchStructure(
          canvas,
          hip.translate(-14, 12),
          hip.translate(12, 12),
          7,
          palette,
        );
        // Angled preacher arm pad.
        _drawBenchStructure(
          canvas,
          hip.translate(18, -28),
          hip.translate(32, -8),
          7,
          palette,
          drawLegs: false,
        );
      case ApparatusType.hyperBench:
        canvas.drawLine(
          const Offset(80, floorY),
          Offset(hip.dx, hip.dy + 6),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(138, floorY),
          Offset(hip.dx + 4, hip.dy + 8),
          palette.frameStroke,
        );
        _drawBenchStructure(
          canvas,
          hip.translate(-8, 4),
          hip.translate(10, 6),
          7,
          palette,
          drawLegs: false,
        );
      case ApparatusType.squatRack:
      case ApparatusType.smithFrame:
        canvas.drawLine(
          const Offset(96, 26),
          const Offset(96, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(164, 26),
          const Offset(164, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(94, 28),
          const Offset(166, 28),
          palette.frameStroke,
        );
      case ApparatusType.pullUpRig:
      case ApparatusType.dipStation:
        canvas.drawLine(
          const Offset(82, 24),
          const Offset(82, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(178, 24),
          const Offset(178, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(80, 26),
          const Offset(180, 26),
          palette.frameHeavyStroke,
        );
        if (spec.apparatus == ApparatusType.dipStation) {
          canvas.drawLine(
            const Offset(96, 108),
            const Offset(164, 108),
            palette.frameHeavyStroke,
          );
        }
      case ApparatusType.cableHigh:
      case ApparatusType.cableMid:
      case ApparatusType.cableLow:
      case ApparatusType.latMachine:
      case ApparatusType.rowMachine:
      case ApparatusType.skiErg:
        const towerX = 212.0;
        canvas.drawRRect(
          RRect.fromLTRBR(
            towerX - 8,
            24,
            towerX + 8,
            floorY,
            const Radius.circular(3),
          ),
          palette.padFill,
        );
        final pulleyY = switch (spec.apparatus) {
          ApparatusType.cableHigh ||
          ApparatusType.latMachine ||
          ApparatusType.skiErg => 32.0,
          ApparatusType.cableMid => 96.0,
          ApparatusType.cableLow || ApparatusType.rowMachine => 152.0,
          _ => 96.0,
        };
        final pulley = Offset(towerX - 8, pulleyY);
        canvas.drawCircle(pulley, 4.5, palette.frameHeavyStroke);
        canvas.drawLine(pulley, wristMain, palette.cableStroke);
        if (spec.apparatus == ApparatusType.rowMachine ||
            spec.apparatus == ApparatusType.latMachine) {
          _drawBenchStructure(
            canvas,
            hip.translate(-16, 10),
            hip.translate(16, 10),
            7,
            palette,
          );
        }
      case ApparatusType.legPressMachine:
      case ApparatusType.hackSquatMachine:
        canvas.drawLine(
          const Offset(84, floorY),
          const Offset(196, 72),
          palette.frameHeavyStroke,
        );
        _drawBenchStructure(
          canvas,
          shoulder.translate(-10, 6),
          hip.translate(4, 10),
          7,
          palette,
        );
        // Sliding footplate anchored to feet!
        canvas.drawLine(
          ankleFront.translate(4, -14),
          ankleFront.translate(10, 12),
          palette.frameHeavyStroke,
        );
      case ApparatusType.legExtMachine:
      case ApparatusType.legCurlMachine:
      case ApparatusType.calfMachine:
        _drawBenchStructure(
          canvas,
          hip.translate(-22, 8),
          hip.translate(20, 8),
          7,
          palette,
        );
        // Pivot roller arm tracking ankle!
        canvas.drawLine(hip.translate(30, 8), ankleFront, palette.frameStroke);
        canvas.drawCircle(ankleFront, 5, palette.padFill);
      case ApparatusType.treadmill:
        canvas.drawLine(
          const Offset(66, floorY - 4),
          const Offset(188, floorY - 10),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          const Offset(172, floorY - 8),
          const Offset(186, 90),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(164, 90),
          const Offset(192, 84),
          palette.frameHeavyStroke,
        );
      case ApparatusType.bike:
        canvas.drawCircle(const Offset(96, 148), 22, palette.frameStroke);
        canvas.drawCircle(const Offset(168, 148), 22, palette.frameStroke);
        canvas.drawLine(
          hip.translate(-4, 10),
          const Offset(164, 98),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(164, 98),
          const Offset(168, 148),
          palette.frameStroke,
        );
      case ApparatusType.rower:
        canvas.drawLine(
          const Offset(66, 150),
          const Offset(202, 150),
          palette.frameHeavyStroke,
        );
        canvas.drawCircle(const Offset(202, 134), 16, palette.padFill);
        canvas.drawLine(const Offset(202, 134), wristMain, palette.cableStroke);
      case ApparatusType.stairClimber:
      case ApparatusType.elliptical:
        canvas.drawLine(
          const Offset(90, floorY),
          const Offset(174, 98),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(174, 98),
          const Offset(174, floorY),
          palette.frameStroke,
        );
      case ApparatusType.sled:
        canvas.drawRRect(
          RRect.fromLTRBR(168, 148, 214, floorY, const Radius.circular(4)),
          palette.padFill,
        );
        canvas.drawLine(
          const Offset(180, 148),
          const Offset(176, 88),
          palette.frameHeavyStroke,
        );
      case ApparatusType.swissBall:
        canvas.drawCircle(ankleFront.translate(4, 12), 18, palette.padFill);
      case ApparatusType.plyoBox:
        canvas.drawRRect(
          RRect.fromLTRBR(136, 136, 190, floorY, const Radius.circular(4)),
          palette.padFill,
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
          palette.padFill,
        );
      case ApparatusType.chestPressMachine:
      case ApparatusType.pecDeckMachine:
      case ApparatusType.cableCrossover:
      case ApparatusType.none:
        break;
    }
  }

  void _paintFrontalApparatus({
    required Canvas canvas,
    required _StudioPalette palette,
    required Offset hip,
    required Offset wristL,
    required Offset wristR,
    required double fixedBarY,
  }) {
    switch (spec.apparatus) {
      case ApparatusType.pullUpRig:
        canvas.drawLine(
          const Offset(66, 26),
          const Offset(66, floorY),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          const Offset(194, 26),
          const Offset(194, floorY),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          Offset(60, fixedBarY),
          Offset(200, fixedBarY),
          palette.frameHeavyStroke,
        );
      case ApparatusType.dipStation:
        canvas.drawLine(
          const Offset(68, 24),
          const Offset(68, floorY),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          const Offset(192, 24),
          const Offset(192, floorY),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          Offset(64, fixedBarY),
          Offset(196, fixedBarY),
          palette.frameHeavyStroke,
        );
        canvas.drawRRect(
          RRect.fromLTRBR(98, 146, 162, 152, const Radius.circular(3)),
          palette.padFill,
        );
      case ApparatusType.latMachine:
        canvas.drawLine(
          const Offset(68, 22),
          const Offset(68, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(192, 22),
          const Offset(192, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(66, 22),
          const Offset(194, 22),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          const Offset(130, 22),
          Offset((wristL.dx + wristR.dx) / 2, (wristL.dy + wristR.dy) / 2),
          palette.cableStroke,
        );
        canvas.drawRRect(
          RRect.fromLTRBR(
            98,
            hip.dy + 6,
            162,
            hip.dy + 16,
            const Radius.circular(4),
          ),
          palette.padFill,
        );
      case ApparatusType.cableCrossover:
      case ApparatusType.cableHigh:
      case ApparatusType.cableMid:
      case ApparatusType.cableLow:
        canvas.drawLine(
          const Offset(44, 28),
          const Offset(44, floorY),
          palette.frameHeavyStroke,
        );
        canvas.drawLine(
          const Offset(216, 28),
          const Offset(216, floorY),
          palette.frameHeavyStroke,
        );
        final py = switch (spec.apparatus) {
          ApparatusType.cableHigh || ApparatusType.cableCrossover => 34.0,
          ApparatusType.cableMid => 96.0,
          _ => 160.0,
        };
        canvas.drawLine(Offset(44, py), wristL, palette.cableStroke);
        canvas.drawLine(Offset(216, py), wristR, palette.cableStroke);
      case ApparatusType.flatBench:
      case ApparatusType.inclineBench:
      case ApparatusType.uprightBench:
      case ApparatusType.pecDeckMachine:
        _drawBenchStructure(
          canvas,
          Offset(102, hip.dy + 8),
          Offset(158, hip.dy + 8),
          8,
          palette,
        );
        if (spec.apparatus == ApparatusType.uprightBench ||
            spec.apparatus == ApparatusType.pecDeckMachine) {
          canvas.drawRRect(
            RRect.fromLTRBR(
              116,
              hip.dy - 46,
              144,
              hip.dy + 8,
              const Radius.circular(6),
            ),
            palette.padFill,
          );
        }
      case ApparatusType.squatRack:
      case ApparatusType.smithFrame:
        canvas.drawLine(
          const Offset(76, 28),
          const Offset(76, floorY),
          palette.frameStroke,
        );
        canvas.drawLine(
          const Offset(184, 28),
          const Offset(184, floorY),
          palette.frameStroke,
        );
      case ApparatusType.plyoBox:
        canvas.drawRRect(
          RRect.fromLTRBR(
            92,
            floorY - 12,
            168,
            floorY,
            const Radius.circular(3),
          ),
          palette.padFill,
        );
      default:
        break;
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // IMPLEMENT PAINTERS (Barbells, Plates, Dumbbells, Kettlebells, Cables, Ropes)
  // ───────────────────────────────────────────────────────────────────────────
  void _paintSideImplement({
    required Canvas canvas,
    required _StudioPalette palette,
    required Offset wristL,
    required Offset wristR,
    required Offset shoulder,
    required Offset hip,
  }) {
    final handCenter = Offset(
      (wristL.dx + wristR.dx) / 2,
      (wristL.dy + wristR.dy) / 2,
    );
    switch (spec.implement) {
      case ImplementType.barbell:
      case ImplementType.ezBar:
      case ImplementType.smithBar:
        // Draw circular weight plate + sleeve end cap around bar in side view!
        canvas.drawLine(
          handCenter.translate(-20, 0),
          handCenter.translate(20, 0),
          palette.barSteelStroke,
        );
        canvas.drawCircle(handCenter, 12.5, palette.plateFill);
        canvas.drawCircle(handCenter, 12.5, palette.plateRimStroke);
        canvas.drawCircle(handCenter, 4.0, palette.barCollarFill);
      case ImplementType.trapBar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: handCenter, width: 46, height: 10),
            const Radius.circular(3),
          ),
          palette.plateRimStroke,
        );
        canvas.drawCircle(handCenter.translate(-22, 0), 12, palette.plateFill);
        canvas.drawCircle(handCenter.translate(22, 0), 12, palette.plateFill);
      case ImplementType.dumbbellPair:
      case ImplementType.dumbbellSingle:
        _drawSideDumbbell(canvas, wristR, palette);
      case ImplementType.kettlebell:
        canvas.drawArc(
          Rect.fromCenter(
            center: wristR.translate(0, 6),
            width: 12,
            height: 12,
          ),
          math.pi,
          math.pi,
          false,
          palette.barSteelStroke,
        );
        canvas.drawCircle(wristR.translate(0, 12), 7.5, palette.plateFill);
      case ImplementType.weightPlate:
        canvas.drawCircle(wristR, 10, palette.plateFill);
        canvas.drawCircle(wristR, 10, palette.plateRimStroke);
      case ImplementType.cableStraightBar:
      case ImplementType.cableWideBar:
      case ImplementType.cableHandle:
        canvas.drawLine(
          wristR.translate(-8, -4),
          wristR.translate(8, 4),
          palette.barSteelStroke,
        );
      case ImplementType.cableRope:
        canvas.drawLine(wristR, wristR.translate(-4, 10), palette.ropeStroke);
        canvas.drawCircle(wristR.translate(-4, 11), 3.2, palette.plateFill);
      case ImplementType.abWheel:
        canvas.drawCircle(wristR.translate(0, 4), 10, palette.plateFill);
        canvas.drawCircle(wristR.translate(0, 4), 10, palette.plateRimStroke);
      case ImplementType.battleRopes:
        final wavePath = Path()..moveTo(wristR.dx, wristR.dy);
        for (var i = 1; i <= 5; i++) {
          final x = wristR.dx + i * 16;
          final y =
              wristR.dy +
              (floorY - wristR.dy) * (i / 5.0) +
              math.sin(progress * math.pi * 4 + i * 1.4) * 8;
          wavePath.lineTo(x, math.min(floorY, y));
        }
        canvas.drawPath(wavePath, palette.ropeStroke);
      case ImplementType.medicineBall:
        canvas.drawCircle(wristR, 11, palette.plateFill);
        canvas.drawCircle(wristR, 11, palette.plateRimStroke);
      case ImplementType.band:
        canvas.drawLine(
          hip.translate(10, 20),
          hip.translate(-10, 20),
          palette.bandStroke,
        );
      default:
        break;
    }
  }

  void _paintFrontalImplement(
    Canvas canvas,
    _StudioPalette palette,
    Offset wristL,
    Offset wristR,
    Offset shoulderL,
    Offset shoulderR,
  ) {
    switch (spec.implement) {
      case ImplementType.barbell:
      case ImplementType.ezBar:
      case ImplementType.smithBar:
        final dx = (wristR.dx - wristL.dx).abs() < 8 ? 28.0 : 18.0;
        final leftEnd = wristL.translate(-dx, 0);
        final rightEnd = wristR.translate(dx, 0);
        canvas.drawLine(leftEnd, rightEnd, palette.barSteelStroke);
        // Bumper plates!
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: leftEnd.translate(4, 0),
              width: 6,
              height: 26,
            ),
            const Radius.circular(2),
          ),
          palette.plateFill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: rightEnd.translate(-4, 0),
              width: 6,
              height: 26,
            ),
            const Radius.circular(2),
          ),
          palette.plateFill,
        );
      case ImplementType.trapBar:
        canvas.drawRRect(
          RRect.fromLTRBR(
            wristL.dx - 16,
            wristL.dy - 2,
            wristR.dx + 16,
            wristR.dy + 6,
            const Radius.circular(6),
          ),
          palette.plateRimStroke,
        );
      case ImplementType.dumbbellPair:
        _drawSideDumbbell(canvas, wristL, palette);
        _drawSideDumbbell(canvas, wristR, palette);
      case ImplementType.dumbbellSingle:
        _drawSideDumbbell(canvas, wristR, palette);
      case ImplementType.kettlebell:
        final center = wristR;
        canvas.drawCircle(center.translate(0, 8), 7, palette.plateFill);
      case ImplementType.cableWideBar:
      case ImplementType.cableStraightBar:
        canvas.drawLine(
          wristL.translate(-8, 0),
          wristR.translate(8, 0),
          palette.barSteelStroke,
        );
      case ImplementType.cableHandle:
        canvas.drawCircle(wristL, 4.5, palette.plateRimStroke);
        canvas.drawCircle(wristR, 4.5, palette.plateRimStroke);
      case ImplementType.weightPlate:
        final center = Offset(
          (wristL.dx + wristR.dx) / 2,
          (wristL.dy + wristR.dy) / 2,
        );
        canvas.drawCircle(center, 11, palette.plateFill);
        canvas.drawCircle(center, 11, palette.plateRimStroke);
      case ImplementType.jumpRope:
        final sag = progress < 0.5 ? 24.0 : -140.0;
        final arc = Path()
          ..moveTo(wristL.dx, wristL.dy)
          ..quadraticBezierTo(130, floorY + sag * 0.08, wristR.dx, wristR.dy);
        canvas.drawPath(arc, palette.ropeStroke);
      case ImplementType.band:
        canvas.drawLine(
          Offset(105, shoulderL.dy + 54),
          Offset(155, shoulderR.dy + 54),
          palette.bandStroke,
        );
      default:
        break;
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // ANATOMICAL BODY DRAWING HELPERS (Sculpted Contours & Muscle Highlights)
  // ───────────────────────────────────────────────────────────────────────────
  void _drawSideDumbbell(Canvas canvas, Offset wrist, _StudioPalette palette) {
    canvas.drawLine(
      wrist.translate(-9, 0),
      wrist.translate(9, 0),
      palette.barSteelStroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: wrist.translate(-8, 0), width: 6, height: 14),
        const Radius.circular(2),
      ),
      palette.plateFill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: wrist.translate(8, 0), width: 6, height: 14),
        const Radius.circular(2),
      ),
      palette.plateFill,
    );
  }

  void _drawBenchStructure(
    Canvas canvas,
    Offset start,
    Offset end,
    double thickness,
    _StudioPalette palette, {
    bool drawLegs = true,
  }) {
    if (drawLegs) {
      canvas.drawLine(
        Offset(start.dx + 8, start.dy),
        Offset(start.dx + 4, floorY),
        palette.frameStroke,
      );
      canvas.drawLine(
        Offset(end.dx - 8, end.dy),
        Offset(end.dx - 4, floorY),
        palette.frameStroke,
      );
    }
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
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, palette.padFill);
    canvas.drawRRect(rect, palette.outline);
    canvas.restore();
  }

  void _drawSideTorso(
    Canvas canvas,
    Offset hip,
    Offset shoulder,
    double torsoRad,
    _StudioPalette palette, {
    bool emphasizeBack = false,
  }) {
    final perpX = math.cos(torsoRad);
    final perpY = math.sin(torsoRad);
    // Anterior (chest/abs) and Posterior (upper back/lats) split cleanly!
    final backTop = Offset(
      shoulder.dx - perpX * 8.5,
      shoulder.dy - perpY * 8.5,
    );
    final frontTop = Offset(
      shoulder.dx + perpX * 9.0,
      shoulder.dy + perpY * 9.0,
    );
    final backHip = Offset(hip.dx - perpX * 7.0, hip.dy - perpY * 7.0);
    final frontHip = Offset(hip.dx + perpX * 7.2, hip.dy + perpY * 7.2);

    final midBack = Offset.lerp(backTop, backHip, 0.45)!;
    final midFront = Offset.lerp(frontTop, frontHip, 0.48)!;

    // Back upper & lat region
    final backPath = Path()
      ..moveTo(backTop.dx, backTop.dy)
      ..lineTo(shoulder.dx, shoulder.dy)
      ..lineTo(hip.dx, hip.dy)
      ..lineTo(backHip.dx, backHip.dy)
      ..lineTo(midBack.dx - perpX * 1.2, midBack.dy - perpY * 1.2)
      ..close();
    canvas.drawPath(backPath, palette.paintFor('back'));

    // Chest pectoral upper-front region
    final chestPath = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..lineTo(frontTop.dx, frontTop.dy)
      ..lineTo(midFront.dx, midFront.dy)
      ..lineTo(
        Offset.lerp(shoulder, hip, 0.46)!.dx,
        Offset.lerp(shoulder, hip, 0.46)!.dy,
      )
      ..close();
    canvas.drawPath(
      chestPath,
      emphasizeBack ? palette.neutralMuscle : palette.paintFor('chest'),
    );

    // Core lower-front region
    final corePath = Path()
      ..moveTo(
        Offset.lerp(shoulder, hip, 0.46)!.dx,
        Offset.lerp(shoulder, hip, 0.46)!.dy,
      )
      ..lineTo(midFront.dx, midFront.dy)
      ..lineTo(frontHip.dx, frontHip.dy)
      ..lineTo(hip.dx, hip.dy)
      ..close();
    canvas.drawPath(
      corePath,
      emphasizeBack ? palette.neutralMuscle : palette.paintFor('core'),
    );

    // Outer torso anatomical outline.
    final outerPath = Path()
      ..moveTo(backTop.dx, backTop.dy)
      ..lineTo(frontTop.dx, frontTop.dy)
      ..lineTo(midFront.dx, midFront.dy)
      ..lineTo(frontHip.dx, frontHip.dy)
      ..lineTo(backHip.dx, backHip.dy)
      ..lineTo(midBack.dx - perpX * 1.2, midBack.dy - perpY * 1.2)
      ..close();
    canvas.drawPath(outerPath, palette.outline);
  }

  void _drawFrontalTorso(
    Canvas canvas,
    Offset hip,
    Offset shoulderL,
    Offset shoulderR,
    _StudioPalette palette, {
    required bool isBack,
  }) {
    final hipL = hip.translate(-11.5, -2);
    final hipR = hip.translate(11.5, -2);
    final mid = Offset.lerp(
      Offset(
        (shoulderL.dx + shoulderR.dx) / 2,
        (shoulderL.dy + shoulderR.dy) / 2,
      ),
      hip,
      0.52,
    )!;
    final waistL = mid.translate(-12.5, -2);
    final waistR = mid.translate(12.5, -2);

    if (isBack) {
      // Lats & Upper Back V-Taper!
      final backPath = Path()
        ..moveTo(shoulderL.dx - 1, shoulderL.dy)
        ..lineTo(shoulderR.dx + 1, shoulderR.dy)
        ..lineTo(waistR.dx + 2, waistR.dy)
        ..lineTo(hipR.dx, hipR.dy)
        ..lineTo(hipL.dx, hipL.dy)
        ..lineTo(waistL.dx - 2, waistL.dy)
        ..close();
      canvas.drawPath(backPath, palette.paintFor('back'));
      canvas.drawPath(backPath, palette.outline);
      // Spine contour groove.
      canvas.drawLine(
        Offset((shoulderL.dx + shoulderR.dx) / 2, shoulderL.dy + 2),
        hip.translate(0, -4),
        palette.outline,
      );
    } else {
      // Sculpted Pectorals + Abs!
      final chestPath = Path()
        ..moveTo(shoulderL.dx, shoulderL.dy)
        ..lineTo(shoulderR.dx, shoulderR.dy)
        ..lineTo(waistR.dx, waistR.dy)
        ..lineTo(waistL.dx, waistL.dy)
        ..close();
      canvas.drawPath(chestPath, palette.paintFor('chest'));
      canvas.drawPath(chestPath, palette.outline);

      final corePath = Path()
        ..moveTo(waistL.dx + 1, waistL.dy)
        ..lineTo(waistR.dx - 1, waistR.dy)
        ..lineTo(hipR.dx, hipR.dy)
        ..lineTo(hipL.dx, hipL.dy)
        ..close();
      canvas.drawPath(corePath, palette.paintFor('core'));
      canvas.drawPath(corePath, palette.outline);
      canvas.drawLine(
        Offset((shoulderL.dx + shoulderR.dx) / 2, shoulderL.dy + 4),
        mid.translate(0, 14),
        palette.outline,
      );
    }
  }

  void _drawPelvisShorts(
    Canvas canvas,
    Offset hip,
    double halfW,
    _StudioPalette palette, {
    bool frontal = false,
  }) {
    final rect = RRect.fromLTRBR(
      hip.dx - halfW,
      hip.dy - 6,
      hip.dx + halfW,
      hip.dy + (frontal ? 12 : 9),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, palette.shortsFill);
    canvas.drawRRect(rect, palette.outline);
  }

  void _drawHeadAndNeck(
    Canvas canvas,
    Offset shoulder,
    Offset headCenter,
    double tiltRad,
    _StudioPalette palette, {
    required bool sideFacing,
    bool isBack = false,
  }) {
    canvas.drawLine(
      shoulder,
      headCenter,
      Paint()
        ..color = palette.skinColor
        ..strokeWidth = 7.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(headCenter, 9.2, palette.headFill);
    canvas.drawCircle(headCenter, 9.2, palette.outline);

    // Clean anatomical hair/headband contour differentiating front vs back!
    if (isBack) {
      canvas.drawArc(
        Rect.fromCircle(center: headCenter, radius: 9.2),
        math.pi * 0.9,
        math.pi * 1.2,
        false,
        Paint()
          ..color = palette.shortsFill.color
          ..strokeWidth = 4.0
          ..style = PaintingStyle.stroke,
      );
    } else if (sideFacing) {
      final faceMark = Offset(
        headCenter.dx + math.cos(tiltRad) * 6,
        headCenter.dy + math.sin(tiltRad) * 2,
      );
      canvas.drawCircle(faceMark, 1.3, palette.outline);
    }
  }

  void _drawFoot(
    Canvas canvas,
    Offset ankle, {
    required bool facingRight,
    required Paint paint,
    required Paint outline,
  }) {
    final dir = facingRight ? 1.0 : -1.0;
    final shoe = RRect.fromLTRBR(
      facingRight ? ankle.dx - 4 : ankle.dx - 11,
      ankle.dy - 2,
      facingRight ? ankle.dx + 11 : ankle.dx + 4,
      math.min(floorY + 1, ankle.dy + 5),
      Radius.circular(3.0 * dir.abs()),
    );
    canvas.drawRRect(shoe, paint);
    canvas.drawRRect(shoe, outline);
  }

  /// Draws a tapered muscular limb polygon bulging cleanly at midpoint [rMid].
  void _drawSculptedLimb(
    Canvas canvas,
    Offset p1,
    Offset p2,
    double r1,
    double rMid,
    double r2,
    Paint fill,
    Paint outline,
  ) {
    final diff = p2 - p1;
    final len = diff.distance;
    if (len < 1.0) return;

    final dir = diff / len;
    final perp = Offset(-dir.dy, dir.dx);
    final mid = Offset.lerp(p1, p2, 0.42)!;

    final path = Path()
      ..moveTo(p1.dx + perp.dx * r1, p1.dy + perp.dy * r1)
      ..lineTo(mid.dx + perp.dx * rMid, mid.dy + perp.dy * rMid)
      ..lineTo(p2.dx + perp.dx * r2, p2.dy + perp.dy * r2)
      ..lineTo(p2.dx - perp.dx * r2, p2.dy - perp.dy * r2)
      ..lineTo(mid.dx - perp.dx * rMid, mid.dy - perp.dy * rMid)
      ..lineTo(p1.dx - perp.dx * r1, p1.dy - perp.dy * r1)
      ..close();

    canvas.drawPath(path, fill);
    canvas.drawPath(path, outline);
  }

  @override
  bool shouldRepaint(covariant AnatomicalRigPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.cyclePhase != cyclePhase ||
        oldDelegate.spec.exerciseId != spec.exerciseId ||
        oldDelegate.isDark != isDark ||
        oldDelegate.compact != compact;
  }
}

class _StudioPalette {
  _StudioPalette({
    required this.isDark,
    required this.primarySlug,
    required this.secondarySlugs,
    required this.pulse,
  }) {
    final primaryColor = Color.lerp(
      const Color(0xFFDC2626),
      const Color(0xFFF97316),
      pulse * 0.55,
    )!;
    final secondaryColor = const Color(0xFFF59E0B)
        .withValues(alpha: 0.72 + 0.20 * pulse);
    final baseMuscle = isDark
        ? const Color(0xFF7D8DA6)
        : const Color(0xFFA7B4C9);
    final baseDim = isDark ? const Color(0xFF55637A) : const Color(0xFF8C9AB0);

    primaryFill = Paint()..color = primaryColor;
    secondaryFill = Paint()..color = secondaryColor;
    neutralMuscle = Paint()..color = baseMuscle;
    neutralMuscleDim = Paint()..color = baseDim;
    primaryFillDim = Paint()..color = primaryColor.withValues(alpha: 0.62);
    secondaryFillDim = Paint()..color = secondaryColor.withValues(alpha: 0.58);

    outline = Paint()
      ..color = isDark ? const Color(0xFF1E293B) : const Color(0xFF334155)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeJoin = StrokeJoin.round;

    shortsFill = Paint()
      ..color = isDark ? const Color(0xFF0F172A) : const Color(0xFF1E293B);
    headFill = Paint()
      ..color = isDark ? const Color(0xFF94A3B8) : const Color(0xFFB4C0D2);
    skinColor = isDark ? const Color(0xFF8392A9) : const Color(0xFF9EACC2);
    handFill = Paint()..color = skinColor;

    shoe = Paint()
      ..color = isDark ? const Color(0xFF334155) : const Color(0xFF475569);
    shoeDim = Paint()
      ..color = isDark ? const Color(0xFF1E293B) : const Color(0xFF64748B);

    padFill = Paint()
      ..color = isDark ? const Color(0xFF334155) : const Color(0xFF475569);
    frameStroke = Paint()
      ..color = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    frameHeavyStroke = Paint()
      ..color = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    barSteelStroke = Paint()
      ..color = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155)
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    plateFill = Paint()
      ..color = isDark ? const Color(0xFF1E293B) : const Color(0xFF1E293B);
    plateRimStroke = Paint()
      ..color = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    barCollarFill = Paint()..color = AppColors.cyan;
    cableStroke = Paint()
      ..color = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)
      ..strokeWidth = 1.6;
    ropeStroke = Paint()
      ..color = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    bandStroke = Paint()
      ..color = AppColors.ember
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    floorShadow = isDark
        ? Colors.black.withValues(alpha: 0.35)
        : Colors.black.withValues(alpha: 0.08);
    floorLine = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.12);
  }

  final bool isDark;
  final String primarySlug;
  final List<String> secondarySlugs;
  final double pulse;

  late final Paint primaryFill;
  late final Paint secondaryFill;
  late final Paint primaryFillDim;
  late final Paint secondaryFillDim;
  late final Paint neutralMuscle;
  late final Paint neutralMuscleDim;
  late final Paint outline;
  late final Paint shortsFill;
  late final Paint headFill;
  late final Color skinColor;
  late final Paint handFill;
  late final Paint shoe;
  late final Paint shoeDim;
  late final Paint padFill;
  late final Paint frameStroke;
  late final Paint frameHeavyStroke;
  late final Paint barSteelStroke;
  late final Paint plateFill;
  late final Paint plateRimStroke;
  late final Paint barCollarFill;
  late final Paint cableStroke;
  late final Paint ropeStroke;
  late final Paint bandStroke;
  late final Color floorShadow;
  late final Color floorLine;

  Paint paintFor(String slug, {bool dim = false}) {
    if (slug == primarySlug) return dim ? primaryFillDim : primaryFill;
    if (secondarySlugs.contains(slug)) {
      return dim ? secondaryFillDim : secondaryFill;
    }
    return dim ? neutralMuscleDim : neutralMuscle;
  }

  Paint paintForAny(List<String> slugs, {bool dim = false}) {
    if (slugs.contains(primarySlug)) return dim ? primaryFillDim : primaryFill;
    for (final s in slugs) {
      if (secondarySlugs.contains(s)) {
        return dim ? secondaryFillDim : secondaryFill;
      }
    }
    return dim ? neutralMuscleDim : neutralMuscle;
  }
}
