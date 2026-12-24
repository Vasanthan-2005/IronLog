import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/auth/safe_logout_helper.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';
import 'package:ironlog/features/settings/sync_queue_inspector_sheet.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum SettingsCategory {
  account(
    id: 'account',
    title: 'Account & Profile',
    subtitle: 'Identity, profile details & safe sign out',
    icon: Icons.person_outline_rounded,
  ),
  appearance(
    id: 'appearance',
    title: 'Appearance & Themes',
    subtitle: 'Brightness mode & 2-color theme',
    icon: Icons.palette_outlined,
  ),
  workout(
    id: 'workout',
    title: 'Workout Preferences',
    subtitle: 'Rest timer mode, superset flow & wake lock',
    icon: Icons.fitness_center_rounded,
  ),
  tracking(
    id: 'tracking',
    title: 'Exercise & Tracking',
    subtitle: 'Units, PR rules, previous weights & nutrition goals',
    icon: Icons.straighten_rounded,
  ),
  notifications(
    id: 'notifications',
    title: 'Notifications',
    subtitle: 'Timer sound, vibration pattern & lock-screen alerts',
    icon: Icons.notifications_none_rounded,
  ),
  sync(
    id: 'sync',
    title: 'Data & Synchronization',
    subtitle: 'Offline SQLite storage, event sync, backup & reset',
    icon: Icons.cloud_sync_outlined,
  ),
  privacy(
    id: 'privacy',
    title: 'Privacy & Security',
    subtitle: 'Password reset, account isolation & local protection',
    icon: Icons.shield_outlined,
  ),
  app(
    id: 'app',
    title: 'Application Preferences',
    subtitle: 'Calendar week start & backend endpoint config',
    icon: Icons.tune_rounded,
  ),
  about(
    id: 'about',
    title: 'About & Support',
    subtitle: 'App version & 3D anatomy open licenses',
    icon: Icons.info_outline_rounded,
  );

  const SettingsCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;

  static SettingsCategory fromId(String id) {
    return SettingsCategory.values.firstWhere(
      (c) => c.id == id,
      orElse: () => SettingsCategory.account,
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  void _openCategory(BuildContext context, SettingsCategory category) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/settings/category/${category.id}');
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsCategoryScreen(categoryId: category.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authSession = ref.watch(authSessionProvider).asData?.value;
    final syncStatus =
        ref.watch(syncStatusProvider).asData?.value ?? const SyncStatusSnapshot();
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    String dynamicHint(SettingsCategory cat) {
      return switch (cat) {
        SettingsCategory.account =>
          authSession != null ? authSession.email : cat.subtitle,
        SettingsCategory.appearance =>
          settings != null
              ? '${settings.themeMode.label} · ${settings.themeVariant.label}'
              : cat.subtitle,
        SettingsCategory.workout =>
          settings != null
              ? '${settings.restTimerEnabled ? 'Rest On' : 'Rest Off'} · ${settings.restTimerMode.label}'
              : cat.subtitle,
        SettingsCategory.tracking =>
          settings != null
              ? '${settings.weightUnit.label.toUpperCase()} · ${settings.measurementUnit.label.toUpperCase()}'
              : cat.subtitle,
        SettingsCategory.notifications =>
          settings != null && settings.timerSoundEnabled
              ? 'Sound & alerts enabled'
              : cat.subtitle,
        SettingsCategory.sync =>
          '${syncStatus.visualState.label} · ${syncStatus.totalPendingOrFailed} pending',
        SettingsCategory.privacy => cat.subtitle,
        SettingsCategory.app =>
          settings != null
              ? 'Week starts ${settings.weekStartDay == 7 ? 'Sunday' : 'Monday'}'
              : cat.subtitle,
        SettingsCategory.about => 'IRONLOG v1.0.0',
      };
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: SettingsCategory.values.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
          itemBuilder: (context, index) {
            if (index == SettingsCategory.values.length) {
              final isSignedIn = authSession != null;
              final accentColor = isSignedIn ? scheme.error : scheme.primary;
              return AppCard(
                onTap: () async {
                  if (isSignedIn) {
                    await performSafeSignOutFlow(context, ref);
                  } else if (context.mounted) {
                    context.go('/login');
                  }
                },
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        isSignedIn
                            ? Icons.logout_rounded
                            : Icons.login_rounded,
                        color: accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSignedIn
                                ? 'Log Out Safely'
                                : 'Sign In / Create Account',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: isSignedIn ? scheme.error : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSignedIn
                                ? 'Upload pending workout & nutrition changes before signing out'
                                : 'Sign in with your IronLog account for cloud backup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isSignedIn
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              );
            }
            final cat = SettingsCategory.values[index];
            return AppCard(
              onTap: () => _openCategory(context, cat),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(cat.icon, color: scheme.primary, size: 20),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cat.title, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          dynamicHint(cat),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (cat == SettingsCategory.sync &&
                      syncStatus.totalPendingOrFailed > 0) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => showSyncQueueInspectorSheet(context),
                      child: Container(
                        margin: const EdgeInsets.only(right: AppSpacing.xs),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (syncStatus.failedCount > 0
                                  ? scheme.error
                                  : Colors.amber.shade700)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          '${syncStatus.totalPendingOrFailed} pending',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: syncStatus.failedCount > 0
                                ? scheme.error
                                : Colors.amber.shade600,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class SettingsCategoryScreen extends ConsumerStatefulWidget {
  const SettingsCategoryScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  ConsumerState<SettingsCategoryScreen> createState() =>
      _SettingsCategoryScreenState();
}

class _SettingsCategoryScreenState
    extends ConsumerState<SettingsCategoryScreen> with WidgetsBindingObserver {
  bool? _exactAlarmsAllowed;
  bool? _notificationsAllowed;

  SettingsCategory get _category => SettingsCategory.fromId(widget.categoryId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _refreshPermissions() async {
    final feedback = ref.read(feedbackServiceProvider);
    final exact = await feedback.canScheduleExactAlarms();
    final notif = await feedback.areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _exactAlarmsAllowed = exact;
      _notificationsAllowed = notif;
    });
  }

  Future<void> _update(
    UserSettingsEntity current,
    UserSettingsEntity Function(UserSettingsEntity) mutate,
  ) async {
    final updated = mutate(
      current,
    ).copyWith(updatedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch);
    await ref.read(settingsRepositoryProvider).saveSettings(updated);
  }

  Future<void> _confirmAndClearAllData() async {
    final confirm = await AppDialog.confirm(
      context: context,
      title: 'Clear All Local Data?',
      message:
          'This erases your history, routines, measurements, nutrition, photos and custom exercises from this phone, including changes that are not synced yet. Your cloud copy is kept and comes back the next time you sign in.',
      confirmLabel: 'Clear Everything',
      destructive: true,
    );
    if (!confirm) return;
    await ref.read(backupRepositoryProvider).clearAllData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All local training data cleared.')),
    );
  }

  Future<void> _showAnatomyLicenseDialog() async {
    var noticeText =
        'Z-Anatomy & BodyParts3D (The Database Center for Life Science) under CC BY-SA 4.0.';
    try {
      noticeText = [
        await rootBundle.loadString('assets/anatomy/NOTICE.txt'),
        await rootBundle.loadString('assets/exercise3d/NOTICE.txt'),
      ].join('\n\n');
    } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('3D Model Licenses'),
        content: SingleChildScrollView(
          child: Text(noticeText, style: Theme.of(ctx).textTheme.bodySmall),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _navigateOrPush(BuildContext context, String route, Widget fallback) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(route);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => fallback),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(userSettingsProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final authSession = ref.watch(authSessionProvider).asData?.value;
    final syncStatus =
        ref.watch(syncStatusProvider).asData?.value ?? const SyncStatusSnapshot();
    final targets = ref.watch(nutritionTargetsProvider).asData?.value;

    return Scaffold(
      appBar: AppBar(title: Text(_category.title)),
      body: SafeArea(
        child: settingsAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: e.toString()),
          data: (s) => ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: _buildCategoryChildren(
              context: context,
              settings: s,
              profile: profile,
              authSession: authSession,
              syncStatus: syncStatus,
              targets: targets,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildCategoryChildren({
    required BuildContext context,
    required UserSettingsEntity settings,
    required UserProfileEntity? profile,
    required AuthSessionEntity? authSession,
    required SyncStatusSnapshot syncStatus,
    required NutritionTargetsEntity? targets,
  }) {
    final theme = Theme.of(context);
    final feedback = ref.read(feedbackServiceProvider);
    final syncService = ref.read(cloudAuthSyncServiceProvider);

    switch (_category) {
      case SettingsCategory.account:
        final signedInDate = authSession != null
            ? DateFormat.yMMMd().format(
                DateTime.fromMillisecondsSinceEpoch(
                  authSession.signedInAtMs,
                  isUtc: true,
                ).toLocal(),
              )
            : null;
        return [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.verified_user_rounded,
                        color: theme.colorScheme.primary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            authSession?.displayName ??
                                profile?.displayName ??
                                'Athlete',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            authSession?.email ?? 'Local Offline Workspace',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (authSession != null
                                ? AppColors.success
                                : AppColors.warning)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        authSession != null ? 'Active' : 'Offline',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: authSession != null
                              ? AppColors.success
                              : AppColors.warning,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(height: 1),
                const SizedBox(height: AppSpacing.xs),
                _InlineDetailRow(
                  label: 'Email',
                  value: authSession?.email ?? 'Not connected',
                ),
                _InlineDetailRow(
                  label: 'Account ID',
                  value: authSession?.userId ?? 'Local only',
                ),
                _InlineDetailRow(
                  label: 'Role',
                  value: (authSession?.role ?? 'athlete').toUpperCase(),
                ),
                if (signedInDate != null)
                  _InlineDetailRow(
                    label: 'Signed In',
                    value: signedInDate,
                  ),
                _InlineDetailRow(
                  label: 'Last Cloud Sync',
                  value: syncStatus.lastSuccessfulSyncMs != null
                      ? DateFormat('MMM d, jm').format(
                          DateTime.fromMillisecondsSinceEpoch(
                            syncStatus.lastSuccessfulSyncMs!,
                            isUtc: true,
                          ).toLocal(),
                        )
                      : 'Pending initial sync',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile Snapshot (Used for 3D Anatomy & Load)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                _InlineDetailRow(
                  label: 'Gender / Anatomy Model',
                  value: profile?.gender.label ?? 'Male',
                ),
                _InlineDetailRow(
                  label: 'Height',
                  value: profile?.heightMm != null
                      ? UnitConverter.formatBodyLength(
                          profile!.heightMm!,
                          settings.measurementUnit,
                        )
                      : 'Not set',
                ),
                _InlineDetailRow(
                  label: 'Current Weight',
                  value: profile?.currentWeightGrams != null
                      ? UnitConverter.formatWeight(
                          profile!.currentWeightGrams!,
                          settings.weightUnit,
                        )
                      : 'Not set',
                ),
                _InlineDetailRow(
                  label: 'Target Weight',
                  value: profile?.targetWeightGrams != null
                      ? UnitConverter.formatWeight(
                          profile!.targetWeightGrams!,
                          settings.weightUnit,
                        )
                      : 'Not set',
                ),
                _InlineDetailRow(
                  label: 'Weekly Workout Goal',
                  value: '${profile?.weeklyWorkoutGoal ?? 4} sessions / week',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Edit Athlete Profile',
                  icon: Icons.edit_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.push('/profile-setup'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: ListTile(
              leading: Icon(
                authSession != null
                    ? Icons.logout_rounded
                    : Icons.login_rounded,
                color: authSession != null
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
              title: Text(
                authSession != null
                    ? 'Log Out Safely'
                    : 'Sign In / Create Account',
                style: TextStyle(
                  color: authSession != null
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                authSession != null
                    ? 'Synchronizes pending records before signing out'
                    : 'Authentication is required to access cloud sync',
              ),
              onTap: () async {
                if (authSession != null) {
                  await performSafeSignOutFlow(context, ref);
                } else if (context.mounted) {
                  context.go('/login');
                }
              },
            ),
          ),
        ];

      case SettingsCategory.appearance:
        return [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  title: const Text('Theme Brightness'),
                  trailing: DropdownButton<AppThemePreference>(
                    value: settings.themeMode,
                    items: AppThemePreference.values
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _update(settings, (x) => x.copyWith(themeMode: v));
                      }
                    },
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('2-Color Theme Style', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: AppThemeVariant.values.map((v) {
                          final pal = ThemeVariantPalette.of(v);
                          final isDark = theme.brightness == Brightness.dark;
                          final swatchBg =
                              isDark ? pal.darkSurface : AppColors.lightSurface;
                          final swatchAccent =
                              isDark ? pal.darkAccent : pal.lightAccent;
                          final selected = settings.themeVariant == v;
                          return InkWell(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            onTap: () => _update(
                              settings,
                              (x) => x.copyWith(themeVariant: v),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? swatchAccent.withValues(alpha: 0.16)
                                    : theme.colorScheme.surface,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                                border: Border.all(
                                  color: selected
                                      ? swatchAccent
                                      : theme.colorScheme.outline,
                                  width: selected ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: swatchBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: theme.colorScheme.outline,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: swatchAccent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      v.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.accessibility_new_rounded),
                  title: const Text('3D Anatomy Rig'),
                  subtitle: Text(
                    'Automatically matches your profile gender (${profile?.gender.label ?? 'Male'})',
                  ),
                ),
              ],
            ),
          ),
        ];

      case SettingsCategory.workout:
        return [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  title: const Text('Rest Timer'),
                  subtitle: const Text(
                    'Automatically start countdown between sets and exercises',
                  ),
                  value: settings.restTimerEnabled,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(restTimerEnabled: v),
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rest Timer Mode', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        settings.restTimerMode == RestTimerMode.auto
                            ? 'Auto (Recommended): assigns adaptive recovery from load and exercise demand.'
                            : 'Manual: uses your custom set and transition durations below.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<RestTimerMode>(
                          segments: const [
                            ButtonSegment(
                              value: RestTimerMode.auto,
                              icon: Icon(Icons.auto_awesome, size: 16),
                              label: Text('Auto'),
                            ),
                            ButtonSegment(
                              value: RestTimerMode.manual,
                              icon: Icon(Icons.tune_rounded, size: 16),
                              label: Text('Manual'),
                            ),
                          ],
                          selected: {settings.restTimerMode},
                          onSelectionChanged: (sel) => _update(
                            settings,
                            (x) => x.copyWith(restTimerMode: sel.first),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (settings.restTimerMode == RestTimerMode.manual) ...[
                  const Divider(),
                  ListTile(
                    title: const Text('Manual Set Rest Duration'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${settings.defaultRestSeconds} seconds',
                          style: theme.textTheme.bodySmall,
                        ),
                        Slider(
                          value: settings.defaultRestSeconds
                              .toDouble()
                              .clamp(30, 300),
                          min: 30,
                          max: 300,
                          divisions: 18,
                          label: '${settings.defaultRestSeconds}s',
                          onChanged: (v) => _update(
                            settings,
                            (x) => x.copyWith(defaultRestSeconds: v.round()),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text('Between-Exercises Rest'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${settings.betweenExercisesRestSeconds}s between exercises',
                          style: theme.textTheme.bodySmall,
                        ),
                        Slider(
                          value: settings.betweenExercisesRestSeconds
                              .toDouble()
                              .clamp(30, 300),
                          min: 30,
                          max: 300,
                          divisions: 18,
                          label: '${settings.betweenExercisesRestSeconds}s',
                          onChanged: (v) => _update(
                            settings,
                            (x) => x.copyWith(
                              betweenExercisesRestSeconds: v.round(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Divider(),
                SwitchListTile(
                  title: const Text('Smart Superset Scrolling'),
                  subtitle: const Text(
                    'Advance highlight automatically across superset exercises',
                  ),
                  value: settings.smartSupersetScrolling,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(smartSupersetScrolling: v),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Keep Screen Awake'),
                  subtitle: const Text(
                    'Prevents lock screen during an active workout',
                  ),
                  value: settings.keepScreenAwake,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(keepScreenAwake: v),
                  ),
                ),
              ],
            ),
          ),
        ];

      case SettingsCategory.tracking:
        return [
          AppCard(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Weight Unit'),
                  trailing: SegmentedButton<WeightUnit>(
                    segments: WeightUnit.values
                        .map((u) => ButtonSegment(value: u, label: Text(u.label)))
                        .toList(),
                    selected: {settings.weightUnit},
                    onSelectionChanged: (sel) => _update(
                      settings,
                      (x) => x.copyWith(weightUnit: sel.first),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('Measurement Unit'),
                  trailing: SegmentedButton<BodyMeasurementUnit>(
                    segments: BodyMeasurementUnit.values
                        .map((u) => ButtonSegment(value: u, label: Text(u.label)))
                        .toList(),
                    selected: {settings.measurementUnit},
                    onSelectionChanged: (sel) => _update(
                      settings,
                      (x) => x.copyWith(measurementUnit: sel.first),
                    ),
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('Distance Unit'),
                  trailing: SegmentedButton<DistanceUnit>(
                    segments: DistanceUnit.values
                        .map((u) => ButtonSegment(value: u, label: Text(u.label)))
                        .toList(),
                    selected: {settings.distanceUnit},
                    onSelectionChanged: (sel) => _update(
                      settings,
                      (x) => x.copyWith(distanceUnit: sel.first),
                    ),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Include Warmups in PRs'),
                  value: settings.includeWarmupsInPr,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(includeWarmupsInPr: v),
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('Previous Values Reference'),
                  subtitle: Text(settings.previousValueMode.label),
                  trailing: DropdownButton<PreviousValueMode>(
                    value: settings.previousValueMode,
                    items: PreviousValueMode.values
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(
                              m == PreviousValueMode.allRoutines
                                  ? 'All Workouts'
                                  : 'Same Routine',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _update(
                          settings,
                          (x) => x.copyWith(previousValueMode: v),
                        );
                      }
                    },
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.local_fire_department_outlined),
                  title: const Text('Daily Calorie & Macro Targets'),
                  subtitle: Text(
                    targets == null
                        ? 'Loading targets...'
                        : '${targets.caloriesKcal} kcal · P ${targets.proteinGrams.round()}g · C ${targets.carbsGrams.round()}g · F ${targets.fatGrams.round()}g',
                  ),
                  trailing: const Icon(Icons.tune_rounded),
                  onTap: targets == null
                      ? null
                      : () => showNutritionTargetsSheet(
                            context,
                            currentTargets: targets,
                          ),
                ),
              ],
            ),
          ),
        ];

      case SettingsCategory.notifications:
        return [
          AppCard(
            child: Column(
              children: [
                if (_exactAlarmsAllowed == false ||
                    _notificationsAllowed == false) ...[
                  Container(
                    margin: const EdgeInsets.all(AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.warning),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Background & Lock-Screen Alert Setup',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Grant exact alarms and notifications so IRONLOG alerts work reliably even when locked.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (_exactAlarmsAllowed == false)
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    feedback.requestExactAlarmPermission(),
                                icon: const Icon(Icons.alarm_on_rounded, size: 16),
                                label: const Text('Grant Exact Alarms'),
                              ),
                            if (_notificationsAllowed == false)
                              FilledButton.tonalIcon(
                                onPressed: () async {
                                  await feedback.requestNotificationPermission();
                                  await _refreshPermissions();
                                },
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 16,
                                ),
                                label: const Text('Enable Notifications'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                ],
                SwitchListTile(
                  title: const Text('Rest Completion Sound'),
                  value: settings.timerSoundEnabled,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(timerSoundEnabled: v),
                  ),
                ),
                if (settings.timerSoundEnabled) ...[
                  ListTile(
                    title: const Text('Alert Sound Effect'),
                    trailing: DropdownButton<String>(
                      value: const ['cling', 'bell', 'chime']
                              .contains(settings.timerSoundKey)
                          ? settings.timerSoundKey
                          : 'cling',
                      items: const [
                        DropdownMenuItem(
                          value: 'cling',
                          child: Text('Metallic Cling'),
                        ),
                        DropdownMenuItem(value: 'bell', child: Text('Gym Bell')),
                        DropdownMenuItem(
                          value: 'chime',
                          child: Text('Soft Chime'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          _update(
                            settings,
                            (x) => x.copyWith(timerSoundKey: v),
                          );
                        }
                      },
                    ),
                  ),
                  ListTile(
                    title: Text('Alert Volume (${settings.timerVolume}%)'),
                    subtitle: Slider(
                      value: settings.timerVolume.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 10,
                      label: '${settings.timerVolume}%',
                      onChanged: (v) => _update(
                        settings,
                        (x) => x.copyWith(timerVolume: v.round()),
                      ),
                    ),
                  ),
                ],
                const Divider(),
                SwitchListTile(
                  title: const Text('Rest Completion Vibration'),
                  value: settings.hapticFeedback,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(hapticFeedback: v),
                  ),
                ),
                if (settings.hapticFeedback)
                  ListTile(
                    title: const Text('Vibration Pattern'),
                    trailing: DropdownButton<RestVibrationPattern>(
                      value: settings.vibrationPattern,
                      items: RestVibrationPattern.values
                          .map(
                            (vp) => DropdownMenuItem(
                              value: vp,
                              child: Text(vp.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          _update(
                            settings,
                            (x) => x.copyWith(vibrationPattern: v),
                          );
                        }
                      },
                    ),
                  ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Lock-Screen Notification'),
                  value: settings.restCompletionNotification,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(restCompletionNotification: v),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Personal Record Notifications'),
                  value: settings.prNotifications,
                  onChanged: (v) => _update(
                    settings,
                    (x) => x.copyWith(prNotifications: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.music_note_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PR & Achievement Sound Studio',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Choose the motivational anthem played when you set a new Personal Record.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mute PR & Achievement Sounds'),
                    subtitle: Text(
                      settings.prSoundEnabled
                          ? 'Active (${settings.prSoundVolume}% volume)'
                          : 'Muted — haptic feedback only',
                    ),
                    value: !settings.prSoundEnabled,
                    onChanged: (mute) => _update(
                      settings,
                      (x) => x.copyWith(prSoundEnabled: !mute),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.35,
                    ),
                    itemCount: WorkoutFeedbackService.prSoundOptions.length,
                    itemBuilder: (context, index) {
                      final opt = WorkoutFeedbackService.prSoundOptions[index];
                      final selected = settings.prSoundKey == opt.key;
                      final icon = switch (opt.key) {
                        'victory' => Icons.emoji_events_rounded,
                        'power_up' => Icons.bolt_rounded,
                        'beast_mode' => Icons.local_fire_department_rounded,
                        _ => Icons.workspace_premium_rounded,
                      };
                      return InkWell(
                        key: ValueKey('pr-sound-card-${opt.key}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _update(
                          settings,
                          (x) => x.copyWith(prSoundKey: opt.key),
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant,
                              width: selected ? 1.8 : 1,
                            ),
                            color: selected
                                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.25)
                                : theme.colorScheme.surfaceContainerLow,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(
                                    icon,
                                    size: 20,
                                    color: selected
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  IconButton(
                                    key: ValueKey('pr-sound-preview-${opt.key}'),
                                    tooltip: 'Preview ${opt.title}',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 30,
                                      minHeight: 30,
                                    ),
                                    onPressed: () {
                                      unawaited(
                                        feedback.previewPrSound(
                                          soundKey: opt.key,
                                          volumePercent: settings.prSoundVolume,
                                        ),
                                      );
                                    },
                                    icon: Icon(
                                      Icons.play_circle_filled_rounded,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    opt.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    opt.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('PR Sound Volume (${settings.prSoundVolume}%)'),
                    subtitle: Slider(
                      value: settings.prSoundVolume.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 10,
                      label: '${settings.prSoundVolume}%',
                      onChanged: settings.prSoundEnabled
                          ? (v) => _update(
                              settings,
                              (x) => x.copyWith(prSoundVolume: v.round()),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ];

      case SettingsCategory.sync:
        return [
          AppCard(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.storage_rounded),
                  title: Text('Offline Storage'),
                  subtitle: Text('Active · Local SQLite database (offline-first)'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Cloud Sync Status'),
                  subtitle: Text(
                    '${syncStatus.visualState.label} · ${syncStatus.totalPendingOrFailed} pending · Tap to inspect details'
                    '${syncStatus.lastSyncError != null ? '\n${syncStatus.lastSyncError}' : ''}',
                  ),
                  trailing: syncStatus.totalPendingOrFailed > 0
                      ? Chip(
                          label: Text(
                            '${syncStatus.totalPendingOrFailed} pending',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSyncQueueInspectorSheet(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Last Successful Sync'),
                  subtitle: Text(
                    syncStatus.lastSuccessfulSyncMs == null
                        ? 'Never synced to cloud'
                        : DateFormat.yMMMd().add_jm().format(
                            DateTime.fromMillisecondsSinceEpoch(
                              syncStatus.lastSuccessfulSyncMs!,
                              isUtc: true,
                            ).toLocal(),
                          ),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Automatic Event-Driven Cloud Sync'),
                  subtitle: const Text(
                    'Automatically queues and pushes workouts, nutrition & edits whenever connected',
                  ),
                  value: authSession != null && syncStatus.autoSyncEnabled,
                  onChanged: authSession == null
                      ? null
                      : (v) => syncService.setAutoSyncEnabled(v),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: syncStatus.isSyncing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  title: Text(syncStatus.isSyncing ? 'Syncing...' : 'Sync Now'),
                  subtitle: const Text(
                    'Push pending workouts, sets, nutrition & measurements',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: syncStatus.isSyncing
                      ? null
                      : () async {
                          final res = await syncService.syncNow();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.message)),
                          );
                        },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Backup & CSV Export'),
                  subtitle: const Text('JSON snapshots & spreadsheet CSV exports'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _navigateOrPush(
                    context,
                    '/settings/backup',
                    const BackupScreen(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Clear All Data',
            icon: Icons.delete_forever_outlined,
            variant: AppButtonVariant.danger,
            onPressed: _confirmAndClearAllData,
          ),
        ];

      case SettingsCategory.privacy:
        return [
          AppCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Account Protection'),
                  subtitle: Text(
                    authSession != null
                        ? 'Authenticated as ${authSession.email} · Multi-user local vault active'
                        : 'Authentication required before accessing application routes',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_outlined),
                  title: const Text('Reset Password (Admin Authorised)'),
                  subtitle: const Text(
                    'Verify administrator authorization on backend to update password',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/forgot-password'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.logout_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    'Sign Out & Protect Pending Data',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Attempts cloud upload first and never deletes local offline records',
                  ),
                  onTap: () => performSafeSignOutFlow(context, ref),
                ),
              ],
            ),
          ),
        ];

      case SettingsCategory.app:
        return [
          AppCard(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Week Starts On'),
                  subtitle: const Text(
                    'Controls weekly muscle activation reset & calendar week calculations',
                  ),
                  trailing: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 7, label: Text('Sun')),
                      ButtonSegment(value: 1, label: Text('Mon')),
                    ],
                    selected: {settings.weekStartDay == 1 ? 1 : 7},
                    onSelectionChanged: (sel) => _update(
                      settings,
                      (x) => x.copyWith(weekStartDay: sel.first),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Nutrition & Sync Server Endpoint'),
                  subtitle: const Text(
                    'Configure custom backend endpoint or test server connection',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: targets == null
                      ? null
                      : () => showNutritionTargetsSheet(
                            context,
                            currentTargets: targets,
                          ),
                ),
              ],
            ),
          ),
        ];

      case SettingsCategory.about:
        return [
          AppCard(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('App Information'),
                  subtitle: Text('IRONLOG · Version 1.0.0 · Offline-First Edition'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.attribution_outlined),
                  title: const Text('3D Model Attribution'),
                  subtitle: const Text('Z-Anatomy & BodyParts3D (CC BY-SA 4.0), MakeHuman (CC0)'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showAnatomyLicenseDialog,
                ),
              ],
            ),
          ),
        ];
    }
  }
}

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  Future<void> _exportAndShare({
    required String fileName,
    required Future<String> Function() generator,
  }) async {
    setState(() => _busy = true);
    try {
      final content = await generator();
      final tempDir = await getTemporaryDirectory();
      final file = File(p.join(tempDir.path, fileName));
      await file.writeAsString(content, encoding: utf8);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: fileName),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromJson() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final content = utf8.decode(bytes);
      if (content.trim().isEmpty || !mounted) return;

      final confirmed = await AppDialog.confirm(
        context: context,
        title: 'Overwrite Local Data?',
        message: 'Restoring this backup will replace all current routines, workouts, cardio and sports, measurements, and settings. This cannot be undone.',
        confirmLabel: 'Restore Backup',
        destructive: true,
      );
      if (!confirmed) return;

      setState(() => _busy = true);
      final result = await ref
          .read(backupRepositoryProvider)
          .importFullJsonBackup(content, confirmedOverwrite: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored v${result.backupVersion} backup (${result.importedRecords['workouts'] ?? 0} workouts, '
            '${result.importedRecords['activityLogs'] ?? 0} cardio and sports entries).',
          ),
        ),
      );
    } on AppFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Import failed: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearAllData() async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Clear All Data?',
      message: 'This erases your history, routines, measurements, nutrition, photos and custom exercises from this phone, including changes that are not synced yet. Your cloud copy is kept and comes back the next time you sign in.',
      confirmLabel: 'Clear Everything',
      destructive: true,
    );
    if (!confirmed) return;
    setState(() => _busy = true);
    try {
      await ref.read(backupRepositoryProvider).clearAllData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local training data cleared.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(backupRepositoryProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Export')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (_busy) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: AppSpacing.md),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Full JSON Backup (v1)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Exports all exercises, routines, workouts, sets, PRs, cardio and sports, measurements, settings, and photo metadata references.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Export JSON',
                          icon: Icons.upload_file,
                          onPressed: _busy
                              ? null
                              : () => _exportAndShare(
                                  fileName: 'ironlog_backup_v1.json',
                                  generator: repo.exportFullJsonBackup,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: 'Restore JSON',
                          icon: Icons.restore,
                          variant: AppButtonVariant.secondary,
                          onPressed: _busy ? null : _restoreFromJson,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'CSV Reports'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.table_chart_outlined),
                    title: const Text('Export Workouts CSV'),
                    trailing: const Icon(Icons.share_outlined),
                    onTap: _busy
                        ? null
                        : () => _exportAndShare(
                            fileName: 'ironlog_workouts.csv',
                            generator: repo.exportWorkoutsCsv,
                          ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.fitness_center),
                    title: const Text('Export Exercise History CSV'),
                    trailing: const Icon(Icons.share_outlined),
                    onTap: _busy
                        ? null
                        : () => _exportAndShare(
                            fileName: 'ironlog_exercise_history.csv',
                            generator: repo.exportExerciseHistoryCsv,
                          ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.directions_run_rounded),
                    title: const Text('Export Cardio & Sports CSV'),
                    trailing: const Icon(Icons.share_outlined),
                    onTap: _busy
                        ? null
                        : () => _exportAndShare(
                            fileName: 'ironlog_cardio_sports.csv',
                            generator: repo.exportActivitiesCsv,
                          ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.straighten),
                    title: const Text('Export Body Measurements CSV'),
                    trailing: const Icon(Icons.share_outlined),
                    onTap: _busy
                        ? null
                        : () => _exportAndShare(
                            fileName: 'ironlog_measurements.csv',
                            generator: repo.exportMeasurementsCsv,
                          ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.summarize_outlined),
                    title: const Text('Export Current Month Report CSV'),
                    trailing: const Icon(Icons.share_outlined),
                    onTap: _busy
                        ? null
                        : () => _exportAndShare(
                            fileName:
                                'ironlog_report_${now.year}_${now.month}.csv',
                            generator: () => repo.exportMonthlyReportCsv(
                              year: now.year,
                              month: now.month,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Danger Zone'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              borderColor: AppColors.danger.withValues(alpha: 0.45),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reset Local Database',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: AppColors.danger),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Deletes all logged workouts, cardio and sports, routines, PRs, measurements, progress photos, and custom exercises while keeping the built-in exercise catalog.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Clear All Data',
                    icon: Icons.delete_forever_outlined,
                    variant: AppButtonVariant.destructiveText,
                    onPressed: _busy ? null : _clearAllData,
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

class _InlineDetailRow extends StatelessWidget {
  const _InlineDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
