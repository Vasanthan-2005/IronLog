import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final theme = Theme.of(context);
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final lengthUnit = settings?.measurementUnit ?? BodyMeasurementUnit.cm;

    final statsParts = <String>[
      if (profile != null) profile.gender.label,
      if (profile?.dobMs != null)
        () {
          final dob = DateTime.fromMillisecondsSinceEpoch(
            profile!.dobMs!,
            isUtc: true,
          ).toLocal();
          final now = DateTime.now();
          var age = now.year - dob.year;
          if (now.month < dob.month ||
              (now.month == dob.month && now.day < dob.day)) {
            age--;
          }
          return '$age yrs';
        }(),
      if (profile?.heightMm != null)
        UnitConverter.formatBodyLength(profile!.heightMm!, lengthUnit),
      if (profile?.currentWeightGrams != null)
        UnitConverter.formatWeight(profile!.currentWeightGrams!, weightUnit),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Tools'),
        actions: [
          IconButton(
            tooltip: 'Gym Calendar',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => openGymCalendarPage(context),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            AppCard(
              onTap: () => context.push('/profile-setup'),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.person,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile?.displayName ?? 'Athlete',
                          style: theme.textTheme.titleLarge,
                        ),
                        if (statsParts.isNotEmpty)
                          Text(
                            statsParts.join(' · '),
                            style: theme.textTheme.bodySmall,
                          ),
                        Text(
                          'Goal: ${profile?.weeklyWorkoutGoal ?? 4} workouts/week',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppSectionHeader(
              title: 'Gym Calendar',
              subtitle: 'Green circles highlight completed gym days',
              actionLabel: 'Full View',
              onAction: () => openGymCalendarPage(context),
            ),
            const SizedBox(height: AppSpacing.xs),
            const GymAttendanceCalendarSection(futuristic: true),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Body Tracking'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.straighten),
                    title: const Text('Body Measurements'),
                    subtitle: const Text('Weight, body fat %, circumferences'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/measurements'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Progress Photos'),
                    subtitle: const Text(
                      'Private on-device photos & comparison',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/measurements/photos'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Training & Nutrition'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.restaurant_menu_rounded),
                    title: const Text('Nutrition & Macros Calculator'),
                    subtitle: const Text('Indian & fitness food DB, AI photo scan'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/nutrition'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.whatshot_outlined),
                    title: const Text('Warm-Up Calculator'),
                    subtitle: const Text('Configurable ramp stages & rounding'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/utilities/warmup'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('Exercise Library'),
                    subtitle: const Text('Curated popular & custom exercises'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/exercises'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Preferences & Data'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('App Settings'),
                    subtitle: const Text('Theme, units, timers, PR rules'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/settings'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('Backup & CSV Export'),
                    subtitle: const Text('Offline JSON backup & restore'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/settings/backup'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
