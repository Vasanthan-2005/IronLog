import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  bool? _exactAlarmsAllowed;
  bool? _notificationsAllowed;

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
          'This will permanently erase all workout logs, routines, splits, personal records, body measurements, progress photos, and custom exercises. Built-in exercises remain intact.',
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
      noticeText = await rootBundle.loadString('assets/anatomy/NOTICE.txt');
    } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('3D Anatomy Licenses'),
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

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(userSettingsProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final theme = Theme.of(context);
    final feedback = ref.read(feedbackServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: settingsAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: e.toString()),
          data: (s) {
            final details = <String>[
              profile?.gender.label ?? s.bodyModel.label,
              if (profile?.dobMs != null) ...[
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
              ],
              if (profile?.heightMm != null)
                UnitConverter.formatBodyLength(
                  profile!.heightMm!,
                  s.measurementUnit,
                ),
              if (profile?.currentWeightGrams != null)
                UnitConverter.formatWeight(
                  profile!.currentWeightGrams!,
                  s.weightUnit,
                ),
            ];
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                const AppSectionHeader(title: 'General'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.person_outline,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(profile?.displayName ?? 'Athlete'),
                    subtitle: Text(
                      details.isEmpty
                          ? 'Name, gender, date of birth, height & weight'
                          : '${details.join(' · ')}\nTap to edit name, gender, DOB, height & weight',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/profile-setup'),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Workout Preferences'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        title: const Text('Rest Timer'),
                        subtitle: const Text(
                          'Automatically start countdown between sets and exercises',
                        ),
                        value: s.restTimerEnabled,
                        onChanged: (v) => _update(
                          s,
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
                            Text(
                              'Rest Timer Mode',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.restTimerMode == RestTimerMode.auto
                                  ? 'Auto (Recommended): assigns 45s-5m recovery based on compound load, intensity, and muscle recovery science.'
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
                                selected: {s.restTimerMode},
                                onSelectionChanged: (sel) => _update(
                                  s,
                                  (x) => x.copyWith(restTimerMode: sel.first),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (s.restTimerMode == RestTimerMode.manual) ...[
                        const Divider(),
                        ListTile(
                          title: const Text('Manual Set Rest Duration'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s.defaultRestSeconds} seconds',
                                style: theme.textTheme.bodySmall,
                              ),
                              Slider(
                                value: s.defaultRestSeconds
                                    .toDouble()
                                    .clamp(30, 300),
                                min: 30,
                                max: 300,
                                divisions: 18,
                                label: '${s.defaultRestSeconds}s',
                                onChanged: (v) => _update(
                                  s,
                                  (x) =>
                                      x.copyWith(defaultRestSeconds: v.round()),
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
                                '${s.betweenExercisesRestSeconds}s when transitioning to the next exercise',
                                style: theme.textTheme.bodySmall,
                              ),
                              Slider(
                                value: s.betweenExercisesRestSeconds
                                    .toDouble()
                                    .clamp(30, 360),
                                min: 30,
                                max: 360,
                                divisions: 22,
                                label: '${s.betweenExercisesRestSeconds}s',
                                onChanged: (v) => _update(
                                  s,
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
                      ListTile(
                        title: const Text('Weight Unit'),
                        trailing: SegmentedButton<WeightUnit>(
                          segments: WeightUnit.values
                              .map(
                                (u) => ButtonSegment(
                                  value: u,
                                  label: Text(u.label.toUpperCase()),
                                ),
                              )
                              .toList(),
                          selected: {s.weightUnit},
                          onSelectionChanged: (sel) => _update(
                            s,
                            (x) => x.copyWith(weightUnit: sel.first),
                          ),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('Measurements Unit'),
                        trailing: SegmentedButton<BodyMeasurementUnit>(
                          segments: BodyMeasurementUnit.values
                              .map(
                                (u) => ButtonSegment(
                                  value: u,
                                  label: Text(u.label.toUpperCase()),
                                ),
                              )
                              .toList(),
                          selected: {s.measurementUnit},
                          onSelectionChanged: (sel) => _update(
                            s,
                            (x) => x.copyWith(measurementUnit: sel.first),
                          ),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('Previous Values Mode'),
                        subtitle: Text(s.previousValueMode.label),
                        trailing: DropdownButton<PreviousValueMode>(
                          value: s.previousValueMode,
                          items: PreviousValueMode.values
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                    m == PreviousValueMode.allRoutines
                                        ? 'All Routines'
                                        : 'Same Routine',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _update(
                                s,
                                (x) => x.copyWith(previousValueMode: v),
                              );
                            }
                          },
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Include Warm-Up Sets in PRs'),
                        value: s.includeWarmupsInPr,
                        onChanged: (v) async {
                          await _update(
                            s,
                            (x) => x.copyWith(includeWarmupsInPr: v),
                          );
                          await ref
                              .read(personalRecordRepositoryProvider)
                              .recalculateAllRecords();
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Rest Timer Alerts'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_exactAlarmsAllowed == false ||
                          _notificationsAllowed == false) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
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
                                'Grant exact alarms and notifications so IRONLOG plays your rest cling and alert even when the phone is locked.',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (_exactAlarmsAllowed == false)
                                    FilledButton.tonalIcon(
                                      onPressed: () => feedback
                                          .requestExactAlarmPermission(),
                                      icon: const Icon(
                                        Icons.alarm_on_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Grant Exact Alarms'),
                                    ),
                                  if (_notificationsAllowed == false)
                                    FilledButton.tonalIcon(
                                      onPressed: () async {
                                        await feedback
                                            .requestNotificationPermission();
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
                      ],
                      SwitchListTile(
                        title: const Text('Rest Completion Sound'),
                        subtitle: const Text(
                          'Plays crisp alert audio even when locked or backgrounded',
                        ),
                        value: s.timerSoundEnabled,
                        onChanged: (v) => _update(
                          s,
                          (x) => x.copyWith(timerSoundEnabled: v),
                        ),
                      ),
                      ListTile(
                        title: const Text('Alert Sound Effect'),
                        trailing: DropdownButton<String>(
                          value: const ['cling', 'bell', 'chime']
                                  .contains(s.timerSoundKey)
                              ? s.timerSoundKey
                              : 'cling',
                          items: const [
                            DropdownMenuItem(
                              value: 'cling',
                              child: Text('Metallic Cling'),
                            ),
                            DropdownMenuItem(
                              value: 'bell',
                              child: Text('Gym Bell'),
                            ),
                            DropdownMenuItem(
                              value: 'chime',
                              child: Text('Soft Chime'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              _update(s, (x) => x.copyWith(timerSoundKey: v));
                            }
                          },
                        ),
                      ),
                      ListTile(
                        title: Text('Alert Volume (${s.timerVolume}%)'),
                        subtitle: Slider(
                          value: s.timerVolume.toDouble(),
                          min: 0,
                          max: 100,
                          divisions: 10,
                          label: '${s.timerVolume}%',
                          onChanged: s.timerSoundEnabled
                              ? (v) => _update(
                                  s,
                                  (x) => x.copyWith(timerVolume: v.round()),
                                )
                              : null,
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Rest Completion Vibration'),
                        subtitle: const Text(
                          'Fires hardware vibration when rest ends',
                        ),
                        value: s.hapticFeedback,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(hapticFeedback: v)),
                      ),
                      ListTile(
                        title: const Text('Vibration Pattern'),
                        trailing: DropdownButton<RestVibrationPattern>(
                          value: s.vibrationPattern,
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
                                s,
                                (x) => x.copyWith(vibrationPattern: v),
                              );
                            }
                          },
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Lock-Screen Notification'),
                        subtitle: const Text(
                          'Show "Rest Complete!" banner with Open / Dismiss actions',
                        ),
                        value: s.restCompletionNotification,
                        onChanged: (v) => _update(
                          s,
                          (x) => x.copyWith(restCompletionNotification: v),
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('Personal Record Notifications'),
                        value: s.prNotifications,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(prNotifications: v)),
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Test Completion Alerts',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => feedback.testRestSound(
                                    soundKey: s.timerSoundKey,
                                    volumePercent: s.timerVolume,
                                  ),
                                  icon: const Icon(
                                    Icons.volume_up_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Test Sound'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => feedback.testRestVibration(
                                    pattern: s.vibrationPattern.dbValue,
                                  ),
                                  icon: const Icon(
                                    Icons.vibration_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Test Vibration'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      feedback.testRestNotification(
                                        soundEnabled: s.timerSoundEnabled,
                                        vibrateEnabled: s.hapticFeedback,
                                        soundKey: s.timerSoundKey,
                                        vibratePattern:
                                            s.vibrationPattern.dbValue,
                                        volumePercent: s.timerVolume,
                                      ),
                                  icon: const Icon(
                                    Icons.notifications_active_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Test Notification'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Workout Experience'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        title: const Text('Theme Brightness'),
                        trailing: DropdownButton<AppThemePreference>(
                          value: s.themeMode,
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
                              _update(s, (x) => x.copyWith(themeMode: v));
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
                            Text(
                              '2-Color Theme Style',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: AppThemeVariant.values.map((v) {
                                final pal = ThemeVariantPalette.of(v);
                                final isDark =
                                    theme.brightness == Brightness.dark;
                                final swatchBg = isDark
                                    ? pal.darkSurface
                                    : AppColors.lightSurface;
                                final swatchAccent = isDark
                                    ? pal.darkAccent
                                    : pal.lightAccent;
                                final selected = s.themeVariant == v;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                  onTap: () => _update(
                                    s,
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
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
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
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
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
                        title: const Text('Week Starts On'),
                        trailing: SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 1, label: Text('Mon')),
                            ButtonSegment(value: 7, label: Text('Sun')),
                          ],
                          selected: {s.weekStartDay == 7 ? 7 : 1},
                          onSelectionChanged: (sel) => _update(
                            s,
                            (x) => x.copyWith(weekStartDay: sel.first),
                          ),
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Show RPE Column'),
                        value: s.showRpe,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(showRpe: v)),
                      ),
                      SwitchListTile(
                        title: const Text('Keep Screen Awake'),
                        subtitle: const Text(
                          'Prevents lock screen during active workout',
                        ),
                        value: s.keepScreenAwake,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(keepScreenAwake: v)),
                      ),
                      SwitchListTile(
                        title: const Text('Smart Superset Scrolling'),
                        value: s.smartSupersetScrolling,
                        onChanged: (v) => _update(
                          s,
                          (x) => x.copyWith(smartSupersetScrolling: v),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.attribution_outlined),
                        title: const Text('3D Anatomy Assets Attribution'),
                        subtitle: const Text(
                          'Z-Anatomy & BodyParts3D (CC BY-SA 4.0)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _showAnatomyLicenseDialog,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: 'Backup & Data Portability',
                  icon: Icons.backup_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.push('/settings/backup'),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Clear All Data',
                  icon: Icons.delete_forever_outlined,
                  variant: AppButtonVariant.danger,
                  onPressed: _confirmAndClearAllData,
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            );
          },
        ),
      ),
    );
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
        message: 'Restoring this backup will replace all current routines, workouts, measurements, and settings. This cannot be undone.',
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
            'Restored v${result.backupVersion} backup (${result.importedRecords['workouts'] ?? 0} workouts).',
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
      message: 'This will permanently erase all workouts, routines, personal records, measurements, progress photos, and custom exercises. This cannot be undone.',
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
                    'Exports all exercises, routines, workouts, sets, PRs, measurements, settings, and photo metadata references.',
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
                    'Deletes all logged workouts, routines, PRs, measurements, progress photos, and custom exercises while keeping the built-in exercise catalog.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Clear All Data',
                    icon: Icons.delete_forever_outlined,
                    variant: AppButtonVariant.danger,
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
