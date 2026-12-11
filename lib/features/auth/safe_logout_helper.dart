import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';

/// Shared logout workflow guaranteeing pending data is synchronized before
/// clearing session tokens, and never losing offline data when backend is asleep/offline.
Future<bool> performSafeSignOutFlow(BuildContext context, WidgetRef ref) async {
  final syncService = ref.read(cloudAuthSyncServiceProvider);
  final status = await syncService.getSyncStatus(includeLocalCount: false);

  if (status.totalPendingOrFailed > 0 && context.mounted) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text('Synchronizing pending records before sign out...'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  final outcome = await syncService.attemptSignOutSafely();
  if (status.totalPendingOrFailed > 0 && context.mounted) {
    Navigator.of(context, rootNavigator: true).pop();
  }

  if (outcome.signedOut) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(outcome.message)),
      );
      context.go('/login');
    }
    return true;
  }

  if (!outcome.pendingBlocked || !context.mounted) {
    return false;
  }

  final choice = await showDialog<_OfflineLogoutChoice>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cloud_off_rounded, size: 22),
            SizedBox(width: AppSpacing.sm),
            Expanded(child: Text('Pending Data Not Uploaded')),
          ],
        ),
        content: Text(
          '${outcome.pendingPreservedCount} pending record(s) could not be '
          'synchronized yet because the cloud server is offline or waking up.\n\n'
          'Your local workouts, food logs, and pending sync queue will NOT be deleted. '
          'You can retry uploading now or sign out safely while keeping everything '
          'stored locally for your account.',
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(_OfflineLogoutChoice.cancel),
            child: const Text('Stay Signed In'),
          ),
          OutlinedButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_OfflineLogoutChoice.preserveAndSignOut),
            child: const Text('Sign Out Offline (Keep Data)'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(_OfflineLogoutChoice.retry),
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: const Text('Retry Sync & Sign Out'),
          ),
        ],
      );
    },
  );

  if (choice == _OfflineLogoutChoice.retry && context.mounted) {
    return performSafeSignOutFlow(context, ref);
  }
  if (choice == _OfflineLogoutChoice.preserveAndSignOut && context.mounted) {
    final forced = await syncService.attemptSignOutSafely(
      forceOfflinePreserve: true,
    );
    if (forced.signedOut && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(forced.message)),
      );
      context.go('/login');
      return true;
    }
  }
  return false;
}

enum _OfflineLogoutChoice { cancel, retry, preserveAndSignOut }
