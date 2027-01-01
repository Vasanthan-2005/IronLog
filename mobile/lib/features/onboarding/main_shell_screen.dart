import 'package:app_updater/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/app_updater_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/utils/unit_converter.dart';
import 'package:ironlog/core/widgets/every_second.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/features/settings/settings_screen.dart';
import 'package:ironlog/features/settings/sync_queue_inspector_sheet.dart';

/// The five main pages with the bar that switches between them.
class MainShellScreen extends StatelessWidget {
  const MainShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: navigationShell),
          const _UpdateNotice(),
          const _SyncProblem(),
          const _AutoFinishedWorkout(),
          const _RunningWorkout(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outline.withValues(alpha: 0.65))),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (index) =>
              navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.fitness_center_outlined),
              selectedIcon: Icon(Icons.fitness_center_rounded),
              label: 'Workouts',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Statistics',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

/// Says by itself that there is a new version: once in a dialog and after that in one line. Never
/// during a workout.
class _UpdateNotice extends ConsumerWidget {
  const _UpdateNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until this is loaded, a running workout would not be known.
    final isWorkoutKnown = ref.watch(activeWorkoutProvider).hasValue;
    final updater = ref.watch(appUpdaterProvider);
    return UpdateAnnouncer(updater, enabled: isWorkoutKnown, child: UpdateBanner(updater));
  }
}

/// Shown when changes do not reach the cloud by themselves. While syncing just works there is
/// nothing to see; the settings say when it last did.
class _SyncProblem extends ConsumerWidget {
  const _SyncProblem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value;
    if (status == null || !status.isAuthenticated) return const SizedBox.shrink();
    final state = status.visualState;
    final isStuck = status.totalPendingOrFailed > 0 && !status.autoSyncEnabled && !status.isSyncing;
    final isOffline = state == CloudSyncVisualState.waitingForConnection;
    final hasFailed = state == CloudSyncVisualState.syncFailed;
    if (!isStuck && !isOffline && !hasFailed && !status.restorePending) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: () => showSyncQueueInspectorSheet(context),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xxs),
          child: Row(
            children: [
              Icon(
                hasFailed ? Icons.cloud_off_rounded : (isOffline ? Icons.wifi_off_rounded : Icons.cloud_queue_rounded),
                size: 18,
                color: hasFailed ? scheme.error : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  status.restorePending && status.isSyncing ? 'Loading your data from the cloud' : syncText(status),
                  style: theme.textTheme.bodySmall!.copyWith(color: scheme.onSurface),
                ),
              ),
              TextButton(
                onPressed: status.isSyncing ? null : () => ref.read(cloudAuthSyncServiceProvider).syncNow(),
                child: Text(status.isSyncing ? 'Syncing…' : 'Try Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Says once that a forgotten workout was finished, and where it is now.
class _AutoFinishedWorkout extends ConsumerWidget {
  const _AutoFinishedWorkout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(autoFinishedWorkoutProvider).value;
    if (workout == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    void seen() => ref.read(workoutRepositoryProvider).dismissAutoFinished();
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: scheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md, top: AppSpacing.xxs, bottom: AppSpacing.xxs),
          child: Row(
            children: [
              Icon(Icons.timer_off_outlined, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${workout.name} finished', style: theme.textTheme.titleSmall),
                    Text(
                      autoFinishedText(workout),
                      style: theme.textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  seen();
                  context.push('/history/${workout.workoutId}');
                },
                child: const Text('View'),
              ),
              IconButton(tooltip: 'Close', onPressed: seen, icon: const Icon(Icons.close_rounded, size: 20)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The way back to the workout that is running.
class _RunningWorkout extends ConsumerWidget {
  const _RunningWorkout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(activeWorkoutProvider).value;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: detail == null ? const SizedBox(width: double.infinity) : _RunningWorkoutBar(detail),
    );
  }
}

class _RunningWorkoutBar extends StatelessWidget {
  const _RunningWorkoutBar(this.detail);

  final WorkoutDetailEntity detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final workout = detail.workout;
    final sets = detail.completedSetCount;
    return Material(
      color: scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: () => context.push('/workout/active'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          child: Row(
            children: [
              Icon(workout.isPaused ? Icons.pause_rounded : Icons.fitness_center_rounded, color: scheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(workout.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                    EverySecond(
                      builder: (context, nowMs) {
                        final rest = workout.computeRestRemainingSeconds(nowMs);
                        return Text(
                          [
                            if (workout.isPaused) 'Paused',
                            UnitConverter.formatClockDuration(workout.computeElapsedSeconds(nowMs)),
                            if (rest > 0)
                              'Rest ${UnitConverter.formatClockDuration(rest)}'
                            else
                              sets == 1 ? '1 set' : '$sets sets',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall!.copyWith(fontFeatures: AppTypography.tabular),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              FilledButton(onPressed: () => context.push('/workout/active'), child: const Text('Resume')),
            ],
          ),
        ),
      ),
    );
  }
}
