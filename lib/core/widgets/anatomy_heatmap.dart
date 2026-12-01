import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Original front & back anatomical muscle map rendered via Flutter CustomPainter.
///
/// Colors each muscle group according to [muscleIntensity] (0.0 .. 1.0) or
/// highlights [primaryMuscleSlug] / [secondaryMuscleSlugs].
class AnatomicalBodyMap extends StatelessWidget {
  const AnatomicalBodyMap({
    super.key,
    this.muscleIntensity = const {},
    this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    this.height = 190,
  });

  /// Map of muscle slug (e.g. 'chest', 'back', 'shoulders') -> normalized 0..1 intensity.
  final Map<String, double> muscleIntensity;
  final String? primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final double height;

  Color _colorFor(BuildContext context, String slug) {
    final scheme = Theme.of(context).colorScheme;
    final baseMuted = scheme.surfaceContainerHighest;

    if (primaryMuscleSlug != null) {
      if (slug == primaryMuscleSlug) return AppColors.ember;
      if (secondaryMuscleSlugs.contains(slug)) return AppColors.gold;
      return baseMuted;
    }

    final intensity = (muscleIntensity[slug] ?? 0.0).clamp(0.0, 1.0);
    if (intensity <= 0.0) return baseMuted;
    // Smooth blue/cyan/ember heat ramp from light activation to heavy load.
    return Color.lerp(
      AppColors.cyan.withValues(alpha: 0.35),
      const Color(0xFF2563EB),
      intensity,
    )!;
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final slugColors = <String, Color>{
      'chest': _colorFor(context, 'chest'),
      'back': _colorFor(context, 'back'),
      'shoulders': _colorFor(context, 'shoulders'),
      'biceps': _colorFor(context, 'biceps'),
      'triceps': _colorFor(context, 'triceps'),
      'forearms': _colorFor(context, 'forearms'),
      'quadriceps': _colorFor(context, 'quadriceps'),
      'hamstrings': _colorFor(context, 'hamstrings'),
      'glutes': _colorFor(context, 'glutes'),
      'calves': _colorFor(context, 'calves'),
      'core': _colorFor(context, 'core'),
    };

    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _AnatomyFigurePainter(
                      isFront: true,
                      colors: slugColors,
                      outlineColor: outline,
                    ),
                    size: Size.infinite,
                  ),
                ),
                Text('Front', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _AnatomyFigurePainter(
                      isFront: false,
                      colors: slugColors,
                      outlineColor: outline,
                    ),
                    size: Size.infinite,
                  ),
                ),
                Text('Back', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnatomyFigurePainter extends CustomPainter {
  const _AnatomyFigurePainter({
    required this.isFront,
    required this.colors,
    required this.outlineColor,
  });

  final bool isFront;
  final Map<String, Color> colors;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final unit = math.min(w / 100.0, h / 160.0);
    final ox = (w - 100.0 * unit) / 2.0;
    final oy = (h - 160.0 * unit) / 2.0;

    canvas.save();
    canvas.translate(ox, oy);
    canvas.scale(unit, unit);

    final stroke = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    Paint fillFor(String slug) => Paint()
      ..color = colors[slug] ?? Colors.grey
      ..style = PaintingStyle.fill;

    final headPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    void drawRRect(
      double l,
      double t,
      double r,
      double b,
      double rad,
      Paint p,
    ) {
      final rr = RRect.fromLTRBR(l, t, r, b, Radius.circular(rad));
      canvas.drawRRect(rr, p);
      canvas.drawRRect(rr, stroke);
    }

    // Head & Neck
    canvas.drawOval(const Rect.fromLTWH(42, 4, 16, 18), headPaint);
    canvas.drawOval(const Rect.fromLTWH(42, 4, 16, 18), stroke);
    drawRRect(46, 21, 54, 27, 2, headPaint);

    // Shoulders (Deltoids)
    drawRRect(21, 27, 33, 41, 6, fillFor('shoulders'));
    drawRRect(67, 27, 79, 41, 6, fillFor('shoulders'));

    if (isFront) {
      // Chest (Pecs)
      drawRRect(34, 28, 49.5, 45, 4, fillFor('chest'));
      drawRRect(50.5, 28, 66, 45, 4, fillFor('chest'));

      // Core (Abs & Obliques)
      drawRRect(38, 46, 62, 74, 4, fillFor('core'));

      // Biceps
      drawRRect(19, 42, 29, 60, 4, fillFor('biceps'));
      drawRRect(71, 42, 81, 60, 4, fillFor('biceps'));

      // Forearms
      drawRRect(16, 61, 26, 82, 4, fillFor('forearms'));
      drawRRect(74, 61, 84, 82, 4, fillFor('forearms'));

      // Quadriceps
      drawRRect(34, 76, 48.5, 115, 6, fillFor('quadriceps'));
      drawRRect(51.5, 76, 66, 115, 6, fillFor('quadriceps'));

      // Calves / Tibialis
      drawRRect(36, 117, 47, 148, 5, fillFor('calves'));
      drawRRect(53, 117, 64, 148, 5, fillFor('calves'));
    } else {
      // Upper & Mid Back (Traps + Lats)
      drawRRect(34, 27, 66, 66, 5, fillFor('back'));

      // Triceps
      drawRRect(19, 42, 29, 60, 4, fillFor('triceps'));
      drawRRect(71, 42, 81, 60, 4, fillFor('triceps'));

      // Forearms
      drawRRect(16, 61, 26, 82, 4, fillFor('forearms'));
      drawRRect(74, 61, 84, 82, 4, fillFor('forearms'));

      // Glutes
      drawRRect(34, 68, 49.5, 86, 6, fillFor('glutes'));
      drawRRect(50.5, 68, 66, 86, 6, fillFor('glutes'));

      // Hamstrings
      drawRRect(35, 87, 48.5, 115, 6, fillFor('hamstrings'));
      drawRRect(51.5, 87, 65, 115, 6, fillFor('hamstrings'));

      // Calves
      drawRRect(36, 117, 47, 148, 5, fillFor('calves'));
      drawRRect(53, 117, 64, 148, 5, fillFor('calves'));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnatomyFigurePainter oldDelegate) {
    return oldDelegate.isFront != isFront ||
        oldDelegate.colors != colors ||
        oldDelegate.outlineColor != outlineColor;
  }
}

/// Interactive anatomical & movement demonstration card styled after modern
/// strength-tracking exercise summaries (with Play/Pause motion toggle).
class ExerciseDemoCard extends StatefulWidget {
  const ExerciseDemoCard({
    super.key,
    required this.exerciseName,
    required this.equipment,
    required this.exerciseType,
    required this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
  });

  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;

  @override
  State<ExerciseDemoCard> createState() => _ExerciseDemoCardState();
}

class _ExerciseDemoCardState extends State<ExerciseDemoCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 205,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outline),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (_, _) {
                      return CustomPaint(
                        painter: _MovementPosePainter(
                          progress: _controller.value,
                          equipment: widget.equipment,
                          exerciseType: widget.exerciseType,
                          primaryMuscleSlug: widget.primaryMuscleSlug,
                          outlineColor: scheme.onSurface,
                        ),
                        size: Size.infinite,
                      );
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AnatomicalBodyMap(
                    primaryMuscleSlug: widget.primaryMuscleSlug,
                    secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
                    height: 155,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton.filledTonal(
              tooltip: _playing ? 'Pause form guide' : 'Play form guide',
              onPressed: _togglePlayback,
              icon: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 18),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 12,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.ember,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text('Primary', style: Theme.of(context).textTheme.labelSmall),
                if (widget.secondaryMuscleSlugs.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Secondary',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementPosePainter extends CustomPainter {
  const _MovementPosePainter({
    required this.progress,
    required this.equipment,
    required this.exerciseType,
    required this.primaryMuscleSlug,
    required this.outlineColor,
  });

  final double progress;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String primaryMuscleSlug;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final bodyPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.78)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final activePaint = Paint()
      ..color = AppColors.ember
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final equipmentPaint = Paint()
      ..color = AppColors.cyan
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final headPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final travel = (progress - 0.5) * 26.0;

    if (primaryMuscleSlug == 'chest' || primaryMuscleSlug == 'triceps') {
      // Bench / Horizontal press silhouette
      canvas.drawLine(
        Offset(cx - 48, cy + 28),
        Offset(cx + 48, cy + 28),
        bodyPaint,
      );
      canvas.drawCircle(Offset(cx - 32, cy + 16), 8, headPaint);
      canvas.drawLine(
        Offset(cx - 22, cy + 20),
        Offset(cx + 22, cy + 22),
        activePaint,
      );
      final barY = cy - 18 - travel * 0.6;
      canvas.drawLine(
        Offset(cx - 10, cy + 20),
        Offset(cx - 10, barY),
        activePaint,
      );
      canvas.drawLine(
        Offset(cx - 34, barY),
        Offset(cx + 20, barY),
        equipmentPaint,
      );
      return;
    }

    if (primaryMuscleSlug == 'back' || primaryMuscleSlug == 'biceps') {
      // Pull / Row silhouette
      canvas.drawCircle(Offset(cx, cy - 36 + travel * 0.35), 8, headPaint);
      canvas.drawLine(
        Offset(cx, cy - 26 + travel * 0.35),
        Offset(cx, cy + 14 + travel * 0.25),
        activePaint,
      );
      canvas.drawLine(
        Offset(cx - 22, cy - 42),
        Offset(cx + 22, cy - 42),
        equipmentPaint,
      );
      canvas.drawLine(
        Offset(cx - 16, cy - 42),
        Offset(cx - 8, cy - 16 + travel * 0.35),
        bodyPaint,
      );
      canvas.drawLine(
        Offset(cx + 16, cy - 42),
        Offset(cx + 8, cy - 16 + travel * 0.35),
        bodyPaint,
      );
      canvas.drawLine(
        Offset(cx, cy + 14 + travel * 0.25),
        Offset(cx - 10, cy + 46),
        bodyPaint,
      );
      canvas.drawLine(
        Offset(cx, cy + 14 + travel * 0.25),
        Offset(cx + 10, cy + 46),
        bodyPaint,
      );
      return;
    }

    if (primaryMuscleSlug == 'quadriceps' ||
        primaryMuscleSlug == 'hamstrings' ||
        primaryMuscleSlug == 'glutes' ||
        primaryMuscleSlug == 'calves') {
      // Squat / Hinge lower-body silhouette
      final hipDrop = (progress) * 20.0;
      canvas.drawCircle(Offset(cx, cy - 40 + hipDrop), 8, headPaint);
      canvas.drawLine(
        Offset(cx - 28, cy - 28 + hipDrop),
        Offset(cx + 28, cy - 28 + hipDrop),
        equipmentPaint,
      );
      canvas.drawLine(
        Offset(cx, cy - 30 + hipDrop),
        Offset(cx - 8, cy + 4 + hipDrop * 0.8),
        bodyPaint,
      );
      canvas.drawLine(
        Offset(cx - 8, cy + 4 + hipDrop * 0.8),
        Offset(cx + 14, cy + 26 + hipDrop * 0.3),
        activePaint,
      );
      canvas.drawLine(
        Offset(cx + 14, cy + 26 + hipDrop * 0.3),
        Offset(cx, cy + 50),
        activePaint,
      );
      return;
    }

    // Shoulders / Core / Cardio / General athletic silhouette
    canvas.drawCircle(Offset(cx, cy - 38), 8, headPaint);
    canvas.drawLine(Offset(cx, cy - 28), Offset(cx, cy + 14), activePaint);
    final armLift = cy - 16 - travel * 0.7;
    canvas.drawLine(Offset(cx, cy - 20), Offset(cx - 24, armLift), activePaint);
    canvas.drawLine(Offset(cx, cy - 20), Offset(cx + 24, armLift), activePaint);
    canvas.drawCircle(Offset(cx - 26, armLift), 5, equipmentPaint);
    canvas.drawCircle(Offset(cx + 26, armLift), 5, equipmentPaint);
    canvas.drawLine(Offset(cx, cy + 14), Offset(cx - 12, cy + 48), bodyPaint);
    canvas.drawLine(Offset(cx, cy + 14), Offset(cx + 12, cy + 48), bodyPaint);
  }

  @override
  bool shouldRepaint(covariant _MovementPosePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primaryMuscleSlug != primaryMuscleSlug ||
        oldDelegate.equipment != equipment;
  }
}
