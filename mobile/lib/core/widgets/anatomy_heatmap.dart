import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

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
/// A tap anywhere on them opens the 3D body from that side, with the tapped muscle selected.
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

  /// Whether taps open the 3D body.
  final bool allowExpandModal;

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
    final highlight = AnatomyHighlight.resolve(
      primaryMuscleSlug: primaryMuscleSlug,
      secondaryMuscleSlugs: secondaryMuscleSlugs,
      muscleIntensity: muscleIntensity,
      profile: profile,
      subMuscleIntensities: subMuscleIntensities,
    );
    final palette = AnatomyThemePalette.of(context);
    final colors = highlight.figureColors(palette);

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
                  scores: highlight.subScores,
                  colors: colors,
                  height: height,
                  showMostTrained: showMostTrained,
                  onOpen3D: allowExpandModal ? (muscle) => _open3D(context, muscle, front: front) : null,
                ),
              ),
            ],
          ],
        ),
        if (allowExpandModal) ...[
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton.icon(
              onPressed: () => _open3D(context, null, front: true),
              icon: const Icon(Icons.view_in_ar_rounded, size: 18),
              label: const Text('Open in 3D'),
            ),
          ),
        ],
      ],
    );
  }
}

/// One side of the body in a panel, which is one large button.
class _BodySide extends StatefulWidget {
  const _BodySide({
    required this.bodyModel,
    required this.front,
    required this.scores,
    required this.colors,
    required this.height,
    required this.showMostTrained,
    required this.onOpen3D,
  });

  final String bodyModel;
  final bool front;
  final Map<String, double> scores;

  /// The color of every trained muscle.
  final Map<String, Color> colors;
  final double height;
  final bool showMostTrained;

  /// Called with the tapped muscle, or null for a tap beside all muscles.
  final ValueChanged<String?>? onOpen3D;

  @override
  State<_BodySide> createState() => _BodySideState();
}

class _BodySideState extends State<_BodySide> {
  /// Muscles in the list below the figure.
  static const _listed = 3;

  /// The painted picture, or null until it is ready.
  ui.Image? _image;
  int _request = 0;

  final _figureKey = GlobalKey();

  /// Where the finger went down on the screen; null when a screen reader opens the panel.
  Offset? _touched;

  AnatomyFigure? get _figure => AnatomyFigure.peek(widget.bodyModel, front: widget.front);

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(covariant _BodySide old) {
    super.didUpdateWidget(old);
    final isOtherBody = old.bodyModel != widget.bodyModel || old.front != widget.front;
    if (isOtherBody) _image = null;
    if (isOtherBody || !mapEquals(old.colors, widget.colors)) _show();
  }

  /// Shows the picture at once if it was painted before. Otherwise the last one of this body stays until then.
  void _show() {
    final request = ++_request;
    // The list below the figure needs both sides.
    final isLoaded = [
      for (final front in const [true, false]) AnatomyFigure.peek(widget.bodyModel, front: front),
    ].every((figure) => figure != null);
    final ready = isLoaded ? _figure!.painted(widget.colors) : null;
    if (ready != null) {
      _image = ready;
      return;
    }
    unawaited(() async {
      if (!isLoaded) await AnatomyFigure.loadBoth(widget.bodyModel);
      final image = await _figure?.paint(widget.colors);
      if (mounted && request == _request) setState(() => _image = image);
    }());
  }

  void _open() => widget.onOpen3D!(_touchedMuscle());

  String? _touchedMuscle() {
    final touched = _touched;
    _touched = null;
    final box = _figureKey.currentContext?.findRenderObject();
    if (touched == null || box is! RenderBox) return null;
    final picture = _BodyPainter.placeOn(box.size);
    final place = box.globalToLocal(touched) - picture.topLeft;
    return _figure?.muscleAt(place.dx / picture.width, place.dy / picture.height);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final image = _image;
    final name = widget.front ? 'Front' : 'Back';
    final trained = [
      for (final spec in AnatomyCatalog.subMuscles)
        if ((widget.scores[spec.subKey] ?? 0) > AnatomyHighlight.inactiveBelow &&
            AnatomyFigure.isMainlySeenFrom(spec.subKey, widget.bodyModel, front: widget.front))
          spec,
    ]..sort((a, b) => widget.scores[b.subKey]!.compareTo(widget.scores[a.subKey]!));

    final onOpen3D = widget.onOpen3D;
    return Material(
      color: Color.lerp(scheme.surfaceContainerHigh, scheme.onSurface, 0.045),
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // The figure below says what this button does.
        excludeFromSemantics: true,
        onTapDown: onOpen3D == null ? null : (details) => _touched = details.globalPosition,
        onTap: onOpen3D == null ? null : _open,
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
                    button: onOpen3D != null,
                    onTapHint: 'open in 3D',
                    onTap: onOpen3D == null ? null : _open,
                    label: trained.isEmpty
                        ? '$name of the body, no trained muscles'
                        : '$name of the body. Trained: ${[for (final spec in trained.take(6)) '${spec.shortLabel} ${_level(spec.subKey).label.toLowerCase()}'].join(', ')}',
                    child: RepaintBoundary(
                      child: SizedBox.fromSize(
                        key: _figureKey,
                        size: size,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: image == null
                              ? const SizedBox.expand()
                              : CustomPaint(size: Size.infinite, painter: _BodyPainter(image)),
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
                  for (final spec in trained.take(_listed))
                    _MuscleLine(
                      spec: spec,
                      score: widget.scores[spec.subKey]!,
                      onTap: onOpen3D == null ? null : () => onOpen3D(spec.subKey),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  AnatomyActivationTier _level(String subKey) => AnatomyActivationTier.fromScore(widget.scores[subKey] ?? 0);
}

class _MuscleLine extends StatelessWidget {
  const _MuscleLine({required this.spec, required this.score, required this.onTap});

  final AnatomySubMuscleSpec spec;
  final double score;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Text(spec.shortLabel, style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurface));
    final meter = _LevelMeter(score: score);
    // Large text leaves no room for both in one line.
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12.5;
    return Semantics(
      button: onTap != null,
      onTapHint: 'open in 3D',
      onTap: onTap,
      label: '${spec.shortLabel}, ${AnatomyActivationTier.fromScore(score).label.toLowerCase()}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 5),
          child: isLarge
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, const SizedBox(height: 4), meter])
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
              color: step <= level ? palette.colorForScore(score) : palette.emptyStepColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter(this.image);

  final ui.Image image;

  /// Where the picture lies: as large as possible, in the middle.
  static Rect placeOn(Size size) {
    final scale = math.min(size.width / AnatomyFigure.size.width, size.height / AnatomyFigure.size.height);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: AnatomyFigure.size.width * scale,
      height: AnatomyFigure.size.height * scale,
    );
  }

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    placeOn(size),
    Paint()..filterQuality = FilterQuality.medium,
  );

  @override
  bool shouldRepaint(covariant _BodyPainter old) => old.image != image;
}
