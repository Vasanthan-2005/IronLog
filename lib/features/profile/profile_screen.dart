import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Tools'),
        actions: [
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
                        Text(
                          'Goal: ${profile?.weeklyWorkoutGoal ?? 4} workouts/week',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined),
                ],
              ),
            ),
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
            const AppSectionHeader(title: 'Training Utilities'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.calculate_outlined),
                    title: const Text('Plate Calculator'),
                    subtitle: const Text('Barbell loading per side'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/utilities/plates'),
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
                    subtitle: const Text('156+ built-in & custom exercises'),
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
