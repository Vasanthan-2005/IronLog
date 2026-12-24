import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/motion_muscles.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/core/widgets/studio_texture.dart';

/// Directions from which a demonstration can be watched.
enum MotionView {
  best('Best', 'Best view'),
  front('Front', 'Front view'),
  side('Side', 'Side view'),
  back('Back', 'Back view');

  const MotionView(this.label, this.description);

  final String label;
  final String description;
}

/// Shows how an exercise is done: a 3D athlete moves through the whole repetition with
/// the trained muscles in colour. Can be paused, slowed down, replayed, moved to any
/// moment, turned freely and watched with a male or a female athlete.
///
/// The scene is drawn by the native `ExerciseMotionView` (see [StudioTexture]). Where that is not
/// available, pictures of the start and the end position follow the same clock.
class ExerciseMotionPlayer extends StatefulWidget {
  const ExerciseMotionPlayer({
    super.key,
    required this.catalog,
    required this.motion,
    this.exact = true,
    this.exerciseId,
    this.exerciseName,
    this.primaryMuscleSlug,
    this.secondaryMuscleSlugs,
    this.bodyModel,
    this.stageHeight = 320,
    this.autoPlay = true,
    this.showLegend = true,
    this.fullscreen = false,
    this.compact = false,
    this.collapse,
    this.startAt = 0,
  });

  final ExerciseMotionCatalog catalog;
  final ExerciseMotion motion;

  /// False when a similar movement stands in for an exercise the user made.
  final bool exact;

  /// Name used to weigh the parts of a muscle; the name of the movement by default.
  final String? exerciseId;
  final String? exerciseName;
  final String? primaryMuscleSlug;
  final List<String>? secondaryMuscleSlugs;

  /// 'male' or 'female' to start with; the user's own choice from [AthleteScope] by default.
  final String? bodyModel;
  final double stageHeight;
  final bool autoPlay;
  final bool showLegend;

  /// Fills the available height and takes every touch on the scene.
  final bool fullscreen;

  /// Only the scene, with a button to pause it and one for the full screen with all
  /// controls: for screens on which the movement is not the main thing.
  final bool compact;

  /// For a player that stays at the top of a page: how much of it is folded away while the page
  /// scrolls. Its size is then [pinnedHeight], and every touch on the scene belongs to the scene.
  final double? collapse;

  /// Moment of the repetition (0 to 1) to begin with.
  final double startAt;

  /// Height of the controls below a pinned scene.
  static const double pinnedControlsHeight = 100;

  /// Height of a pinned player for a scene of [stageHeight] that shrinks to [foldedHeight].
  static double pinnedHeight(double stageHeight, double foldedHeight, double collapse) =>
      (stageHeight + pinnedControlsHeight) * (1 - collapse) + foldedHeight * collapse;

  @override
  State<ExerciseMotionPlayer> createState() => _ExerciseMotionPlayerState();
}

class _ExerciseMotionPlayerState extends State<ExerciseMotionPlayer>
    with SingleTickerProviderStateMixin {
  /// Seconds to wait for the 3D scene before pictures take its place.
  static const _patience = Duration(seconds: 20);

  late final ValueNotifier<double> _position = ValueNotifier(widget.startAt);
  late final Ticker _pictureClock = createTicker(_advancePictures);
  Duration _lastTick = Duration.zero;

  String? _chosenModel;
  bool? _playingOrNull;
  double _speed = 1;
  bool _showMuscles = true;
  MotionView? _view = MotionView.best;
  bool _resumeAfterDrag = false;

  StudioChannel? _channel;
  bool _sceneReady = false;
  bool _sceneFailed = false;
  Timer? _sceneTimeout;

  bool get _playing => _playingOrNull ?? false;
  String get _bodyModel => _chosenModel ?? widget.bodyModel ?? AthleteScope.of(context);
  ExerciseMotion get _motion => widget.motion;

  bool get _useScene => StudioTexture.supported && !_sceneFailed;
  bool get _pinned => widget.collapse != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who switched animations off start it themselves.
    _playingOrNull ??= widget.autoPlay && !MediaQuery.disableAnimationsOf(context);
    _sendState(); // the colours depend on the theme
    _runPictureClock();
  }

  @override
  void didUpdateWidget(covariant ExerciseMotionPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // While a page folds the player it is built again for every frame, with the same muscles.
    if (oldWidget.motion.key != _motion.key ||
        oldWidget.exerciseName != widget.exerciseName ||
        oldWidget.primaryMuscleSlug != widget.primaryMuscleSlug ||
        !listEquals(oldWidget.secondaryMuscleSlugs, widget.secondaryMuscleSlugs)) {
      _musclesOrNull = null;
    }
    final oldModel = _chosenModel ?? oldWidget.bodyModel ?? AthleteScope.of(context);
    if (oldWidget.motion.key != _motion.key) {
      _position.value = 0;
      _view = MotionView.best;
      _waitForScene();
    } else if (oldModel != _bodyModel) {
      _waitForScene();
    }
    _sendState();
  }

  @override
  void dispose() {
    _sceneTimeout?.cancel();
    _pictureClock.dispose();
    _position.dispose();
    super.dispose();
  }

  // ---- Colours

  MotionMuscles? _musclesOrNull;
  MotionMuscles get _muscles => _musclesOrNull ??= MotionMuscles.of(
    _motion,
    exerciseId: widget.exerciseId,
    exerciseName: widget.exerciseName,
    primaryMuscle: widget.primaryMuscleSlug,
    secondaryMuscles: widget.secondaryMuscleSlugs,
  );

  // ---- The native scene

  /// What the scene was told last; it is told again only when this changes.
  Object? _sentLook;

  Object _look() {
    final palette = AnatomyThemePalette.of(context);
    final muscles = _muscles;
    return (
      _motion.key,
      _bodyModel,
      _showMuscles,
      palette.studioBackgroundArgb,
      palette.studioShadow,
      muscles.primary,
      muscles.secondary.join(','),
      widget.exerciseName,
    );
  }

  Map<String, Object?> _sceneState() {
    final palette = AnatomyThemePalette.of(context);
    final highlight = _muscles.highlight;
    final take = _motion.takeFor(_bodyModel);
    return {
      'exercise': _motion.key,
      'bodyModel': _bodyModel,
      'offset': take.offset,
      'box': take.view,
      'ground': take.ground,
      'barefoot': _motion.isBarefoot,
      'yaw': _motion.yaw,
      'pitch': _motion.pitch,
      'timing': Float64List.fromList(_motion.timing),
      'loopSeconds': _motion.loopSeconds,
      'joints': widget.catalog.joints,
      'pieces': widget.catalog.pieces,
      'pieceBoxes': widget.catalog.pieceBoxes,
      'backgroundColor': palette.studioBackgroundArgb,
      'floorColor': palette.studioFloor,
      'shadowStrength': palette.studioShadow,
      'materials': AnatomyTint.bodyMaterials(
        colorOf: (subKey) => _showMuscles ? highlight.subColor(subKey, palette) : null,
      ),
    };
  }

  void _call(String method, [Object? arguments]) => unawaited(_channel?.call(method, arguments));

  void _sendState() {
    if (_channel == null) return;
    final look = _look();
    if (look == _sentLook) return;
    _sentLook = look;
    _call('setState', _sceneState());
  }

  void _waitForScene() {
    _sceneReady = false;
    _sceneTimeout?.cancel();
    if (_useScene) _sceneTimeout = Timer(_patience, () => _sceneMissing());
  }

  void _sceneMissing() {
    if (!mounted || _sceneReady) return;
    setState(() {
      _sceneFailed = true;
      _channel = null;
    });
    _runPictureClock();
  }

  void _onSceneCreated(StudioChannel channel) {
    _channel = channel;
    _sentLook = null;
    _waitForScene();
    _sendState();
    _call('setPlaying', _playing);
    _call('setSpeed', _speed);
  }

  void _onSceneMessage(String method, Object? arguments) {
    switch (method) {
      case 'onModelLoaded':
        final info = arguments as Map<dynamic, dynamic>?;
        if (info?['exercise'] != _motion.key || info?['bodyModel'] != _bodyModel) return;
        _sceneTimeout?.cancel();
        if (!_sceneReady) setState(() => _sceneReady = true);
      case 'onModelError':
        _sceneTimeout?.cancel();
        _sceneMissing();
      case 'onProgress':
        if (!_dragging) _position.value = (arguments! as num).toDouble();
    }
  }

  void _onSceneTouched() {
    if (_view != null) setState(() => _view = null);
  }

  // ---- Pictures as a stand-in

  void _runPictureClock() {
    final run = !_useScene && _playing;
    if (run && !_pictureClock.isActive) {
      _lastTick = Duration.zero;
      unawaited(_pictureClock.start());
    } else if (!run && _pictureClock.isActive) {
      _pictureClock.stop();
    }
  }

  void _advancePictures(Duration elapsed) {
    final step = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final next = _position.value + step * _speed / _motion.seconds;
    _position.value = next - next.floorToDouble();
  }

  // ---- Controls

  bool _dragging = false;

  void _setPlaying(bool value) {
    setState(() => _playingOrNull = value);
    _call('setPlaying', value);
    _runPictureClock();
  }

  void _seek(double position) {
    _position.value = position.clamp(0.0, 1.0);
    _call('seek', _position.value);
  }

  void _replay() {
    _seek(0);
    _setPlaying(true);
  }

  /// Stops at the start or the end position.
  void _showMoment(double position) {
    _setPlaying(false);
    _seek(position);
  }

  void _onDrag(double position, {required bool done}) {
    if (!_dragging) {
      _dragging = true;
      _resumeAfterDrag = _playing;
      if (_playing) _setPlaying(false);
    }
    _seek(position);
    if (done) {
      _dragging = false;
      if (_resumeAfterDrag) _setPlaying(true);
    }
  }

  void _setSpeed(double value) {
    setState(() => _speed = value);
    _call('setSpeed', value);
  }

  void _setView(MotionView view) {
    setState(() => _view = view);
    // From the side on which the best view lies
    final side = math.sin(_motion.yaw * math.pi / 180) < 0 ? -90.0 : 90.0;
    _call('setCamera', switch (view) {
      MotionView.best => {'yaw': _motion.yaw, 'pitch': _motion.pitch},
      MotionView.front => {'yaw': 0.0, 'pitch': 5.0},
      MotionView.side => {'yaw': side, 'pitch': 4.0},
      MotionView.back => {'yaw': 180.0, 'pitch': 5.0},
    });
  }

  void _setModel(String model) {
    if (model == _bodyModel) return;
    setState(() {
      _chosenModel = model;
      _waitForScene();
    });
    _sendState();
  }

  void _toggleMuscles() {
    setState(() => _showMuscles = !_showMuscles);
    _sendState();
  }

  void _openFullscreen() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(widget.exerciseName ?? _motion.name)),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: ExerciseMotionPlayer(
                  catalog: widget.catalog,
                  motion: _motion,
                  exact: widget.exact,
                  exerciseName: widget.exerciseName,
                  primaryMuscleSlug: widget.primaryMuscleSlug,
                  secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
                  bodyModel: _bodyModel,
                  autoPlay: _playing,
                  startAt: _position.value,
                  fullscreen: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Layout

  @override
  Widget build(BuildContext context) {
    if (_pinned) return _buildPinned(context);
    final stage = _buildStage(context);
    if (widget.compact) return SizedBox(height: widget.stageHeight, child: stage);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final muscles = _muscles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.fullscreen ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.fullscreen)
          Expanded(child: stage)
        else
          SizedBox(
            height: math.min(widget.stageHeight, math.max(180, screenHeight * 0.62)),
            child: stage,
          ),
        const SizedBox(height: AppSpacing.xs),
        _buildControls(context),
        if (widget.showLegend && !muscles.isEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          MotionMuscleLegend(muscles: muscles),
        ],
        if (!widget.exact) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Similar movement shown: ${_motion.name}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  Widget _buildStage(BuildContext context, {double folded = 0, double? width}) {
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final showPictures = !_useScene;
    final small = widget.compact || folded > 0.5;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.studioBackground,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        position: DecorationPosition.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_useScene)
              _pinned
                  ? FittedBox(
                      fit: BoxFit.fitHeight,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: width,
                        height: widget.stageHeight,
                        child: _buildScene(context),
                      ),
                    )
                  : _buildScene(context),
            // Also covers the scene until it is there, so there is always something to see.
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: showPictures || !_sceneReady ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: ColoredBox(
                  color: palette.studioBackground,
                  child: ValueListenableBuilder<double>(
                    valueListenable: showPictures ? _position : const AlwaysStoppedAnimation(0),
                    builder: (context, position, _) => ExercisePicture(
                      motion: _motion,
                      bodyModel: _bodyModel,
                      phase: showPictures ? _motion.phaseAt(position) : 0,
                      missing: Icon(
                        Icons.fitness_center,
                        size: 56,
                        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Without the scene a tap still pauses and plays the pictures.
            Semantics(
              image: true,
              label: '3D demonstration of ${widget.exerciseName ?? _motion.name}, '
                  '${_bodyModel == 'female' ? 'female' : 'male'} athlete',
              child: _useScene
                  ? null
                  : GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => _setPlaying(!_playing),
                    ),
            ),
            if (_useScene && !_sceneReady)
              const Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              ),
            if (small)
              PositionedDirectional(
                bottom: 10,
                start: 10,
                child: _StageButton(
                  icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: _playing ? 'Pause' : 'Play',
                  onTap: () => _setPlaying(!_playing),
                ),
              )
            else
              PositionedDirectional(
                top: 10,
                start: 10,
                child: _Segments<String>(
                  options: const [
                    ('male', 'Male', 'Male athlete'),
                    ('female', 'Female', 'Female athlete'),
                  ],
                  selected: _bodyModel,
                  onSelected: _setModel,
                  onStage: true,
                ),
              ),
            PositionedDirectional(
              top: 10,
              end: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_useScene && !small && !_muscles.isEmpty)
                    _StageButton(
                      icon: _showMuscles ? Icons.invert_colors_rounded : Icons.invert_colors_off_rounded,
                      tooltip: _showMuscles ? 'Hide muscle colours' : 'Show muscle colours',
                      onTap: _toggleMuscles,
                    ),
                  if (!widget.fullscreen) ...[
                    const SizedBox(width: 6),
                    _StageButton(
                      icon: Icons.open_in_full_rounded,
                      tooltip: 'Full screen',
                      onTap: _openFullscreen,
                    ),
                  ],
                ],
              ),
            ),
            if (!small)
              PositionedDirectional(
                start: 10,
                end: 10,
                bottom: 10,
                child: IgnorePointer(
                  child: Center(
                    child: _CuePill(motion: _motion, position: _position),
                  ),
                ),
              ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.45)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScene(BuildContext context) => StudioTexture(
    kind: 'motion',
    params: () => {
      ..._sceneState(),
      'playing': _playing,
      'speed': _speed,
      'position': _position.value,
    },
    onCreated: _onSceneCreated,
    onMessage: _onSceneMessage,
    onFailed: _sceneMissing,
    onTap: (_, _) => _setPlaying(!_playing),
    onTouched: _onSceneTouched,
    takesEveryTouch: widget.fullscreen || _pinned,
  );

  /// The scene keeps its size while the page folds it; only its picture is made smaller. So
  /// scrolling never makes the 3D view set itself up anew.
  Widget _buildPinned(BuildContext context) {
    final folded = widget.collapse!.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Without the choice of views the scene gets that row.
        final full = _useScene ? ExerciseMotionPlayer.pinnedControlsHeight : 60.0;
        final controls = full * (1 - folded);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _buildStage(context, folded: folded, width: constraints.maxWidth)),
            if (controls > 0)
              SizedBox(
                height: controls,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: full,
                    maxHeight: full,
                    child: Opacity(
                      opacity: (1 - folded * 1.6).clamp(0.0, 1.0),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: _buildControls(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildControls(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton.filled(
              tooltip: _playing ? 'Pause' : 'Play',
              onPressed: () => _setPlaying(!_playing),
              icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: _MovementTimeline(
                motion: _motion,
                position: _position,
                onDrag: _onDrag,
                onShowMoment: _showMoment,
              ),
            ),
            _SpeedButton(speed: _speed, onSelected: _setSpeed),
            IconButton(
              tooltip: 'Replay from the start',
              onPressed: _replay,
              color: scheme.onSurfaceVariant,
              icon: const Icon(Icons.replay_rounded),
            ),
          ],
        ),
        if (_useScene) ...[
          const SizedBox(height: AppSpacing.xxs),
          _Segments<MotionView>(
            options: [for (final v in MotionView.values) (v, v.label, v.description)],
            selected: _view,
            onSelected: _setView,
            wide: true,
          ),
        ],
      ],
    );
  }
}

/// Goes from normal to half to quarter speed and back.
class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.speed, required this.onSelected});

  final double speed;
  final ValueChanged<double> onSelected;

  static const _speeds = [
    (1.0, '1×', 'Normal speed'),
    (0.5, '½×', 'Half speed'),
    (0.25, '¼×', 'Quarter speed'),
  ];

  @override
  Widget build(BuildContext context) {
    final index = _speeds.indexWhere((s) => s.$1 == speed);
    final (_, label, description) = _speeds[index < 0 ? 0 : index];
    final next = _speeds[(index + 1) % _speeds.length];
    return Tooltip(
      message: '$description, tap for ${next.$3.toLowerCase()}',
      child: TextButton(
        onPressed: () => onSelected(next.$1),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
        ),
        child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

/// What to do at this moment, with the step it belongs to.
class _CuePill extends StatefulWidget {
  const _CuePill({required this.motion, required this.position});

  final ExerciseMotion motion;
  final ValueListenable<double> position;

  @override
  State<_CuePill> createState() => _CuePillState();
}

class _CuePillState extends State<_CuePill> {
  late int _index = widget.motion.cueIndexAt(widget.position.value);

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_follow);
  }

  @override
  void didUpdateWidget(covariant _CuePill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _index = widget.motion.cueIndexAt(widget.position.value);
  }

  @override
  void dispose() {
    widget.position.removeListener(_follow);
    super.dispose();
  }

  /// The position changes many times a second, the hint four times in a repetition.
  void _follow() {
    final next = widget.motion.cueIndexAt(widget.position.value);
    if (next != _index) setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final motion = widget.motion;
    final index = _index;
    final step = motion.isLoop ? null : const ['Start', 'Move', 'End', 'Return'].elementAtOrNull(index);
    final marked = step == 'Start' || step == 'End';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC0A0E14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step != null) ...[
            Text(
              step.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: marked ? AppColors.gold : AppColors.cyan,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              motion.cues[index].text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// The repetition from left to right, with flags at the start and the end position.
class _MovementTimeline extends StatelessWidget {
  const _MovementTimeline({
    required this.motion,
    required this.position,
    required this.onDrag,
    required this.onShowMoment,
  });

  final ExerciseMotion motion;
  final ValueNotifier<double> position;
  final void Function(double position, {required bool done}) onDrag;
  final ValueChanged<double> onShowMoment;

  static const double _inset = 9;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(1.0, constraints.maxWidth - 2 * _inset);
        double at(Offset local) => ((local.dx - _inset) / width).clamp(0.0, 1.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              slider: true,
              label: 'Moment of the movement',
              value: '${(position.value * 100).round()} %',
              increasedValue: 'Later',
              decreasedValue: 'Earlier',
              onIncrease: () => onShowMoment(math.min(1, position.value + 0.1)),
              onDecrease: () => onShowMoment(math.max(0, position.value - 0.1)),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => onDrag(at(d.localPosition), done: true),
                onHorizontalDragStart: (d) => onDrag(at(d.localPosition), done: false),
                onHorizontalDragUpdate: (d) => onDrag(at(d.localPosition), done: false),
                onHorizontalDragEnd: (_) => onDrag(position.value, done: true),
                onHorizontalDragCancel: () => onDrag(position.value, done: true),
                // Repaints by itself, nothing around it is built again while it plays.
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: const Size.fromHeight(26),
                    painter: _TimelinePainter(
                      motion: motion,
                      position: position,
                      inset: _inset,
                      track: scheme.surfaceContainerHighest,
                      played: scheme.primary,
                      thumb: scheme.primary,
                      flag: AppColors.gold,
                    ),
                  ),
                ),
              ),
            ),
            if (!motion.isLoop)
              SizedBox(
                height: 22,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      child: _MomentLabel('Start', () => onShowMoment(0)),
                    ),
                    Positioned(
                      left: math.min(_inset + width * motion.endMark - 14, width - 20),
                      child: _MomentLabel('End', () => onShowMoment(motion.endMark + 0.001)),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MomentLabel extends StatelessWidget {
  const _MomentLabel(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Show the ${text.toLowerCase()} position',
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.motion,
    required this.position,
    required this.inset,
    required this.track,
    required this.played,
    required this.thumb,
    required this.flag,
  }) : super(repaint: position);

  final ExerciseMotion motion;
  final ValueListenable<double> position;
  final double inset;
  final Color track;
  final Color played;
  final Color thumb;
  final Color flag;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final width = size.width - 2 * inset;
    double x(double p) => inset + width * p;
    final line = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawLine(Offset(x(0), y), Offset(x(1), y), line);
    canvas.drawLine(Offset(x(0), y), Offset(x(position.value), y), line..color = played.withValues(alpha: 0.75));
    final marks = motion.isLoop ? [for (final c in motion.cues) c.from] : [0.0, motion.endMark];
    for (final m in marks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x(m), y), width: 3, height: 16),
          const Radius.circular(2),
        ),
        Paint()..color = flag,
      );
    }
    canvas
      ..drawCircle(Offset(x(position.value), y), 8, Paint()..color = thumb)
      ..drawCircle(Offset(x(position.value), y), 3.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.position != position ||
      old.motion != motion ||
      old.track != track ||
      old.played != played ||
      old.flag != flag;
}

/// A row of choices of which one applies.
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.onStage = false,
    this.wide = false,
  });

  /// Value, short label and description for screen readers.
  final List<(T, String, String)> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  /// Lies over the scene, which is dark or light independent of the theme's surfaces.
  final bool onStage;

  /// Shares the whole width evenly.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget choice(T value, String label, String description) => Semantics(
      button: true,
      selected: value == selected,
      label: description,
      excludeSemantics: true,
      onTap: () => onSelected(value),
      child: InkWell(
        onTap: () => onSelected(value),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: BoxConstraints(minHeight: onStage ? 28 : 32, minWidth: 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: value == selected ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              fontSize: onStage ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: value == selected
                  ? scheme.onPrimary
                  : (onStage ? Colors.white : scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onStage ? const Color(0xBD0A0E14) : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: onStage ? Colors.white.withValues(alpha: 0.14) : scheme.outline.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final (value, label, description) in options)
            wide
                ? Expanded(child: choice(value, label, description))
                : choice(value, label, description),
        ],
      ),
    );
  }
}

class _StageButton extends StatelessWidget {
  const _StageButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: const Color(0xBD0A0E14),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.14))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(dimension: 34, child: Icon(icon, size: 18, color: Colors.white)),
      ),
    ),
  );
}

/// Which colour stands for the main and for the supporting muscles.
class MotionMuscleLegend extends StatelessWidget {
  const MotionMuscleLegend({super.key, required this.muscles});

  final MotionMuscles muscles;

  @override
  Widget build(BuildContext context) {
    final palette = AnatomyThemePalette.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    Widget entry(Color color, String role, String names) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$role ',
                  style: style?.copyWith(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: names),
              ],
            ),
            style: style,
          ),
        ),
      ],
    );
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: 4,
      children: [
        entry(palette.colorForScore(AnatomyCatalog.previewScore), 'Main', MotionMuscles.nameOf(muscles.primary)),
        if (muscles.secondary.isNotEmpty)
          entry(
            palette.colorForScore(AnatomyHighlight.supportingScore),
            'Supporting',
            muscles.secondary.map(MotionMuscles.nameOf).join(', '),
          ),
      ],
    );
  }
}
