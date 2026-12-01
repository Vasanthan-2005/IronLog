import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// 3D anatomical muscle atlas (Front & Back) rendered via sculpted ZBrush
/// studio renders with theme-synced per-muscle intensity highlights.
class AnatomicalBodyMap extends StatefulWidget {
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

  @override
  State<AnatomicalBodyMap> createState() => _AnatomicalBodyMapState();
}

class _AnatomicalBodyMapState extends State<AnatomicalBodyMap> {
  @override
  void initState() {
    super.initState();
    unawaited(ExerciseSpriteAtlas.preload());
  }

  Color _highlightAccent(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final hsl = HSLColor.fromColor(primary);
    // For monochrome white/black theme variants, fall back to warm studio coral for clear muscle readability.
    if (hsl.saturation < 0.14) return AppColors.ember;
    return primary;
  }

  Color? _colorFor(BuildContext context, String slug) {
    final accent = _highlightAccent(context);
    if (widget.primaryMuscleSlug != null) {
      if (slug == widget.primaryMuscleSlug) return accent;
      if (widget.secondaryMuscleSlugs.contains(slug)) {
        return Color.lerp(accent, AppColors.gold, 0.55);
      }
      return null;
    }

    final intensity = (widget.muscleIntensity[slug] ?? 0.0).clamp(0.0, 1.0);
    if (intensity <= 0.0) return null;
    return Color.lerp(accent.withValues(alpha: 0.45), accent, intensity)!;
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final baseNeutral = Theme.of(context).colorScheme.surfaceContainerHighest;
    final slugColors = <String, Color?>{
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

    return ValueListenableBuilder<int>(
      valueListenable: ExerciseSpriteAtlas.readyVersion,
      builder: (context, _, _) {
        final frontImg = ExerciseSpriteAtlas.get('body_front');
        final backImg = ExerciseSpriteAtlas.get('body_back');
        return SizedBox(
          height: widget.height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFC5CAD1), Color(0xFFDCE0E6)],
                          ),
                        ),
                        child: CustomPaint(
                          painter: _AnatomyFigurePainter(
                            isFront: true,
                            atlasImage: frontImg,
                            colors: slugColors,
                            baseNeutral: baseNeutral,
                            outlineColor: outline,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Front',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFC5CAD1), Color(0xFFDCE0E6)],
                          ),
                        ),
                        child: CustomPaint(
                          painter: _AnatomyFigurePainter(
                            isFront: false,
                            atlasImage: backImg,
                            colors: slugColors,
                            baseNeutral: baseNeutral,
                            outlineColor: outline,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Back', style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnatomyFigurePainter extends CustomPainter {
  const _AnatomyFigurePainter({
    required this.isFront,
    required this.atlasImage,
    required this.colors,
    required this.baseNeutral,
    required this.outlineColor,
  });

  final bool isFront;
  final ui.Image? atlasImage;
  final Map<String, Color?> colors;
  final Color baseNeutral;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final img = atlasImage;
    if (img != null) {
      _paint3DAtlas(canvas, size, img);
      return;
    }
    _paintVectorFallback(canvas, size);
  }

  void _paint3DAtlas(Canvas canvas, Size size, ui.Image img) {
    final imgAspect = img.width / img.height;
    final boxAspect = size.width / math.max(1.0, size.height);
    late final Rect dst;
    if (boxAspect > imgAspect) {
      final h = size.height;
      final w = h * imgAspect;
      dst = Rect.fromLTWH((size.width - w) / 2, 0, w, h);
    } else {
      final w = size.width;
      final h = w / imgAspect;
      dst = Rect.fromLTWH(0, (size.height - h) / 2, w, h);
    }

    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );

    // Subtle ground contact shadow matching studio render aesthetic
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(dst.center.dx, dst.bottom - 3),
        width: dst.width * 0.56,
        height: 8,
      ),
      Paint()..color = const Color(0x281E293B),
    );

    final hasHighlight = colors.values.any((c) => c != null);
    if (!hasHighlight) {
      canvas.drawImageRect(
        img,
        src,
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }

    // Save layer, paint base 3D figure, shift hue/saturation inside active muscle regions using BlendMode.color,
    // then mask strictly to the 3D athlete alpha silhouette via BlendMode.dstIn.
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );

    void tintOval(
      double nx0,
      double ny0,
      double nx1,
      double ny1,
      Color c, {
      double angleRad = 0,
    }) {
      final r = Rect.fromLTRB(
        dst.left + dst.width * nx0,
        dst.top + dst.height * ny0,
        dst.left + dst.width * nx1,
        dst.top + dst.height * ny1,
      );
      canvas.save();
      canvas.translate(r.center.dx, r.center.dy);
      if (angleRad != 0) canvas.rotate(angleRad);
      final local = Rect.fromCenter(
        center: Offset.zero,
        width: r.width,
        height: r.height,
      );
      final tint = Paint()
        ..color = c
        ..blendMode = BlendMode.color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
      canvas.drawOval(local, tint);
      // Warm coral intensity punch on mid-tone muscle fibers without hiding dark grooves
      canvas.drawOval(
        local,
        Paint()
          ..color = c.withValues(alpha: (0.28 * c.a).clamp(0.12, 0.34))
          ..blendMode = BlendMode.srcATop
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.restore();
    }

    if (isFront) {
      final shoulders = colors['shoulders'];
      if (shoulders != null) {
        tintOval(0.28, 0.16, 0.41, 0.245, shoulders, angleRad: -0.35);
        tintOval(0.59, 0.16, 0.72, 0.245, shoulders, angleRad: 0.35);
      }
      final chest = colors['chest'];
      if (chest != null) {
        tintOval(0.355, 0.19, 0.495, 0.285, chest);
        tintOval(0.505, 0.19, 0.645, 0.285, chest);
      }
      final core = colors['core'];
      if (core != null) {
        tintOval(0.39, 0.275, 0.61, 0.415, core);
      }
      final biceps = colors['biceps'];
      if (biceps != null) {
        tintOval(0.22, 0.23, 0.345, 0.345, biceps, angleRad: 0.42);
        tintOval(0.655, 0.23, 0.78, 0.345, biceps, angleRad: -0.42);
      }
      final forearms = colors['forearms'];
      if (forearms != null) {
        tintOval(0.12, 0.32, 0.26, 0.445, forearms, angleRad: 0.55);
        tintOval(0.74, 0.32, 0.88, 0.445, forearms, angleRad: -0.55);
      }
      final quads = colors['quadriceps'];
      if (quads != null) {
        tintOval(0.355, 0.585, 0.495, 0.70, quads);
        tintOval(0.505, 0.585, 0.645, 0.70, quads);
      }
      final calves = colors['calves'];
      if (calves != null) {
        tintOval(0.365, 0.72, 0.485, 0.87, calves);
        tintOval(0.515, 0.72, 0.635, 0.87, calves);
      }
    } else {
      final shoulders = colors['shoulders'];
      if (shoulders != null) {
        tintOval(0.21, 0.165, 0.35, 0.235, shoulders, angleRad: -0.32);
        tintOval(0.65, 0.165, 0.79, 0.235, shoulders, angleRad: 0.32);
      }
      final back = colors['back'];
      if (back != null) {
        tintOval(0.35, 0.135, 0.65, 0.26, back);
        tintOval(0.30, 0.22, 0.70, 0.39, back);
      }
      final triceps = colors['triceps'];
      if (triceps != null) {
        tintOval(0.15, 0.22, 0.285, 0.345, triceps, angleRad: 0.35);
        tintOval(0.715, 0.22, 0.85, 0.345, triceps, angleRad: -0.35);
      }
      final forearms = colors['forearms'];
      if (forearms != null) {
        tintOval(0.08, 0.325, 0.215, 0.465, forearms, angleRad: 0.28);
        tintOval(0.785, 0.325, 0.92, 0.465, forearms, angleRad: -0.28);
      }
      final glutes = colors['glutes'];
      if (glutes != null) {
        tintOval(0.295, 0.435, 0.705, 0.555, glutes);
      }
      final hamstrings = colors['hamstrings'];
      if (hamstrings != null) {
        tintOval(0.30, 0.56, 0.485, 0.695, hamstrings);
        tintOval(0.515, 0.56, 0.70, 0.695, hamstrings);
      }
      final calves = colors['calves'];
      if (calves != null) {
        tintOval(0.335, 0.71, 0.47, 0.85, calves);
        tintOval(0.53, 0.71, 0.665, 0.85, calves);
      }
    }

    canvas.drawImageRect(
      img,
      src,
      dst,
      Paint()..blendMode = ui.BlendMode.dstIn,
    );
    canvas.restore();
  }

  void _paintVectorFallback(Canvas canvas, Size size) {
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
      ..color = colors[slug] ?? baseNeutral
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

    canvas.drawOval(const Rect.fromLTWH(42, 4, 16, 18), headPaint);
    canvas.drawOval(const Rect.fromLTWH(42, 4, 16, 18), stroke);
    drawRRect(46, 21, 54, 27, 2, headPaint);

    drawRRect(21, 27, 33, 41, 6, fillFor('shoulders'));
    drawRRect(67, 27, 79, 41, 6, fillFor('shoulders'));

    if (isFront) {
      drawRRect(34, 28, 49.5, 45, 4, fillFor('chest'));
      drawRRect(50.5, 28, 66, 45, 4, fillFor('chest'));
      drawRRect(38, 46, 62, 74, 4, fillFor('core'));
      drawRRect(19, 42, 29, 60, 4, fillFor('biceps'));
      drawRRect(71, 42, 81, 60, 4, fillFor('biceps'));
      drawRRect(16, 61, 26, 82, 4, fillFor('forearms'));
      drawRRect(74, 61, 84, 82, 4, fillFor('forearms'));
      drawRRect(34, 76, 48.5, 115, 6, fillFor('quadriceps'));
      drawRRect(51.5, 76, 66, 115, 6, fillFor('quadriceps'));
      drawRRect(36, 117, 47, 148, 5, fillFor('calves'));
      drawRRect(53, 117, 64, 148, 5, fillFor('calves'));
    } else {
      drawRRect(34, 27, 66, 66, 5, fillFor('back'));
      drawRRect(19, 42, 29, 60, 4, fillFor('triceps'));
      drawRRect(71, 42, 81, 60, 4, fillFor('triceps'));
      drawRRect(16, 61, 26, 82, 4, fillFor('forearms'));
      drawRRect(74, 61, 84, 82, 4, fillFor('forearms'));
      drawRRect(34, 68, 49.5, 86, 6, fillFor('glutes'));
      drawRRect(50.5, 68, 66, 86, 6, fillFor('glutes'));
      drawRRect(35, 87, 48.5, 115, 6, fillFor('hamstrings'));
      drawRRect(51.5, 87, 65, 115, 6, fillFor('hamstrings'));
      drawRRect(36, 117, 47, 148, 5, fillFor('calves'));
      drawRRect(53, 117, 64, 148, 5, fillFor('calves'));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnatomyFigurePainter oldDelegate) {
    return oldDelegate.isFront != isFront ||
        oldDelegate.atlasImage != atlasImage ||
        oldDelegate.colors != colors ||
        oldDelegate.baseNeutral != baseNeutral ||
        oldDelegate.outlineColor != outlineColor;
  }
}
