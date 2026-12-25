import 'package:flutter/foundation.dart';

/// Kinds of media an exercise can be shown with.
enum ExerciseMediaFormat {
  /// The app's own 3D demonstration.
  motion3d,
  gif,
  webp,
  staticImage,
}

/// What to show for an exercise and where it is stored.
@immutable
class ExerciseMediaSource {
  const ExerciseMediaSource({required this.format, this.path = '', this.isLocalFile = false});

  final ExerciseMediaFormat format;

  /// Asset or file; empty for the 3D demonstration.
  final String path;
  final bool isLocalFile;
}

/// Decides whether an exercise is shown with its own picture or animation, or with the
/// 3D demonstration from `ExerciseMotionCatalog`.
abstract final class ExerciseAnimationRegistry {
  /// Marker stored in the `exercise_media` table for exercises without media of their
  /// own; they are shown with the 3D demonstration.
  static String rigUriForExercise(String exerciseId) => 'rig://exercise/$exerciseId';

  static bool _isOwnFile(String? path) =>
      path != null &&
      path.isNotEmpty &&
      !path.startsWith('rig://') &&
      !path.startsWith('generated://') &&
      // Animations of early versions; those files are no longer part of the app.
      !path.toLowerCase().endsWith('.json');

  /// The kind of media a path stands for.
  static ExerciseMediaFormat detectFormat(String? path) {
    if (!_isOwnFile(path)) return ExerciseMediaFormat.motion3d;
    final lower = path!.toLowerCase();
    if (lower.endsWith('.gif')) return ExerciseMediaFormat.gif;
    if (lower.endsWith('.webp')) return ExerciseMediaFormat.webp;
    return ExerciseMediaFormat.staticImage;
  }

  static ExerciseMediaSource resolve(String? path) {
    if (!_isOwnFile(path)) return const ExerciseMediaSource(format: ExerciseMediaFormat.motion3d);
    return ExerciseMediaSource(
      format: detectFormat(path),
      path: path!,
      isLocalFile: path.startsWith('/') || (path.length > 2 && path[1] == ':'),
    );
  }
}
