import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController(text: 'Athlete');
  final _heightController = TextEditingController();
  final _currentWeightController = TextEditingController();
  final _targetWeightController = TextEditingController();
  final _accountEmailController = TextEditingController();
  final _accountPasswordController = TextEditingController();
  final _accountConfirmController = TextEditingController();

  BodyModelPreference _gender = BodyModelPreference.male;
  DateTime? _dob;
  int _weeklyGoal = 4;
  bool _wasOnboarded = false;
  bool _loaded = false;
  bool _saving = false;
  bool _createCloudAccount = false;
  String? _accountError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadExistingProfile);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _heightController.dispose();
    _currentWeightController.dispose();
    _targetWeightController.dispose();
    _accountEmailController.dispose();
    _accountPasswordController.dispose();
    _accountConfirmController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingProfile() async {
    final repo = ref.read(settingsRepositoryProvider);
    final settings = await repo.getSettings();
    final profile = await repo.ensureProfile();
    if (!mounted || _loaded) return;

    _loaded = true;
    _wasOnboarded = profile.onboardingCompleted;
    _nameController.text = profile.displayName;
    _gender = profile.gender;
    _dob = profile.dobMs != null
        ? DateTime.fromMillisecondsSinceEpoch(profile.dobMs!, isUtc: true)
            .toLocal()
        : null;
    _weeklyGoal = profile.weeklyWorkoutGoal;

    if (profile.heightMm != null && profile.heightMm! > 0) {
      _heightController.text = UnitConverter.formatBodyLength(
        profile.heightMm!,
        settings.measurementUnit,
        includeUnit: false,
      );
    }
    if (profile.currentWeightGrams != null &&
        profile.currentWeightGrams! > 0) {
      _currentWeightController.text = UnitConverter.formatWeight(
        profile.currentWeightGrams!,
        settings.weightUnit,
        includeUnit: false,
      );
    }
    if (profile.targetWeightGrams != null && profile.targetWeightGrams! > 0) {
      _targetWeightController.text = UnitConverter.formatWeight(
        profile.targetWeightGrams!,
        settings.weightUnit,
        includeUnit: false,
      );
    }
    setState(() {});
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = _dob ?? DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(DateTime(now.year - 12, 12, 31))
          ? DateTime(now.year - 18, 1, 1)
          : initial,
      firstDate: DateTime(1925, 1, 1),
      lastDate: DateTime(now.year - 10, 12, 31),
      helpText: 'Select Date of Birth',
    );
    if (picked != null && mounted) {
      setState(() => _dob = picked);
    }
  }

  int? _computeAgeYears(DateTime? dob) {
    if (dob == null) return null;
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age >= 0 ? age : null;
  }

  String _formatDob(DateTime dob) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final age = _computeAgeYears(dob);
    final ageLabel = age != null ? ' · $age yrs' : '';
    return '${months[dob.month - 1]} ${dob.day}, ${dob.year}$ageLabel';
  }

  Future<void> _saveAndStart() async {
    if (!_wasOnboarded && _createCloudAccount) {
      final email = _accountEmailController.text.trim();
      final pwd = _accountPasswordController.text;
      if (!email.contains('@') || !email.contains('.')) {
        setState(() => _accountError = 'Enter a valid email address.');
        return;
      }
      if (pwd.length < 6) {
        setState(
          () => _accountError = 'Password must be at least 6 characters.',
        );
        return;
      }
      if (pwd != _accountConfirmController.text) {
        setState(() => _accountError = 'Passwords do not match.');
        return;
      }
    }

    setState(() {
      _saving = true;
      _accountError = null;
    });
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final settings = await repo.getSettings();
      final profile = await repo.ensureProfile();

      final parsedHeight = double.tryParse(_heightController.text.trim());
      final heightMm = parsedHeight != null && parsedHeight > 0
          ? UnitConverter.bodyLengthToMm(parsedHeight, settings.measurementUnit)
          : null;

      final parsedCurrentWeight =
          double.tryParse(_currentWeightController.text.trim());
      final currentGrams =
          parsedCurrentWeight != null && parsedCurrentWeight > 0
              ? UnitConverter.weightToGrams(
                  parsedCurrentWeight,
                  settings.weightUnit,
                )
              : null;

      final parsedTargetWeight =
          double.tryParse(_targetWeightController.text.trim());
      final targetGrams = parsedTargetWeight != null && parsedTargetWeight > 0
          ? UnitConverter.weightToGrams(
              parsedTargetWeight,
              settings.weightUnit,
            )
          : null;

      final dobMs = _dob != null
          ? DateTime.utc(_dob!.year, _dob!.month, _dob!.day)
              .millisecondsSinceEpoch
          : null;

      final savedName = _nameController.text.trim().isEmpty
          ? 'Athlete'
          : _nameController.text.trim();

      await repo.saveProfile(
        profile.copyWith(
          displayName: savedName,
          gender: _gender,
          dobMs: dobMs,
          clearDob: dobMs == null,
          heightMm: heightMm,
          clearHeight: heightMm == null,
          currentWeightGrams: currentGrams,
          clearCurrentWeight: currentGrams == null,
          targetWeightGrams: targetGrams,
          clearTargetWeight: targetGrams == null,
          weeklyWorkoutGoal: _weeklyGoal,
          onboardingCompleted: true,
        ),
      );

      if (!_wasOnboarded && _createCloudAccount) {
        try {
          await ref.read(cloudAuthSyncServiceProvider).registerAccount(
                email: _accountEmailController.text.trim(),
                password: _accountPasswordController.text,
                displayName: savedName,
              );
        } catch (e) {
          if (mounted) {
            setState(() => _accountError = '$e');
          }
          return;
        }
      }

      if (!mounted) return;
      if (_wasOnboarded && context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final weightUnit = settings?.weightUnit ?? WeightUnit.kg;
    final lengthUnit = settings?.measurementUnit ?? BodyMeasurementUnit.cm;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_wasOnboarded ? 'Personal Profile' : 'Create Your Profile'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              _wasOnboarded
                  ? 'General Information'
                  : 'Personalize Your Profile',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Stored locally on your device. Helps tailor body stats and training overview.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              controller: _nameController,
              label: 'Full Name / Display Name',
              hint: 'e.g. Alex',
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Gender', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<BodyModelPreference>(
                segments: const [
                  ButtonSegment(
                    value: BodyModelPreference.male,
                    icon: Icon(Icons.male_rounded),
                    label: Text('Male'),
                  ),
                  ButtonSegment(
                    value: BodyModelPreference.female,
                    icon: Icon(Icons.female_rounded),
                    label: Text('Female'),
                  ),
                ],
                selected: {_gender},
                onSelectionChanged: (sel) =>
                    setState(() => _gender = sel.first),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              onTap: _pickDob,
              child: Row(
                children: [
                  Icon(
                    Icons.cake_outlined,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Date of Birth',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _dob != null
                              ? _formatDob(_dob!)
                              : 'Select birth date',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                  if (_dob != null)
                    IconButton(
                      tooltip: 'Clear date of birth',
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => setState(() => _dob = null),
                    )
                  else
                    const Icon(Icons.calendar_today_outlined, size: 18),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _heightController,
                    label: 'Height (${lengthUnit.label})',
                    hint: lengthUnit == BodyMeasurementUnit.cm
                        ? 'e.g. 175'
                        : 'e.g. 69',
                    prefixIcon: Icons.height_rounded,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppTextField(
                    controller: _currentWeightController,
                    label: 'Weight (${weightUnit.label})',
                    hint: weightUnit == WeightUnit.kg ? 'e.g. 72.5' : 'e.g. 160',
                    prefixIcon: Icons.scale_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _targetWeightController,
              label: 'Target Body Weight (${weightUnit.label}) — Optional',
              hint: weightUnit == WeightUnit.kg ? 'e.g. 75.0' : 'e.g. 165.0',
              prefixIcon: Icons.flag_outlined,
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
            if (!_wasOnboarded) ...[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Create Cloud Account (Optional)'),
                      subtitle: const Text(
                        'Keep data purely offline now, or create an email & password to enable cloud backup.',
                      ),
                      value: _createCloudAccount,
                      onChanged: (v) => setState(() {
                        _createCloudAccount = v;
                        _accountError = null;
                      }),
                    ),
                    if (_createCloudAccount) ...[
                      const SizedBox(height: AppSpacing.xs),
                      AppTextField(
                        controller: _accountEmailController,
                        label: 'Email (User ID)',
                        hint: 'athlete@example.com',
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: _accountPasswordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password (min 6 characters)',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: _accountConfirmController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm Password',
                        ),
                      ),
                      if (_accountError != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _accountError!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: _wasOnboarded
                  ? 'Save Profile'
                  : (_createCloudAccount ? 'Create Account & Enter' : 'Enter IRONLOG'),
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
