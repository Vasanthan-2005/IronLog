import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _formatAge(int? dobMs) {
    if (dobMs == null) return 'Not set';
    final dob = DateTime.fromMillisecondsSinceEpoch(dobMs, isUtc: true).toLocal();
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return '${DateFormat.yMMMd().format(dob)} ($age yrs)';
  }

  Future<void> _editInlineProfile(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final repo = ref.read(settingsRepositoryProvider);
    final profile = await repo.ensureProfile();
    final settings = await repo.getSettings();
    if (!context.mounted) return;

    final nameCtrl = TextEditingController(text: profile.displayName);
    final heightCtrl = TextEditingController(
      text: profile.heightMm == null
          ? ''
          : UnitConverter.mmToBodyLength(
              profile.heightMm!,
              settings.measurementUnit,
            ).toStringAsFixed(0),
    );
    final weightCtrl = TextEditingController(
      text: profile.currentWeightGrams == null
          ? ''
          : UnitConverter.gramsToWeight(
              profile.currentWeightGrams!,
              settings.weightUnit,
            ).toStringAsFixed(1),
    );
    final targetCtrl = TextEditingController(
      text: profile.targetWeightGrams == null
          ? ''
          : UnitConverter.gramsToWeight(
              profile.targetWeightGrams!,
              settings.weightUnit,
            ).toStringAsFixed(1),
    );
    var gender = profile.gender;
    var weeklyGoal = profile.weeklyWorkoutGoal;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final scheme = Theme.of(ctx).colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.md,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Edit Profile Information',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(controller: nameCtrl, label: 'Display Name'),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Gender (Drives 3D Anatomy)', style: Theme.of(ctx).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  SegmentedButton<BodyModelPreference>(
                    segments: const [
                      ButtonSegment(value: BodyModelPreference.male, label: Text('Male')),
                      ButtonSegment(value: BodyModelPreference.female, label: Text('Female')),
                    ],
                    selected: {gender},
                    onSelectionChanged: (sel) =>
                        setSheetState(() => gender = sel.first),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: heightCtrl,
                          label: 'Height (${settings.measurementUnit.label})',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: weightCtrl,
                          label: 'Current (${settings.weightUnit.label})',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: targetCtrl,
                          label: 'Target (${settings.weightUnit.label})',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Weekly Goal',
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              InkWell(
                                onTap: weeklyGoal > 1
                                    ? () => setSheetState(() => weeklyGoal--)
                                    : null,
                                child: Icon(
                                  Icons.remove_circle_outline,
                                  color: scheme.primary,
                                  size: 20,
                                ),
                              ),
                              Text('$weeklyGoal days', style: AppTypography.metric(ctx, size: 15)),
                              InkWell(
                                onTap: weeklyGoal < 14
                                    ? () => setSheetState(() => weeklyGoal++)
                                    : null,
                                child: Icon(
                                  Icons.add_circle_outline,
                                  color: scheme.primary,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Save Profile Changes',
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (saved == true) {
      final h = double.tryParse(heightCtrl.text.trim());
      final w = double.tryParse(weightCtrl.text.trim());
      final tw = double.tryParse(targetCtrl.text.trim());
      await repo.saveProfile(
        profile.copyWith(
          displayName: nameCtrl.text.trim().isEmpty ? 'Athlete' : nameCtrl.text.trim(),
          gender: gender,
          heightMm: h != null && h > 0
              ? UnitConverter.bodyLengthToMm(h, settings.measurementUnit)
              : null,
          clearHeight: h == null || h <= 0,
          currentWeightGrams: w != null && w > 0
              ? UnitConverter.weightToGrams(w, settings.weightUnit)
              : null,
          clearCurrentWeight: w == null || w <= 0,
          targetWeightGrams: tw != null && tw > 0
              ? UnitConverter.weightToGrams(tw, settings.weightUnit)
              : null,
          clearTargetWeight: tw == null || tw <= 0,
          weeklyWorkoutGoal: weeklyGoal,
          onboardingCompleted: true,
        ),
      );
    }

    nameCtrl.dispose();
    heightCtrl.dispose();
    weightCtrl.dispose();
    targetCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).asData?.value;
    final authSession = ref.watch(authSessionProvider).asData?.value;
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final lengthUnit = settings?.measurementUnit ?? BodyMeasurementUnit.cm;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Tools'),
        actions: [
          IconButton(
            tooltip: 'Gym Calendar',
            icon: const Icon(Icons.calendar_month_rounded),
            onPressed: () => openGymCalendarPage(context),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(
                          Icons.person,
                          color: scheme.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile?.displayName ?? 'Athlete',
                              style: theme.textTheme.titleLarge,
                            ),
                            if (authSession != null)
                              Text(
                                authSession.email,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Edit Profile',
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () => _editInlineProfile(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _ProfileMetricChip(
                        label: 'Gender / 3D Rig',
                        value: profile?.gender.label ?? 'Male',
                      ),
                      _ProfileMetricChip(
                        label: 'Height',
                        value: profile?.heightMm != null
                            ? UnitConverter.formatBodyLength(
                                profile!.heightMm!,
                                lengthUnit,
                              )
                            : 'Not set',
                      ),
                      _ProfileMetricChip(
                        label: 'Current Weight',
                        value: profile?.currentWeightGrams != null
                            ? UnitConverter.formatWeight(
                                profile!.currentWeightGrams!,
                                weightUnit,
                              )
                            : 'Not set',
                      ),
                      _ProfileMetricChip(
                        label: 'Target Weight',
                        value: profile?.targetWeightGrams != null
                            ? UnitConverter.formatWeight(
                                profile!.targetWeightGrams!,
                                weightUnit,
                              )
                            : 'Not set',
                      ),
                      _ProfileMetricChip(
                        label: 'Weekly Goal',
                        value: '${profile?.weeklyWorkoutGoal ?? 4} / week',
                      ),
                      _ProfileMetricChip(
                        label: 'Date of Birth',
                        value: _formatAge(profile?.dobMs),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppSectionHeader(
              title: 'Gym Calendar',
              subtitle: 'Green circles highlight completed gym days',
              actionLabel: 'Full View',
              onAction: () => openGymCalendarPage(context),
            ),
            const SizedBox(height: AppSpacing.xs),
            const GymAttendanceCalendarSection(futuristic: true),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Body Tracking'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.straighten),
                    title: const Text('Body Measurements'),
                    subtitle: const Text('Weight, body fat %, circumferences'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/measurements'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Progress Photos'),
                    subtitle: const Text(
                      'Private on-device photos & comparison',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/measurements/photos'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Training & Nutrition'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.restaurant_menu_rounded),
                    title: const Text('Nutrition & Macros Calculator'),
                    subtitle: const Text('Indian & fitness food DB, AI photo scan'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/nutrition'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.whatshot_outlined),
                    title: const Text('Warm-Up Calculator'),
                    subtitle: const Text('Configurable ramp stages & rounding'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/utilities/warmup'),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('Exercise Library'),
                    subtitle: const Text('Curated popular & custom exercises'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/exercises'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSectionHeader(title: 'Preferences'),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              child: ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings & Cloud Sync'),
                subtitle: const Text(
                  'Account, fitness targets, nutrition, sync & backup',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileMetricChip extends StatelessWidget {
  const _ProfileMetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.metric(context, size: 13.5),
          ),
        ],
      ),
    );
  }
}
