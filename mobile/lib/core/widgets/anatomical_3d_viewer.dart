import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/anatomy/anatomy_touch_model.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/muscle_activation_panel.dart';
import 'package:ironlog/core/widgets/studio_texture.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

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
    this.height = 340,
    this.compact = false,
    this.allowExpandModal = true,
    this.initialViewPreset = 'front',
    this.onSubMuscleSelected,
    this.onExpandRequested,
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
  final double height;
  final bool compact;
  final bool allowExpandModal;
  final String initialViewPreset;
  final ValueChanged<String?>? onSubMuscleSelected;
  final VoidCallback? onExpandRequested;

  @override
  State<Anatomical3DViewer> createState() => _Anatomical3DViewerState();
}

class _Anatomical3DViewerState extends State<Anatomical3DViewer> {
  StudioChannel? _channel;
  bool _isModelLoaded = false;
  String? _loadError;
  String? _selectedSubKey;
  final _panelKey = GlobalKey();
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
      _isModelLoaded = false;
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
  Map<String, dynamic> _nativeState(
    AnatomyHighlight highlight,
    AnatomyThemePalette palette,
  ) {
    return {
      'bodyModel': widget.bodyModel,
      'backgroundColor': palette.studioBackgroundArgb,
      'materials': AnatomyTint.bodyMaterials(
        colorOf: (subKey) => highlight.subColor(subKey, palette),
        selectedSubKey: _selectedSubKey,
      ),
    };
  }

  void _onSceneCreated(StudioChannel channel) {
    _channel = channel;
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
          _isModelLoaded = false;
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

  /// The panel opens under the body; on a small screen the page moves up to show it.
  void _showPanel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _panelKey.currentContext;
      if (panel == null || Scrollable.maybeOf(panel) == null) return;
      Scrollable.ensureVisible(
        panel,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  void _selectSubKey(String? subKey, {bool focusCamera = true}) {
    final normalized = (subKey == _selectedSubKey) ? null : subKey;
    setState(() => _selectedSubKey = normalized);
    if (normalized != null) _showPanel();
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
    if (!mounted) return;
    _channel?.call('setState', _nativeState(_highlight(), AnatomyThemePalette.of(context)));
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
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final highlight = _highlight();
    final subScores = highlight.subScores;
    final activatedSpecs = AnatomyCatalog.subMuscles
        .where((s) => (subScores[s.subKey] ?? 0) > 0.01)
        .toList()
      ..sort(
        (a, b) => (subScores[b.subKey] ?? 0).compareTo(
          subScores[a.subKey] ?? 0,
        ),
      );
    final pillSpecs = _showAllMuscles || activatedSpecs.isEmpty
        ? AnatomyCatalog.subMuscles
        : activatedSpecs;

    final selectedSpec = _selectedSubKey != null
        ? AnatomyCatalog.subMuscleByKey[_selectedSubKey!]
        : null;

    final useNativeFilament = StudioTexture.supported;

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - 86).clamp(140.0, widget.height)
            : widget.height;
        final content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Container(
                height: effectiveHeight,
                decoration: BoxDecoration(
                  color: palette.studioBackground,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.45),
                  ),
                ),
                child: Stack(
              children: [
                if (useNativeFilament)
                  Positioned.fill(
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
                  )
                else
                  Positioned.fill(
                    child: _HeadlessAnatomyCanvas(
                      bodyModel: widget.bodyModel,
                      subScores: subScores,
                      selectedSubKey: _selectedSubKey,
                      onSelectSubKey: (k) => _selectSubKey(k, focusCamera: false),
                    ),
                  ),

                if (useNativeFilament && !_isModelLoaded && _loadError == null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        color: const Color(0x880D1219),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Loading ${widget.bodyModel == 'female' ? 'Female' : 'Male'} 3D Anatomy...',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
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
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                // Top-left model and hint
                Positioned(
                    left: 10,
                    top: 10,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xAA0A0E14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.bodyModel == 'female'
                                  ? Icons.accessibility_new_rounded
                                  : Icons.boy_rounded,
                              size: 14,
                              color: palette.heatMidColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${widget.bodyModel == 'female' ? 'FEMALE' : 'MALE'} 3D · DRAG TO ORBIT',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Top-right camera zoom, reset, and fullscreen buttons
                Positioned(
                  right: 10,
                  top: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StudioIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Zoom in',
                        onTap: () => _adjustZoom(0.35),
                      ),
                      const SizedBox(width: 6),
                      _StudioIconButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Zoom out',
                        onTap: () => _adjustZoom(-0.35),
                      ),
                      const SizedBox(width: 6),
                      _StudioIconButton(
                        icon: Icons.refresh_rounded,
                        tooltip: 'Reset camera',
                        onTap: () => _setCameraPreset('reset'),
                      ),
                      if (widget.allowExpandModal) ...[
                        const SizedBox(width: 6),
                        _StudioIconButton(
                          icon: Icons.open_in_full_rounded,
                          tooltip: 'Fullscreen 3D Anatomy',
                          onTap:
                              widget.onExpandRequested ??
                              () => showAnatomical3DModal(
                                context,
                                bodyModel: widget.bodyModel,
                                profile: widget.profile,
                                muscleIntensity: widget.muscleIntensity,
                                secondaryMuscleSlugs:
                                    widget.secondaryMuscleSlugs,
                                primaryMuscleSlug: widget.primaryMuscleSlug,
                                initialSelectedSubKey: _selectedSubKey,
                                initialViewPreset: _activePreset == 'reset'
                                    ? 'front'
                                    : _activePreset,
                                weightUnit: widget.weightUnit,
                                subMuscleIntensities: widget.subMuscleIntensities,
                                periodLabel: widget.periodLabel,
                              ),
                        ),
                      ],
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xBD0A0E14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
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
        ),
        const SizedBox(height: AppSpacing.sm),
        // Sub-muscle selector chips
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: pillSpecs.length + (activatedSpecs.isEmpty ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              if (idx == pillSpecs.length) {
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(_showAllMuscles ? 'Trained only' : 'All muscles'),
                  onPressed: () => setState(() => _showAllMuscles = !_showAllMuscles),
                );
              }
              final spec = pillSpecs[idx];
              final isSelected = _selectedSubKey == spec.subKey;
              return FilterChip(
                selected: isSelected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: MuscleLevelDot(score: subScores[spec.subKey] ?? 0, size: 9),
                label: Text(
                  spec.shortLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                onSelected: (_) => _selectSubKey(spec.subKey),
              );
            },
          ),
        ),
        if (selectedSpec != null) ...[
          const SizedBox(height: AppSpacing.sm),
          MuscleActivationPanel(
            key: _panelKey,
            subKey: selectedSpec.subKey,
            score: subScores[selectedSpec.subKey] ?? 0,
            profile: widget.profile,
            periodLabel: widget.periodLabel,
            weightUnit: widget.weightUnit,
            onClose: () => _selectSubKey(null),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        const MuscleLevelLegend(),
        if (selectedSpec == null && !widget.compact) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tap a muscle to see which exercises trained it. $muscleEstimateNote',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
          ],
        );
        if (constraints.hasBoundedHeight) {
          return SingleChildScrollView(child: content);
        }
        return content;
      },
    );
  }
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
    final active = AnatomyCatalog.subMuscles
        .where((m) => (subScores[m.subKey] ?? 0) > 0.01)
        .toList();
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
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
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
  const _StudioIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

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
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _CameraPresetChip extends StatelessWidget {
  const _CameraPresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFFFF6C1C)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : Colors.white70,
            ),
          ),
        ),
      ),
    );
  }
}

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
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);
      final viewerHeight = (size.height * 0.54).clamp(320.0, 560.0);
      return Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: const Text('3D Muscular Anatomy'),
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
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
              height: viewerHeight,
              allowExpandModal: false,
            ),
          ),
        ),
      );
    },
  );
}
