import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/onboarding/profile_setup_screen.dart';
import 'package:ironlog/features/settings/settings_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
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
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
        children: [
          const _AboutYou(),
          const SizedBox(height: AppSpacing.lg),
          AppGroup(
            title: 'Body',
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
                subtitle: 'Calories, protein, carbs and fat of your day',
                onTap: () => context.push('/nutrition'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppGroup(
            title: 'Training',
            indent: 50,
            children: [
              AppRow(
                icon: Icons.menu_book_outlined,
                title: 'Exercise Library',
                subtitle: 'How to do every exercise, and your own ones',
                onTap: () => context.push('/exercises'),
              ),
              AppRow(
                icon: Icons.local_fire_department_outlined,
                title: 'Warm-Up Calculator',
                subtitle: 'Light sets up to your working weight',
                onTap: () => context.push('/utilities/warmup'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppSectionHeader(
            title: 'Gym Calendar',
            actionLabel: 'Full View',
            onAction: () => openGymCalendarPage(context),
          ),
          const SizedBox(height: AppSpacing.xs),
          const GymAttendanceCalendarSection(),
          const SizedBox(height: AppSpacing.lg),
          AppGroup(
            children: [
              AppRow(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Units, timers, theme, cloud sync and backup',
                onTap: () => context.push('/settings'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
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
        (settings) => (
          settings.value?.weightUnit ?? WeightUnit.kg,
          settings.value?.measurementUnit ?? BodyMeasurementUnit.cm,
        ),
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
              NameAvatar(name: name, radius: 26),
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
              StatTile(label: 'Weight', value: weight(profile?.currentWeightGrams)),
              StatTile(label: 'Target', value: weight(profile?.targetWeightGrams)),
              StatTile(
                label: 'Height',
                value: switch (profile?.heightMm) {
                  final mm? => UnitConverter.formatBodyLength(mm, lengthUnit),
                  null => '–',
                },
              ),
              StatTile(label: 'Weekly Goal', value: '${profile?.weeklyWorkoutGoal ?? 4} days'),
              StatTile(
                label: 'Age',
                value: switch (birthDateOf(profile)) {
                  final date? => '${ageOn(today, date)}',
                  null => '–',
                },
              ),
              StatTile(label: 'Gender', value: profile?.gender.label ?? '–'),
            ],
          ),
        ],
      ),
    );
  }
}
