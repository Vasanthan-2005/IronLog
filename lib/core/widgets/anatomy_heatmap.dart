import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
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

/// Compatibility wrapper delegating anatomical & movement demonstrations
/// to the reusable [ExerciseAnimation] component.
class ExerciseDemoCard extends StatelessWidget {
  const ExerciseDemoCard({
    super.key,
    required this.exerciseName,
    required this.equipment,
    required this.exerciseType,
    required this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    this.exerciseId,
  });

  final String exerciseName;
  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final String? exerciseId;

  @override
  Widget build(BuildContext context) {
    return ExerciseAnimation(
      exerciseId: exerciseId ?? 'custom-$exerciseName',
      secondaryMuscleSlugs: secondaryMuscleSlugs,
      height: 224,
      showMuscleLegend: true,
    );
  }
}
