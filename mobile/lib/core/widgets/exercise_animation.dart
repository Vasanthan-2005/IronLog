import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_match.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:lottie/lottie.dart';

/// Shows how an exercise is done: with the picture or animation the user gave it, and
/// otherwise with the 3D demonstration of the exercise or, for exercises the user made,
/// of the most similar movement.
class ExerciseAnimation extends StatelessWidget {
  const ExerciseAnimation({
    super.key,
    this.exerciseId,
    this.assetPath,
    this.exercise,
    this.secondaryMuscleSlugs,
    this.height = 320,
    this.autoPlay = true,
    this.showMuscleLegend = true,
  }) : assert(
         exerciseId != null || assetPath != null || exercise != null,
         'ExerciseAnimation requires an exerciseId, assetPath, or exercise.',
       );

  /// Identifier from the database.
  final String? exerciseId;

  /// The exercise's own media: a file or asset (`.json`, `.gif`, `.webp`, picture).
  final String? assetPath;

  /// Needed for exercises the user made, to find a similar movement.
  final ExerciseEntity? exercise;

  /// Supporting muscles; those of the built-in movement by default.
  final List<String>? secondaryMuscleSlugs;

  /// Height of the picture or of the 3D scene, without the controls below it.
  final double height;
  final bool autoPlay;
  final bool showMuscleLegend;

  @override
  Widget build(BuildContext context) {
    final media = ExerciseAnimationRegistry.resolve(
      exerciseId: exerciseId ?? exercise?.id,
      assetPath: assetPath,
    );
    if (media.format == ExerciseMediaFormat.motion3d) return _demonstration(context);
    return _OwnMedia(media: media, height: height, fallback: _demonstration);
  }

  Widget _demonstration(BuildContext context) => ExerciseMotionLoader(
    height: height,
    builder: (context, catalog) {
      final match = ExerciseMotionMatch.find(
        catalog,
        exerciseId: exerciseId ?? exercise?.id,
        name: exercise?.name ?? '',
        equipment: exercise?.equipment.dbValue ?? '',
        primaryMuscle: exercise?.primaryMuscleSlug,
      );
      if (match == null) return _DemonstrationMissing(height: height);
      return ExerciseMotionPlayer(
        catalog: catalog,
        motion: match.motion,
        exact: match.exact,
        exerciseName: exercise?.name,
        primaryMuscleSlug: exercise?.primaryMuscleSlug,
        secondaryMuscleSlugs: secondaryMuscleSlugs ?? (match.exact ? null : const []),
        stageHeight: height,
        autoPlay: autoPlay,
        showLegend: showMuscleLegend,
      );
    },
  );
}

/// Reads the catalogue of movements and builds its child with it.
class ExerciseMotionLoader extends StatefulWidget {
  const ExerciseMotionLoader({super.key, required this.height, required this.builder});

  final double height;
  final Widget Function(BuildContext context, ExerciseMotionCatalog catalog) builder;

  @override
  State<ExerciseMotionLoader> createState() => _ExerciseMotionLoaderState();
}

class _ExerciseMotionLoaderState extends State<ExerciseMotionLoader> {
  late Future<ExerciseMotionCatalog> _catalog = ExerciseMotionCatalog.load();

  @override
  Widget build(BuildContext context) {
    final ready = ExerciseMotionCatalog.loaded;
    if (ready != null) return widget.builder(context, ready);
    return FutureBuilder<ExerciseMotionCatalog>(
      future: _catalog,
      builder: (context, snapshot) {
        if (snapshot.hasData) return widget.builder(context, snapshot.requireData);
        if (snapshot.hasError) {
          return _DemonstrationMissing(
            height: widget.height,
            onRetry: () => setState(() => _catalog = ExerciseMotionCatalog.load()),
          );
        }
        return _Frame(
          height: widget.height,
          child: const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
        );
      },
    );
  }
}

class _DemonstrationMissing extends StatelessWidget {
  const _DemonstrationMissing({required this.height, this.onRetry});

  final double height;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => _Frame(
    height: height,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.fitness_center, size: 40),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'The demonstration could not be loaded.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}

class _Frame extends StatelessWidget {
  const _Frame({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// A picture or animation that belongs to the exercise itself.
class _OwnMedia extends StatelessWidget {
  const _OwnMedia({required this.media, required this.height, required this.fallback});

  final ExerciseMediaSource media;
  final double height;

  /// Shown when the file is gone or cannot be read.
  final WidgetBuilder fallback;

  @override
  Widget build(BuildContext context) {
    Widget onError(BuildContext context, Object _, StackTrace? _) => fallback(context);
    Widget framed(BuildContext context, Widget child, int? frame, bool _) =>
        frame == null ? SizedBox(height: height) : _Frame(height: height, child: child);

    if (media.format == ExerciseMediaFormat.lottieJson) {
      return media.isLocalFile
          ? Lottie.file(File(media.path), height: height, errorBuilder: onError)
          : Lottie.asset(media.path, height: height, errorBuilder: onError);
    }
    final image = media.isLocalFile ? FileImage(File(media.path)) : AssetImage(media.path) as ImageProvider;
    return Image(
      image: image,
      fit: BoxFit.contain,
      height: height,
      gaplessPlayback: true,
      frameBuilder: framed,
      errorBuilder: onError,
    );
  }
}
