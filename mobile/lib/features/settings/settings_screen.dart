import 'package:app_updater/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/app_updater_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/features/auth/safe_logout_helper.dart';
import 'package:ironlog/features/profile/profile_picture.dart';
import 'package:ironlog/features/settings/backup_screen.dart';
import 'package:ironlog/features/settings/settings_category_screen.dart';

/// What a page of the settings is about.
enum SettingsCategory {
  account('Account & Profile', Icons.person_outline_rounded),
  workout('Workout Preferences', Icons.fitness_center_rounded),
  tracking('Exercise & Tracking', Icons.straighten_rounded),
  notifications('Notifications', Icons.notifications_none_rounded),
  appearance('Appearance & Themes', Icons.palette_outlined),
  sync('Data & Synchronization', Icons.cloud_outlined),
  about('About & Support', Icons.info_outline_rounded);

  const SettingsCategory(this.title, this.icon);

  final String title;
  final IconData icon;

  /// The page behind `/settings/category/<id>`, also for the pages there used to be.
  static SettingsCategory fromId(String id) => switch (id) {
    'app' => tracking,
    'privacy' => account,
    _ => values.firstWhere((category) => category.name == id, orElse: () => account),
  };
}

/// Opens [route], or [page] where there is no router.
void openSettingsPage(BuildContext context, String route, WidgetBuilder page) {
  if (GoRouter.maybeOf(context) case final router?) {
    router.push(route);
  } else {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: page));
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(userSettingsProvider).value;
    Widget row(SettingsCategory category, String subtitle, {Widget? leading, Widget? trailing}) => AppRow(
      icon: category.icon,
      leading: leading,
      title: category.title,
      subtitle: subtitle,
      trailing: trailing,
      showsChevron: true,
      onTap: () => openSettingsPage(
        context,
        '/settings/category/${category.name}',
        (_) => SettingsCategoryScreen(categoryId: category.name),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            Consumer(
              builder: (context, ref, _) {
                final session = ref.watch(authSessionProvider).value;
                final name = ref.watch(userProfileProvider.select((profile) => profile.value?.displayName));
                return AppGroup(
                  children: [
                    row(
                      SettingsCategory.account,
                      session?.email ?? 'Not signed in',
                      leading: ProfileAvatar(name: name ?? ''),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              title: 'Training',
              indent: 50,
              children: [
                row(SettingsCategory.workout, settings == null ? '' : _restText(settings)),
                row(
                  SettingsCategory.tracking,
                  settings == null
                      ? ''
                      : [
                          settings.weightUnit.label,
                          settings.distanceUnit.label,
                          settings.measurementUnit.label,
                          'week from ${settings.weekStartDay == 1 ? 'Monday' : 'Sunday'}',
                        ].join(' · '),
                ),
                row(SettingsCategory.notifications, settings == null ? '' : _alertText(settings)),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              title: 'App',
              indent: 50,
              children: [
                row(
                  SettingsCategory.appearance,
                  settings == null ? '' : '${settings.themeMode.label} · ${settings.themeVariant.label}',
                ),
                Consumer(
                  builder: (context, ref, _) {
                    final status = ref.watch(syncStatusProvider).value ?? const SyncStatusSnapshot();
                    return row(SettingsCategory.sync, syncText(status));
                  },
                ),
                AppRow(
                  icon: Icons.save_alt_rounded,
                  title: 'Backup & Export',
                  subtitle: 'A file with everything, or tables',
                  onTap: () => openSettingsPage(context, '/settings/backup', (_) => const BackupScreen()),
                ),
                Consumer(
                  builder: (context, ref, _) => InstalledVersion(
                    ref.watch(appUpdaterProvider),
                    builder: (context, version) => row(SettingsCategory.about, 'Version $version · App updates'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppGroup(children: [SignInOrOutRow()]),
          ],
        ),
      ),
    );
  }

  static String _restText(UserSettingsEntity settings) =>
      settings.restTimerEnabled ? 'Rest timer on · ${settings.restTimerMode.label}' : 'Rest timer off';

  static String _alertText(UserSettingsEntity settings) {
    final ways = [
      if (settings.timerSoundEnabled) 'Sound',
      if (settings.hapticFeedback) 'vibration',
      if (settings.restCompletionNotification) 'lock screen',
    ];
    if (ways.isEmpty) return 'Off';
    final text = ways.join(', ');
    return text[0].toUpperCase() + text.substring(1);
  }
}

/// Whether everything is in the cloud, in a few words.
String syncText(SyncStatusSnapshot status) {
  final waiting = status.totalPendingOrFailed;
  final waitingText = waiting == 1 ? '1 change waiting' : '$waiting changes waiting';
  return switch (status.visualState) {
    CloudSyncVisualState.syncing => 'Syncing',
    _ when !status.isAuthenticated => 'Saved on this phone',
    CloudSyncVisualState.waitingForConnection => 'Offline · $waitingText',
    CloudSyncVisualState.syncFailed => waiting == 0 ? 'The last sync failed' : 'Sync failed · $waitingText',
    CloudSyncVisualState.savedLocally when status.restorePending => 'Your cloud data is still loading',
    CloudSyncVisualState.savedLocally => waiting == 0 ? 'Not synced yet' : waitingText,
    CloudSyncVisualState.synced => 'Everything is synced',
  };
}

/// The way into an account, or out of it.
class SignInOrOutRow extends ConsumerWidget {
  const SignInOrOutRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSignedIn = ref.watch(authSessionProvider).value != null;
    final color = isSignedIn ? Theme.of(context).colorScheme.error : null;
    return AppRow(
      icon: isSignedIn ? Icons.logout_rounded : Icons.login_rounded,
      iconColor: color,
      titleColor: color,
      title: isSignedIn ? 'Log Out Safely' : 'Sign In / Create Account',
      subtitle: isSignedIn
          ? 'Uploads what is not in the cloud yet first'
          : 'Keeps your data in the cloud and on other phones',
      onTap: () => isSignedIn ? performSafeSignOutFlow(context, ref) : context.go('/login'),
    );
  }
}
