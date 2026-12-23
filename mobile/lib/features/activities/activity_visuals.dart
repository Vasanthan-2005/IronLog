import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_surfaces.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// One colour per kind of day, used by every calendar, list and summary.
enum TrainingKind {
  gym('Gym', AppColors.gym, Icons.fitness_center_rounded),
  cardio('Cardio', AppColors.cardio, Icons.directions_run_rounded),
  sport('Sports', AppColors.sport, Icons.sports_tennis_rounded);

  const TrainingKind(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;

  static TrainingKind of(ActivityKind kind) => kind == ActivityKind.sport ? sport : cardio;
}

IconData activityIcon(ActivityType type) => switch (type) {
  ActivityType.running || ActivityType.jogging || ActivityType.treadmillRunning => Icons.directions_run_rounded,
  ActivityType.walking || ActivityType.treadmillWalking => Icons.directions_walk_rounded,
  ActivityType.cycling => Icons.directions_bike_rounded,
  ActivityType.swimming => Icons.pool_rounded,
  ActivityType.rowing => Icons.rowing_rounded,
  ActivityType.stairClimbing => Icons.stairs_rounded,
  ActivityType.hiking => Icons.hiking_rounded,
  ActivityType.football => Icons.sports_soccer_rounded,
  ActivityType.basketball => Icons.sports_basketball_rounded,
  ActivityType.cricket => Icons.sports_cricket_rounded,
  ActivityType.volleyball => Icons.sports_volleyball_rounded,
  ActivityType.badminton || ActivityType.tennis || ActivityType.tableTennis => Icons.sports_tennis_rounded,
  ActivityType.otherSport => Icons.sports_rounded,
  _ => Icons.monitor_heart_outlined,
};

/// Distances follow the unit chosen in Settings (kilometres by default).
bool usesMiles(DistanceUnit? unit) => unit == DistanceUnit.mi;
double metersPerUnit(DistanceUnit? unit) => usesMiles(unit) ? 1609.344 : 1000;
String distanceLabel(DistanceUnit? unit) => usesMiles(unit) ? 'mi' : 'km';

String formatActivityDistance(int meters, DistanceUnit? unit) =>
    '${NumberFormat('0.##').format(meters / metersPerUnit(unit))} ${distanceLabel(unit)}';

String? formatPace(ActivityLogEntity a, DistanceUnit? unit) {
  final perKm = a.paceSecondsPerKm;
  if (perKm == null) return null;
  final s = (perKm * metersPerUnit(unit) / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')} /${distanceLabel(unit)}';
}

String? formatSpeed(ActivityLogEntity a, DistanceUnit? unit) {
  final kmh = a.speedKmh;
  if (kmh == null) return null;
  return '${(kmh * 1000 / metersPerUnit(unit)).toStringAsFixed(1)} ${usesMiles(unit) ? 'mph' : 'km/h'}';
}

class ActivityTile extends StatelessWidget {
  const ActivityTile({super.key, required this.activity, required this.onTap, this.distanceUnit});

  final ActivityLogEntity activity;
  final VoidCallback onTap;
  final DistanceUnit? distanceUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = TrainingKind.of(activity.kind);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: kind.color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(activityIcon(activity.type), color: kind.color),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(activity.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                Text(
                  [
                    kind.label,
                    DateFormat.MMMd().add_jm().format(activity.startedLocal),
                    if (activity.distanceMeters != null) formatActivityDistance(activity.distanceMeters!, distanceUnit),
                    if (activity.caloriesKcal != null) '${activity.caloriesKcal} kcal',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(UnitConverter.formatDuration(activity.durationSeconds), style: theme.textTheme.labelLarge),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
