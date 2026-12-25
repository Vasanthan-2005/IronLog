import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// The date of birth in a profile, which is saved as midnight UTC. Null if there is none.
DateTime? birthDateOf(UserProfileEntity? profile) => switch (profile?.dobMs) {
  final ms? => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
  null => null,
};

/// Full years on [today].
int ageOn(DateTime today, DateTime birthDate) {
  final hadBirthday =
      (today.month, today.day) == (birthDate.month, birthDate.day) ||
      today.month > birthDate.month ||
      (today.month == birthDate.month && today.day > birthDate.day);
  return today.year - birthDate.year - (hadBirthday ? 0 : 1);
}

/// The profile: on the first start as its last step, later to change it.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _target = TextEditingController();

  UserProfileEntity? _profile;
  UserSettingsEntity? _settings;
  BodyModelPreference _gender = BodyModelPreference.male;
  DateTime? _birthDate;
  int _weeklyGoal = 4;
  bool _isSaving = false;

  bool get _isFirstStart => !(_profile?.onboardingCompleted ?? false);

  String _heightText(int? mm) =>
      mm == null || mm <= 0 ? '' : UnitConverter.formatBodyLength(mm, _settings!.measurementUnit, includeUnit: false);

  String _weightText(int? grams) =>
      grams == null || grams <= 0 ? '' : UnitConverter.formatWeight(grams, _settings!.weightUnit, includeUnit: false);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final field in [_name, _height, _weight, _target]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final repository = ref.read(settingsRepositoryProvider);
    final settings = await repository.getSettings();
    final profile = await repository.ensureProfile();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _profile = profile;
      _name.text = profile.displayName;
      _gender = profile.gender;
      _birthDate = birthDateOf(profile);
      _weeklyGoal = profile.weeklyWorkoutGoal;
      _height.text = _heightText(profile.heightMm);
      _weight.text = _weightText(profile.currentWeightGrams);
      _target.text = _weightText(profile.targetWeightGrams);
    });
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 25, now.month),
      firstDate: DateTime(1925),
      lastDate: DateTime(now.year - 10, 12, 31),
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'Date of Birth',
    );
    if (picked != null && mounted) setState(() => _birthDate = picked);
  }

  /// What [text] says, or what was there before if nobody changed it: a weight that is only
  /// converted to pounds and back must not become another one.
  int? _numberOf(String text, {required String before, required int? saved, required int Function(double) convert}) {
    if (text.trim() == before) return saved;
    final number = parseDecimalInput(text);
    return number == null || number <= 0 ? null : convert(number);
  }

  String? _checkNumber(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final number = parseDecimalInput(text);
    return number == null || number <= 0 ? 'Not a number' : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final profile = _profile!;
    final settings = _settings!;
    final isFirstStart = _isFirstStart;
    setState(() => _isSaving = true);

    final height = _numberOf(
      _height.text,
      before: _heightText(profile.heightMm),
      saved: profile.heightMm,
      convert: (value) => UnitConverter.bodyLengthToMm(value, settings.measurementUnit),
    );
    int? weightOf(TextEditingController field, int? saved) => _numberOf(
      field.text,
      before: _weightText(saved),
      saved: saved,
      convert: (value) => UnitConverter.weightToGrams(value, settings.weightUnit),
    );
    final weight = weightOf(_weight, profile.currentWeightGrams);
    final target = weightOf(_target, profile.targetWeightGrams);
    final birthDate = _birthDate;

    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveProfile(
            profile.copyWith(
              displayName: _name.text.trim().isEmpty ? 'Athlete' : _name.text.trim(),
              gender: _gender,
              dobMs: birthDate == null
                  ? null
                  : DateTime.utc(birthDate.year, birthDate.month, birthDate.day).millisecondsSinceEpoch,
              clearDob: birthDate == null,
              heightMm: height,
              clearHeight: height == null,
              currentWeightGrams: weight,
              clearCurrentWeight: weight == null,
              targetWeightGrams: target,
              clearTargetWeight: target == null,
              weeklyWorkoutGoal: _weeklyGoal,
              onboardingCompleted: true,
            ),
          );
      if (!mounted) return;
      if (!isFirstStart && context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your profile could not be saved.')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = _settings;
    final title = _isFirstStart ? 'Create Your Profile' : 'Edit Profile';
    if (settings == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const AppLoadingIndicator(),
      );
    }

    const decimal = TextInputType.numberWithOptions(decimal: true);
    final isMetric = settings.weightUnit == WeightUnit.kg;
    final birthDate = _birthDate;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
            children: [
              if (_isFirstStart) ...[
                Text(
                  'Used for your statistics and the 3D anatomy. Everything except the name can stay empty.',
                  style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              AppTextField(controller: _name, label: 'Name', textInputAction: TextInputAction.next),
              const SizedBox(height: AppSpacing.md),
              Text('Gender', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              AppSegments(
                options: [for (final gender in BodyModelPreference.values) (gender, gender.label)],
                selected: _gender,
                onChanged: (value) => setState(() => _gender = value),
              ),
              const SizedBox(height: AppSpacing.md),
              AppGroup(
                children: [
                  AppRow(
                    icon: Icons.cake_outlined,
                    title: 'Date of Birth',
                    subtitle: birthDate == null
                        ? 'Not set'
                        : '${DateFormat.yMMMMd().format(birthDate)} · ${ageOn(DateTime.now(), birthDate)} years',
                    onTap: _pickBirthDate,
                    trailing: birthDate == null
                        ? null
                        : IconButton(
                            tooltip: 'Remove the date of birth',
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => setState(() => _birthDate = null),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _height,
                      label: 'Height (${settings.measurementUnit.label})',
                      hint: settings.measurementUnit == BodyMeasurementUnit.cm ? '175' : '69',
                      keyboardType: decimal,
                      textInputAction: TextInputAction.next,
                      validator: _checkNumber,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppTextField(
                      controller: _weight,
                      label: 'Weight (${settings.weightUnit.label})',
                      hint: isMetric ? '72.5' : '160',
                      keyboardType: decimal,
                      textInputAction: TextInputAction.next,
                      validator: _checkNumber,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _target,
                label: 'Target Weight (${settings.weightUnit.label})',
                hint: isMetric ? '75' : '165',
                keyboardType: decimal,
                validator: _checkNumber,
              ),
              const SizedBox(height: AppSpacing.md),
              AppGroup(
                children: [
                  AppRow(
                    icon: Icons.flag_outlined,
                    title: 'Weekly Goal',
                    subtitle: 'Days with a workout, cardio or sports',
                    trailing: NumberStepper(
                      value: _weeklyGoal,
                      min: 1,
                      max: _weeklyGoal > 7 ? _weeklyGoal : 7,
                      onChanged: (value) => setState(() => _weeklyGoal = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: _isFirstStart ? 'Start Training' : 'Save Profile',
                isLoading: _isSaving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
