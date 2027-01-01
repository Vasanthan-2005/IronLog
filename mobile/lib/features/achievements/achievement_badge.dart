import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/domain/services/achievements.dart';

/// The metal and the sign of a group of achievements.
({Color color, IconData icon}) lookOf(AchievementGroup group) => switch (group) {
  AchievementGroup.workouts => (color: AppColors.ember, icon: Icons.fitness_center_rounded),
  AchievementGroup.consistency => (color: AppColors.cardio, icon: Icons.local_fire_department_rounded),
  AchievementGroup.records => (color: AppColors.gold, icon: Icons.emoji_events_rounded),
  AchievementGroup.volume => (color: AppColors.body, icon: Icons.monitor_weight_rounded),
  AchievementGroup.muscles => (color: AppColors.gym, icon: Icons.accessibility_new_rounded),
};

/// A medal: full of color when it is earned, otherwise a rim that fills up on the way there.
class AchievementBadge extends StatelessWidget {
  const AchievementBadge(this.achievement, {super.key, this.size = 72});

  final Achievement achievement;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final look = lookOf(achievement.group);
    final isEarned = achievement.isEarned;
    final ink = !isEarned
        ? scheme.onSurfaceVariant
        // Gold is too light for white.
        : look.color == AppColors.gold
        ? const Color(0xFF2B1C00)
        : Colors.white;
    final number = _number(achievement);
    final icon = switch (achievement.measure) {
      AchievementMeasure.heavierLifts => Icons.trending_up_rounded,
      AchievementMeasure.biggestWorkouts => Icons.bolt_rounded,
      _ => look.icon,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _MedalPainter(
            color: look.color,
            isEarned: isEarned,
            progress: achievement.progress,
            face: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
            rim: scheme.outline,
          ),
          child: Center(
            child: number == null
                ? Icon(icon, size: size * 0.4, color: ink)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: size * 0.2,
                        color: ink.withValues(alpha: isEarned ? 0.85 : 0.7),
                      ),
                      SizedBox(
                        width: size * 0.58,
                        height: size * 0.32,
                        child: FittedBox(
                          child: Text(
                            number,
                            textScaler: TextScaler.noScaling,
                            style: AppTypography.metric(context, size: 24).copyWith(color: ink, height: 1.1),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// What stands on the medal; the first of its kind has only a sign.
  static String? _number(Achievement a) => switch (a.measure) {
    AchievementMeasure.volume => _short(a.title.split(' ').first),
    AchievementMeasure.weeksInARow => '${a.goal}W',
    AchievementMeasure.daysInARow => '${a.goal}D',
    _ => a.goal == 1 ? null : '${a.goal}',
  };

  /// "10,000" as "10K", "1,000,000" as "1M".
  static String _short(String amount) =>
      amount.endsWith(',000,000') ? '${amount.split(',').first}M' : '${amount.split(',').first}K';
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter({
    required this.color,
    required this.isEarned,
    required this.progress,
    required this.face,
    required this.rim,
  });

  final Color color;
  final bool isEarned;
  final double progress;
  final Color face;
  final Color rim;

  /// Six sides with round corners, standing on a corner.
  static Path _shape(Offset center, double radius) {
    Offset corner(int i) => center + Offset.fromDirection(-math.pi / 2 + i * math.pi / 3, radius);
    final path = Path();
    const round = 0.22;
    for (var i = 0; i < 6; i++) {
      final at = corner(i);
      final from = Offset.lerp(at, corner(i + 5), round)!;
      final to = Offset.lerp(at, corner(i + 1), round)!;
      i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
      path.quadraticBezierTo(at.dx, at.dy, to.dx, to.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final width = radius * 0.09;
    final outer = _shape(center, radius - width / 2);
    final bounds = Offset.zero & size;

    if (!isEarned) {
      canvas.drawPath(outer, Paint()..color = face);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(outer, line..color = rim);
      if (progress > 0) {
        final metric = outer.computeMetrics().first;
        canvas.drawPath(metric.extractPath(0, metric.length * progress), line..color = color);
      }
      return;
    }

    final light = Color.lerp(color, Colors.white, 0.34)!;
    final dark = Color.lerp(color, Colors.black, 0.42)!;
    Paint metal(List<Color> colors) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(bounds);
    // A light rim, and a face that is lit from the other side: it looks pressed into the metal.
    canvas.drawPath(outer, metal([light, color, dark]));
    final inner = _shape(center, radius * 0.82);
    canvas.drawPath(inner, metal([Color.lerp(color, Colors.black, 0.26)!, color]));
    canvas.save();
    canvas.clipPath(inner);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width * 0.78, 0)
        ..lineTo(0, size.height * 0.78)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MedalPainter old) =>
      old.color != color || old.isEarned != isEarned || old.progress != progress || old.face != face || old.rim != rim;
}
