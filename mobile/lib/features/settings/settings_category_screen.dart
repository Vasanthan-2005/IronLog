import 'dart:async';

import 'package:app_updater/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/app_updater_provider.dart';
import 'package:ironlog/core/services/workout_feedback_service.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';
import 'package:ironlog/features/profile/profile_picture.dart';
import 'package:ironlog/features/settings/backup_screen.dart';
import 'package:ironlog/features/settings/settings_screen.dart';
import 'package:ironlog/features/settings/settings_widgets.dart';
import 'package:ironlog/features/settings/sync_queue_inspector_sheet.dart';

/// One page of the settings.
class SettingsCategoryScreen extends ConsumerWidget {
  const SettingsCategoryScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = SettingsCategory.fromId(categoryId);
    return Scaffold(
      appBar: AppBar(title: Text(category.title)),
      body: SafeArea(
        child: AsyncContent(
          value: ref.watch(userSettingsProvider),
          onRetry: () => ref.invalidate(userSettingsProvider),
          builder: (context, settings) => switch (category) {
            SettingsCategory.account => _AccountPage(settings),
            SettingsCategory.workout => _WorkoutPage(settings),
            SettingsCategory.tracking => _TrackingPage(settings),
            SettingsCategory.notifications => _NotificationsPage(settings),
            SettingsCategory.appearance => _AppearancePage(settings),
            SettingsCategory.sync => const _DataPage(),
            SettingsCategory.about => const _AboutPage(),
          },
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
    children: [
      for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpacing.lg), child],
    ],
  );
}

String _momentText(int ms) =>
    DateFormat('d MMM y, h:mm a').format(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal());

class _AccountPage extends ConsumerWidget {
  const _AccountPage(this.settings);

  final UserSettingsEntity settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(userProfileProvider).value;
    final session = ref.watch(authSessionProvider).value;
    final status = ref.watch(syncStatusProvider).value ?? const SyncStatusSnapshot();
    final name = profile?.displayName ?? session?.displayName ?? 'Athlete';
    String weight(int? grams) => grams == null ? 'Not set' : UnitConverter.formatWeight(grams, settings.weightUnit);

    return _Page(
      children: [
        AppCard(
          child: Row(
            children: [
              ProfileAvatar(name: name, radius: 26),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(session?.email ?? 'Your data is only on this phone', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        AppGroup(
          title: 'Profile',
          children: [
            AppRow(title: 'Gender', value: profile?.gender.label ?? 'Not set'),
            AppRow(
              title: 'Height',
              value: switch (profile?.heightMm) {
                final mm? => UnitConverter.formatBodyLength(mm, settings.measurementUnit),
                null => 'Not set',
              },
            ),
            AppRow(title: 'Current Weight', value: weight(profile?.currentWeightGrams)),
            AppRow(title: 'Target Weight', value: weight(profile?.targetWeightGrams)),
            AppRow(title: 'Weekly Goal', value: '${profile?.weeklyWorkoutGoal ?? 4} sessions'),
            AppRow(icon: Icons.edit_outlined, title: 'Edit Profile', onTap: () => context.push('/profile-setup')),
          ],
        ),
        AppGroup(
          title: 'Account',
          children: [
            if (session != null) ...[
              AppRow(title: 'Signed In Since', value: _momentText(session.signedInAtMs)),
              AppRow(
                title: 'Last Sync',
                value: switch (status.lastSuccessfulSyncMs) {
                  final ms? => _momentText(ms),
                  null => 'Not yet',
                },
              ),
              AppRow(title: 'Account ID', subtitle: session.userId),
            ],
            AppRow(
              icon: Icons.lock_reset_rounded,
              title: 'Reset Password',
              subtitle: 'An administrator confirms it',
              onTap: () => context.push('/forgot-password'),
            ),
            const SignInOrOutRow(),
          ],
        ),
      ],
    );
  }
}

class _WorkoutPage extends ConsumerWidget {
  const _WorkoutPage(this.settings);

  final UserSettingsEntity settings;

  static String _duration(int seconds) =>
      seconds % 60 == 0 ? '${seconds ~/ 60} min' : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} min';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isManual = settings.restTimerMode == RestTimerMode.manual;
    return _Page(
      children: [
        AppGroup(
          title: 'Rest Between Sets',
          children: [
            SwitchSetting(
              title: 'Rest Timer',
              subtitle: 'Starts by itself when you tick a set',
              value: settings.restTimerEnabled,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(restTimerEnabled: value)),
            ),
            if (settings.restTimerEnabled) ...[
              SegmentSetting(
                title: 'Rest Timer Mode',
                subtitle: isManual
                    ? 'The same times for every exercise.'
                    : 'Longer after heavy and demanding exercises, shorter after light ones.',
                options: [for (final mode in RestTimerMode.values) (mode, mode.label)],
                selected: settings.restTimerMode,
                onChanged: (value) => changeSettings(ref, (s) => s.copyWith(restTimerMode: value)),
              ),
              if (isManual) ...[
                SliderSetting(
                  title: 'Between Sets',
                  value: settings.defaultRestSeconds,
                  min: 30,
                  max: 300,
                  step: 15,
                  textOf: _duration,
                  onChanged: (value) => changeSettings(ref, (s) => s.copyWith(defaultRestSeconds: value)),
                ),
                SliderSetting(
                  title: 'Between Exercises',
                  value: settings.betweenExercisesRestSeconds,
                  min: 30,
                  max: 300,
                  step: 15,
                  textOf: _duration,
                  onChanged: (value) => changeSettings(ref, (s) => s.copyWith(betweenExercisesRestSeconds: value)),
                ),
              ],
            ],
          ],
        ),
        AppGroup(
          title: 'During a Workout',
          children: [
            SwitchSetting(
              title: 'Follow Supersets',
              subtitle: 'Moves on to the next exercise of a superset after each set',
              value: settings.smartSupersetScrolling,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(smartSupersetScrolling: value)),
            ),
            SwitchSetting(
              title: 'Keep Screen Awake',
              subtitle: 'The phone does not lock while you train',
              value: settings.keepScreenAwake,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(keepScreenAwake: value)),
            ),
          ],
        ),
      ],
    );
  }
}

class _TrackingPage extends ConsumerWidget {
  const _TrackingPage(this.settings);

  final UserSettingsEntity settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targets = ref.watch(nutritionTargetsProvider).value;
    return _Page(
      children: [
        AppGroup(
          title: 'Units & Week',
          children: [
            SegmentSetting(
              title: 'Weight',
              options: [for (final unit in WeightUnit.values) (unit, unit.label)],
              optionWidth: 56,
              selected: settings.weightUnit,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(weightUnit: value)),
            ),
            SegmentSetting(
              title: 'Distance',
              options: [for (final unit in DistanceUnit.values) (unit, unit.label)],
              optionWidth: 56,
              selected: settings.distanceUnit,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(distanceUnit: value)),
            ),
            SegmentSetting(
              title: 'Body Measurements',
              options: [for (final unit in BodyMeasurementUnit.values) (unit, unit.label)],
              optionWidth: 56,
              selected: settings.measurementUnit,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(measurementUnit: value)),
            ),
            SegmentSetting(
              title: 'Week Starts On',
              options: const [(7, 'Sunday'), (1, 'Monday')],
              optionWidth: 84,
              selected: settings.weekStartDay == 1 ? 1 : 7,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(weekStartDay: value)),
            ),
          ],
        ),
        AppGroup(
          title: 'Records & Last Time',
          children: [
            SwitchSetting(
              title: 'Count Warm-Up Sets in Records',
              value: settings.includeWarmupsInPr,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(includeWarmupsInPr: value)),
            ),
            SegmentSetting(
              title: 'Previous Values',
              subtitle: 'What a set is compared with during a workout',
              options: const [
                (PreviousValueMode.allRoutines, 'Any workout'),
                (PreviousValueMode.currentRoutine, 'Same routine'),
              ],
              selected: settings.previousValueMode,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(previousValueMode: value)),
            ),
          ],
        ),
        AppGroup(
          title: 'Nutrition',
          children: [
            AppRow(
              icon: Icons.local_fire_department_outlined,
              title: 'Daily Targets & Photo Server',
              subtitle: targets == null
                  ? null
                  : '${targets.caloriesKcal} kcal · ${targets.proteinGrams.round()} g protein · '
                        '${targets.carbsGrams.round()} g carbs · ${targets.fatGrams.round()} g fat',
              onTap: targets == null ? null : () => showNutritionTargetsSheet(context, currentTargets: targets),
            ),
          ],
        ),
      ],
    );
  }
}

class _NotificationsPage extends ConsumerStatefulWidget {
  const _NotificationsPage(this.settings);

  final UserSettingsEntity settings;

  @override
  ConsumerState<_NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<_NotificationsPage> with WidgetsBindingObserver {
  bool _canAlarm = true;
  bool _canNotify = true;

  WorkoutFeedbackService get _feedback => ref.read(feedbackServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the settings of the phone.
    if (state == AppLifecycleState.resumed) unawaited(_checkPermissions());
  }

  Future<void> _checkPermissions() async {
    final feedback = _feedback;
    final canAlarm = await feedback.canScheduleExactAlarms();
    final canNotify = await feedback.areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _canAlarm = canAlarm;
      _canNotify = canNotify;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    const sounds = [('cling', 'Cling'), ('bell', 'Gym Bell'), ('chime', 'Chime')];
    return _Page(
      children: [
        if (!_canAlarm || !_canNotify) _permissions(context),
        AppGroup(
          title: 'When a Rest Is Over',
          children: [
            SwitchSetting(
              title: 'Sound',
              value: settings.timerSoundEnabled,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(timerSoundEnabled: value)),
            ),
            if (settings.timerSoundEnabled) ...[
              SegmentSetting(
                title: 'Which Sound',
                options: sounds,
                selected: sounds.any((sound) => sound.$1 == settings.timerSoundKey)
                    ? settings.timerSoundKey
                    : sounds.first.$1,
                onChanged: (value) {
                  unawaited(_feedback.testRestSound(soundKey: value, volumePercent: settings.timerVolume));
                  unawaited(changeSettings(ref, (s) => s.copyWith(timerSoundKey: value)));
                },
              ),
              SliderSetting(
                title: 'Volume',
                value: settings.timerVolume,
                min: 0,
                max: 100,
                step: 10,
                textOf: (value) => '$value%',
                onChanged: (value) {
                  unawaited(_feedback.testRestSound(soundKey: settings.timerSoundKey, volumePercent: value));
                  unawaited(changeSettings(ref, (s) => s.copyWith(timerVolume: value)));
                },
              ),
            ],
            SwitchSetting(
              title: 'Vibration',
              value: settings.hapticFeedback,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(hapticFeedback: value)),
            ),
            if (settings.hapticFeedback)
              SegmentSetting(
                title: 'How It Vibrates',
                options: [for (final pattern in RestVibrationPattern.values) (pattern, pattern.label)],
                selected: settings.vibrationPattern,
                onChanged: (value) {
                  unawaited(_feedback.testRestVibration(pattern: value.dbValue));
                  unawaited(changeSettings(ref, (s) => s.copyWith(vibrationPattern: value)));
                },
              ),
            SwitchSetting(
              title: 'Lock-Screen Notification',
              value: settings.restCompletionNotification,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(restCompletionNotification: value)),
            ),
          ],
        ),
        AppGroup(
          title: 'When You Set a Record',
          children: [
            SwitchSetting(
              title: 'Notification',
              value: settings.prNotifications,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(prNotifications: value)),
            ),
            SwitchSetting(
              title: 'Record Sound',
              value: settings.prSoundEnabled,
              onChanged: (value) => changeSettings(ref, (s) => s.copyWith(prSoundEnabled: value)),
            ),
            if (settings.prSoundEnabled) ...[
              for (final sound in WorkoutFeedbackService.prSoundOptions)
                _RecordSoundRow(
                  key: ValueKey('pr-sound-card-${sound.key}'),
                  soundKey: sound.key,
                  title: sound.title,
                  subtitle: sound.subtitle,
                  isSelected: settings.prSoundKey == sound.key,
                  onTap: () => changeSettings(ref, (s) => s.copyWith(prSoundKey: sound.key)),
                  onPlay: () => _feedback.previewPrSound(soundKey: sound.key, volumePercent: settings.prSoundVolume),
                ),
              SliderSetting(
                title: 'Volume',
                value: settings.prSoundVolume,
                min: 0,
                max: 100,
                step: 10,
                textOf: (value) => '$value%',
                onChanged: (value) => changeSettings(ref, (s) => s.copyWith(prSoundVolume: value)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _permissions(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      borderColor: AppColors.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_off_outlined, size: 20, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text('Alerts are limited', style: theme.textTheme.titleSmall)),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Allow this, so that the end of a rest also reaches you while the phone is locked.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (!_canNotify)
                FilledButton.tonal(
                  onPressed: () async {
                    await _feedback.requestNotificationPermission();
                    await _checkPermissions();
                  },
                  child: const Text('Allow Notifications'),
                ),
              if (!_canAlarm)
                FilledButton.tonal(
                  onPressed: _feedback.requestExactAlarmPermission,
                  child: const Text('Allow Exact Alarms'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecordSoundRow extends StatelessWidget {
  const _RecordSoundRow({
    super.key,
    required this.soundKey,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
    required this.onPlay,
  });

  final String soundKey;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: AppRow(
        leading: Icon(
          isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
          size: 22,
          color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
        ),
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        trailing: IconButton(
          key: ValueKey('pr-sound-preview-$soundKey'),
          tooltip: 'Play $title',
          onPressed: onPlay,
          icon: const Icon(Icons.play_arrow_rounded),
        ),
      ),
    );
  }
}

class _AppearancePage extends ConsumerWidget {
  const _AppearancePage(this.settings);

  final UserSettingsEntity settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Page(
    children: [
      AppGroup(
        children: [
          SegmentSetting(
            title: 'Theme Brightness',
            options: [for (final mode in AppThemePreference.values) (mode, mode.label)],
            selected: settings.themeMode,
            onChanged: (value) => changeSettings(ref, (s) => s.copyWith(themeMode: value)),
          ),
        ],
      ),
      AppGroup(
        title: 'Color Theme',
        children: [
          for (final variant in AppThemeVariant.values)
            _ThemeRow(
              variant: variant,
              isSelected: settings.themeVariant == variant,
              onTap: () => changeSettings(ref, (s) => s.copyWith(themeVariant: variant)),
            ),
        ],
      ),
      Text(
        'The 3D anatomy follows the gender in your profile.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _ThemeRow extends StatelessWidget {
  const _ThemeRow({required this.variant, required this.isSelected, required this.onTap});

  final AppThemeVariant variant;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ThemeVariantPalette.of(variant);
    final isDark = theme.brightness == Brightness.dark;
    return Semantics(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: AppRow(
        leading: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDark ? palette.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(color: isDark ? palette.darkAccent : palette.lightAccent, shape: BoxShape.circle),
          ),
        ),
        title: variant.label,
        showsChevron: false,
        trailing: isSelected ? Icon(Icons.check_rounded, color: theme.colorScheme.primary) : null,
        onTap: onTap,
      ),
    );
  }
}

class _DataPage extends ConsumerWidget {
  const _DataPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final status = ref.watch(syncStatusProvider).value ?? const SyncStatusSnapshot();
    final isSignedIn = ref.watch(authSessionProvider).value != null;
    final sync = ref.read(cloudAuthSyncServiceProvider);
    final last = status.lastSuccessfulSyncMs;
    final hasFailed = status.visualState == CloudSyncVisualState.syncFailed;

    return _Page(
      children: [
        AppGroup(
          title: 'Cloud',
          indent: 50,
          children: [
            AppRow(
              icon: hasFailed ? Icons.cloud_off_rounded : Icons.cloud_done_outlined,
              iconColor: hasFailed ? scheme.error : null,
              title: syncText(status),
              subtitle: [
                if (last != null) 'Last sync ${_momentText(last)}' else 'Never synced on this phone',
                if (hasFailed) ?status.lastSyncError,
              ].join('\n'),
              onTap: () => showSyncQueueInspectorSheet(context),
            ),
            SwitchSetting(
              title: 'Sync Automatically',
              subtitle: isSignedIn ? 'After every change, as soon as there is a connection' : 'Sign in to use it',
              value: isSignedIn && status.autoSyncEnabled,
              onChanged: isSignedIn ? sync.setAutoSyncEnabled : null,
            ),
            AppRow(
              leading: status.isSyncing
                  ? const SizedBox.square(
                      dimension: 22,
                      child: Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  : null,
              icon: Icons.sync_rounded,
              title: status.isSyncing ? 'Syncing…' : 'Sync Now',
              showsChevron: false,
              onTap: status.isSyncing
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final result = await sync.syncNow();
                      messenger.showSnackBar(SnackBar(content: Text(result.message)));
                    },
            ),
          ],
        ),
        AppGroup(
          title: 'On This Phone',
          indent: 50,
          children: [
            const AppRow(
              icon: Icons.smartphone_rounded,
              title: 'Works Offline',
              subtitle: 'Everything is saved here first, then in the cloud',
            ),
            AppRow(
              icon: Icons.save_alt_rounded,
              title: 'Backup & Export',
              subtitle: 'A file with everything, or tables',
              onTap: () => openSettingsPage(context, '/settings/backup', (_) => const BackupScreen()),
            ),
          ],
        ),
        AppGroup(children: [ClearDataRow(onTap: () => confirmAndClearAllData(context, ref))]),
      ],
    );
  }
}

class _AboutPage extends ConsumerWidget {
  const _AboutPage();

  Future<void> _showLicences(BuildContext context) async {
    var text = 'Z-Anatomy & BodyParts3D (The Database Center for Life Science) under CC BY-SA 4.0.';
    try {
      text = [
        await rootBundle.loadString('assets/anatomy/NOTICE.txt'),
        await rootBundle.loadString('assets/exercise3d/NOTICE.txt'),
      ].join('\n\n');
    } catch (_) {}
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('3D Model Licenses'),
        content: SingleChildScrollView(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updater = ref.watch(appUpdaterProvider);
    ref.watch(activeWorkoutProvider); // No installation during a workout.
    return _Page(
      children: [
        AppGroup(title: 'App Updates', children: [UpdatePanel(updater)]),
        AppGroup(
          children: [
            InstalledVersion(
              updater,
              builder: (context, version) => AppRow(title: 'IRONLOG', value: 'Version $version'),
            ),
            AppRow(
              title: '3D Model Licenses',
              subtitle: 'Z-Anatomy and BodyParts3D (CC BY-SA 4.0), MakeHuman (CC0)',
              onTap: () => _showLicences(context),
            ),
            AppRow(
              title: 'Open-Source Licenses',
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'IRONLOG',
                applicationVersion: updater.installed?.versionName,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
