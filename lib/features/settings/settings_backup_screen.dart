import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _update(
    WidgetRef ref,
    UserSettingsEntity current,
    UserSettingsEntity Function(UserSettingsEntity) mutate,
  ) async {
    await ref.read(settingsRepositoryProvider).saveSettings(mutate(current));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(userSettingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settingsAsync.when(
        loading: () => const AppLoadingIndicator(),
        error: (e, _) => AppErrorView(message: e.toString()),
        data: (s) {
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                const AppSectionHeader(title: 'Appearance & Units'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Theme Brightness'),
                        trailing: DropdownButton<AppThemePreference>(
                          value: s.themeMode,
                          underline: const SizedBox.shrink(),
                          items: AppThemePreference.values
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _update(ref, s, (x) => x.copyWith(themeMode: v));
                            }
                          },
                        ),
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '2-Color Theme Style',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Choose your signature base + accent palette',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: AppThemeVariant.values.map((v) {
                                final pal = ThemeVariantPalette.of(v);
                                final isDarkUi =
                                    theme.brightness == Brightness.dark;
                                final baseSwatch = isDarkUi
                                    ? pal.darkBackground
                                    : AppColors.lightSurface;
                                final accentSwatch = isDarkUi
                                    ? pal.darkAccent
                                    : pal.lightAccent;
                                final selected = s.themeVariant == v;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                  onTap: () => _update(
                                    ref,
                                    s,
                                    (x) => x.copyWith(themeVariant: v),
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? accentSwatch.withValues(alpha: 0.14)
                                          : theme
                                                .colorScheme
                                                .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: selected
                                            ? accentSwatch
                                            : theme.colorScheme.outline,
                                        width: selected ? 1.6 : 1.0,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: baseSwatch,
                                            border: Border.all(
                                              color: theme.colorScheme.outline,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: accentSwatch,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            v.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                                  fontWeight: selected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: selected
                                                      ? accentSwatch
                                                      : theme
                                                            .colorScheme
                                                            .onSurface,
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
                        title: const Text('Weight Unit'),
                        trailing: SegmentedButton<WeightUnit>(
                          segments: WeightUnit.values
                              .map(
                                (u) => ButtonSegment(
                                  value: u,
                                  label: Text(u.label),
                                ),
                              )
                              .toList(),
                          selected: {s.weightUnit},
                          onSelectionChanged: (sel) => _update(
                            ref,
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
                                  label: Text(u.label),
                                ),
                              )
                              .toList(),
                          selected: {s.measurementUnit},
                          onSelectionChanged: (sel) => _update(
                            ref,
                            s,
                            (x) => x.copyWith(measurementUnit: sel.first),
                          ),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('Week Starts On'),
                        trailing: DropdownButton<int>(
                          value: s.weekStartDay,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('Monday')),
                            DropdownMenuItem(value: 7, child: Text('Sunday')),
                            DropdownMenuItem(value: 6, child: Text('Saturday')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              _update(
                                ref,
                                s,
                                (x) => x.copyWith(weekStartDay: v),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: 'Workout & Timer'),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Rest Timer Between Sets'),
                        subtitle: const Text(
                          'Automatically start countdown when a set is marked done',
                        ),
                        value: s.restTimerEnabled,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(restTimerEnabled: v),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('Default Rest Timer'),
                        subtitle: Text('${s.defaultRestSeconds} seconds'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove),
                              onPressed: () => _update(
                                ref,
                                s,
                                (x) => x.copyWith(
                                  defaultRestSeconds:
                                      (x.defaultRestSeconds - 15).clamp(
                                        15,
                                        600,
                                      ),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () => _update(
                                ref,
                                s,
                                (x) => x.copyWith(
                                  defaultRestSeconds:
                                      (x.defaultRestSeconds + 15).clamp(
                                        15,
                                        600,
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Timer Sound'),
                        value: s.timerSoundEnabled,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(timerSoundEnabled: v),
                        ),
                      ),
                      ListTile(
                        title: Text('Timer Volume (${s.timerVolume}%)'),
                        subtitle: Slider(
                          value: s.timerVolume.toDouble(),
                          min: 0,
                          max: 100,
                          divisions: 10,
                          onChanged: (v) => _update(
                            ref,
                            s,
                            (x) => x.copyWith(timerVolume: v.round()),
                          ),
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        title: const Text('Previous Values Mode'),
                        subtitle: Text(s.previousValueMode.label),
                        trailing: DropdownButton<PreviousValueMode>(
                          value: s.previousValueMode,
                          underline: const SizedBox.shrink(),
                          items: PreviousValueMode.values
                              .map(
                                (m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(
                                    m == PreviousValueMode.allRoutines
                                        ? 'All Routines'
                                        : 'This Routine',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _update(
                                ref,
                                s,
                                (x) => x.copyWith(previousValueMode: v),
                              );
                            }
                          },
                        ),
                      ),
                      const Divider(),
                      SwitchListTile(
                        title: const Text('Show RPE Column'),
                        value: s.showRpe,
                        onChanged: (v) =>
                            _update(ref, s, (x) => x.copyWith(showRpe: v)),
                      ),
                      SwitchListTile(
                        title: const Text('Keep Screen Awake'),
                        value: s.keepScreenAwake,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(keepScreenAwake: v),
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('Smart Superset Scrolling'),
                        value: s.smartSupersetScrolling,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(smartSupersetScrolling: v),
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('Haptic Feedback'),
                        value: s.hapticFeedback,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(hapticFeedback: v),
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('PR Notifications'),
                        value: s.prNotifications,
                        onChanged: (v) => _update(
                          ref,
                          s,
                          (x) => x.copyWith(prNotifications: v),
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('Include Warm-Up Sets in PRs'),
                        value: s.includeWarmupsInPr,
                        onChanged: (v) async {
                          await _update(
                            ref,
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
                AppButton(
                  label: 'Backup & Data Portability',
                  icon: Icons.backup_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.push('/settings/backup'),
                ),
              ],
            ),
          );
        },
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
          ],
        ),
      ),
    );
  }
}
