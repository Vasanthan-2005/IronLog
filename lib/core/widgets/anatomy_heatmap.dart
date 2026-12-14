import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Interactive side-by-side Front & Back anatomical muscle map.
/// Tapping the anatomy opens the full 360-degree Filament 3D anatomical modal.
class AnatomicalBodyMap extends StatefulWidget {
  const AnatomicalBodyMap({
    super.key,
    this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    this.muscleIntensity = const {},
    this.muscleSetCounts = const {},
    this.subMuscleIntensities = const {},
    this.secondarySubKeys = const {},
    this.profile,
    this.bodyModel = 'male',
    this.weightUnit = WeightUnit.kg,
    this.statsLookup,
    this.height = 330,
    this.compact = false,
    this.allowExpandModal = true,
    this.onOpen3DModal,
    this.onOpen3DViewModal,
    this.onSubMuscleSelected,
  });

  final String? primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final Map<String, double> muscleIntensity;
  final Map<String, int> muscleSetCounts;
  final Map<String, double> subMuscleIntensities;
  final Set<String> secondarySubKeys;
  final WorkoutAnatomyProfile? profile;
  final String bodyModel;
  final WeightUnit weightUnit;
  final AnatomyMuscleStats? Function(String subKey, String parentSlug)?
      statsLookup;
  final double height;
  final bool compact;
  final bool allowExpandModal;
  final ValueChanged<String?>? onOpen3DModal;
  final void Function(String? selectedSubKey, String initialViewPreset)?
      onOpen3DViewModal;
  final ValueChanged<String?>? onSubMuscleSelected;

  @override
  State<AnatomicalBodyMap> createState() => _AnatomicalBodyMapState();
}

class _AnatomicalBodyMapState extends State<AnatomicalBodyMap> {
  @override
  void initState() {
    super.initState();
    unawaited(ExerciseSpriteAtlas.preload());
  }

  Map<String, double> _resolvedParentScores() {
    final scores = <String, double>{};

    for (final entry in widget.muscleIntensity.entries) {
      final norm = AnatomyCatalog.normalizeParentSlug(entry.key);
      final clamped = entry.value.clamp(0.0, 1.0);
      if (clamped > (scores[norm] ?? 0.0)) {
        scores[norm] = clamped;
      }
    }

    if (widget.profile != null) {
      for (final entry in widget.profile!.parentScores.entries) {
        final norm = AnatomyCatalog.normalizeParentSlug(entry.key);
        final clamped = entry.value.clamp(0.0, 1.0);
        if (clamped > (scores[norm] ?? 0.0)) {
          scores[norm] = clamped;
        }
      }
      for (final entry in widget.profile!.subMuscleScores.entries) {
        final spec = AnatomyCatalog.subMuscleByKey[entry.key];
        if (spec == null) continue;
        final clamped = entry.value.clamp(0.0, 1.0);
        if (clamped > (scores[spec.parentSlug] ?? 0.0)) {
          scores[spec.parentSlug] = clamped;
        }
      }
    }

    for (final entry in widget.subMuscleIntensities.entries) {
      final spec = AnatomyCatalog.subMuscleByKey[entry.key];
      if (spec == null) continue;
      final clamped = entry.value.clamp(0.0, 1.0);
      if (clamped > (scores[spec.parentSlug] ?? 0.0)) {
        scores[spec.parentSlug] = clamped;
      }
    }

    if (widget.primaryMuscleSlug != null &&
        widget.primaryMuscleSlug!.trim().isNotEmpty) {
      final pNorm = AnatomyCatalog.normalizeParentSlug(
        widget.primaryMuscleSlug!,
      );
      scores[pNorm] = 1.0;
      for (final sec in widget.secondaryMuscleSlugs) {
        final sNorm = AnatomyCatalog.normalizeParentSlug(sec);
        if (sNorm == pNorm) continue;
        scores.putIfAbsent(sNorm, () => 0.48);
      }
    }

    return scores;
  }

  Color? _colorFor(
    String slug,
    Map<String, double> parentScores,
    AnatomyThemePalette palette,
  ) {
    if (widget.primaryMuscleSlug != null &&
        widget.primaryMuscleSlug!.trim().isNotEmpty) {
      final pNorm = AnatomyCatalog.normalizeParentSlug(
        widget.primaryMuscleSlug!,
      );
      if (slug == pNorm) return palette.overlayColorForScore(1.0);
      final secSet = widget.secondaryMuscleSlugs
          .map(AnatomyCatalog.normalizeParentSlug)
          .toSet();
      if (secSet.contains(slug)) {
        return palette.overlayColorForScore(0.45, isSecondary: true);
      }
    }

    final intensity = (parentScores[slug] ?? 0.0).clamp(0.0, 1.0);
    return palette.overlayColorForScore(intensity);
  }

  void _openModal({String? initialSubKey, String initialViewPreset = 'front'}) {
    if (!widget.allowExpandModal) return;
    if (widget.onOpen3DViewModal != null) {
      widget.onOpen3DViewModal!(initialSubKey, initialViewPreset);
      return;
    }
    if (widget.onOpen3DModal != null) {
      widget.onOpen3DModal!(initialSubKey);
      return;
    }
    showAnatomical3DModal(
      context,
      bodyModel: widget.bodyModel,
      profile: widget.profile,
      subMuscleIntensities: widget.subMuscleIntensities,
      muscleIntensity: widget.muscleIntensity,
      muscleSetCounts: widget.muscleSetCounts,
      secondarySubKeys: widget.secondarySubKeys,
      secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
      primaryMuscleSlug: widget.primaryMuscleSlug,
      initialSelectedSubKey: initialSubKey,
      initialViewPreset: initialViewPreset,
      weightUnit: widget.weightUnit,
      statsLookup: widget.statsLookup,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final outline = theme.colorScheme.outline;
    final baseNeutral = palette.inactiveColor;
    final parentScores = _resolvedParentScores();
    final slugColors = <String, Color?>{
      'chest': _colorFor('chest', parentScores, palette),
      'back': _colorFor('back', parentScores, palette),
      'shoulders': _colorFor('shoulders', parentScores, palette),
      'biceps': _colorFor('biceps', parentScores, palette),
      'triceps': _colorFor('triceps', parentScores, palette),
      'forearms': _colorFor('forearms', parentScores, palette),
      'quadriceps': _colorFor('quadriceps', parentScores, palette),
      'hamstrings': _colorFor('hamstrings', parentScores, palette),
      'glutes': _colorFor('glutes', parentScores, palette),
      'calves': _colorFor('calves', parentScores, palette),
      'core': _colorFor('core', parentScores, palette),
    };

    final figureHeight =
        (widget.compact
                ? math.min(widget.height, 215.0)
                : math.min(widget.height, 235.0))
            .clamp(155.0, 240.0);
    final modelLabel = widget.bodyModel == 'female' ? 'Female' : 'Male';

    return ValueListenableBuilder<int>(
      valueListenable: ExerciseSpriteAtlas.readyVersion,
      builder: (context, _, _) {
        final isFemale = widget.bodyModel == 'female';
        final frontImg = isFemale
            ? (ExerciseSpriteAtlas.get('body_front_female') ??
                  ExerciseSpriteAtlas.get('body_front'))
            : ExerciseSpriteAtlas.get('body_front');
        final backImg = isFemale
            ? (ExerciseSpriteAtlas.get('body_back_female') ??
                  ExerciseSpriteAtlas.get('body_back'))
            : ExerciseSpriteAtlas.get('body_back');
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: figureHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: _FigureTile(
                      label: 'Front',
                      onTap: widget.allowExpandModal
                          ? () => _openModal(initialViewPreset: 'front')
                          : null,
                      painter: _AnatomyFigurePainter(
                        isFront: true,
                        isFemale: isFemale,
                        atlasImage: frontImg,
                        colors: slugColors,
                        baseNeutral: baseNeutral,
                        outlineColor: outline,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _FigureTile(
                      label: 'Back',
                      onTap: widget.allowExpandModal
                          ? () => _openModal(initialViewPreset: 'back')
                          : null,
                      painter: _AnatomyFigurePainter(
                        isFront: false,
                        isFemale: isFemale,
                        atlasImage: backImg,
                        colors: slugColors,
                        baseNeutral: baseNeutral,
                        outlineColor: outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.allowExpandModal) ...[
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: Tooltip(
                  message: 'Fullscreen 3D Anatomy',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => _openModal(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.view_in_ar_rounded,
                              size: 15,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Tap for $modelLabel 3D',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.open_in_full_rounded,
                              size: 13,
                              color: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _FigureTile extends StatelessWidget {
  const _FigureTile({
    required this.label,
    required this.painter,
    this.onTap,
  });

  final String label;
  final CustomPainter painter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Column(
          children: [
            Expanded(
              child: Ink(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? const [Color(0xFF313A4C), Color(0xFF232A38)]
                        : const [Color(0xFFD6CEC8), Color(0xFFE8E2DC)],
                  ),
                ),
                child: CustomPaint(
                  painter: painter,
                  size: Size.infinite,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnatomyFigurePainter extends CustomPainter {
  const _AnatomyFigurePainter({
    required this.isFront,
    this.isFemale = false,
    required this.atlasImage,
    required this.colors,
    required this.baseNeutral,
    required this.outlineColor,
  });

  final bool isFront;
  final bool isFemale;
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
      // High-density 2D colorization: rich hue saturation + multiplicative/overlay glaze
      // so both front and back views pop clearly while preserving fiber lines.
      final denseHueAlpha = (c.a * 1.42 + 0.22).clamp(0.72, 1.0);
      final fillAlpha = (c.a * 0.68 + 0.16).clamp(0.32, 0.72);
      final glowAlpha = (c.a * 0.54).clamp(0.20, 0.46);

      canvas.drawOval(
        local,
        Paint()
          ..color = c.withValues(alpha: denseHueAlpha)
          ..blendMode = BlendMode.color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
      canvas.drawOval(
        local,
        Paint()
          ..color = c.withValues(alpha: fillAlpha)
          ..blendMode = BlendMode.srcATop
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
      canvas.drawOval(
        local,
        Paint()
          ..color = c.withValues(alpha: glowAlpha)
          ..blendMode = BlendMode.overlay
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
      );
      canvas.restore();
    }

    if (isFront) {
      final shoulders = colors['shoulders'];
      if (shoulders != null) {
        if (isFemale) {
          tintOval(0.245, 0.175, 0.375, 0.255, shoulders, angleRad: -0.35);
          tintOval(0.635, 0.175, 0.765, 0.255, shoulders, angleRad: 0.35);
        } else {
          tintOval(0.28, 0.16, 0.41, 0.245, shoulders, angleRad: -0.35);
          tintOval(0.59, 0.16, 0.72, 0.245, shoulders, angleRad: 0.35);
        }
      }
      final chest = colors['chest'];
      if (chest != null) {
        if (isFemale) {
          tintOval(0.355, 0.195, 0.50, 0.295, chest);
          tintOval(0.51, 0.195, 0.655, 0.295, chest);
        } else {
          tintOval(0.355, 0.19, 0.495, 0.285, chest);
          tintOval(0.505, 0.19, 0.645, 0.285, chest);
        }
      }
      final core = colors['core'];
      if (core != null) {
        if (isFemale) {
          tintOval(0.40, 0.305, 0.62, 0.435, core);
        } else {
          tintOval(0.39, 0.275, 0.61, 0.415, core);
        }
      }
      final biceps = colors['biceps'];
      if (biceps != null) {
        if (isFemale) {
          tintOval(0.21, 0.245, 0.335, 0.345, biceps, angleRad: 0.36);
          tintOval(0.675, 0.245, 0.80, 0.345, biceps, angleRad: -0.36);
        } else {
          tintOval(0.22, 0.23, 0.345, 0.345, biceps, angleRad: 0.42);
          tintOval(0.655, 0.23, 0.78, 0.345, biceps, angleRad: -0.42);
        }
      }
      final forearms = colors['forearms'];
      if (forearms != null) {
        if (isFemale) {
          tintOval(0.115, 0.34, 0.245, 0.46, forearms, angleRad: 0.52);
          tintOval(0.765, 0.34, 0.895, 0.46, forearms, angleRad: -0.52);
        } else {
          tintOval(0.12, 0.32, 0.26, 0.445, forearms, angleRad: 0.55);
          tintOval(0.74, 0.32, 0.88, 0.445, forearms, angleRad: -0.55);
        }
      }
      final quads = colors['quadriceps'];
      if (quads != null) {
        if (isFemale) {
          tintOval(0.285, 0.515, 0.485, 0.675, quads);
          tintOval(0.525, 0.515, 0.725, 0.675, quads);
        } else {
          tintOval(0.355, 0.585, 0.495, 0.70, quads);
          tintOval(0.505, 0.585, 0.645, 0.70, quads);
        }
      }
      final calves = colors['calves'];
      if (calves != null) {
        if (isFemale) {
          tintOval(0.29, 0.725, 0.435, 0.875, calves);
          tintOval(0.575, 0.725, 0.72, 0.875, calves);
        } else {
          tintOval(0.365, 0.72, 0.485, 0.87, calves);
          tintOval(0.515, 0.72, 0.635, 0.87, calves);
        }
      }
    } else {
      final shoulders = colors['shoulders'];
      if (shoulders != null) {
        if (isFemale) {
          tintOval(0.24, 0.18, 0.36, 0.245, shoulders, angleRad: -0.32);
          tintOval(0.64, 0.18, 0.76, 0.245, shoulders, angleRad: 0.32);
        } else {
          tintOval(0.21, 0.165, 0.35, 0.235, shoulders, angleRad: -0.32);
          tintOval(0.65, 0.165, 0.79, 0.235, shoulders, angleRad: 0.32);
        }
      }
      final back = colors['back'];
      if (back != null) {
        if (isFemale) {
          tintOval(0.34, 0.155, 0.66, 0.275, back);
          tintOval(0.32, 0.225, 0.68, 0.38, back);
        } else {
          tintOval(0.35, 0.135, 0.65, 0.26, back);
          tintOval(0.30, 0.22, 0.70, 0.39, back);
        }
      }
      final triceps = colors['triceps'];
      if (triceps != null) {
        if (isFemale) {
          tintOval(0.20, 0.235, 0.325, 0.345, triceps, angleRad: 0.35);
          tintOval(0.675, 0.235, 0.80, 0.345, triceps, angleRad: -0.35);
        } else {
          tintOval(0.15, 0.22, 0.285, 0.345, triceps, angleRad: 0.35);
          tintOval(0.715, 0.22, 0.85, 0.345, triceps, angleRad: -0.35);
        }
      }
      final forearms = colors['forearms'];
      if (forearms != null) {
        if (isFemale) {
          tintOval(0.11, 0.34, 0.24, 0.455, forearms, angleRad: 0.48);
          tintOval(0.76, 0.34, 0.89, 0.455, forearms, angleRad: -0.48);
        } else {
          tintOval(0.08, 0.325, 0.215, 0.465, forearms, angleRad: 0.28);
          tintOval(0.785, 0.325, 0.92, 0.465, forearms, angleRad: -0.28);
        }
      }
      final glutes = colors['glutes'];
      if (glutes != null) {
        if (isFemale) {
          tintOval(0.32, 0.46, 0.68, 0.56, glutes);
        } else {
          tintOval(0.295, 0.435, 0.705, 0.555, glutes);
        }
      }
      final hamstrings = colors['hamstrings'];
      if (hamstrings != null) {
        if (isFemale) {
          tintOval(0.31, 0.56, 0.485, 0.685, hamstrings);
          tintOval(0.515, 0.56, 0.69, 0.685, hamstrings);
        } else {
          tintOval(0.30, 0.56, 0.485, 0.695, hamstrings);
          tintOval(0.515, 0.56, 0.70, 0.695, hamstrings);
        }
      }
      final calves = colors['calves'];
      if (calves != null) {
        if (isFemale) {
          tintOval(0.35, 0.71, 0.465, 0.865, calves);
          tintOval(0.535, 0.71, 0.65, 0.865, calves);
        } else {
          tintOval(0.335, 0.71, 0.47, 0.85, calves);
          tintOval(0.53, 0.71, 0.665, 0.85, calves);
        }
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
      ..color = outlineColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35;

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
        oldDelegate.isFemale != isFemale ||
        oldDelegate.atlasImage != atlasImage ||
        oldDelegate.colors != colors ||
        oldDelegate.baseNeutral != baseNeutral ||
        oldDelegate.outlineColor != outlineColor;
  }
}
