import 'package:flutter/foundation.dart';

/// Kinds of media an exercise can be shown with.
enum ExerciseMediaFormat {
  /// The app's own 3D demonstration.
  motion3d,
  lottieJson,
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
  static final Map<String, String> _assetPathOverrides = {};

  /// Marker stored in the `exercise_media` table for exercises without media of their
  /// own; they are shown with the 3D demonstration.
  static String rigUriForExercise(String exerciseId) => 'rig://exercise/$exerciseId';

  /// Shows a bundled or stored file (Lottie `.json`, `.gif`, `.webp` or a picture) for an
  /// exercise instead of the 3D demonstration.
  static void registerAssetOverride(String exerciseId, String assetPath) {
    _assetPathOverrides[exerciseId] = assetPath;
  }

  @visibleForTesting
  static void removeAssetOverride(String exerciseId) => _assetPathOverrides.remove(exerciseId);

  static bool _isOwnFile(String? path) =>
      path != null &&
      path.isNotEmpty &&
      !path.startsWith('rig://') &&
      !path.startsWith('generated://');

  /// The kind of media a path stands for.
  static ExerciseMediaFormat detectFormat(String? path) {
    if (!_isOwnFile(path)) return ExerciseMediaFormat.motion3d;
    final lower = path!.toLowerCase();
    if (lower.endsWith('.json')) return ExerciseMediaFormat.lottieJson;
    if (lower.endsWith('.gif')) return ExerciseMediaFormat.gif;
    if (lower.endsWith('.webp')) return ExerciseMediaFormat.webp;
    return ExerciseMediaFormat.staticImage;
  }

  static ExerciseMediaSource resolve({String? exerciseId, String? assetPath}) {
    final path = _isOwnFile(assetPath) ? assetPath : _assetPathOverrides[exerciseId];
    if (!_isOwnFile(path)) return const ExerciseMediaSource(format: ExerciseMediaFormat.motion3d);
    return ExerciseMediaSource(
      format: detectFormat(path),
      path: path!,
      isLocalFile: path.startsWith('/') || (path.length > 2 && path[1] == ':'),
    );
  }
}
