import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

bool get _isFlutterTestRuntime {
  if (kIsWeb) return false;
  return Platform.environment.containsKey('FLUTTER_TEST');
}

@immutable
class AnatomyMuscleStats {
  const AnatomyMuscleStats({
    required this.exerciseCount,
    required this.totalSets,
    required this.totalVolumeGramReps,
    required this.sessionFrequency,
    required this.primarySets,
    required this.secondarySets,
    this.lastTrainedMs,
    this.weeklyTrendLabel,
  });

  final int exerciseCount;
  final int totalSets;
  final int totalVolumeGramReps;
  final int sessionFrequency;
  final int primarySets;
  final int secondarySets;
  final int? lastTrainedMs;
  final String? weeklyTrendLabel;
}

class Anatomical3DViewer extends StatefulWidget {
  const Anatomical3DViewer({
    super.key,
    this.bodyModel = 'male',
    this.profile,
    this.subMuscleIntensities = const {},
    this.muscleIntensity = const {},
    this.muscleSetCounts = const {},
    this.secondarySubKeys = const {},
    this.secondaryMuscleSlugs = const [],
    this.primaryMuscleSlug,
    this.selectedSubKey,
    this.weightUnit = WeightUnit.kg,
    this.statsLookup,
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
  final Map<String, int> muscleSetCounts;
  final Set<String> secondarySubKeys;
  final List<String> secondaryMuscleSlugs;
  final String? primaryMuscleSlug;
  final String? selectedSubKey;
  final WeightUnit weightUnit;
  final AnatomyMuscleStats? Function(String subKey, String parentSlug)?
      statsLookup;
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
  MethodChannel? _channel;
  int? _platformViewId;
  bool _isModelLoaded = false;
  String? _loadError;
  String? _selectedSubKey;
  bool _showAllMuscles = false;
  String _activePreset = 'front';

  @override
  void initState() {
    super.initState();
    _selectedSubKey = widget.selectedSubKey;
    _activePreset = widget.initialViewPreset;
    AnatomyCatalog.loadManifest();
  }

  static double _initialYawForPreset(String preset) {
    switch (preset) {
      case 'back':
        return 180.0;
      case 'left':
        return 90.0;
      case 'right':
        return -90.0;
      case 'front':
        return 0.0;
      default:
        return 16.0;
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
    }
    _pushNativeState();
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  Map<String, double> _resolvedSubIntensities() {
    final merged = <String, double>{};
    if (widget.muscleIntensity.isNotEmpty) {
      merged.addAll(
        AnatomyCatalog.expandParentScoresToSubKeys(widget.muscleIntensity),
      );
    }
    if (widget.primaryMuscleSlug != null &&
        widget.primaryMuscleSlug!.trim().isNotEmpty) {
      final pNorm = AnatomyCatalog.normalizeParentSlug(
        widget.primaryMuscleSlug!,
      );
      for (final spec in AnatomyCatalog.subMusclesForParent(pNorm)) {
        merged[spec.subKey] = 1.0;
      }
      for (final sec in widget.secondaryMuscleSlugs) {
        final sNorm = AnatomyCatalog.normalizeParentSlug(sec);
        if (sNorm == pNorm) continue;
        for (final spec in AnatomyCatalog.subMusclesForParent(sNorm)) {
          merged.putIfAbsent(spec.subKey, () => 0.48);
        }
      }
    }
    if (widget.profile != null) {
      merged.addAll(widget.profile!.subMuscleScores);
    }
    if (widget.subMuscleIntensities.isNotEmpty) {
      merged.addAll(widget.subMuscleIntensities);
    }
    return merged;
  }

  Set<String> _resolvedSecondarySubKeys() {
    final out = <String>{...widget.secondarySubKeys};
    if (widget.profile != null) {
      out.addAll(widget.profile!.secondarySubKeys);
    }
    for (final secSlug in widget.secondaryMuscleSlugs) {
      for (final s in AnatomyCatalog.subMusclesForParent(secSlug)) {
        if (widget.profile == null ||
            !widget.profile!.primarySubKeys.contains(s.subKey)) {
          out.add(s.subKey);
        }
      }
    }
    return out;
  }

  Color _studioBgColor(BuildContext context) {
    return AnatomyThemePalette.of(context).studioBackground;
  }

  void _onPlatformViewCreated(int viewId) {
    _platformViewId = viewId;
    final channel = MethodChannel('com.ironlog.app/anatomy_3d_$viewId');
    _channel = channel;
    channel.setMethodCallHandler(_handleNativeCallback);
    _pushNativeState();
  }

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'onModelLoaded':
        setState(() {
          _isModelLoaded = true;
          _loadError = null;
        });
        break;
      case 'onModelError':
        final args = call.arguments as Map<dynamic, dynamic>?;
        setState(() {
          _isModelLoaded = false;
          _loadError = args?['message'] as String? ?? '3D model error';
        });
        break;
      case 'onMuscleTapped':
        final args = call.arguments as Map<dynamic, dynamic>?;
        final tappedSubKey = args?['subKey'] as String?;
        _selectSubKey(tappedSubKey, focusCamera: false);
        break;
    }
    return null;
  }

  void _selectSubKey(String? subKey, {bool focusCamera = true}) {
    final normalized = (subKey == _selectedSubKey) ? null : subKey;
    setState(() => _selectedSubKey = normalized);
    widget.onSubMuscleSelected?.call(normalized);
    _pushNativeState();

    if (focusCamera && _channel != null) {
      if (normalized == null) {
        _channel!.invokeMethod('focusRegion', <String, dynamic>{});
      } else {
        final spec = AnatomyCatalog.subMuscleByKey[normalized];
        if (spec != null) {
          _channel!.invokeMethod('focusRegion', {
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
    unawaited(_sendNativeState());
  }

  Future<void> _sendNativeState() async {
    final channel = _channel;
    if (channel == null || _platformViewId == null) return;
    final subScores = _resolvedSubIntensities();
    final secKeys = _resolvedSecondarySubKeys().toList(growable: false);
    final palette = mounted
        ? AnatomyThemePalette.of(context)
        : AnatomyThemePalette.fromColorScheme(const ColorScheme.dark());
    final bg = palette.studioBackgroundArgb;
    try {
      final response = await channel.invokeMethod<dynamic>('setState', {
        'bodyModel': widget.bodyModel,
        'activations': subScores,
        'secondarySubKeys': secKeys,
        'selectedSubKey': _selectedSubKey,
        'backgroundColor': bg,
        'heatLowColor': palette.heatLowArgb,
        'heatMidColor': palette.heatMidArgb,
        'heatHighColor': palette.heatHighArgb,
        'inactiveColor': palette.inactiveArgb,
        'contextColor': palette.contextColor.toARGB32(),
      });
      if (!mounted || response is! Map) return;
      final loaded = response['loaded'] == true;
      final errorMsg = response['error'] as String?;
      if (loaded != _isModelLoaded || errorMsg != _loadError) {
        setState(() {
          if (loaded) _isModelLoaded = true;
          if (errorMsg != null) _loadError = errorMsg;
        });
      }
    } catch (_) {
      // Safe guard if widget disposes mid-channel call.
    }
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
      _channel?.invokeMethod('setCameraPreset', {'preset': 'reset'});
      return;
    }
    setState(() => _activePreset = preset);
    _channel?.invokeMethod('setCameraPreset', {'preset': preset});
  }

  void _adjustZoom(double delta) {
    _channel?.invokeMethod('adjustZoom', {'delta': delta});
  }

  Color _colorForScore(
    double score, {
    bool isSecondary = false,
    AnatomyThemePalette? palette,
  }) {
    final resolvedPalette =
        palette ?? AnatomyThemePalette.of(context);
    return resolvedPalette.colorForScore(score, isSecondary: isSecondary);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subScores = _resolvedSubIntensities();
    final secKeys = _resolvedSecondarySubKeys();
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

    final useNativeFilament =
        !_isFlutterTestRuntime &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android;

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
                  color: _studioBgColor(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.45),
                  ),
                ),
                child: Stack(
              children: [
                if (useNativeFilament)
                  Positioned.fill(
                    child: PlatformViewLink(
                      key: ValueKey('filament_${widget.bodyModel}'),
                      viewType: 'com.ironlog.app/anatomy_3d_view',
                      surfaceFactory: (context, controller) {
                        return AndroidViewSurface(
                          controller: controller as AndroidViewController,
                          gestureRecognizers:
                              <Factory<OneSequenceGestureRecognizer>>{
                                Factory<EagerGestureRecognizer>(
                                  EagerGestureRecognizer.new,
                                ),
                              },
                          hitTestBehavior: PlatformViewHitTestBehavior.opaque,
                        );
                      },
                      onCreatePlatformView: (params) {
                        return PlatformViewsService.initExpensiveAndroidView(
                            id: params.id,
                            viewType: 'com.ironlog.app/anatomy_3d_view',
                            layoutDirection: Directionality.of(context),
                            creationParams: {
                              'bodyModel': widget.bodyModel,
                              'activations': subScores,
                              'secondarySubKeys': secKeys.toList(
                                growable: false,
                              ),
                              'selectedSubKey': _selectedSubKey,
                              'backgroundColor': _studioBgColor(
                                context,
                              ).toARGB32(),
                              'initialCameraPreset': widget.initialViewPreset,
                              'initialYaw': _initialYawForPreset(
                                widget.initialViewPreset,
                              ),
                            },
                            creationParamsCodec: const StandardMessageCodec(),
                            onFocus: () => params.onFocusChanged(true),
                          )
                          ..addOnPlatformViewCreatedListener(
                            params.onPlatformViewCreated,
                          )
                          ..addOnPlatformViewCreatedListener(
                            _onPlatformViewCreated,
                          )
                          ..create();
                      },
                    ),
                  )
                else
                  Positioned.fill(
                    child: _HeadlessAnatomyCanvas(
                      bodyModel: widget.bodyModel,
                      subScores: subScores,
                      secondarySubKeys: secKeys,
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

                // Top-left model & orbit badge OR active muscle activation HUD when tapped
                if (selectedSpec != null)
                  Positioned(
                    left: 10,
                    top: 10,
                    right: widget.allowExpandModal ? 154 : 118,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: GestureDetector(
                        onTap: () => _selectSubKey(null, focusCamera: false),
                        child: Builder(
                          builder: (context) {
                            final selScore = subScores[selectedSpec.subKey] ?? 0;
                            final selContribs =
                                widget.profile?.contributionsBySubKey[selectedSpec.subKey] ??
                                const <AnatomyExerciseContribution>[];
                            final selStats = widget.statsLookup?.call(
                              selectedSpec.subKey,
                              selectedSpec.parentSlug,
                            );
                            final isActivated =
                                selScore > 0.01 ||
                                selContribs.isNotEmpty ||
                                (selStats?.totalSets ?? 0) > 0;
                            final reasonLine = _buildBriefReasonLine(
                              score: selScore,
                              contributions: selContribs,
                              stats: selStats,
                            );
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xD90A0E14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isActivated
                                      ? const Color(0xFFFF8C2B)
                                      : Colors.white24,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: isActivated
                                          ? const Color(0xFFFF8C2B)
                                          : Colors.white38,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${selectedSpec.shortLabel} · ${selectedSpec.parentName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                        Text(
                                          reasonLine,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.close_rounded,
                                    size: 14,
                                    color: Colors.white60,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  )
                else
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
                              color: AnatomyThemePalette.of(context).heatMidColor,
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
                                subMuscleIntensities: subScores,
                                muscleIntensity: widget.muscleIntensity,
                                muscleSetCounts: widget.muscleSetCounts,
                                secondarySubKeys: secKeys,
                                secondaryMuscleSlugs:
                                    widget.secondaryMuscleSlugs,
                                primaryMuscleSlug: widget.primaryMuscleSlug,
                                initialSelectedSubKey: _selectedSubKey,
                                initialViewPreset: _activePreset == 'reset'
                                    ? 'front'
                                    : _activePreset,
                                weightUnit: widget.weightUnit,
                                statsLookup: widget.statsLookup,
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
        const SizedBox(height: AppSpacing.xs),
        // Heat activation legend
        Wrap(
          spacing: 12,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                _LegendDot(
                  color: AnatomyThemePalette.of(context).inactiveColor,
                  label: 'Inactive',
                ),
                _LegendDot(
                  color: AnatomyThemePalette.of(context).heatLowColor,
                  label: 'Low',
                ),
                _LegendDot(
                  color: AnatomyThemePalette.of(context).heatMidColor,
                  label: 'Moderate',
                ),
                _LegendDot(
                  color: AnatomyThemePalette.of(context).heatHighColor,
                  label: 'High',
                ),
              ],
            ),
            InkWell(
              onTap: () => setState(() => _showAllMuscles = !_showAllMuscles),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  _showAllMuscles
                      ? 'Activated Only (${activatedSpecs.length})'
                      : 'All Muscles (${AnatomyCatalog.subMuscles.length})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        // Sub-muscle selector chips
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: pillSpecs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final spec = pillSpecs[idx];
              final score = subScores[spec.subKey] ?? 0;
              final isSelected = _selectedSubKey == spec.subKey;
              final isSec = secKeys.contains(spec.subKey);
              final dotColor = _colorForScore(score, isSecondary: isSec);
              return FilterChip(
                selected: isSelected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                label: Text(
                  score > 0.01
                      ? '${spec.shortLabel} ${(score * 100).round()}'
                      : spec.shortLabel,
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
          _SelectedMuscleInspectorCard(
            spec: selectedSpec,
            score: subScores[selectedSpec.subKey] ?? 0,
            role: widget.profile != null
                ? widget.profile!.roleForSubKey(selectedSpec.subKey)
                : (secKeys.contains(selectedSpec.subKey)
                      ? MuscleInvolvementRole.secondary
                      : ((subScores[selectedSpec.subKey] ?? 0) > 0.01
                            ? MuscleInvolvementRole.primary
                            : MuscleInvolvementRole.inactive)),
            contributions:
                widget.profile?.contributionsBySubKey[selectedSpec.subKey] ??
                const [],
            stats: widget.statsLookup?.call(
              selectedSpec.subKey,
              selectedSpec.parentSlug,
            ),
            weightUnit: widget.weightUnit,
            onClear: () => _selectSubKey(null),
          ),
        ] else if (!widget.compact) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tap any muscle directly on the 3D body or select a chip to inspect activation and contributing exercises.',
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
    required this.secondarySubKeys,
    required this.selectedSubKey,
    required this.onSelectSubKey,
  });

  final String bodyModel;
  final Map<String, double> subScores;
  final Set<String> secondarySubKeys;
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
                '${bodyModel == 'female' ? 'Female' : 'Male'} 3D Z-Anatomy Filament View',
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

class _SelectedMuscleInspectorCard extends StatelessWidget {
  const _SelectedMuscleInspectorCard({
    required this.spec,
    required this.score,
    required this.role,
    required this.contributions,
    required this.weightUnit,
    this.stats,
    required this.onClear,
  });

  final AnatomySubMuscleSpec spec;
  final double score;
  final MuscleInvolvementRole role;
  final List<AnatomyExerciseContribution> contributions;
  final AnatomyMuscleStats? stats;
  final WeightUnit weightUnit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tier = AnatomyActivationTier.fromScore(score);
    final relativeScore = (score * 100).round().clamp(0, 100);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spec.displayName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Group: ${spec.parentName} · ${role.label}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  score > 0.01 ? '${tier.label} · $relativeScore' : 'Inactive',
                  style: AppTypography.metric(context, size: 12).copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: 'Clear selection',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: (score > 0.01 || contributions.isNotEmpty || (stats?.totalSets ?? 0) > 0)
                    ? theme.colorScheme.primary.withValues(alpha: 0.32)
                    : theme.colorScheme.outline.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Why activated',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _buildDetailedActivationReason(
                    spec: spec,
                    score: score,
                    role: role,
                    contributions: contributions,
                    stats: stats,
                    weightUnit: weightUnit,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (stats != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _StatBadge(
                  label: 'Exercises',
                  value: '${stats!.exerciseCount}',
                ),
                _StatBadge(
                  label: 'Total Sets',
                  value: '${stats!.totalSets}',
                ),
                _StatBadge(
                  label: 'Volume',
                  value: _formatVolume(stats!.totalVolumeGramReps, weightUnit),
                ),
                _StatBadge(
                  label: 'Sessions',
                  value: '${stats!.sessionFrequency}x',
                ),
                _StatBadge(
                  label: 'Split Role',
                  value:
                      '${stats!.primarySets}P / ${stats!.secondarySets}S',
                ),
                if (stats!.lastTrainedMs != null)
                  _StatBadge(
                    label: 'Last Trained',
                    value: DateFormat.MMMd().format(
                      DateTime.fromMillisecondsSinceEpoch(stats!.lastTrainedMs!),
                    ),
                  ),
                if (stats!.weeklyTrendLabel != null)
                  _StatBadge(
                    label: 'Trend',
                    value: stats!.weeklyTrendLabel!,
                  ),
              ],
            ),
          ],
          if (contributions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Contributing Exercises',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            for (final c in contributions.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.role == MuscleInvolvementRole.primary
                            ? theme.colorScheme.primary.withValues(alpha: 0.16)
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: Text(
                        c.role.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: c.role == MuscleInvolvementRole.primary
                              ? theme.colorScheme.primary
                              : null,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.exerciseName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      c.volumeGramReps > 0
                          ? '${c.sets} ${c.sets == 1 ? 'set' : 'sets'} · ${_formatVolume(c.volumeGramReps, weightUnit)}'
                          : '${c.sets} ${c.sets == 1 ? 'set' : 'sets'}',
                      style: AppTypography.metric(context, size: 12),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _formatVolume(int volumeGramReps, WeightUnit unit) {
    final kg = volumeGramReps / 1000.0;
    final val = unit == WeightUnit.kg ? kg : kg * 2.20462;
    if (val >= 1000) {
      return '${(val / 1000).toStringAsFixed(1)}k ${unit.label}';
    }
    return '${val.round()} ${unit.label}';
  }
}

String _buildBriefReasonLine({
  required double score,
  required List<AnatomyExerciseContribution> contributions,
  required AnatomyMuscleStats? stats,
}) {
  if (contributions.isNotEmpty) {
    final top = contributions
        .take(2)
        .map((c) => '${c.exerciseName} (${c.sets}s)')
        .join(', ');
    return 'Activated by $top';
  }
  if (stats != null && stats.totalSets > 0) {
    return 'Activated across ${stats.totalSets} sets (${stats.exerciseCount} exercises)';
  }
  if (score > 0.01) {
    return 'Activated in selected training · tap again to reset';
  }
  return 'Untrained in this period · tap again to reset';
}

String _buildDetailedActivationReason({
  required AnatomySubMuscleSpec spec,
  required double score,
  required MuscleInvolvementRole role,
  required List<AnatomyExerciseContribution> contributions,
  required AnatomyMuscleStats? stats,
  required WeightUnit weightUnit,
}) {
  if (contributions.isNotEmpty) {
    final primaryList = contributions
        .where((c) => c.role == MuscleInvolvementRole.primary)
        .toList();
    final secondaryList = contributions
        .where((c) => c.role == MuscleInvolvementRole.secondary)
        .toList();
    final parts = <String>[];
    if (primaryList.isNotEmpty) {
      final summary = primaryList
          .take(2)
          .map((c) {
            final volText = c.volumeGramReps > 0
                ? ' · ${_SelectedMuscleInspectorCard._formatVolume(c.volumeGramReps, weightUnit)}'
                : '';
            return '${c.exerciseName} (${c.sets} ${c.sets == 1 ? 'set' : 'sets'}$volText)';
          })
          .join(' & ');
      parts.add('Primary target in $summary');
    }
    if (secondaryList.isNotEmpty) {
      final summary = secondaryList
          .take(2)
          .map((c) => '${c.exerciseName} (${c.sets}s)')
          .join(' & ');
      parts.add('Secondary involvement from $summary');
    }
    return '${parts.join('; ')}. Tap the muscle again to return to normal view.';
  }
  if (stats != null && stats.totalSets > 0) {
    return 'Triggered across ${stats.totalSets} completed set(s) in ${stats.exerciseCount} exercise(s) (${stats.primarySets} primary, ${stats.secondarySets} secondary). Tap again to reset.';
  }
  if (score > 0.01) {
    return 'Highlighted as ${role.label.toLowerCase()} muscle from your logged activity. Tap again to return to normal view.';
  }
  return 'No exercises targeted ${spec.displayName} in this workout or date window. Tap the muscle again to return to normal view.';
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
          ),
          Text(
            value,
            style: AppTypography.metric(context, size: 12),
          ),
        ],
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

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}

Future<void> showAnatomical3DModal(
  BuildContext context, {
  String bodyModel = 'male',
  WorkoutAnatomyProfile? profile,
  Map<String, double> subMuscleIntensities = const {},
  Map<String, double> muscleIntensity = const {},
  Map<String, int> muscleSetCounts = const {},
  Set<String> secondarySubKeys = const {},
  List<String> secondaryMuscleSlugs = const [],
  String? primaryMuscleSlug,
  String? initialSelectedSubKey,
  String initialViewPreset = 'front',
  WeightUnit weightUnit = WeightUnit.kg,
  AnatomyMuscleStats? Function(String subKey, String parentSlug)? statsLookup,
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
              muscleSetCounts: muscleSetCounts,
              secondarySubKeys: secondarySubKeys,
              secondaryMuscleSlugs: secondaryMuscleSlugs,
              primaryMuscleSlug: primaryMuscleSlug,
              selectedSubKey: initialSelectedSubKey,
              initialViewPreset: initialViewPreset,
              weightUnit: weightUnit,
              statsLookup: statsLookup,
              height: viewerHeight,
              allowExpandModal: false,
            ),
          ),
        ),
      );
    },
  );
}
