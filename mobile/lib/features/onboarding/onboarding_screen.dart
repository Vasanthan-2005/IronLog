import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;
  WeightUnit _weightUnit = WeightUnit.kg;
  BodyMeasurementUnit _measurementUnit = BodyMeasurementUnit.cm;
  int _defaultRestSeconds = 90;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_page < 2) {
      await _pageController.nextPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    final repo = ref.read(settingsRepositoryProvider);
    final current = await repo.getSettings();
    await repo.saveSettings(
      current.copyWith(
        weightUnit: _weightUnit,
        distanceUnit: _weightUnit == WeightUnit.kg
            ? DistanceUnit.km
            : DistanceUnit.mi,
        measurementUnit: _measurementUnit,
        defaultRestSeconds: _defaultRestSeconds,
      ),
    );
    if (!mounted) return;
    context.go('/profile-setup');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      SvgPicture.asset(
                        'assets/branding/ironlog_logo.svg',
                        width: 32,
                        height: 32,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'IRONLOG',
                        style: theme.textTheme.titleMedium?.copyWith(
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: () => context.go('/profile-setup'),
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) => setState(() => _page = index),
                  children: [
                    const _OnboardingSlide(
                      icon: Icons.bolt,
                      title: 'Built for Gym-Floor Speed',
                      subtitle: 'Log sets in one tap, see previous lifts instantly, and never lose an active session to app kills or restarts.',
                      accent: AppColors.ember,
                    ),
                    const _OnboardingSlide(
                      icon: Icons.layers_outlined,
                      title: 'Smart Supersets & Timers',
                      subtitle: 'Build routines with grouped supersets, automatic rest timers, drop-set awareness, and plate & warm-up calculators.',
                      accent: AppColors.cyan,
                    ),
                    _buildPreferencesSlide(theme),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (index) {
                  final active = index == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: _page < 2 ? 'Next' : 'Configure Profile',
                onPressed: _continue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesSlide(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your Training Units', style: theme.textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Everything stays 100% offline on your device. You can change these anytime in Settings.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Weight Unit', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: WeightUnit.values.map((u) {
              return AppChip(
                label: u == WeightUnit.kg ? 'Kilograms (kg)' : 'Pounds (lb)',
                selected: _weightUnit == u,
                onTap: () => setState(() => _weightUnit = u),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Body Measurements', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: BodyMeasurementUnit.values.map((u) {
              return AppChip(
                label: u == BodyMeasurementUnit.cm
                    ? 'Centimeters (cm)'
                    : 'Inches (in)',
                selected: _measurementUnit == u,
                onTap: () => setState(() => _measurementUnit = u),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Default Rest Timer', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [60, 90, 120, 180].map((sec) {
              return AppChip(
                label: '${sec}s',
                selected: _defaultRestSeconds == sec,
                onTap: () => setState(() => _defaultRestSeconds = sec),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, size: 46, color: accent),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          title,
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
