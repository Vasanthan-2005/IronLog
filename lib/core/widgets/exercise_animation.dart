import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/anatomical_rig_painter.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:lottie/lottie.dart';

/// Reusable responsive component displaying an exercise's animated human movement
/// demonstration (supporting articulated 2D anatomical rigs, Lottie JSON, GIF, WebP, and images).
class ExerciseAnimation extends StatefulWidget {
  const ExerciseAnimation({
    super.key,
    this.exerciseId,
    this.assetPath,
    this.exercise,
    this.secondaryMuscleSlugs = const [],
    this.height,
    this.width,
    this.aspectRatio,
    this.autoPlay = true,
    this.loop = true,
    this.showPlaybackControl = true,
    this.showMuscleLegend = false,
    this.compact = false,
    this.borderRadius,
  }) : assert(
         exerciseId != null || assetPath != null || exercise != null,
         'ExerciseAnimation requires an exerciseId, assetPath, or exercise.',
       );

  /// Database UUID or catalog ID resolved through [ExerciseAnimationRegistry].
  final String? exerciseId;

  /// Optional explicit asset or file path (`.json`, `.gif`, `.webp`, `.png`, `rig://`).
  final String? assetPath;

  /// Optional entity metadata used for custom user exercises not in the seed catalog.
  final ExerciseEntity? exercise;

  /// Secondary worked muscle slugs highlighted in warm amber on the anatomical figure.
  final List<String> secondaryMuscleSlugs;

  final double? height;
  final double? width;
  final double? aspectRatio;
  final bool autoPlay;
  final bool loop;
  final bool showPlaybackControl;
  final bool showMuscleLegend;

  /// Enables compact square/thumbnail styling (disables floor shadow & overlays).
  final bool compact;
  final BorderRadius? borderRadius;

  @override
  State<ExerciseAnimation> createState() => _ExerciseAnimationState();
}

class _ExerciseAnimationState extends State<ExerciseAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late ExerciseAnimationResolution _resolution;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    unawaited(ExerciseSpriteAtlas.preload());
    _resolution = _resolve();
    _playing = widget.autoPlay;
    _controller = AnimationController(
      vsync: this,
      duration: _durationFor(_resolution),
    );
    _syncPlayback(initial: true);
  }

  @override
  void didUpdateWidget(covariant ExerciseAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changedTarget =
        oldWidget.exerciseId != widget.exerciseId ||
        oldWidget.assetPath != widget.assetPath ||
        oldWidget.exercise?.id != widget.exercise?.id ||
        oldWidget.secondaryMuscleSlugs != widget.secondaryMuscleSlugs;

    if (changedTarget) {
      _resolution = _resolve();
      _controller.duration = _durationFor(_resolution);
      _syncPlayback(initial: true);
    } else if (oldWidget.autoPlay != widget.autoPlay ||
        oldWidget.loop != widget.loop) {
      _playing = widget.autoPlay;
      _syncPlayback(initial: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ExerciseAnimationResolution _resolve() {
    return ExerciseAnimationRegistry.resolve(
      exerciseId: widget.exerciseId,
      assetPath: widget.assetPath,
      exercise: widget.exercise,
      secondaryMuscleSlugs: widget.secondaryMuscleSlugs,
    );
  }

  Duration _durationFor(ExerciseAnimationResolution res) {
    return Duration(milliseconds: res.spec?.tempoMs ?? 1900);
  }

  void _syncPlayback({bool initial = false}) {
    if (!widget.autoPlay && !_playing) {
      _controller.stop();
      _controller.value = 0.45;
      return;
    }
    if (_playing) {
      final mode = _resolution.spec?.cycleMode ?? CycleMode.smoothRep;
      final reverse = mode == CycleMode.smoothRep;
      if (widget.loop) {
        _controller.repeat(reverse: reverse);
      } else {
        if (initial) _controller.reset();
        _controller.forward();
      }
    } else {
      _controller.stop();
    }
  }

  void _togglePlayback() {
    setState(() {
      _playing = !_playing;
      _syncPlayback();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius =
        widget.borderRadius ??
        BorderRadius.circular(widget.compact ? 12.0 : AppRadius.md);

    final content = _buildStageBody(isDark, scheme);

    final decorated = Container(
      width: widget.width,
      height: widget.compact ? widget.height : (widget.height ?? 216),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB4B9C0), Color(0xFFD2D6DC), Color(0xFFC6CCD3)],
          stops: [0.0, 0.72, 1.0],
        ),
        borderRadius: radius,
        border: Border.all(
          color: scheme.outline.withValues(alpha: widget.compact ? 0.45 : 1.0),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(widget.compact ? 2 : 0),
            child: content,
          ),
          if (!widget.compact && widget.showPlaybackControl)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: _playing ? 'Pause animation' : 'Play animation',
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFE2E8F0),
                  foregroundColor: const Color(0xFF1E293B),
                ),
                onPressed: _togglePlayback,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 18),
              ),
            ),
          if (!widget.compact && widget.showMuscleLegend)
            _MuscleLegendPill(
              primaryColor: _accentColorFor(scheme),
              hasSecondary:
                  (_resolution.spec?.secondaryMuscleSlugs ??
                          widget.secondaryMuscleSlugs)
                      .isNotEmpty,
            ),
        ],
      ),
    );

    if (widget.aspectRatio != null) {
      return AspectRatio(aspectRatio: widget.aspectRatio!, child: decorated);
    }
    return decorated;
  }

  Color _accentColorFor(ColorScheme scheme) {
    final hsl = HSLColor.fromColor(scheme.primary);
    if (hsl.saturation < 0.25) {
      return const Color(0xFFE85D3F);
    }
    return scheme.primary;
  }

  Widget _buildStageBody(bool isDark, ColorScheme scheme) {
    Widget rigFallback(BuildContext ctx, Object err, StackTrace? st) =>
        _buildAnatomicalRig(isDark, scheme);

    switch (_resolution.format) {
      case ExerciseAnimationFormat.lottieJson:
        if (_resolution.isLocalFile) {
          return Lottie.file(
            File(_resolution.assetPath),
            fit: BoxFit.contain,
            animate: _playing,
            repeat: widget.loop,
            errorBuilder: rigFallback,
          );
        }
        return Lottie.asset(
          _resolution.assetPath,
          fit: BoxFit.contain,
          animate: _playing,
          repeat: widget.loop,
          errorBuilder: rigFallback,
        );

      case ExerciseAnimationFormat.gif:
      case ExerciseAnimationFormat.webp:
      case ExerciseAnimationFormat.staticImage:
        if (_resolution.isLocalFile) {
          return Image.file(
            File(_resolution.assetPath),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: rigFallback,
          );
        }
        return Image.asset(
          _resolution.assetPath,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: rigFallback,
        );

      case ExerciseAnimationFormat.anatomicalRig:
        return _buildAnatomicalRig(isDark, scheme);
    }
  }

  Widget _buildAnatomicalRig(bool isDark, ColorScheme scheme) {
    final spec = _resolution.spec;
    if (spec == null) {
      return const SizedBox.shrink();
    }
    final accent = _accentColorFor(scheme);

    return ValueListenableBuilder<int>(
      valueListenable: ExerciseSpriteAtlas.readyVersion,
      builder: (_, atlasVersion, _) {
        if (!widget.autoPlay && !_playing) {
          return RepaintBoundary(
            child: CustomPaint(
              painter: AnatomicalRigPainter(
                spec: spec,
                progress: 0.45,
                cyclePhase: 0.65,
                isDark: isDark,
                compact: widget.compact,
                accentColor: accent,
                atlasVersion: atlasVersion,
              ),
              size: Size.infinite,
            ),
          );
        }

        return RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, _) {
              return CustomPaint(
                painter: AnatomicalRigPainter(
                  spec: spec,
                  progress: _controller.value,
                  cyclePhase: _controller.value,
                  isDark: isDark,
                  compact: widget.compact,
                  accentColor: accent,
                  atlasVersion: atlasVersion,
                ),
                size: Size.infinite,
              );
            },
          ),
        );
      },
    );
  }
}

class _MuscleLegendPill extends StatelessWidget {
  const _MuscleLegendPill({
    required this.hasSecondary,
    required this.primaryColor,
  });

  final bool hasSecondary;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryColor = Color.lerp(
      primaryColor,
      const Color(0xFFF59E0B),
      0.5,
    )!;
    return Positioned(
      bottom: 8,
      left: 10,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xCCF8FAFC),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              'Primary',
              style: theme.textTheme.labelSmall?.copyWith(
                color: const Color(0xFF1E293B),
              ),
            ),
            if (hasSecondary) ...[
              const SizedBox(width: 8),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: secondaryColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'Secondary',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFF1E293B),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
