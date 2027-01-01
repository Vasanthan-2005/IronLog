import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/achievements/achievement_badge.dart';
import 'package:ironlog/features/onboarding/profile_setup_screen.dart';
import 'package:ironlog/features/profile/profile_picture.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Profile'),
      actions: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => context.push('/settings'),
        ),
        const SizedBox(width: AppSpacing.xxs),
      ],
    ),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final side = max(AppSpacing.md, (box.maxWidth - 640) / 2);
          return ListView(
            padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, AppSpacing.xl),
            children: [
              const _AboutYou(),
              const SizedBox(height: AppSpacing.sm),
              const AppGroup(children: [_AchievementsRow()]),
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                title: 'Calendar',
                actionLabel: 'Full View',
                onAction: () => openGymCalendarPage(context),
              ),
              const SizedBox(height: AppSpacing.xs),
              const GymAttendanceCalendarSection(),
              const SizedBox(height: AppSpacing.lg),
              AppGroup(
                title: 'More',
                indent: 50,
                children: [
                  AppRow(
                    icon: Icons.straighten_rounded,
                    title: 'Body Measurements',
                    subtitle: 'Weight, body fat and circumferences',
                    onTap: () => context.push('/measurements'),
                  ),
                  AppRow(
                    icon: Icons.photo_library_outlined,
                    title: 'Progress Photos',
                    subtitle: 'Only on this phone',
                    onTap: () => context.push('/measurements/photos'),
                  ),
                  AppRow(
                    icon: Icons.restaurant_rounded,
                    title: 'Nutrition',
                    subtitle: 'Your meals, calories and macros',
                    onTap: () => context.push('/nutrition'),
                  ),
                  AppRow(
                    icon: Icons.menu_book_outlined,
                    title: 'Exercise Library',
                    subtitle: 'How to do every exercise, and your own ones',
                    onTap: () => context.push('/exercises'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _AchievementsRow extends ConsumerWidget {
  const _AchievementsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final achievements = ref.watch(achievementsProvider).value;
    final latest = achievements?.latest;
    return AppRow(
      icon: Icons.emoji_events_outlined,
      leading: latest == null ? null : AchievementBadge(latest, size: 40),
      title: 'Achievements',
      subtitle: achievements == null
          ? 'What you reached with your training'
          : [
              '${achievements.earned.length} of ${achievements.all.length} earned',
              if (latest != null) 'latest: ${latest.title}',
            ].join(', '),
      onTap: () => context.push('/achievements'),
    );
  }
}

class _AboutYou extends ConsumerWidget {
  const _AboutYou();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(userProfileProvider).value;
    final email = ref.watch(authSessionProvider.select((session) => session.value?.email));
    final (weightUnit, lengthUnit) = ref.watch(
      userSettingsProvider.select(
        (settings) =>
            (settings.value?.weightUnit ?? WeightUnit.kg, settings.value?.measurementUnit ?? BodyMeasurementUnit.cm),
      ),
    );
    final today = ref.watch(todayProvider);
    String weight(int? grams) => grams == null ? '–' : UnitConverter.formatWeight(grams, weightUnit);
    final name = profile?.displayName ?? '';

    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xxs),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => changeProfilePicture(context, ref),
                child: Semantics(
                  button: true,
                  label: 'Change profile picture',
                  child: Stack(
                    children: [
                      ProfileAvatar(name: name, radius: 36),
                      PositionedDirectional(
                        end: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            shape: BoxShape.circle,
                            border: Border.all(color: theme.colorScheme.surface, width: 2),
                          ),
                          child: Icon(Icons.photo_camera_outlined, size: 14, color: theme.colorScheme.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleLarge),
                    if (email != null) ...[
                      const SizedBox(height: 2),
                      Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit Profile',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push('/profile-setup'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
          StatGrid(
            columns: 3,
            tiles: [
              StatTile(
                label: 'Age',
                value: switch (birthDateOf(profile)) {
                  final date? => '${ageOn(today, date)}',
                  null => '–',
                },
              ),
              StatTile(
                label: 'Height',
                value: switch (profile?.heightMm) {
                  final mm? => UnitConverter.formatBodyLength(mm, lengthUnit),
                  null => '–',
                },
              ),
              StatTile(label: 'Weight', value: weight(profile?.currentWeightGrams)),
              StatTile(label: 'Gender', value: profile?.gender.label ?? '–'),
              StatTile(label: 'Target Weight', value: weight(profile?.targetWeightGrams)),
              StatTile(label: 'Weekly Goal', value: '${profile?.weeklyWorkoutGoal ?? 4} days'),
            ],
          ),
        ],
      ),
    );
  }
}
