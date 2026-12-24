import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/decimal_input.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';

/// The daily targets, and the address of the photo recognition for those who run their own.
Future<bool> showNutritionTargetsSheet(
  BuildContext context, {
  required NutritionTargetsEntity currentTargets,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _NutritionTargetsSheet(currentTargets: currentTargets),
  );
  return saved == true;
}

class _NutritionTargetsSheet extends ConsumerStatefulWidget {
  const _NutritionTargetsSheet({required this.currentTargets});

  final NutritionTargetsEntity currentTargets;

  @override
  ConsumerState<_NutritionTargetsSheet> createState() =>
      _NutritionTargetsSheetState();
}

class _NutritionTargetsSheetState
    extends ConsumerState<_NutritionTargetsSheet> {
  late final TextEditingController _calCtrl;
  late final TextEditingController _protCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fiberCtrl;
  late final TextEditingController _urlCtrl;
  String? _error;
  bool _saving = false;
  bool _testingServer = false;
  String? _serverTestMessage;
  bool _serverTestOk = false;
  String? _envDefaultUrl;

  @override
  void initState() {
    super.initState();
    final t = widget.currentTargets;
    _calCtrl = TextEditingController(text: '${t.caloriesKcal}');
    _protCtrl = TextEditingController(text: t.proteinGrams.round().toString());
    _carbCtrl = TextEditingController(text: t.carbsGrams.round().toString());
    _fatCtrl = TextEditingController(text: t.fatGrams.round().toString());
    _fiberCtrl = TextEditingController(text: t.fiberGrams.round().toString());
    _urlCtrl = TextEditingController(text: t.nutritionApiBaseUrl ?? '');
    AppEnvConfig.resolveDefaultEnvBackendUrl().then((url) {
      if (mounted && url.isNotEmpty) {
        setState(() => _envDefaultUrl = url);
      }
    });
  }

  @override
  void dispose() {
    _calCtrl.dispose();
    _protCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _fiberCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(double calFactor) {
    final profile = ref.read(userProfileProvider).asData?.value;
    final weightKg = (profile?.currentWeightGrams ?? 70000) / 1000.0;
    final maintenance = (weightKg * 32).round();
    final targetCal = (maintenance * calFactor).round().clamp(1200, 5000);
    final prot = (weightKg * 1.8).round();
    final fat = ((targetCal * 0.27) / 9.0).round();
    final carbs = ((targetCal - prot * 4 - fat * 9) / 4.0)
        .round()
        .clamp(60, 700);
    final fiber = (targetCal / 1000.0 * 14).round().clamp(20, 60);

    setState(() {
      _calCtrl.text = '$targetCal';
      _protCtrl.text = '$prot';
      _carbCtrl.text = '$carbs';
      _fatCtrl.text = '$fat';
      _fiberCtrl.text = '$fiber';
    });
  }

  Future<void> _save() async {
    final cal = parseDecimalInput(_calCtrl.text)?.round();
    final prot = parseDecimalInput(_protCtrl.text);
    final carbs = parseDecimalInput(_carbCtrl.text);
    final fat = parseDecimalInput(_fatCtrl.text);
    final fiber = parseDecimalInput(_fiberCtrl.text);

    if (cal == null ||
        cal < 0 ||
        prot == null ||
        prot < 0 ||
        carbs == null ||
        carbs < 0 ||
        fat == null ||
        fat < 0 ||
        fiber == null ||
        fiber < 0) {
      setState(() => _error = 'Enter a number in every field.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(nutritionRepositoryProvider)
          .saveNutritionTargets(
            widget.currentTargets.copyWith(
              caloriesKcal: cal,
              proteinGrams: prot,
              carbsGrams: carbs,
              fatGrams: fat,
              fiberGrams: fiber,
              nutritionApiBaseUrl: () => _urlCtrl.text.trim(),
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'The targets could not be saved. Please try again.';
          _saving = false;
        });
      }
    }
  }

  Future<void> _testConnection() async {
    final client = ref.read(nutritionVisionClientProvider);
    if (client is! HttpNutritionVisionService) return;
    setState(() {
      _testingServer = true;
      _serverTestMessage = null;
    });
    final res = await client.checkServerHealth(
      customBackendBaseUrl: _urlCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _testingServer = false;
      _serverTestOk = res.ok;
      _serverTestMessage = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Daily Targets', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Start from a goal, worked out from your body weight, or type your own numbers.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                AppChip(
                  label: 'Lose Fat',
                  onTap: () => _applyPreset(0.82),
                ),
                AppChip(
                  label: 'Keep Weight',
                  onTap: () => _applyPreset(1.0),
                ),
                AppChip(
                  label: 'Build Muscle',
                  onTap: () => _applyPreset(1.15),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _calCtrl,
              label: 'Calories (kcal)',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _protCtrl,
                    label: 'Protein (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _carbCtrl,
                    label: 'Carbs (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _fatCtrl,
                    label: 'Fat (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AppTextField(
                    controller: _fiberCtrl,
                    label: 'Fiber (g)',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.xs),
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text('Photo Recognition Server', style: theme.textTheme.titleSmall),
              subtitle: const Text('Only needed if you run your own. Leave it empty otherwise.'),
              children: [
                AppTextField(
                  controller: _urlCtrl,
                  label: 'Address',
                  hint: _envDefaultUrl ?? 'https://…',
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _testingServer ? null : _testConnection,
                    icon: _testingServer
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.wifi_find_rounded, size: 18),
                    label: Text(
                      _testingServer ? 'Testing…' : 'Test Connection',
                    ),
                  ),
                ),
                if (_serverTestMessage != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: (_serverTestOk ? AppColors.success : AppColors.warning)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: _serverTestOk ? AppColors.success : AppColors.warning,
                      ),
                    ),
                    child: Text(
                      _serverTestMessage!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: _saving ? 'Saving…' : 'Save Targets',
              icon: Icons.check_rounded,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
