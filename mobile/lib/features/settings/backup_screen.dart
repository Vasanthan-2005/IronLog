import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Asks, then erases what is on this phone.
Future<void> confirmAndClearAllData(BuildContext context, WidgetRef ref) async {
  final confirmed = await AppDialog.confirm(
    context: context,
    title: 'Clear All Data?',
    message:
        'This erases your history, routines, measurements, nutrition, photos and custom exercises from this phone, '
        'including changes that are not synced yet. Your cloud copy is kept and comes back the next time you sign in.',
    confirmLabel: 'Clear Everything',
    destructive: true,
  );
  if (!confirmed) return;
  await ref.read(backupRepositoryProvider).clearAllData();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Everything on this phone was cleared.')));
}

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _isBusy = false;

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() work, {required String failure}) async {
    setState(() => _isBusy = true);
    try {
      await work();
    } on AppFailure catch (e) {
      _say(e.message);
    } catch (e) {
      _say('$failure: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _share(String fileName, Future<String> Function() content) => _run(() async {
    final text = await content();
    final file = File(p.join((await getTemporaryDirectory()).path, fileName));
    await file.writeAsString(text, encoding: utf8);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: fileName));
  }, failure: 'Export failed');

  Future<void> _restore() => _run(() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (file == null) return;
    final content = utf8.decode(await file.readAsBytes());
    if (content.trim().isEmpty || !mounted) return;
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Overwrite Local Data?',
      message: 'Restoring this backup will replace all current routines, workouts, cardio and sports, measurements, and settings. This cannot be undone.',
      confirmLabel: 'Restore Backup',
      destructive: true,
    );
    if (!confirmed) return;
    final result = await ref.read(backupRepositoryProvider).importFullJsonBackup(content, confirmedOverwrite: true);
    final workouts = result.importedRecords['workouts'] ?? 0;
    final activities = result.importedRecords['activityLogs'] ?? 0;
    _say('Backup restored: $workouts workouts, $activities cardio and sports entries.');
  }, failure: 'Import failed');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backup = ref.read(backupRepositoryProvider);
    final now = DateTime.now();
    Widget table(IconData icon, String title, String fileName, Future<String> Function() content) => AppRow(
      icon: icon,
      title: title,
      trailing: Icon(Icons.ios_share_rounded, size: 20, color: theme.colorScheme.onSurfaceVariant),
      onTap: _isBusy ? null : () => _share(fileName, content),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Export'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: _isBusy ? const LinearProgressIndicator(minHeight: 3) : const SizedBox(height: 3),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Full Backup', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'One file with your exercises, routines, workouts, records, cardio and sports, nutrition, '
                    'measurements and settings. Photos stay on the phone.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Save Backup File',
                    icon: Icons.upload_file_rounded,
                    onPressed: _isBusy ? null : () => _share('ironlog_backup_v1.json', backup.exportFullJsonBackup),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Restore from File',
                    icon: Icons.restore_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: _isBusy ? null : _restore,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              title: 'Tables (CSV)',
              indent: 50,
              children: [
                table(Icons.fitness_center_rounded, 'Workouts', 'ironlog_workouts.csv', backup.exportWorkoutsCsv),
                table(
                  Icons.list_alt_rounded,
                  'Exercise History',
                  'ironlog_exercise_history.csv',
                  backup.exportExerciseHistoryCsv,
                ),
                table(
                  Icons.directions_run_rounded,
                  'Cardio & Sports',
                  'ironlog_cardio_sports.csv',
                  backup.exportActivitiesCsv,
                ),
                table(
                  Icons.straighten_rounded,
                  'Body Measurements',
                  'ironlog_measurements.csv',
                  backup.exportMeasurementsCsv,
                ),
                table(
                  Icons.calendar_month_rounded,
                  'Report of This Month',
                  'ironlog_report_${now.year}_${now.month}.csv',
                  () => backup.exportMonthlyReportCsv(year: now.year, month: now.month),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              children: [
                ClearDataRow(
                  onTap: _isBusy
                      ? null
                      : () => _run(() => confirmAndClearAllData(context, ref), failure: 'Not cleared'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ClearDataRow extends StatelessWidget {
  const ClearDataRow({super.key, required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return AppRow(
      icon: Icons.delete_forever_outlined,
      iconColor: color,
      titleColor: color,
      title: 'Clear All Data',
      subtitle: 'From this phone. The cloud copy is kept.',
      showsChevron: false,
      onTap: onTap,
    );
  }
}
