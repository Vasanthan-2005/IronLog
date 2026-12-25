import 'dart:math';

import 'package:flutter/material.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_visuals.dart';

/// The recorded 3D movement that shows an activity, as named in `motions.json`. Every
/// activity has one, so the lists never mix pictures and symbols.
String activityMotionKey(ActivityType type) => switch (type) {
  ActivityType.running || ActivityType.outdoorRunning || ActivityType.trailRunning => '147',
  ActivityType.treadmillRunning => '145',
  ActivityType.jogging => '232',
  ActivityType.walking || ActivityType.outdoorWalking => '231',
  ActivityType.treadmillWalking => 'treadmill_walk',
  ActivityType.hiking => 'hiking',
  ActivityType.cycling || ActivityType.outdoorCycling || ActivityType.mountainBiking => '224',
  ActivityType.indoorCycling => '149',
  ActivityType.swimming || ActivityType.poolSwimming || ActivityType.openWaterSwimming => 'swimming',
  ActivityType.elliptical => '152',
  ActivityType.stairClimbing => '151',
  ActivityType.rowing => '148',
  ActivityType.jumpRope => '153',
  ActivityType.hiit => '227',
  ActivityType.aerobics => '233',
  ActivityType.dancing => 'dancing',
  ActivityType.skating => 'skating',
  ActivityType.otherCardio => '166',
  ActivityType.football => 'football',
  ActivityType.basketball => 'basketball',
  ActivityType.cricket => 'cricket',
  ActivityType.volleyball => 'volleyball',
  ActivityType.badminton => 'badminton',
  ActivityType.tennis => 'tennis',
  ActivityType.tableTennis => 'table_tennis',
  ActivityType.otherSport => 'other_sport',
};

/// Builds with the movement of [type], or with null while the recordings are read and if
/// they cannot be read.
class _WithMotion extends StatelessWidget {
  const _WithMotion({required this.type, required this.builder});

  final ActivityType type;
  final Widget Function(ExerciseMotionCatalog? catalog, ExerciseMotion? motion) builder;

  @override
  Widget build(BuildContext context) {
    final key = activityMotionKey(type);
    Widget build(ExerciseMotionCatalog? catalog) => builder(catalog, catalog?.motions[key]);
    if (ExerciseMotionCatalog.loaded != null) return build(ExerciseMotionCatalog.loaded);
    return FutureBuilder<ExerciseMotionCatalog>(
      future: ExerciseMotionCatalog.load(),
      builder: (context, snapshot) => build(snapshot.data),
    );
  }
}

/// The picture of an activity in tiles and lists, a square of [size]: the athlete doing
/// it, or its symbol if the picture cannot be shown. The name is always written next to it, so it is hidden from screen
/// readers.
class ActivityPicture extends StatelessWidget {
  const ActivityPicture(this.type, {super.key, this.size = 44});

  final ActivityType type;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size < 60 ? AppRadius.sm : AppRadius.md),
      child: SizedBox.square(
        dimension: size,
        child: _WithMotion(
          type: type,
          builder: (_, motion) => _Stage(type: type, iconSize: size * 0.54, motion: motion),
        ),
      ),
    ),
  );
}

/// The large picture at the top of the logging screen: the 3D athlete in motion, or the
/// symbol of the activity if the recordings cannot be read. It takes the width it gets and sets its own height: 180 to
/// 240, less where the screen is low.
class ActivityDemo extends StatelessWidget {
  const ActivityDemo(this.type, {super.key});

  final ActivityType type;

  static double heightFor(BuildContext context, double width) =>
      min((width * 0.56).clamp(180.0, 240.0), max(120.0, MediaQuery.sizeOf(context).height * 0.42));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = heightFor(context, constraints.maxWidth);
      return _WithMotion(
        type: type,
        builder: (catalog, motion) {
          if (catalog != null && motion != null) {
            return ExerciseMotionPlayer(
              catalog: catalog,
              motion: motion,
              exerciseName: type.label,
              stageHeight: height,
              compact: true,
            );
          }
          return Semantics(
            image: true,
            label: type.label,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: SizedBox(
                width: double.infinity,
                height: height,
                child: _Stage(type: type, iconSize: height * 0.52),
              ),
            ),
          );
        },
      );
    },
  );
}

/// The athlete of the activity, or its symbol, standing on a softly lit floor.
class _Stage extends StatelessWidget {
  const _Stage({required this.type, required this.iconSize, this.motion});

  final ActivityType type;
  final double iconSize;
  final ExerciseMotion? motion;

  /// Where it is done, for activities that differ only in that.
  static IconData? _place(ActivityType type) => switch (type) {
    ActivityType.outdoorRunning || ActivityType.outdoorWalking || ActivityType.outdoorCycling => Icons.park_rounded,
    ActivityType.treadmillRunning || ActivityType.treadmillWalking || ActivityType.indoorCycling => Icons.home_rounded,
    ActivityType.trailRunning || ActivityType.mountainBiking => Icons.terrain_rounded,
    ActivityType.openWaterSwimming => Icons.water_rounded,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = TrainingKind.of(type.kind).color;
    final dark = scheme.brightness == Brightness.dark;
    final place = _place(type);
    final motion = this.motion;
    final symbol = Center(
      child: Icon(activityIcon(type), size: iconSize, color: color),
    );
    return CustomPaint(
      painter: _FloorPainter(
        top: Color.lerp(scheme.surfaceContainerHighest, color, dark ? 0.10 : 0.05)!,
        bottom: Color.lerp(scheme.surface, color, dark ? 0.20 : 0.16)!,
        shadow: Colors.black.withValues(alpha: dark ? 0.38 : 0.14),
        // The athletes bring their own shadow.
        symbol: motion == null ? iconSize : 0,
      ),
      child: Stack(
        children: [
          if (motion == null)
            symbol
          else
            ExercisePicture(motion: motion, bodyModel: AthleteScope.of(context), missing: symbol),
          if (place != null)
            PositionedDirectional(
              end: iconSize * 0.16,
              top: iconSize * 0.14,
              child: Icon(place, size: iconSize * 0.36, color: color.withValues(alpha: 0.6)),
            ),
        ],
      ),
    );
  }
}

class _FloorPainter extends CustomPainter {
  const _FloorPainter({required this.top, required this.bottom, required this.shadow, required this.symbol});

  final Color top;
  final Color bottom;
  final Color shadow;

  /// Size of the symbol whose shade is painted; 0 for none.
  final double symbol;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(area),
    );
    if (symbol <= 0) return;
    // A flat circle of shade where the symbol stands; symbols have a small margin.
    canvas
      ..translate(size.width / 2, size.height / 2 + symbol * 0.43)
      ..scale(1, 0.17);
    final floor = Rect.fromCircle(center: Offset.zero, radius: symbol * 0.46);
    canvas.drawOval(
      floor,
      Paint()..shader = RadialGradient(colors: [shadow, shadow.withValues(alpha: 0)]).createShader(floor),
    );
  }

  @override
  bool shouldRepaint(_FloorPainter old) =>
      old.top != top || old.bottom != bottom || old.shadow != shadow || old.symbol != symbol;
}
