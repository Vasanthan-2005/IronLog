import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/anatomy/anatomy_touch_model.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/muscle_activation_panel.dart';
import 'package:ironlog/core/widgets/studio_texture.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// The 3D body that can be turned, and what is known about its muscles.
///
/// The body stands on a stage of its own that neither scrolls nor changes its size: a finger on it
/// always turns the body, and only the part beside or below it scrolls. Needs a bounded height.
class Anatomical3DViewer extends StatefulWidget {
  const Anatomical3DViewer({
    super.key,
    this.bodyModel = 'male',
    this.profile,
    this.subMuscleIntensities = const {},
    this.muscleIntensity = const {},
    this.secondaryMuscleSlugs = const [],
    this.primaryMuscleSlug,
    this.selectedSubKey,
    this.weightUnit = WeightUnit.kg,
    this.periodLabel,
    this.initialViewPreset = 'front',
    this.onSubMuscleSelected,
  });

  final String bodyModel;
  final WorkoutAnatomyProfile? profile;
  final Map<String, double> subMuscleIntensities;
  final Map<String, double> muscleIntensity;
  final List<String> secondaryMuscleSlugs;
  final String? primaryMuscleSlug;
  final String? selectedSubKey;
  final WeightUnit weightUnit;

  /// The days or the workout that the colours belong to, such as "This week".
  final String? periodLabel;
  final String initialViewPreset;
  final ValueChanged<String?>? onSubMuscleSelected;

  @override
  State<Anatomical3DViewer> createState() => _Anatomical3DViewerState();
}

class _Anatomical3DViewerState extends State<Anatomical3DViewer> {
  StudioChannel? _channel;
  bool _isModelLoaded = false;

  /// The scene covers the still picture completely.
  bool _isSceneShown = false;
  String? _loadError;
  String? _selectedSubKey;
  final _stageKey = GlobalKey();
  bool _showAllMuscles = false;
  String _activePreset = 'front';

  @override
  void initState() {
    super.initState();
    _selectedSubKey = widget.selectedSubKey;
    _activePreset = widget.initialViewPreset;
    unawaited(AnatomyTouchModel.load(widget.bodyModel));
  }

  static double _initialYawForPreset(String preset) {
    switch (preset) {
      case 'back':
        return 180.0;
      case 'left':
        return 90.0;
      case 'right':
        return -90.0;
      default:
        return 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant Anatomical3DViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedSubKey != oldWidget.selectedSubKey) {
      _selectedSubKey = widget.selectedSubKey;
    }
    if (oldWidget.bodyModel != widget.bodyModel) {
      _isModelLoaded = _isSceneShown = false;
      _loadError = null;
      unawaited(AnatomyTouchModel.load(widget.bodyModel));
    }
    _pushNativeState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pushNativeState(); // the colours depend on the theme
  }

  /// The same decision as in the 2D map, so both always show the same colours.
  AnatomyHighlight _highlight() {
    return AnatomyHighlight.resolve(
      primaryMuscleSlug: widget.primaryMuscleSlug,
      secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
      muscleIntensity: widget.muscleIntensity,
      profile: widget.profile,
      subMuscleIntensities: widget.subMuscleIntensities,
    );
  }

  /// Everything the native 3D view needs to draw the current state.
  Map<String, dynamic> _nativeState(AnatomyHighlight highlight, AnatomyThemePalette palette) {
    return {
      'bodyModel': widget.bodyModel,
      'backgroundColor': palette.studioBackgroundArgb,
      'materials': AnatomyTint.bodyMaterials(
        colorOf: (subKey) => highlight.subColor(subKey, palette),
        selectedSubKey: _selectedSubKey,
      ),
    };
  }

  /// What the scene shows now, to send it nothing twice.
  ({String body, AnatomyThemePalette palette, String? selected, Map<String, double> scores})? _shown;

  void _onSceneCreated(StudioChannel channel) {
    _channel = channel;
    _shown = null;
    _pushNativeState();
  }

  void _onSceneMessage(String method, Object? arguments) {
    switch (method) {
      case 'onModelLoaded':
        if (arguments is Map && arguments['bodyModel'] != widget.bodyModel) return;
        setState(() {
          _isModelLoaded = true;
          _loadError = null;
        });
      case 'onModelError':
        setState(() {
          _isModelLoaded = _isSceneShown = false;
          _loadError = (arguments as Map<dynamic, dynamic>?)?['message'] as String? ?? '3D model error';
        });
      case 'onTap':
        unawaited(_onTapped(AnatomyTap.fromMap(arguments! as Map<dynamic, dynamic>)));
    }
  }

  Future<void> _onTapped(AnatomyTap tap) async {
    final model = await AnatomyTouchModel.load(widget.bodyModel);
    if (!mounted || model == null) return;
    _selectSubKey(model.muscleAt(tap), focusCamera: false);
  }

  void _selectSubKey(String? subKey, {bool focusCamera = true}) {
    final normalized = (subKey == _selectedSubKey) ? null : subKey;
    setState(() => _selectedSubKey = normalized);
    widget.onSubMuscleSelected?.call(normalized);
    _pushNativeState();

    if (focusCamera && _channel != null) {
      if (normalized == null) {
        _channel!.call('focusRegion', <String, dynamic>{});
      } else {
        final spec = AnatomyCatalog.subMuscleByKey[normalized];
        if (spec != null) {
          _channel!.call('focusRegion', {
            'subKey': normalized,
            'targetX': spec.focusTarget[0],
            'targetY': spec.focusTarget[1],
            'targetZ': spec.focusTarget[2],
            'dirX': spec.focusDir[0],
            'dirY': spec.focusDir[1],
            'dirZ': spec.focusDir[2],
            'zoom': 1.85,
          });
        }
      }
    }
  }

  void _pushNativeState() {
    final channel = _channel;
    if (!mounted || channel == null) return;
    final highlight = _highlight();
    final palette = AnatomyThemePalette.of(context);
    final shown = _shown;
    if (shown != null &&
        shown.body == widget.bodyModel &&
        shown.selected == _selectedSubKey &&
        shown.palette.studioBackgroundArgb == palette.studioBackgroundArgb &&
        shown.palette.isDark == palette.isDark &&
        mapEquals(shown.scores, highlight.subScores)) {
      return;
    }
    _shown = (body: widget.bodyModel, palette: palette, selected: _selectedSubKey, scores: highlight.subScores);
    channel.call('setState', _nativeState(highlight, palette));
  }

  void _setCameraPreset(String preset) {
    if (preset == 'reset') {
      final hadSel = _selectedSubKey != null;
      setState(() {
        _activePreset = 'front';
        _selectedSubKey = null;
      });
      if (hadSel) {
        widget.onSubMuscleSelected?.call(null);
      }
      _pushNativeState();
      _channel?.call('setCameraPreset', {'preset': 'reset'});
      return;
    }
    setState(() => _activePreset = preset);
    _channel?.call('setCameraPreset', {'preset': preset});
  }

  void _adjustZoom(double delta) {
    _channel?.call('adjustZoom', {'delta': delta});
  }

  @override
  Widget build(BuildContext context) {
    final subScores = _highlight().subScores;
    return LayoutBuilder(
      builder: (context, box) {
        final isWide = box.maxWidth > box.maxHeight && box.maxWidth >= 600;
        // The same view moves along when the phone is turned, with the body as it stands.
        final stage = KeyedSubtree(key: _stageKey, child: _stage(context, subScores));
        final details = _details(context, subScores);
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: stage),
              const SizedBox(width: AppSpacing.md),
              Expanded(flex: 2, child: details),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: box.maxHeight * 0.6, child: stage),
            const SizedBox(height: AppSpacing.sm),
            Expanded(child: details),
          ],
        );
      },
    );
  }

  Widget _stage(BuildContext context, Map<String, double> subScores) {
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final useNativeFilament = StudioTexture.supported;
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.studioBackground, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          children: [
            if (useNativeFilament) ...[
              // The keys keep the scene as it is when the picture before it goes away.
              if (!_isSceneShown)
                Positioned.fill(
                  key: const ValueKey('still'),
                  child: _StillBody(
                    bodyModel: widget.bodyModel,
                    front: widget.initialViewPreset != 'back',
                    colors: _highlight().figureColors(palette),
                    selected: _selectedSubKey,
                  ),
                ),
              Positioned.fill(
                key: const ValueKey('scene'),
                child: AnimatedOpacity(
                  opacity: _isModelLoaded ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  onEnd: () => setState(() => _isSceneShown = _isModelLoaded),
                  child: StudioTexture(
                    kind: 'anatomy',
                    params: () => {
                      ..._nativeState(_highlight(), AnatomyThemePalette.of(context)),
                      'initialYaw': _initialYawForPreset(widget.initialViewPreset),
                    },
                    onCreated: _onSceneCreated,
                    onMessage: _onSceneMessage,
                    onFailed: () => setState(() => _loadError = 'The 3D view could not be started'),
                    onTap: (at, size) => _channel?.call('tap', {
                      'x': at.dx,
                      'y': at.dy,
                      'width': size.width,
                      'height': size.height,
                      'touchRadius': 12.0,
                    }),
                  ),
                ),
              ),
            ] else
              Positioned.fill(
                child: _HeadlessAnatomyCanvas(
                  bodyModel: widget.bodyModel,
                  subScores: subScores,
                  selectedSubKey: _selectedSubKey,
                  onSelectSubKey: (k) => _selectSubKey(k, focusCamera: false),
                ),
              ),

            if (_loadError != null)
              Positioned.fill(
                child: Container(
                  color: const Color(0xCC0D1219),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    _loadError!,
                    style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),

            Positioned(
              left: 14,
              top: 18,
              right: 170,
              child: IgnorePointer(
                child: Text(
                  useNativeFilament && !_isModelLoaded ? 'Loading the 3D body…' : 'Drag to turn, pinch to zoom',
                  maxLines: 2,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),

            // Zoom and reset
            Positioned(
              right: 10,
              top: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StudioIconButton(icon: Icons.add_rounded, tooltip: 'Zoom in', onTap: () => _adjustZoom(0.35)),
                  const SizedBox(width: 6),
                  _StudioIconButton(icon: Icons.remove_rounded, tooltip: 'Zoom out', onTap: () => _adjustZoom(-0.35)),
                  const SizedBox(width: 6),
                  _StudioIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Reset camera',
                    onTap: () => _setCameraPreset('reset'),
                  ),
                ],
              ),
            ),

            // Bottom camera presets pill strip (Front / Back / Left / Right)
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xBD0A0E14),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final item in const [
                          ('front', 'Front'),
                          ('back', 'Back'),
                          ('left', 'Left'),
                          ('right', 'Right'),
                        ])
                          _CameraPresetChip(
                            label: item.$2,
                            selected: _activePreset == item.$1,
                            onTap: () => _setCameraPreset(item.$1),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The names of the muscles, and what is known about the chosen one.
  Widget _details(BuildContext context, Map<String, double> subScores) {
    final theme = Theme.of(context);
    double scoreOf(AnatomySubMuscleSpec spec) => subScores[spec.subKey] ?? 0;
    final trained = AnatomyCatalog.subMuscles.where((s) => scoreOf(s) > 0.01).toList()
      ..sort((a, b) => scoreOf(b).compareTo(scoreOf(a)));
    final listed = _showAllMuscles || trained.isEmpty ? AnatomyCatalog.subMuscles : trained;
    final selected = AnatomyCatalog.subMuscleByKey[_selectedSubKey];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: listed.length + (trained.isEmpty ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              if (index == listed.length) {
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(_showAllMuscles ? 'Trained only' : 'All muscles'),
                  onPressed: () => setState(() => _showAllMuscles = !_showAllMuscles),
                );
              }
              final spec = listed[index];
              final isSelected = _selectedSubKey == spec.subKey;
              return FilterChip(
                selected: isSelected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: MuscleLevelDot(score: scoreOf(spec), size: 9),
                label: Text(
                  spec.shortLabel,
                  style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500),
                ),
                onSelected: (_) => _selectSubKey(spec.subKey),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (selected != null) ...[
                  MuscleActivationPanel(
                    subKey: selected.subKey,
                    score: scoreOf(selected),
                    profile: widget.profile,
                    periodLabel: widget.periodLabel,
                    weightUnit: widget.weightUnit,
                    onClose: () => _selectSubKey(null),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const MuscleLevelLegend(),
                if (selected == null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Tap a muscle to see which exercises trained it. $muscleEstimateNote',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The picture of the 2D map, just where the 3D body is about to stand: there is a body from the
/// first moment on, and it does not move when the scene takes its place.
class _StillBody extends StatefulWidget {
  const _StillBody({required this.bodyModel, required this.front, required this.colors, required this.selected});

  final String bodyModel;
  final bool front;
  final Map<String, Color> colors;
  final String? selected;

  @override
  State<_StillBody> createState() => _StillBodyState();
}

class _StillBodyState extends State<_StillBody> {
  /// The picture as a share of the height of the stage, and how far its middle is below that of
  /// the stage. Measured on pictures of both, see `tools/exercise3d`.
  static const _height = 0.905;
  static const _below = 0.0025;

  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    // The map has painted this one already; the one with the chosen muscle takes a moment.
    _image = AnatomyFigure.peek(widget.bodyModel, front: widget.front)?.painted(widget.colors);
    unawaited(_paint());
  }

  Future<void> _paint() async {
    final figure =
        AnatomyFigure.peek(widget.bodyModel, front: widget.front) ??
        await AnatomyFigure.load(widget.bodyModel, front: widget.front);
    final image = await figure?.paint(widget.colors, selected: widget.selected);
    if (mounted && image != null) setState(() => _image = image);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final height = box.maxHeight * _height;
      return Center(
        child: Transform.translate(
          offset: Offset(0, box.maxHeight * _below),
          child: RawImage(
            image: _image,
            width: height * AnatomyFigure.size.width / AnatomyFigure.size.height,
            height: height,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
      );
    },
  );
}

class _HeadlessAnatomyCanvas extends StatelessWidget {
  const _HeadlessAnatomyCanvas({
    required this.bodyModel,
    required this.subScores,
    required this.selectedSubKey,
    required this.onSelectSubKey,
  });

  final String bodyModel;
  final Map<String, double> subScores;
  final String? selectedSubKey;
  final ValueChanged<String?> onSelectSubKey;

  @override
  Widget build(BuildContext context) {
    final active = AnatomyCatalog.subMuscles.where((m) => (subScores[m.subKey] ?? 0) > 0.01).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 46, 12, 50),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${bodyModel == 'female' ? 'Female' : 'Male'} 3D Anatomy',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: Colors.white70, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              if (active.isEmpty)
                const Text(
                  'No activated muscle regions in current selection',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final spec in active.take(8))
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(
                          '${spec.shortLabel} · ${AnatomyActivationTier.fromScore(subScores[spec.subKey] ?? 0).label}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: selectedSubKey == spec.subKey
                            ? const Color(0xFFFF6C1C).withValues(alpha: 0.35)
                            : Colors.white.withValues(alpha: 0.12),
                        onPressed: () => onSelectSubKey(spec.subKey),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudioIconButton extends StatelessWidget {
  const _StudioIconButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xBA0A0E14),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _CameraPresetChip extends StatelessWidget {
  const _CameraPresetChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFF6C1C) : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the 3D body on a page of its own.
Future<void> showAnatomical3DModal(
  BuildContext context, {
  String bodyModel = 'male',
  WorkoutAnatomyProfile? profile,
  Map<String, double> subMuscleIntensities = const {},
  Map<String, double> muscleIntensity = const {},
  List<String> secondaryMuscleSlugs = const [],
  String? primaryMuscleSlug,
  String? initialSelectedSubKey,
  String initialViewPreset = 'front',
  WeightUnit weightUnit = WeightUnit.kg,
  String? periodLabel,
}) {
  // A page and not a dialog: what is behind a dialog is drawn again for every picture of the scene.
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: 0.94, end: 1.0).chain(CurveTween(curve: Curves.easeOutCubic))),
          child: child,
        ),
      ),
      pageBuilder: (context, _, _) => Scaffold(
        appBar: AppBar(
          title: const Text('3D Muscular Anatomy'),
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
            child: Anatomical3DViewer(
              bodyModel: bodyModel,
              profile: profile,
              subMuscleIntensities: subMuscleIntensities,
              muscleIntensity: muscleIntensity,
              secondaryMuscleSlugs: secondaryMuscleSlugs,
              primaryMuscleSlug: primaryMuscleSlug,
              selectedSubKey: initialSelectedSubKey,
              initialViewPreset: initialViewPreset,
              weightUnit: weightUnit,
              periodLabel: periodLabel,
            ),
          ),
        ),
      ),
    ),
  );
}
