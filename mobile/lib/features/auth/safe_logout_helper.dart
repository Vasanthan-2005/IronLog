import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';

/// Shared logout workflow guaranteeing pending data is synchronized before
/// clearing session tokens, and never losing offline data when backend is asleep/offline.
Future<bool> performSafeSignOutFlow(BuildContext context, WidgetRef ref) async {
  final syncService = ref.read(cloudAuthSyncServiceProvider);
  if (context.mounted) {
    unawaited(showDialog<void>(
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
                child: Text('Checking that everything is in the cloud...'),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  final outcome = await syncService.attemptSignOutSafely();
  if (context.mounted) {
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
            Expanded(child: Text('Not Everything Is in the Cloud')),
          ],
        ),
        content: Text(
          '${outcome.message}\n\n'
          '${outcome.pendingPreservedCount} change(s) exist only on this phone. If you sign out '
          'now, they are locked and return when you sign in to this account again on this '
          'phone. Do not uninstall the app before then.',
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
            child: const Text('Sign Out, Keep Changes Locked'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(_OfflineLogoutChoice.retry),
            icon: const Icon(Icons.sync_rounded, size: 18),
            label: const Text('Sync Again'),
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
