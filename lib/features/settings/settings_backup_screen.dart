import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';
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

  Future<void> _handleCloudAccountTap(
    BuildContext context, {
    required AuthSessionEntity? authSession,
    required UserProfileEntity? profile,
    required SyncStatusSnapshot syncStatus,
  }) async {
    final syncService = ref.read(cloudAuthSyncServiceProvider);
    if (authSession != null) {
      final confirm = await AppDialog.confirm(
        context: context,
        title: 'Sign Out of Cloud Account?',
        message:
            'Your local workouts, food logs, and settings stay safely stored offline on this device. Cloud uploads pause until you sign in again.',
        confirmLabel: 'Sign Out',
      );
      if (!confirm) return;
      await syncService.signOut();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Signed out. Local offline tracking continues.'),
        ),
      );
      return;
    }

    var isCreateMode = true;
    var obscurePwd = true;
    var submitting = false;
    String? errorMsg;

    final nameCtrl = TextEditingController(
      text: (profile?.displayName.trim().isNotEmpty == true)
          ? profile!.displayName.trim()
          : 'Athlete',
    );
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      barrierDismissible: !submitting,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final theme = Theme.of(ctx);
          final existingCount = syncStatus.localDataCount;
          return AlertDialog(
            title: Text(
              isCreateMode
                  ? (existingCount > 0
                        ? 'Create Account for Local Data'
                        : 'Create Cloud Account')
                  : 'Sign In to Cloud Account',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Create Account')),
                      ButtonSegment(value: false, label: Text('Sign In')),
                    ],
                    selected: {isCreateMode},
                    onSelectionChanged: submitting
                        ? null
                        : (sel) => setDialogState(() {
                            isCreateMode = sel.first;
                            errorMsg = null;
                          }),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (isCreateMode && existingCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: 0.35,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Text(
                        '$existingCount local record(s) on this device will be mapped to this new account and pushed to the cloud.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (isCreateMode) ...[
                    AppTextField(
                      controller: nameCtrl,
                      label: 'Athlete Name',
                      hint: 'e.g. Vasanthan',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  AppTextField(
                    controller: emailCtrl,
                    label: 'Email (User ID)',
                    hint: 'athlete@example.com',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: passCtrl,
                    obscureText: obscurePwd,
                    decoration: InputDecoration(
                      labelText: 'Password (min 6 characters)',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscurePwd
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setDialogState(() => obscurePwd = !obscurePwd),
                      ),
                    ),
                  ),
                  if (isCreateMode) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: obscurePwd,
                      decoration: const InputDecoration(
                        labelText: 'Confirm Password',
                      ),
                    ),
                  ],
                  if (errorMsg != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      errorMsg!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final email = emailCtrl.text.trim();
                        final pwd = passCtrl.text;
                        if (isCreateMode && pwd != confirmCtrl.text) {
                          setDialogState(
                            () => errorMsg = 'Passwords do not match.',
                          );
                          return;
                        }
                        setDialogState(() {
                          submitting = true;
                          errorMsg = null;
                        });
                        try {
                          final outcome = isCreateMode
                              ? await syncService.registerAccount(
                                  email: email,
                                  password: pwd,
                                  displayName: nameCtrl.text.trim(),
                                )
                              : await syncService.signInWithEmailPassword(
                                  email: email,
                                  password: pwd,
                                );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (context.mounted) {
                            final msg = outcome.initialSync.success
                                ? 'Linked ${outcome.session.email} · Synced ${outcome.initialSync.syncedCount} record(s) to cloud.'
                                : 'Account ready (${outcome.session.email}). ${outcome.initialSync.message}';
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(msg)));
                          }
                        } catch (e) {
                          setDialogState(() {
                            submitting = false;
                            errorMsg = '$e';
                          });
                        }
                      },
                child: Text(
                  submitting
                      ? 'Working...'
                      : (isCreateMode ? 'Create & Sync' : 'Sign In & Sync'),
                ),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(userSettingsProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final authSession = ref.watch(authSessionProvider).asData?.value;
    final syncStatus =
        ref.watch(syncStatusProvider).asData?.value ?? const SyncStatusSnapshot();
    final theme = Theme.of(context);
    final feedback = ref.read(feedbackServiceProvider);
    final syncService = ref.read(cloudAuthSyncServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: settingsAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: e.toString()),
          data: (s) {
            final targets =
                ref.watch(nutritionTargetsProvider).asData?.value;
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
                const AppSectionHeader(title: 'Account'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Icon(
                            Icons.person_outline,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        title: Text(
                          authSession?.displayName ??
                              profile?.displayName ??
                              'Athlete',
                        ),
                        subtitle: Text(
                          authSession != null
                              ? '${authSession.email}\n${details.isEmpty ? 'Tap to edit profile' : details.join(' · ')}'
                              : details.isEmpty
                              ? 'Local athlete profile · Tap to edit'
                              : '${details.join(' · ')}\nTap to edit name, gender & body profile',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/profile-setup'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          authSession != null
                              ? Icons.verified_user_outlined
                              : Icons.person_add_alt_1_outlined,
                          color: authSession != null
                              ? AppColors.success
                              : theme.colorScheme.primary,
                        ),
                        title: Text(
                          authSession != null
                              ? 'Cloud Account Linked'
                              : (syncStatus.localDataCount > 0
                                    ? 'Create Account for Existing Data'
                                    : 'Create Account / Sign In'),
                        ),
                        subtitle: Text(
                          authSession != null
                              ? '${authSession.email} · Tap to sign out'
                              : (syncStatus.localDataCount > 0
                                    ? '${syncStatus.localDataCount} local record(s) saved offline · Create ID & password to map & sync to cloud'
                                    : 'No cloud upload until you create a User ID & password · Works 100% offline'),
                        ),
                        trailing: Icon(
                          authSession != null
                              ? Icons.logout_rounded
                              : Icons.login_rounded,
                          size: 20,
                        ),
                        onTap: () => _handleCloudAccountTap(
                          context,
                          authSession: authSession,
                          profile: profile,
                          syncStatus: syncStatus,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Fitness Preferences'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.monitor_weight_outlined),
                        title: const Text('Weight, Height & Weekly Goal'),
                        subtitle: Text(
                          '${profile?.currentWeightGrams != null ? UnitConverter.formatWeight(profile!.currentWeightGrams!, s.weightUnit) : 'Weight not set'}'
                          ' · ${profile?.heightMm != null ? UnitConverter.formatBodyLength(profile!.heightMm!, s.measurementUnit) : 'Height not set'}'
                          ' · Goal ${profile?.weeklyWorkoutGoal ?? 4}/wk',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/profile-setup'),
                      ),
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
                                '${s.betweenExercisesRestSeconds}s between exercises',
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
                const AppSectionHeader(title: 'Nutrition'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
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

                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Data & Synchronization'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
                      const ListTile(
                        leading: Icon(Icons.storage_rounded),
                        title: Text('Offline Storage'),
                        subtitle: Text('Active · Local SQLite database'),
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
                      ListTile(
                        leading: const Icon(Icons.sync_problem_outlined),
                        title: const Text('Cloud Sync Status'),
                        subtitle: Text(
                          authSession == null
                              ? 'Local-only (${syncStatus.localDataCount} local item(s); 0 uploaded until account created)'
                              : '${syncStatus.totalPendingOrFailed} pending record(s)'
                                    '${syncStatus.lastSyncError != null ? ' · ${syncStatus.lastSyncError}' : ''}',
                        ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Automatic Daily Sync (12:00 PM)'),
                        subtitle: Text(
                          authSession == null
                              ? 'Disabled until you create or sign into a cloud account'
                              : 'Syncs mapped records daily at noon local time when online',
                        ),
                        value: authSession != null && syncStatus.autoSyncNoonEnabled,
                        onChanged: authSession == null
                            ? null
                            : (v) => syncService.setAutoNoonSyncEnabled(v),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: syncStatus.isSyncing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.cloud_upload_outlined),
                        title: Text(
                          syncStatus.isSyncing ? 'Syncing...' : 'Sync Now',
                        ),
                        subtitle: const Text(
                          'Push pending workouts, nutrition & measurements',
                        ),
                        trailing: const Icon(Icons.chevron_right),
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
                        subtitle: const Text(
                          'JSON snapshots & spreadsheet CSV exports',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/settings/backup'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Application'),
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
                      if (_exactAlarmsAllowed == false ||
                          _notificationsAllowed == false) ...[
                        Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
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
                        const Divider(),
                      ],
                      SwitchListTile(
                        title: const Text('Rest Completion Sound'),
                        value: s.timerSoundEnabled,
                        onChanged: (v) => _update(
                          s,
                          (x) => x.copyWith(timerSoundEnabled: v),
                        ),
                      ),
                      if (s.timerSoundEnabled) ...[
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
                            onChanged: (v) => _update(
                              s,
                              (x) => x.copyWith(timerVolume: v.round()),
                            ),
                          ),
                        ),
                      ],
                      SwitchListTile(
                        title: const Text('Rest Completion Vibration'),
                        value: s.hapticFeedback,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(hapticFeedback: v)),
                      ),
                      if (s.hapticFeedback)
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
                      SwitchListTile(
                        title: const Text('Lock-Screen Notification'),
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
                      SwitchListTile(
                        title: const Text('Keep Screen Awake'),
                        subtitle: const Text(
                          'Prevents lock screen during active workout',
                        ),
                        value: s.keepScreenAwake,
                        onChanged: (v) =>
                            _update(s, (x) => x.copyWith(keepScreenAwake: v)),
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
                      const ListTile(
                        leading: Icon(Icons.info_outline_rounded),
                        title: Text('App Information'),
                        subtitle: Text('IRONLOG · Version 1.0.0'),
                      ),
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
