import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class MeasurementsScreen extends ConsumerStatefulWidget {
  const MeasurementsScreen({super.key});

  @override
  ConsumerState<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends ConsumerState<MeasurementsScreen> {
  String _chartMetric = 'weight';

  Future<void> _openEntryDialog({BodyMeasurementEntity? existing}) async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    final weightUnit = settings.weightUnit;
    final lenUnit = settings.measurementUnit;

    String fmtWeight(int? g) => g == null
        ? ''
        : UnitConverter.formatWeight(g, weightUnit, includeUnit: false);
    String fmtLen(int? mm) => mm == null
        ? ''
        : UnitConverter.formatBodyLength(mm, lenUnit, includeUnit: false);

    final weightCtrl = TextEditingController(
      text: fmtWeight(existing?.bodyWeightGrams),
    );
    final fatCtrl = TextEditingController(
      text: existing?.bodyFatBasisPoints == null
          ? ''
          : (existing!.bodyFatBasisPoints! / 100.0).toStringAsFixed(1),
    );
    final neckCtrl = TextEditingController(text: fmtLen(existing?.neckMm));
    final shouldersCtrl = TextEditingController(
      text: fmtLen(existing?.shouldersMm),
    );
    final chestCtrl = TextEditingController(text: fmtLen(existing?.chestMm));
    final lBicepsCtrl = TextEditingController(
      text: fmtLen(existing?.leftBicepsMm),
    );
    final rBicepsCtrl = TextEditingController(
      text: fmtLen(existing?.rightBicepsMm),
    );
    final lForearmCtrl = TextEditingController(
      text: fmtLen(existing?.leftForearmMm),
    );
    final rForearmCtrl = TextEditingController(
      text: fmtLen(existing?.rightForearmMm),
    );
    final waistCtrl = TextEditingController(text: fmtLen(existing?.waistMm));
    final abdomenCtrl = TextEditingController(
      text: fmtLen(existing?.abdomenMm),
    );
    final hipsCtrl = TextEditingController(text: fmtLen(existing?.hipsMm));
    final lThighCtrl = TextEditingController(
      text: fmtLen(existing?.leftThighMm),
    );
    final rThighCtrl = TextEditingController(
      text: fmtLen(existing?.rightThighMm),
    );
    final lCalfCtrl = TextEditingController(text: fmtLen(existing?.leftCalfMm));
    final rCalfCtrl = TextEditingController(
      text: fmtLen(existing?.rightCalfMm),
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    var selectedDate = existing != null
        ? DateTime.fromMillisecondsSinceEpoch(
            existing.measuredAtMs,
            isUtc: true,
          ).toLocal()
        : DateTime.now();

    if (!mounted) return;
    await AppBottomSheet.show<void>(
      context: context,
      title: existing == null ? 'Log Measurements' : 'Edit Measurements',
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: Text(DateFormat.yMMMd().format(selectedDate)),
              trailing: TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setSheetState(() => selectedDate = picked);
                  }
                },
                child: const Text('Change Date'),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _numRow(
              'Weight (${weightUnit.label})',
              weightCtrl,
              'Body Fat %',
              fatCtrl,
            ),
            _numRow(
              'Neck (${lenUnit.label})',
              neckCtrl,
              'Shoulders (${lenUnit.label})',
              shouldersCtrl,
            ),
            _numRow(
              'Chest (${lenUnit.label})',
              chestCtrl,
              'Waist (${lenUnit.label})',
              waistCtrl,
            ),
            _numRow(
              'Abdomen (${lenUnit.label})',
              abdomenCtrl,
              'Hips (${lenUnit.label})',
              hipsCtrl,
            ),
            _numRow(
              'L Biceps (${lenUnit.label})',
              lBicepsCtrl,
              'R Biceps (${lenUnit.label})',
              rBicepsCtrl,
            ),
            _numRow(
              'L Forearm (${lenUnit.label})',
              lForearmCtrl,
              'R Forearm (${lenUnit.label})',
              rForearmCtrl,
            ),
            _numRow(
              'L Thigh (${lenUnit.label})',
              lThighCtrl,
              'R Thigh (${lenUnit.label})',
              rThighCtrl,
            ),
            _numRow(
              'L Calf (${lenUnit.label})',
              lCalfCtrl,
              'R Calf (${lenUnit.label})',
              rCalfCtrl,
            ),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(
              controller: notesCtrl,
              label: 'Notes (Optional)',
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Save Measurement',
              onPressed: () async {
                int? parseWt(TextEditingController c) {
                  final v = double.tryParse(c.text.trim());
                  return v == null || v <= 0
                      ? null
                      : UnitConverter.weightToGrams(v, weightUnit);
                }

                int? parseLen(TextEditingController c) {
                  final v = double.tryParse(c.text.trim());
                  return v == null || v <= 0
                      ? null
                      : UnitConverter.bodyLengthToMm(v, lenUnit);
                }

                final bf = double.tryParse(fatCtrl.text.trim());
                final entity = BodyMeasurementEntity(
                  id: existing?.id ?? '',
                  measuredAtMs: selectedDate.toUtc().millisecondsSinceEpoch,
                  bodyWeightGrams: parseWt(weightCtrl),
                  bodyFatBasisPoints: bf != null && bf > 0
                      ? UnitConverter.bodyFatPercentToBasisPoints(bf)
                      : null,
                  neckMm: parseLen(neckCtrl),
                  shouldersMm: parseLen(shouldersCtrl),
                  chestMm: parseLen(chestCtrl),
                  leftBicepsMm: parseLen(lBicepsCtrl),
                  rightBicepsMm: parseLen(rBicepsCtrl),
                  leftForearmMm: parseLen(lForearmCtrl),
                  rightForearmMm: parseLen(rForearmCtrl),
                  waistMm: parseLen(waistCtrl),
                  abdomenMm: parseLen(abdomenCtrl),
                  hipsMm: parseLen(hipsCtrl),
                  leftThighMm: parseLen(lThighCtrl),
                  rightThighMm: parseLen(rThighCtrl),
                  leftCalfMm: parseLen(lCalfCtrl),
                  rightCalfMm: parseLen(rCalfCtrl),
                  notes: notesCtrl.text.trim(),
                  createdAtMs: existing?.createdAtMs ?? 0,
                  updatedAtMs: 0,
                );

                try {
                  await ref
                      .read(measurementRepositoryProvider)
                      .saveMeasurement(entity);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } on AppFailure catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx)
                        .showSnackBar(SnackBar(content: Text(e.message)));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );

    for (final c in [
      weightCtrl,
      fatCtrl,
      neckCtrl,
      shouldersCtrl,
      chestCtrl,
      lBicepsCtrl,
      rBicepsCtrl,
      lForearmCtrl,
      rForearmCtrl,
      waistCtrl,
      abdomenCtrl,
      hipsCtrl,
      lThighCtrl,
      rThighCtrl,
      lCalfCtrl,
      rCalfCtrl,
      notesCtrl,
    ]) {
      c.dispose();
    }
  }

  Widget _numRow(
    String l1,
    TextEditingController c1,
    String l2,
    TextEditingController c2,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: AppTextField(
              controller: c1,
              label: l1,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: AppTextField(
              controller: c2,
              label: l2,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final measurementsAsync = ref.watch(bodyMeasurementsProvider);
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final lenUnit = settings?.measurementUnit ?? BodyMeasurementUnit.cm;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Body Measurements'),
        actions: [
          IconButton(
            tooltip: 'Progress Photos',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () => context.push('/measurements/photos'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEntryDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Log Entry'),
      ),
      body: SafeArea(
        child: measurementsAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (e, _) => AppErrorView(message: e.toString()),
          data: (entries) {
            if (entries.isEmpty) {
              return AppEmptyState(
                icon: Icons.straighten,
                title: 'No Measurements Logged',
                message: 'Log bodyweight, body fat %, or circumference measurements — partial entries are always supported.',
                actionLabel: 'Add Measurement',
                onAction: () => _openEntryDialog(),
              );
            }

            final latest = entries.first;
            final previous = entries.length > 1 ? entries[1] : null;
            final chron = entries.reversed.toList();
            final spots = <FlSpot>[];
            for (var i = 0; i < chron.length; i++) {
              final m = chron[i];
              final val = switch (_chartMetric) {
                'waist' =>
                  m.waistMm == null
                      ? null
                      : UnitConverter.mmToBodyLength(m.waistMm!, lenUnit),
                'chest' =>
                  m.chestMm == null
                      ? null
                      : UnitConverter.mmToBodyLength(m.chestMm!, lenUnit),
                'bodyfat' =>
                  m.bodyFatBasisPoints == null
                      ? null
                      : UnitConverter.basisPointsToBodyFatPercent(
                          m.bodyFatBasisPoints!,
                        ),
                _ =>
                  m.bodyWeightGrams == null
                      ? null
                      : UnitConverter.gramsToWeight(
                          m.bodyWeightGrams!,
                          weightUnit,
                        ),
              };
              if (val != null) {
                spots.add(FlSpot(i.toDouble(), val));
              }
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                96,
              ),
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    AppChip(
                      label: 'Weight',
                      selected: _chartMetric == 'weight',
                      onTap: () => setState(() => _chartMetric = 'weight'),
                    ),
                    AppChip(
                      label: 'Body Fat %',
                      selected: _chartMetric == 'bodyfat',
                      onTap: () => setState(() => _chartMetric = 'bodyfat'),
                    ),
                    AppChip(
                      label: 'Waist',
                      selected: _chartMetric == 'waist',
                      onTap: () => setState(() => _chartMetric = 'waist'),
                    ),
                    AppChip(
                      label: 'Chest',
                      selected: _chartMetric == 'chest',
                      onTap: () => setState(() => _chartMetric = 'chest'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (spots.isNotEmpty)
                  AppCard(
                    child: SizedBox(
                      height: 180,
                      child: LineChart(
                        LineChartData(
                          gridData: const FlGridData(show: true),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 22,
                                getTitlesWidget: (x, _) {
                                  final idx = x.toInt();
                                  if (idx < 0 ||
                                      idx >= chron.length ||
                                      x != idx.toDouble()) {
                                    return const SizedBox.shrink();
                                  }
                                  if (chron.length > 5 &&
                                      idx != 0 &&
                                      idx != chron.length - 1 &&
                                      idx != chron.length ~/ 2) {
                                    return const SizedBox.shrink();
                                  }
                                  final dt =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        chron[idx].measuredAtMs,
                                        isUtc: true,
                                      ).toLocal();
                                  return Text(
                                    DateFormat.MMMd().format(dt),
                                    style: theme.textTheme.labelSmall,
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: true,
                              color: theme.colorScheme.primary,
                              barWidth: 3,
                              spots: spots,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Latest (${DateFormat.yMMMd().format(DateTime.fromMillisecondsSinceEpoch(latest.measuredAtMs, isUtc: true).toLocal())})',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (latest.bodyWeightGrams != null)
                        _deltaRow(
                          'Weight',
                          UnitConverter.formatWeight(
                            latest.bodyWeightGrams!,
                            weightUnit,
                          ),
                          previous?.bodyWeightGrams != null
                              ? UnitConverter.gramsToWeight(
                                  latest.bodyWeightGrams! -
                                      previous!.bodyWeightGrams!,
                                  weightUnit,
                                )
                              : null,
                          weightUnit.label,
                        ),
                      if (latest.bodyFatBasisPoints != null)
                        _deltaRow(
                          'Body Fat',
                          '${(latest.bodyFatBasisPoints! / 100.0).toStringAsFixed(1)}%',
                          previous?.bodyFatBasisPoints != null
                              ? (latest.bodyFatBasisPoints! -
                                        previous!.bodyFatBasisPoints!) /
                                    100.0
                              : null,
                          '%',
                        ),
                      if (latest.waistMm != null)
                        _deltaRow(
                          'Waist',
                          UnitConverter.formatBodyLength(
                            latest.waistMm!,
                            lenUnit,
                          ),
                          previous?.waistMm != null
                              ? UnitConverter.mmToBodyLength(
                                  latest.waistMm! - previous!.waistMm!,
                                  lenUnit,
                                )
                              : null,
                          lenUnit.label,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppSectionHeader(title: 'History (${entries.length})'),
                const SizedBox(height: AppSpacing.xs),
                ...entries.map((m) {
                  final dt = DateTime.fromMillisecondsSinceEpoch(
                    m.measuredAtMs,
                    isUtc: true,
                  ).toLocal();
                  final summary = <String>[
                    if (m.bodyWeightGrams != null)
                      UnitConverter.formatWeight(
                        m.bodyWeightGrams!,
                        weightUnit,
                      ),
                    if (m.bodyFatBasisPoints != null)
                      '${(m.bodyFatBasisPoints! / 100).toStringAsFixed(1)}% BF',
                    if (m.waistMm != null)
                      'Waist ${UnitConverter.formatBodyLength(m.waistMm!, lenUnit)}',
                    if (m.chestMm != null)
                      'Chest ${UnitConverter.formatBodyLength(m.chestMm!, lenUnit)}',
                  ];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: AppCard(
                      onTap: () => _openEntryDialog(existing: m),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  DateFormat.yMMMd().format(dt),
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  summary.isEmpty
                                      ? 'Partial entry'
                                      : summary.join(' • '),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.error,
                            ),
                            onPressed: () async {
                              final ok = await AppDialog.confirm(
                                context: context,
                                title: 'Delete Measurement?',
                                message: 'Unrelated progress photos will not be deleted.',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (ok) {
                                await ref
                                    .read(measurementRepositoryProvider)
                                    .deleteMeasurement(m.id);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _deltaRow(String label, String value, double? delta, String unit) {
    final deltaStr = delta == null
        ? ''
        : ' (${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} $unit)';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            '$value$deltaStr',
            style: AppTypography.metric(context, size: 14),
          ),
        ],
      ),
    );
  }
}
