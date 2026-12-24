import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';

/// The lighter sets to do before a heavy one.
class WarmupCalculatorScreen extends ConsumerStatefulWidget {
  const WarmupCalculatorScreen({super.key});

  @override
  ConsumerState<WarmupCalculatorScreen> createState() => _WarmupCalculatorScreenState();
}

class _WarmupCalculatorScreenState extends ConsumerState<WarmupCalculatorScreen> {
  late final _weight = TextEditingController(
    text: ref.read(trainingUnitsProvider).weight == WeightUnit.kg ? '100' : '225',
  );
  final _stages = List.of(TrainingCalculators.defaultWarmupStages);
  bool _isDumbbell = false;

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _addStage() async {
    final stage = await AppBottomSheet.show<WarmupStage>(
      context: context,
      title: 'Add Warm-up Set',
      builder: (_) => const _StageSheet(),
    );
    if (stage == null || !mounted) return;
    setState(
      () => _stages
        ..add(stage)
        ..sort((a, b) => a.percentOfWorking.compareTo(b.percentOfWorking)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = ref.watch(trainingUnitsProvider).weight;
    final isKg = unit == WeightUnit.kg;
    final sets = TrainingCalculators.calculateWarmupSets(
      workingWeightGrams: UnitConverter.weightToGrams(parseDecimalInput(_weight.text) ?? 0, unit),
      stages: _stages,
      roundingIncrementGrams: switch ((_isDumbbell, isKg)) {
        (true, true) => 2000,
        (false, true) => 2500,
        (_, false) => 2268,
      },
      minimumBarWeightGrams: _isDumbbell ? 0 : (isKg ? 20000 : 20412),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Warm-up Calculator')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            AppTextField(
              controller: _weight,
              label: 'Weight You Work With (${unit.label})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSegments(
              options: const [(false, 'Barbell'), (true, 'Dumbbell')],
              selected: _isDumbbell,
              onChanged: (value) => setState(() => _isDumbbell = value),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppGroup(
              title: 'Warm-up Sets',
              children: [
                if (sets.isEmpty && _stages.isNotEmpty)
                  const AppRow(title: 'Enter the weight of your heavy sets above.'),
                for (final (i, set) in sets.indexed)
                  AppRow(
                    title: '${UnitConverter.formatWeight(set.weightGrams, unit)} × ${countOf(set.reps, 'rep')}',
                    subtitle: '${set.percentOfWorking}% of your weight',
                    trailing: IconButton(
                      tooltip: 'Remove set ${i + 1}',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _stages.removeAt(i)),
                    ),
                  ),
                AppRow(
                  icon: Icons.add_rounded,
                  iconColor: Theme.of(context).colorScheme.primary,
                  title: 'Add Set',
                  showsChevron: false,
                  onTap: _addStage,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StageSheet extends StatefulWidget {
  const _StageSheet();

  @override
  State<_StageSheet> createState() => _StageSheetState();
}

class _StageSheetState extends State<_StageSheet> {
  int _percent = 50;
  int _reps = 5;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppRow(
          title: 'Part of Your Weight',
          trailing: NumberStepper(
            label: 'weight',
            value: _percent,
            min: 10,
            max: 95,
            step: 5,
            textOf: (value) => '$value%',
            onChanged: (value) => setState(() => _percent = value),
          ),
        ),
        AppRow(
          title: 'Reps',
          trailing: NumberStepper(
            label: 'reps',
            value: _reps,
            min: 1,
            max: 30,
            onChanged: (value) => setState(() => _reps = value),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
          child: AppButton(
            label: 'Add',
            onPressed: () => Navigator.of(context).pop(WarmupStage(percentOfWorking: _percent, reps: _reps)),
          ),
        ),
      ],
    ),
  );
}
