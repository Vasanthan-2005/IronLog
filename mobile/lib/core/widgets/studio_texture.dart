import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The line to one native 3D view.
class StudioChannel {
  StudioChannel._(this.id) : _channel = MethodChannel('com.ironlog.app/studio_$id');

  final int id;
  final MethodChannel _channel;

  Future<void> call(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (_) {
      // The view may be gone already.
    }
  }
}

/// A native 3D view (`StudioView` in Kotlin). It draws on a thread of its own into a texture, so
/// for Flutter it is an ordinary picture that scrolls, clips and fades without extra cost.
///
/// It only draws while it is on screen, and touches are handled here: one finger turns the scene,
/// two fingers zoom and move it. After a swipe the scene turns on for a while.
class StudioTexture extends StatefulWidget {
  const StudioTexture({
    super.key,
    required this.kind,
    required this.params,
    required this.onCreated,
    required this.onMessage,
    this.onFailed,
    this.onTap,
    this.onTouched,
    this.takesEveryTouch = true,
  });

  /// `motion` or `anatomy`.
  final String kind;

  /// The state to start with.
  final Map<String, Object?> Function() params;
  final ValueChanged<StudioChannel> onCreated;
  final void Function(String method, Object? arguments) onMessage;
  final VoidCallback? onFailed;

  /// Where the scene was tapped, and how large it is.
  final void Function(Offset position, Size size)? onTap;

  /// The user turned, moved or zoomed the scene.
  final VoidCallback? onTouched;

  /// False inside a scrolling page: moving up and down then scrolls the page.
  final bool takesEveryTouch;

  /// For tests, which run without the native side.
  @visibleForTesting
  static bool? debugSupported;

  static bool get supported =>
      debugSupported ?? (!kIsWeb && Platform.isAndroid && !Platform.environment.containsKey('FLUTTER_TEST'));

  @override
  State<StudioTexture> createState() => _StudioTextureState();
}

class _StudioTextureState extends State<StudioTexture> {
  static const _studio = MethodChannel('com.ironlog.app/studio');

  /// Pixels per logical pixel; more is not visible in a moving picture but costs a lot.
  static const _mostPixelRatio = 2.5;
  static bool _cleared = false;

  late final AppLifecycleListener _lifecycle;
  StudioChannel? _channel;
  bool _asked = false;
  bool _inFront = true;
  bool _visible = true;
  bool _sentActive = true;
  Size _size = Size.zero;
  Size _pixels = Size.zero;
  Timer? _resize;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _inFront = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
        _sendActive();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sendActive();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _resize?.cancel();
    final channel = _channel;
    if (channel != null) _close(channel);
    super.dispose();
  }

  static void _close(StudioChannel channel) {
    channel._channel.setMethodCallHandler(null);
    unawaited(_studio.invokeMethod<void>('dispose', channel.id).catchError((_) {}));
  }

  void _sendActive() {
    final active = _inFront && _visible;
    if (_channel == null || active == _sentActive) return;
    _sentActive = active;
    unawaited(_channel!.call('setActive', active));
  }

  Size _pixelsFor(Size size) {
    final ratio = math.min(MediaQuery.devicePixelRatioOf(context), _mostPixelRatio);
    return Size((size.width * ratio).roundToDouble(), (size.height * ratio).roundToDouble());
  }

  Future<void> _create() async {
    _asked = true;
    _pixels = _pixelsFor(_size);
    try {
      if (!_cleared) {
        // Views of the Dart code that ran before a hot restart
        _cleared = true;
        await _studio.invokeMethod<void>('disposeAll');
        if (!mounted) return;
      }
      final id = await _studio.invokeMethod<int>('create', {
        'kind': widget.kind,
        'width': _pixels.width.toInt(),
        'height': _pixels.height.toInt(),
        'params': widget.params(),
      });
      final channel = StudioChannel._(id!);
      if (!mounted) {
        _close(channel);
        return;
      }
      channel._channel.setMethodCallHandler((call) async {
        if (mounted) widget.onMessage(call.method, call.arguments);
      });
      setState(() => _channel = channel);
      widget.onCreated(channel);
      _sendActive();
      _fit();
    } catch (_) {
      if (mounted) widget.onFailed?.call();
    }
  }

  /// Follows a new size once it stays the same for a moment.
  void _fit() {
    final channel = _channel;
    if (channel == null || _pixelsFor(_size) == _pixels) return;
    _resize?.cancel();
    _resize = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      _pixels = _pixelsFor(_size);
      unawaited(
        _studio
            .invokeMethod<void>('resize', {
              'id': channel.id,
              'width': _pixels.width.toInt(),
              'height': _pixels.height.toInt(),
            })
            .catchError((_) {}),
      );
    });
  }

  // ---- Touches

  /// Slower than this, in pixels per second, the finger had stopped before it left.
  static const _slowestSwipe = 100.0;

  int _fingers = 0;
  double _lastScale = 1;

  /// Since two fingers were there. They never leave at the same moment, and the last one is no swipe.
  Stopwatch? _sincePinch;

  /// A swipe may still be turning the scene.
  bool _turnsOn = false;

  // What the fingers did since the scene was told last
  Offset _turned = Offset.zero;
  Offset _moved = Offset.zero;
  double _scaled = 1;
  bool _tellsSoon = false;

  void _turn(Offset delta) {
    _turned += delta;
    _tellSoon();
  }

  /// A finger is reported more often than the screen shows a picture. What arrives together goes to
  /// the scene in one message.
  void _tellSoon() {
    if (_tellsSoon) return;
    _tellsSoon = true;
    scheduleMicrotask(_tell);
  }

  void _tell() {
    final (turned, moved, scaled) = (_turned, _moved, _scaled);
    _turned = _moved = Offset.zero;
    _scaled = 1;
    _tellsSoon = false;
    final height = _size.height;
    final channel = _channel;
    if (channel == null || height <= 0) return;
    if (turned != Offset.zero) unawaited(channel.call('turn', {'dx': turned.dx / height, 'dy': turned.dy / height}));
    if (scaled != 1 || moved != Offset.zero) {
      unawaited(channel.call('zoom', {'scale': scaled, 'dx': moved.dx / height, 'dy': moved.dy / height}));
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount > 1) _sincePinch = Stopwatch()..start();
    if (details.pointerCount != _fingers) {
      _fingers = details.pointerCount;
      _lastScale = details.scale;
      return; // the middle of the fingers jumps when one is added or lifted
    }
    if (details.pointerCount < 2) {
      _turn(details.focalPointDelta);
      return;
    }
    if (_lastScale > 0) _scaled *= details.scale / _lastScale;
    _lastScale = details.scale;
    _moved += details.focalPointDelta;
    _tellSoon();
  }

  /// The finger left with this speed: the scene turns on and comes to rest by itself.
  void _onEnd(Velocity velocity) {
    _tell();
    final speed = velocity.pixelsPerSecond;
    final wasPinch = (_sincePinch?.elapsedMilliseconds ?? 1000) < 250;
    if (_size.height > 0 && speed.distance > _slowestSwipe && !wasPinch && !MediaQuery.disableAnimationsOf(context)) {
      _turnsOn = true;
      unawaited(_channel?.call('swipe', {'dx': speed.dx / _size.height, 'dy': speed.dy / _size.height}));
    }
    widget.onTouched?.call();
  }

  void _onDown(PointerDownEvent _) {
    if (!_turnsOn) return;
    _turnsOn = false;
    unawaited(_channel?.call('hold'));
  }

  /// Decides sooner than a scrolling page around it, whatever the phone calls a drag: a page takes
  /// one after the slop, turning (a movement in any direction) after twice the slop.
  DeviceGestureSettings get _sooner =>
      DeviceGestureSettings(touchSlop: 0.45 * (MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop));

  Map<Type, GestureRecognizerFactory> get _gestures => {
    if (widget.onTap != null)
      TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        TapGestureRecognizer.new,
        (tap) => tap.onTapUp = (details) => widget.onTap?.call(details.localPosition, _size),
      ),
    if (!widget.takesEveryTouch)
      HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
        HorizontalDragGestureRecognizer.new,
        (drag) => drag
          ..onUpdate = ((details) => _turn(details.delta))
          ..onEnd = ((details) => _onEnd(details.velocity)),
      ),
    ScaleGestureRecognizer: GestureRecognizerFactoryWithHandlers<ScaleGestureRecognizer>(
      ScaleGestureRecognizer.new,
      (scale) => scale
        ..gestureSettings = widget.takesEveryTouch ? _sooner : MediaQuery.gestureSettingsOf(context)
        // From where the drag is recognized: the scene does not jump by the way before that.
        ..dragStartBehavior = DragStartBehavior.start
        ..onStart = ((details) {
          _fingers = details.pointerCount;
          _lastScale = 1;
        })
        ..onUpdate = _onScaleUpdate
        ..onEnd = ((details) => _onEnd(details.velocity)),
    ),
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _size = constraints.biggest;
      if (!_size.isEmpty && !_asked) unawaited(Future.microtask(() => mounted ? _create() : null));
      _fit();
      final channel = _channel;
      return Listener(
        onPointerDown: _onDown,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: _gestures,
          child: channel == null ? const SizedBox.expand() : RepaintBoundary(child: Texture(textureId: channel.id)),
        ),
      );
    },
  );
}
