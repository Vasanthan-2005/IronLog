import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/motion_muscles.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';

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
/// The scene is drawn by the native view `ExerciseMotionPlatformView`. Where that is not
/// available, pictures of the start and the end position follow the same clock.
class ExerciseMotionPlayer extends StatefulWidget {
  const ExerciseMotionPlayer({
    super.key,
    required this.catalog,
    required this.motion,
    this.exact = true,
    this.exerciseName,
    this.primaryMuscleSlug,
    this.secondaryMuscleSlugs,
    this.bodyModel,
    this.stageHeight = 320,
    this.autoPlay = true,
    this.showLegend = true,
    this.fullscreen = false,
    this.compact = false,
  });

  final ExerciseMotionCatalog catalog;
  final ExerciseMotion motion;

  /// False when a similar movement stands in for an exercise the user made.
  final bool exact;

  /// Name used to weigh the parts of a muscle; the name of the movement by default.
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

  @override
  State<ExerciseMotionPlayer> createState() => _ExerciseMotionPlayerState();
}

class _ExerciseMotionPlayerState extends State<ExerciseMotionPlayer>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static const _viewType = 'com.ironlog.app/exercise_motion_view';

  /// Seconds to wait for the 3D scene before pictures take its place.
  static const _patience = Duration(seconds: 20);

  final ValueNotifier<double> _position = ValueNotifier(0);
  late final Ticker _pictureClock = createTicker(_advancePictures);
  Duration _lastTick = Duration.zero;

  String? _chosenModel;
  bool? _playingOrNull;
  double _speed = 1;
  bool _showMuscles = true;
  MotionView? _view = MotionView.best;
  bool _resumeAfterDrag = false;

  MethodChannel? _channel;
  bool _sceneReady = false;
  bool _sceneFailed = false;
  bool _visible = true;
  Timer? _sceneTimeout;

  bool get _playing => _playingOrNull ?? false;
  String get _bodyModel => _chosenModel ?? widget.bodyModel ?? AthleteScope.of(context);
  ExerciseMotion get _motion => widget.motion;

  static final bool _nativeSupported =
      !kIsWeb && Platform.isAndroid && !Platform.environment.containsKey('FLUTTER_TEST');

  bool get _useScene => _nativeSupported && !_sceneFailed;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // People who switched animations off start it themselves.
    _playingOrNull ??= widget.autoPlay && !MediaQuery.disableAnimationsOf(context);
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible != _visible) {
      _visible = visible;
      _call('setActive', visible);
    }
    _sendState(); // the colours depend on the theme
    _runPictureClock();
  }

  @override
  void didUpdateWidget(covariant ExerciseMotionPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.motion.key != _motion.key || oldWidget.bodyModel != widget.bodyModel) {
      if (oldWidget.motion.key != _motion.key) {
        _position.value = 0;
        _view = MotionView.best;
      }
      _waitForScene();
    }
    _sendState();
  }

  @override
  void dispose() {
    _sceneTimeout?.cancel();
    _channel?.setMethodCallHandler(null);
    _pictureClock.dispose();
    _position.dispose();
    super.dispose();
  }

  // ---- Colours

  MotionMuscles get _muscles => MotionMuscles.of(
    _motion,
    exerciseName: widget.exerciseName,
    primaryMuscle: widget.primaryMuscleSlug,
    secondaryMuscles: widget.secondaryMuscleSlugs,
  );

  // ---- The native scene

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

  Future<void> _call(String method, [Object? arguments]) async {
    try {
      await _channel?.invokeMethod<dynamic>(method, arguments);
    } catch (_) {
      // The view may be gone already.
    }
  }

  void _sendState() {
    if (_channel != null) unawaited(_call('setState', _sceneState()));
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
      _channel?.setMethodCallHandler(null);
      _channel = null;
    });
    _runPictureClock();
  }

  void _onSceneCreated(int id) {
    if (!mounted) return;
    _channel = MethodChannel('com.ironlog.app/exercise_motion_$id')
      ..setMethodCallHandler(_onSceneCall);
    _waitForScene();
    _sendState();
    _call('setPlaying', _playing);
    _call('setSpeed', _speed);
    _call('setActive', _visible);
  }

  Future<dynamic> _onSceneCall(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'onModelLoaded':
        final info = call.arguments as Map<dynamic, dynamic>?;
        if (info?['exercise'] != _motion.key || info?['bodyModel'] != _bodyModel) return null;
        _sceneTimeout?.cancel();
        setState(() => _sceneReady = true);
      case 'onModelError':
        _sceneTimeout?.cancel();
        _sceneMissing();
      case 'onProgress':
        if (!_dragging) _position.value = (call.arguments as num).toDouble();
      case 'onCameraMoved':
        if (_view != null) setState(() => _view = null);
    }
    return null;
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
    super.build(context);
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
          _MuscleLegend(muscles: muscles, palette: AnatomyThemePalette.of(context)),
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

  Widget _buildStage(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AnatomyThemePalette.of(context);
    final showPictures = !_useScene;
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
            if (_useScene) _buildScene(context),
            // Also covers the scene until it is there, so there is always something to see.
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: showPictures || !_sceneReady ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: ColoredBox(
                  color: palette.studioBackground,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _position,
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
            // A tap anywhere on the scene pauses and plays; turning and zooming go through.
            Semantics(
              image: true,
              label: '3D demonstration of ${widget.exerciseName ?? _motion.name}, '
                  '${_bodyModel == 'female' ? 'female' : 'male'} athlete',
              child: GestureDetector(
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
            if (widget.compact)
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
                  if (_useScene && !widget.compact && !_muscles.isEmpty)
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
            if (!widget.compact)
              PositionedDirectional(
                start: 10,
                end: 10,
                bottom: 10,
                child: IgnorePointer(
                  child: Center(
                    child: ValueListenableBuilder<double>(
                      valueListenable: _position,
                      builder: (context, position, _) =>
                          _CuePill(motion: _motion, index: _motion.cueIndexAt(position)),
                    ),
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

  Widget _buildScene(BuildContext context) {
    return PlatformViewLink(
      viewType: _viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: widget.fullscreen
            ? {const Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)}
            : {
                // Moving up and down still scrolls the page around the scene.
                const Factory<OneSequenceGestureRecognizer>(HorizontalDragGestureRecognizer.new),
                const Factory<OneSequenceGestureRecognizer>(ScaleGestureRecognizer.new),
              },
        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
      ),
      onCreatePlatformView: (params) => PlatformViewsService.initExpensiveAndroidView(
        id: params.id,
        viewType: _viewType,
        layoutDirection: Directionality.of(context),
        creationParams: {..._sceneState(), 'playing': _playing, 'speed': _speed},
        creationParamsCodec: const StandardMessageCodec(),
        onFocus: () => params.onFocusChanged(true),
      )
        ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
        ..addOnPlatformViewCreatedListener(_onSceneCreated)
        ..create(),
    );
  }

  Widget _buildControls(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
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
            IconButton(
              tooltip: 'Replay from the start',
              onPressed: _replay,
              color: scheme.onSurfaceVariant,
              icon: const Icon(Icons.replay_rounded),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.spaceBetween,
          children: [
            _Segments<double>(
              options: const [
                (1, '1×', 'Normal speed'),
                (0.5, '½×', 'Half speed'),
                (0.25, '¼×', 'Slow motion, quarter speed'),
              ],
              selected: _speed,
              onSelected: _setSpeed,
            ),
            if (_useScene)
              _Segments<MotionView>(
                options: [for (final v in MotionView.values) (v, v.label, v.description)],
                selected: _view,
                onSelected: _setView,
              ),
          ],
        ),
      ],
    );
  }
}

/// What to do at this moment, with the step it belongs to.
class _CuePill extends StatelessWidget {
  const _CuePill({required this.motion, required this.index});

  final ExerciseMotion motion;
  final int index;

  @override
  Widget build(BuildContext context) {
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
            ValueListenableBuilder<double>(
              valueListenable: position,
              builder: (context, value, _) => Semantics(
                slider: true,
                label: 'Moment of the movement',
                value: motion.cues[motion.cueIndexAt(value)].text,
                increasedValue: 'Later',
                decreasedValue: 'Earlier',
                onIncrease: () => onShowMoment(math.min(1, value + 0.1)),
                onDecrease: () => onShowMoment(math.max(0, value - 0.1)),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => onDrag(at(d.localPosition), done: true),
                  onHorizontalDragStart: (d) => onDrag(at(d.localPosition), done: false),
                  onHorizontalDragUpdate: (d) => onDrag(at(d.localPosition), done: false),
                  onHorizontalDragEnd: (_) => onDrag(position.value, done: true),
                  onHorizontalDragCancel: () => onDrag(position.value, done: true),
                  child: CustomPaint(
                    size: const Size.fromHeight(26),
                    painter: _TimelinePainter(
                      motion: motion,
                      position: value,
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
  });

  final ExerciseMotion motion;
  final double position;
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
    canvas.drawLine(Offset(x(0), y), Offset(x(position), y), line..color = played.withValues(alpha: 0.75));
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
      ..drawCircle(Offset(x(position), y), 8, Paint()..color = thumb)
      ..drawCircle(Offset(x(position), y), 3.2, Paint()..color = Colors.white);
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
  });

  /// Value, short label and description for screen readers.
  final List<(T, String, String)> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  /// Lies over the scene, which is dark or light independent of the theme's surfaces.
  final bool onStage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, label, description) in options)
            Semantics(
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
                  constraints: BoxConstraints(minHeight: onStage ? 26 : 32, minWidth: 36),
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
            ),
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
class _MuscleLegend extends StatelessWidget {
  const _MuscleLegend({required this.muscles, required this.palette});

  final MotionMuscles muscles;
  final AnatomyThemePalette palette;

  @override
  Widget build(BuildContext context) {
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
        entry(palette.colorForScore(1), 'Primary', MotionMuscles.nameOf(muscles.primary)),
        if (muscles.secondary.isNotEmpty)
          entry(
            palette.colorForScore(AnatomyHighlight.supportingScore, isSecondary: true),
            'Secondary',
            muscles.secondary.map(MotionMuscles.nameOf).join(', '),
          ),
      ],
    );
  }
}
