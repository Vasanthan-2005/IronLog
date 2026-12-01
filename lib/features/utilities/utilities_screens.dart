import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';

class PlateCalculatorScreen extends ConsumerStatefulWidget {
  const PlateCalculatorScreen({super.key});

  @override
  ConsumerState<PlateCalculatorScreen> createState() =>
      _PlateCalculatorScreenState();
}

class _PlateCalculatorScreenState extends ConsumerState<PlateCalculatorScreen> {
  final _targetCtrl = TextEditingController(text: '100');
  final _barCtrl = TextEditingController(text: '20');
  final _customPlateCtrl = TextEditingController();
  WeightUnit _unit = WeightUnit.kg;
  final Set<int> _enabledPlatesGrams = {
    ...TrainingCalculators.defaultKgPlatesGrams,
  };

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final settings = await ref.read(settingsRepositoryProvider).getSettings();
      if (!mounted) return;
      _applyUnit(settings.weightUnit);
    });
  }

  void _applyUnit(WeightUnit unit) {
    setState(() {
      _unit = unit;
      _enabledPlatesGrams.clear();
      if (unit == WeightUnit.kg) {
        _barCtrl.text = '20';
        _targetCtrl.text = '100';
        _enabledPlatesGrams.addAll(TrainingCalculators.defaultKgPlatesGrams);
      } else {
        _barCtrl.text = '45';
        _targetCtrl.text = '225';
        _enabledPlatesGrams.addAll(TrainingCalculators.defaultLbPlatesGrams);
      }
    });
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    _barCtrl.dispose();
    _customPlateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetVal = double.tryParse(_targetCtrl.text.trim()) ?? 0;
    final barVal = double.tryParse(_barCtrl.text.trim()) ?? 0;
    final targetGrams = UnitConverter.weightToGrams(targetVal, _unit);
    final barGrams = UnitConverter.weightToGrams(barVal, _unit);

    final breakdown = TrainingCalculators.calculatePlates(
      targetWeightGrams: targetGrams,
      barWeightGrams: barGrams,
      availablePlateDenominationsGrams: _enabledPlatesGrams.toList(),
    );

    final theme = Theme.of(context);
    final sortedPlates = _enabledPlatesGrams.toList()
      ..sort((a, b) => b.compareTo(a));

    return Scaffold(
      appBar: AppBar(title: const Text('Plate Calculator')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Row(
              children: WeightUnit.values.map((u) {
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: AppChip(
                    label: u.label.toUpperCase(),
                    selected: _unit == u,
                    onTap: () => _applyUnit(u),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _targetCtrl,
                    label: 'Target Weight (${_unit.label})',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _barCtrl,
                    label: 'Bar Weight (${_unit.label})',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderColor: breakdown.isExact
                  ? AppColors.success
                  : AppColors.warning,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    breakdown.isExact
                        ? 'Exact Load Achievable'
                        : 'Closest Achievable Load',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Total: ${UnitConverter.formatWeight(breakdown.achievedWeightGrams, _unit)}',
                    style: AppTypography.metric(context, size: 22),
                  ),
                  if (!breakdown.isExact)
                    Text(
                      'Difference: ${UnitConverter.formatWeight(breakdown.differenceGrams.abs(), _unit)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Plates Per Side', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  if (breakdown.platesPerSideGrams.isEmpty)
                    Text('Empty bar only.', style: theme.textTheme.bodySmall)
                  else
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: breakdown.platesPerSideGrams.entries.map((e) {
                        return AppChip(
                          selected: true,
                          label:
                              '${e.value} × ${UnitConverter.formatWeight(e.key, _unit)}',
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Available Plates'),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: sortedPlates.map((pg) {
                return AppChip(
                  label: UnitConverter.formatWeight(pg, _unit),
                  selected: true,
                  onTap: () => setState(() => _enabledPlatesGrams.remove(pg)),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _customPlateCtrl,
                    label: 'Add Custom Plate (${_unit.label})',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                AppButton(
                  label: 'Add',
                  isExpanded: false,
                  onPressed: () {
                    final v = double.tryParse(_customPlateCtrl.text.trim());
                    if (v != null && v > 0) {
                      setState(() {
                        _enabledPlatesGrams.add(
                          UnitConverter.weightToGrams(v, _unit),
                        );
                        _customPlateCtrl.clear();
                      });
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WarmupCalculatorScreen extends ConsumerStatefulWidget {
  const WarmupCalculatorScreen({super.key});

  @override
  ConsumerState<WarmupCalculatorScreen> createState() =>
      _WarmupCalculatorScreenState();
}

class _WarmupCalculatorScreenState
    extends ConsumerState<WarmupCalculatorScreen> {
  final _workingCtrl = TextEditingController(text: '100');
  WeightUnit _unit = WeightUnit.kg;
  bool _dumbbellRounding = false;
  final List<WarmupStage> _stages = List.of(
    TrainingCalculators.defaultWarmupStages,
  );

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final settings = await ref.read(settingsRepositoryProvider).getSettings();
      if (!mounted) return;
      setState(() {
        _unit = settings.weightUnit;
        _workingCtrl.text = settings.weightUnit == WeightUnit.kg
            ? '100'
            : '225';
      });
    });
  }

  @override
  void dispose() {
    _workingCtrl.dispose();
    super.dispose();
  }

  Future<void> _addStageDialog() async {
    final pctCtrl = TextEditingController(text: '50');
    final repsCtrl = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Warm-Up Stage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(
              controller: pctCtrl,
              label: '% of Working Weight',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: repsCtrl,
              label: 'Reps',
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final pct = int.tryParse(pctCtrl.text.trim()) ?? 50;
      final reps = int.tryParse(repsCtrl.text.trim()) ?? 5;
      setState(() {
        _stages.add(
          WarmupStage(
            percentOfWorking: pct.clamp(10, 99),
            reps: reps.clamp(1, 30),
          ),
        );
      });
    }
    pctCtrl.dispose();
    repsCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workingVal = double.tryParse(_workingCtrl.text.trim()) ?? 0;
    final workingGrams = UnitConverter.weightToGrams(workingVal, _unit);
    final stepGrams = _dumbbellRounding
        ? (_unit == WeightUnit.kg ? 2000 : 2268)
        : (_unit == WeightUnit.kg ? 2500 : 2268);
    final barFloor = _dumbbellRounding
        ? 0
        : (_unit == WeightUnit.kg ? 20000 : 20412);

    final plan = TrainingCalculators.calculateWarmupSets(
      workingWeightGrams: workingGrams,
      stages: _stages,
      roundingIncrementGrams: stepGrams,
      minimumBarWeightGrams: barFloor,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Warm-Up Calculator'),
        actions: [
          IconButton(
            tooltip: 'Add Stage',
            icon: const Icon(Icons.add),
            onPressed: _addStageDialog,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            AppTextField(
              controller: _workingCtrl,
              label: 'Working Weight (${_unit.label})',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dumbbell Rounding'),
              subtitle: const Text(
                'Round to dumbbell steps with no barbell floor',
              ),
              value: _dumbbellRounding,
              onChanged: (v) => setState(() => _dumbbellRounding = v),
            ),
            const SizedBox(height: AppSpacing.md),
            AppSectionHeader(
              title: 'Warm-Up Ramp',
              actionLabel: 'Add Stage',
              onAction: _addStageDialog,
            ),
            const SizedBox(height: AppSpacing.xs),
            ...plan.asMap().entries.map((entry) {
              final i = entry.key;
              final p = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: AppCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Set ${p.stageIndex} (${p.percentOfWorking}%)',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        '${UnitConverter.formatWeight(p.weightGrams, _unit)} × ${p.reps}',
                        style: AppTypography.metric(context, size: 16),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _stages.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
