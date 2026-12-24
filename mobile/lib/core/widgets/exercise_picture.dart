import 'package:flutter/material.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';

/// A picture of the 3D demonstration with the trained muscles in colour, for lists
/// and as a stand-in while the 3D view is not there. [phase] blends from the start
/// (0) to the end position (1).
class ExercisePicture extends StatelessWidget {
  const ExercisePicture({
    super.key,
    required this.motion,
    required this.bodyModel,
    this.phase = 1,
    this.missing,
  });

  final ExerciseMotion motion;
  final String bodyModel;
  final double phase;

  /// Shown when the picture cannot be read.
  final Widget? missing;

  /// Height of the stored pictures in pixels.
  static const double storedHeight = 256;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final pixels = side * MediaQuery.devicePixelRatioOf(context);
        final decodeHeight = pixels.isFinite && pixels < storedHeight ? pixels.ceil() : null;

        // Start and end lie next to each other in one file, so a square cut from
        // the left or right edge is exactly one of the two.
        Widget half(Alignment side) => Image.asset(
          motion.pictureAsset(bodyModel),
          fit: BoxFit.cover,
          alignment: side,
          cacheHeight: decodeHeight,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => missing ?? const SizedBox.shrink(),
        );

        final Widget picture;
        if (phase <= 0) {
          picture = half(Alignment.centerLeft);
        } else if (phase >= 1) {
          picture = half(Alignment.centerRight);
        } else {
          picture = Stack(
            fit: StackFit.expand,
            children: [
              Opacity(opacity: 1 - phase, child: half(Alignment.centerLeft)),
              Opacity(opacity: phase, child: half(Alignment.centerRight)),
            ],
          );
        }
        return Center(child: AspectRatio(aspectRatio: 1, child: picture));
      },
    );
  }
}
