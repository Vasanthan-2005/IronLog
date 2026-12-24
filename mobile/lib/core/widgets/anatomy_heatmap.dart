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

/// Front and back of the body with the trained muscles in their colours.
///
/// The muscles, their colours and their names are the same as on the 3D body.
/// Tapping a muscle opens the 3D view with that muscle selected.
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

  void _tapped(String? subKey, {required bool front}) {
    if (subKey != null) widget.onSubMuscleSelected?.call(subKey);
    _openModal(
      initialSubKey: subKey,
      initialViewPreset: front ? 'front' : 'back',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final highlight = AnatomyHighlight.resolve(
      primaryMuscleSlug: widget.primaryMuscleSlug,
      secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
      muscleIntensity: widget.muscleIntensity,
      profile: widget.profile,
      subMuscleIntensities: widget.subMuscleIntensities,
    );
    final colours = <String, Color>{
      for (final muscle in AnatomyFigure.muscles)
        muscle: ?highlight.subColor(muscle, palette),
    };

    final figureHeight =
        (widget.compact
                ? math.min(widget.height, 230.0)
                : math.min(widget.height, 290.0))
            .clamp(155.0, 290.0);
    final modelLabel = widget.bodyModel == 'female' ? 'Female' : 'Male';
    final tappable =
        widget.allowExpandModal || widget.onSubMuscleSelected != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: figureHeight,
          child: Row(
            children: [
              for (final front in const [true, false]) ...[
                if (!front) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _FigureTile(
                    label: front ? 'Front' : 'Back',
                    bodyModel: widget.bodyModel,
                    front: front,
                    colours: colours,
                    onTapMuscle: tappable
                        ? (muscle) => _tapped(muscle, front: front)
                        : null,
                  ),
                ),
              ],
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
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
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
  }
}

/// One side of the body on its card.
class _FigureTile extends StatefulWidget {
  const _FigureTile({
    required this.label,
    required this.bodyModel,
    required this.front,
    required this.colours,
    this.onTapMuscle,
  });

  final String label;
  final String bodyModel;
  final bool front;
  final Map<String, Color> colours;

  /// Called with the muscle under the finger, or null beside the muscles.
  final ValueChanged<String?>? onTapMuscle;

  @override
  State<_FigureTile> createState() => _FigureTileState();
}

class _FigureTileState extends State<_FigureTile> {
  final _pictureKey = GlobalKey();
  ui.Image? _image;
  bool _missing = false;
  int _request = 0;
  Offset? _tapPosition;

  @override
  void initState() {
    super.initState();
    _image = AnatomyFigure.peek(
      widget.bodyModel,
      front: widget.front,
    )?.painted(widget.colours);
    if (_image == null) unawaited(_paint());
  }

  @override
  void didUpdateWidget(covariant _FigureTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bodyModel != widget.bodyModel ||
        oldWidget.front != widget.front ||
        !mapEquals(oldWidget.colours, widget.colours)) {
      unawaited(_paint());
    }
  }

  Future<void> _paint() async {
    final request = ++_request;
    final figure = await AnatomyFigure.load(
      widget.bodyModel,
      front: widget.front,
    );
    final image = await figure?.paint(widget.colours);
    if (!mounted || request != _request) return;
    setState(() {
      _image = image;
      _missing = image == null;
    });
  }

  void _handleTap() {
    final box = _pictureKey.currentContext?.findRenderObject() as RenderBox?;
    final image = _image;
    final position = _tapPosition;
    _tapPosition = null;
    String? muscle;
    if (box != null && image != null && position != null) {
      final picture = _FigurePainter.pictureRect(image, box.size);
      final spot = box.globalToLocal(position) - picture.topLeft;
      muscle = AnatomyFigure.peek(widget.bodyModel, front: widget.front)
          ?.muscleAt(spot.dx / picture.width, spot.dy / picture.height);
    }
    widget.onTapMuscle?.call(muscle);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final image = _image;
    final radius = BorderRadius.circular(AppRadius.sm);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTapUp: widget.onTapMuscle == null
            ? null
            : (details) => _tapPosition = details.globalPosition,
        onTap: widget.onTapMuscle == null ? null : _handleTap,
        borderRadius: radius,
        child: Column(
          children: [
            Expanded(
              child: Ink(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.45,
                    ),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? const [Color(0xFF313A4C), Color(0xFF232A38)]
                        : const [Color(0xFFD6CEC8), Color(0xFFE8E2DC)],
                  ),
                ),
                child: Semantics(
                  image: true,
                  label: '${widget.label} of the body with the trained muscles',
                  child: SizedBox.expand(
                    key: _pictureKey,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: image != null
                          ? CustomPaint(
                              size: Size.infinite,
                              painter: _FigurePainter(image),
                            )
                          : _missing
                          ? Icon(
                              Icons.accessibility_new_rounded,
                              size: 72,
                              color: theme.colorScheme.outline,
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(widget.label, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  const _FigurePainter(this.image);

  final ui.Image image;

  /// Where the picture lies: as large as possible, in the middle.
  static Rect pictureRect(ui.Image image, Size size) {
    final scale = math.min(size.width / image.width, size.height / image.height);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: image.width * scale,
      height: image.height * scale,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final picture = pictureRect(image, size);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(picture.center.dx, picture.bottom - 3),
        width: picture.width * 0.56,
        height: 8,
      ),
      Paint()..color = const Color(0x281E293B),
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      picture,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _FigurePainter oldDelegate) =>
      oldDelegate.image != image;
}
