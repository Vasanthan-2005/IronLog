import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/domain/entities/workout_models.dart';

class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;

    return Scaffold(
      body: Column(
        children: [
          Expanded(child: navigationShell),
          if (activeWorkout != null)
            _ActiveWorkoutMiniBanner(detail: activeWorkout),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center),
            label: 'Workouts',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Statistics',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ActiveWorkoutMiniBanner extends StatefulWidget {
  const _ActiveWorkoutMiniBanner({required this.detail});

  final WorkoutDetailEntity detail;

  @override
  State<_ActiveWorkoutMiniBanner> createState() =>
      _ActiveWorkoutMiniBannerState();
}

class _ActiveWorkoutMiniBannerState extends State<_ActiveWorkoutMiniBanner> {
  Timer? _ticker;
  int _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        });
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final elapsed = widget.detail.workout.computeElapsedSeconds(_nowMs);
    final restRem = widget.detail.workout.computeRestRemainingSeconds(_nowMs);

    return Material(
      color: scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: () => context.push('/workout/active'),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.primary, width: 2)),
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: widget.detail.workout.isPaused
                      ? AppColors.warning
                      : AppColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.detail.workout.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      restRem > 0
                          ? 'Elapsed ${UnitConverter.formatClockDuration(elapsed)} • Rest ${UnitConverter.formatClockDuration(restRem)}'
                          : '${widget.detail.completedSetCount} sets • ${UnitConverter.formatClockDuration(elapsed)}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontFeatures: AppTypography.tabular),
                    ),
                  ],
                ),
              ),
              FilledButton.tonal(
                onPressed: () => context.push('/workout/active'),
                child: const Text('Resume'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
