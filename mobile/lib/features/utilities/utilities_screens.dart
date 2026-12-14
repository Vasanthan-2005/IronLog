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
