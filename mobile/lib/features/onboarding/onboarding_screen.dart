import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/activities/activity_demo.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/auth/auth_widgets.dart';

/// The first start: what the app does, then the units.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _pageCount = 3;

  final _pages = PageController();
  int _page = 0;
  WeightUnit _weightUnit = WeightUnit.kg;
  BodyMeasurementUnit _measurementUnit = BodyMeasurementUnit.cm;
  int _restSeconds = 90;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_page < _pageCount - 1) {
      await _pages.nextPage(duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);
      return;
    }
    final repository = ref.read(settingsRepositoryProvider);
    final settings = await repository.getSettings();
    await repository.saveSettings(
      settings.copyWith(
        weightUnit: _weightUnit,
        distanceUnit: _weightUnit == WeightUnit.kg ? DistanceUnit.km : DistanceUnit.mi,
        measurementUnit: _measurementUnit,
        defaultRestSeconds: _restSeconds,
      ),
    );
    if (mounted) context.go('/profile-setup');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            children: [
              Row(
                children: [
                  const AppMark(size: 30),
                  const Spacer(),
                  TextButton(onPressed: () => context.go('/profile-setup'), child: const Text('Skip')),
                ],
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: [
                    const _Slide(
                      picture: _SquatPicture(),
                      title: 'Every exercise in 3D',
                      text: 'See the movement from all sides, with the muscles it trains in color.',
                    ),
                    const _Slide(
                      picture: _RunningPicture(),
                      title: 'Strength, cardio and sports',
                      text: 'Log a set with one tap. Your streak, records and statistics follow from what you did.',
                    ),
                    _units(context),
                  ],
                ),
              ),
              Semantics(
                label: 'Step ${_page + 1} of $_pageCount',
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _pageCount; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _page ? scheme.primary : scheme.outline,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(label: 'Continue', onPressed: _continue),
            ],
          ),
        ),
      ),
    );
  }

  Widget _units(BuildContext context) {
    final theme = Theme.of(context);
    Widget choice<T>(String title, List<(T, String)> options, T selected, ValueChanged<T> onChanged) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          AppSegments(options: options, selected: selected, onChanged: onChanged),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Text('How do you measure?', style: theme.textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          'You can change this at any time in the settings.',
          style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        choice(
          'Weights',
          const [(WeightUnit.kg, 'Kilograms'), (WeightUnit.lb, 'Pounds')],
          _weightUnit,
          (value) => setState(() => _weightUnit = value),
        ),
        choice(
          'Body measurements',
          const [(BodyMeasurementUnit.cm, 'Centimeters'), (BodyMeasurementUnit.inch, 'Inches')],
          _measurementUnit,
          (value) => setState(() => _measurementUnit = value),
        ),
        choice(
          'Rest between sets',
          const [(60, '1 min'), (90, '1:30'), (120, '2 min'), (180, '3 min')],
          _restSeconds,
          (value) => setState(() => _restSeconds = value),
        ),
      ],
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.picture, required this.title, required this.text});

  final Widget picture;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(dimension: (constraints.maxHeight * 0.5).clamp(140, 300), child: picture),
              const SizedBox(height: AppSpacing.xl),
              Text(title, textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge!.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RunningPicture extends StatelessWidget {
  const _RunningPicture();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ActivityPicture(ActivityType.running, size: constraints.maxWidth),
  );
}

class _SquatPicture extends StatelessWidget {
  const _SquatPicture();

  @override
  Widget build(BuildContext context) => FutureBuilder<ExerciseMotionCatalog>(
    future: ExerciseMotionCatalog.load(),
    builder: (context, snapshot) => switch (snapshot.data?.motions['81']) {
      final motion? => ExercisePicture(motion: motion, bodyModel: AthleteScope.of(context)),
      null => const SizedBox.shrink(),
    },
  );
}
