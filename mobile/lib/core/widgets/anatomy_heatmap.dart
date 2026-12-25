import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// The front and the back of the body, each in a view of its own, with the trained muscles in
/// their colors. The muscles, colors and names are those of the 3D body.
///
/// With [onSubMuscleSelected] a tap selects a muscle here; without it, a tap opens the 3D body
/// with that muscle selected.
class AnatomicalBodyMap extends StatelessWidget {
  const AnatomicalBodyMap({
    super.key,
    this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    this.muscleIntensity = const {},
    this.subMuscleIntensities = const {},
    this.profile,
    this.bodyModel = 'male',
    this.weightUnit = WeightUnit.kg,
    this.periodLabel,
    this.height = 290,
    this.showMostTrained = false,
    this.allowExpandModal = true,
    this.selectedSubKey,
    this.onSubMuscleSelected,
  });

  final String? primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final Map<String, double> muscleIntensity;
  final Map<String, double> subMuscleIntensities;
  final WorkoutAnatomyProfile? profile;
  final String bodyModel;
  final WeightUnit weightUnit;

  /// The days or the workout that the colors belong to, such as "This week".
  final String? periodLabel;

  /// The most a figure may be high.
  final double height;

  /// Names the muscles that were trained most below each view.
  final bool showMostTrained;
  final bool allowExpandModal;

  /// The muscle with an outline.
  final String? selectedSubKey;

  /// Called with the tapped muscle, or null for a tap beside all muscles.
  final ValueChanged<String?>? onSubMuscleSelected;

  void _open3D(BuildContext context, String? muscle, {required bool front}) => showAnatomical3DModal(
    context,
    bodyModel: bodyModel,
    profile: profile,
    subMuscleIntensities: subMuscleIntensities,
    muscleIntensity: muscleIntensity,
    secondaryMuscleSlugs: secondaryMuscleSlugs,
    primaryMuscleSlug: primaryMuscleSlug,
    initialSelectedSubKey: muscle,
    initialViewPreset: front ? 'front' : 'back',
    weightUnit: weightUnit,
    periodLabel: periodLabel,
  );

  @override
  Widget build(BuildContext context) {
    final scores = AnatomyHighlight.resolve(
      primaryMuscleSlug: primaryMuscleSlug,
      secondaryMuscleSlugs: secondaryMuscleSlugs,
      muscleIntensity: muscleIntensity,
      profile: profile,
      subMuscleIntensities: subMuscleIntensities,
    ).subScores;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final front in const [true, false]) ...[
              if (!front) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _BodySide(
                  bodyModel: bodyModel,
                  front: front,
                  scores: scores,
                  selected: selectedSubKey,
                  height: height,
                  showMostTrained: showMostTrained,
                  onTapMuscle: onSubMuscleSelected ??
                      (allowExpandModal ? (muscle) => _open3D(context, muscle, front: front) : null),
                ),
              ),
            ],
          ],
        ),
        if (allowExpandModal) ...[
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton.icon(
              onPressed: () => _open3D(
                context,
                selectedSubKey,
                front: selectedSubKey == null ||
                    (AnatomyFigure.peek(bodyModel, front: true)?.muscles.containsKey(selectedSubKey) ?? true),
              ),
              icon: const Icon(Icons.view_in_ar_rounded, size: 18),
              label: const Text('Open in 3D'),
            ),
          ),
        ],
      ],
    );
  }
}

/// One side of the body in a panel.
class _BodySide extends StatefulWidget {
  const _BodySide({
    required this.bodyModel,
    required this.front,
    required this.scores,
    required this.selected,
    required this.height,
    required this.showMostTrained,
    required this.onTapMuscle,
  });

  final String bodyModel;
  final bool front;
  final Map<String, double> scores;
  final String? selected;
  final double height;
  final bool showMostTrained;
  final ValueChanged<String?>? onTapMuscle;

  @override
  State<_BodySide> createState() => _BodySideState();
}

class _BodySideState extends State<_BodySide> {
  /// Muscles in the list below the figure.
  static const _listed = 3;

  AnatomyFigure? get _figure => AnatomyFigure.peek(widget.bodyModel, front: widget.front);

  @override
  void initState() {
    super.initState();
    if (_figure == null) {
      unawaited(
        AnatomyFigure.load().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
  }

  void _tapped(Offset position, Size size) {
    final place = _BodyPainter.placeOn(size, position);
    widget.onTapMuscle!(_figure?.muscleAt(place));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final figure = _figure;
    final name = widget.front ? 'Front' : 'Back';
    final trained = [
      for (final spec in AnatomyCatalog.subMuscles)
        if ((widget.scores[spec.subKey] ?? 0) > AnatomyHighlight.inactiveBelow &&
            AnatomyFigure.isMainlySeenFrom(spec.subKey, widget.bodyModel, front: widget.front))
          spec,
    ]..sort((a, b) => widget.scores[b.subKey]!.compareTo(widget.scores[a.subKey]!));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(scheme.surfaceContainerHigh, scheme.onSurface, 0.045),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(name, textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            LayoutBuilder(
              builder: (context, box) {
                final size = Size(
                  box.maxWidth,
                  math.min(widget.height, box.maxWidth * AnatomyFigure.size.height / AnatomyFigure.size.width),
                );
                return Semantics(
                  image: true,
                  label: trained.isEmpty
                      ? '$name of the body, no trained muscles'
                      : '$name of the body. Trained: ${[
                          for (final spec in trained.take(6))
                            '${spec.shortLabel} ${_level(spec.subKey).label.toLowerCase()}',
                        ].join(', ')}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: widget.onTapMuscle == null ? null : (details) => _tapped(details.localPosition, size),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: size,
                        painter: figure == null
                            ? null
                            : _BodyPainter(
                                figure: figure,
                                scores: widget.scores,
                                selected: widget.selected,
                                palette: AnatomyThemePalette.of(context),
                                outline: scheme.onSurface,
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
            if (widget.showMostTrained) ...[
              const SizedBox(height: AppSpacing.sm),
              if (trained.isEmpty)
                Text('Nothing trained', textAlign: TextAlign.center, style: theme.textTheme.bodySmall)
              else
                for (final spec in trained.take(_listed)) _MuscleLine(spec: spec, score: widget.scores[spec.subKey]!),
            ],
          ],
        ),
      ),
    );
  }

  AnatomyActivationTier _level(String subKey) => AnatomyActivationTier.fromScore(widget.scores[subKey] ?? 0);
}

class _MuscleLine extends StatelessWidget {
  const _MuscleLine({required this.spec, required this.score});

  final AnatomySubMuscleSpec spec;
  final double score;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Text(
      spec.shortLabel,
      style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurface),
    );
    final meter = _LevelMeter(score: score);
    // Large text leaves no room for both in one line.
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
        child: isLarge
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, const SizedBox(height: 4), meter],
              )
            : Row(
                children: [
                  Expanded(
                    child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: name),
                  ),
                  const SizedBox(width: 6),
                  meter,
                ],
              ),
      ),
    );
  }
}

/// One to four steps, from low to very high.
class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final palette = AnatomyThemePalette.of(context);
    final level = AnatomyActivationTier.fromScore(score).index;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var step = 1; step < AnatomyActivationTier.values.length; step++)
          Container(
            width: 6,
            height: 8,
            margin: const EdgeInsets.only(left: 2),
            decoration: BoxDecoration(
              color: step <= level ? palette.mapColorForScore(score) : palette.mapBodyColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.figure,
    required this.scores,
    required this.selected,
    required this.palette,
    required this.outline,
  });

  final AnatomyFigure figure;
  final Map<String, double> scores;
  final String? selected;
  final AnatomyThemePalette palette;
  final Color outline;

  static double _scaleOn(Size size) =>
      math.min(size.width / AnatomyFigure.size.width, size.height / AnatomyFigure.size.height);

  /// Where the drawing begins: as large as possible, in the middle.
  static Offset _originOn(Size size) => size.center(Offset.zero) - AnatomyFigure.size.center(Offset.zero) * _scaleOn(size);

  /// The place of the drawing under a point of the widget.
  static Offset placeOn(Size size, Offset point) => (point - _originOn(size)) / _scaleOn(size);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = _scaleOn(size);
    if (scale <= 0) return;
    final origin = _originOn(size);
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(scale)
      ..drawPath(figure.body, Paint()..color = palette.mapBodyColor)
      ..drawPath(figure.hair, Paint()..color = palette.mapHairColor);
    for (final MapEntry(key: muscle, value: shapes) in figure.muscles.entries) {
      final color = palette.mapColorForScore(scores[muscle] ?? 0);
      final isFaded = selected != null && selected != muscle;
      for (final shape in shapes) {
        final bounds = shape.getBounds();
        // Lit from above, which sets the muscles apart without lines of their own.
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              for (final shade in [Color.lerp(color, Colors.white, 0.16)!, Color.lerp(color, Colors.black, 0.05)!])
                isFaded ? Color.lerp(shade, palette.mapBodyColor, 0.55)! : shade,
            ],
          ).createShader(bounds);
        canvas.drawPath(shape, paint);
      }
    }
    if (figure.muscles[selected] case final shapes?) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / scale
        ..strokeJoin = StrokeJoin.round
        ..color = outline;
      for (final shape in shapes) {
        canvas.drawPath(shape, line);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) =>
      old.figure != figure ||
      old.selected != selected ||
      old.palette.mapBodyColor != palette.mapBodyColor ||
      old.palette.isDark != palette.isDark ||
      old.outline != outline ||
      !mapEquals(old.scores, scores);
}
