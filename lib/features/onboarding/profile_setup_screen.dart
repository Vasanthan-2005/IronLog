import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController(text: 'Athlete');
  final _targetWeightController = TextEditingController();
  int _weeklyGoal = 4;
  bool _generateStarterSplit = true;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _targetWeightController.dispose();
    super.dispose();
  }

  Future<void> _saveAndStart() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final settings = await repo.getSettings();
      final profile = await repo.ensureProfile();

      final parsedWeight = double.tryParse(_targetWeightController.text.trim());
      final targetGrams = parsedWeight != null && parsedWeight > 0
          ? UnitConverter.weightToGrams(parsedWeight, settings.weightUnit)
          : null;

      await repo.saveProfile(
        profile.copyWith(
          displayName: _nameController.text.trim().isEmpty
              ? 'Athlete'
              : _nameController.text.trim(),
          targetWeightGrams: targetGrams,
          weeklyWorkoutGoal: _weeklyGoal,
          onboardingCompleted: true,
        ),
      );

      if (_generateStarterSplit) {
        final template = RoutineSplitTemplates.forDaysCount(_weeklyGoal);
        await ref
            .read(routineRepositoryProvider)
            .createSplitProgram(
              folderName: template.title,
              days: template.days,
            );
      }

      if (!mounted) return;
      context.go('/home');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final unit = settings?.weightUnit ?? WeightUnit.kg;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Athlete Profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              'Personalize Your Training',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Set your display name and weekly consistency target.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              controller: _nameController,
              label: 'Display Name',
              hint: 'e.g. Alex',
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _targetWeightController,
              label: 'Target Body Weight (${unit.label}) — Optional',
              hint: unit == WeightUnit.kg ? 'e.g. 75.0' : 'e.g. 165.0',
              prefixIcon: Icons.monitor_weight_outlined,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Weekly Workout Goal: $_weeklyGoal sessions/week',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: List.generate(7, (i) {
                final goal = i + 1;
                return AppChip(
                  label: '$goal',
                  selected: _weeklyGoal == goal,
                  onTap: () => setState(() => _weeklyGoal = goal),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: CheckboxListTile(
                value: _generateStarterSplit,
                onChanged: (value) {
                  setState(() => _generateStarterSplit = value ?? true);
                },
                title: Text(
                  'Create $_weeklyGoal-day training split',
                  style: theme.textTheme.titleSmall,
                ),
                subtitle: Text(
                  RoutineSplitTemplates.forDaysCount(_weeklyGoal).subtitle,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: 'Enter IRONLOG',
              icon: Icons.check,
              isLoading: _saving,
              onPressed: _saveAndStart,
            ),
          ],
        ),
      ),
    );
  }
}
