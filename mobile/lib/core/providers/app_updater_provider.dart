import 'package:app_updater/app_updater.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';

/// Updates come from this app's own GitHub Releases, which .github/workflows/release.yml publishes.
final appUpdaterProvider = Provider<AppUpdater>((ref) {
  final updater = AppUpdater(
    const UpdaterConfig(appName: 'IRONLOG', owner: 'Vasanthan-2005', repository: 'IronLog'),
    busyReason: () => ref.read(activeWorkoutProvider).value == null
        ? null
        : 'Finish your workout first. The app closes while it is updated.',
  );
  ref.onDispose(updater.dispose);
  return updater;
});
