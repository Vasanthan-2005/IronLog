import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/sync_models.dart';

Future<void> showSyncQueueInspectorSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => const SyncQueueInspectorSheet(),
);

/// What is saved on the phone but has not reached the cloud yet.
class SyncQueueInspectorSheet extends ConsumerStatefulWidget {
  const SyncQueueInspectorSheet({super.key});

  @override
  ConsumerState<SyncQueueInspectorSheet> createState() => _SyncQueueInspectorSheetState();
}

class _SyncQueueInspectorSheetState extends ConsumerState<SyncQueueInspectorSheet> {
  bool _sending = false;
  String? _message;

  Future<void> _sendNow() async {
    setState(() {
      _sending = true;
      _message = null;
    });
    String? message;
    try {
      message = (await ref.read(cloudAuthSyncServiceProvider).syncNow()).message;
    } catch (_) {
      message = 'This did not work. Your data is safe on this phone and is sent later.';
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _message = message;
        });
      }
    }
  }

  static IconData _icon(String entityType) => switch (entityType) {
    'workout' || 'workout_set' => Icons.fitness_center_rounded,
    'food_entry' || 'nutrition_targets' => Icons.restaurant_rounded,
    'body_measurement' || 'daily_activity' => Icons.monitor_weight_outlined,
    'profile' => Icons.person_outline_rounded,
    'user_settings' => Icons.tune_rounded,
    'exercise' => Icons.sports_gymnastics_rounded,
    _ => Icons.cloud_upload_outlined,
  };

  static String _time(int ms) => DateFormat(
    'MMM d, h:mm a',
  ).format(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = ref.watch(syncStatusProvider).value ?? const SyncStatusSnapshot();
    final items = ref.watch(syncQueueItemsProvider).value ?? const <SyncQueueItemInfo>[];
    final busy = _sending || status.isSyncing;
    final lastSync = status.lastSuccessfulSyncMs;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => CustomScrollView(
        controller: scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Waiting for the Cloud', style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    items.isEmpty
                        ? 'New entries are sent on their own.'
                        : 'Everything here is saved on this phone and is sent on its own.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (!status.isOnline) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text('No internet connection right now.', style: theme.textTheme.titleSmall),
                  ],
                  if (_message case final message?) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(message, style: theme.textTheme.titleSmall),
                  ],
                  if (items.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: busy ? 'Sending…' : 'Send Now',
                      icon: Icons.cloud_upload_outlined,
                      variant: AppButtonVariant.tonal,
                      onPressed: busy ? null : _sendNow,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverToBoxAdapter(
              child: AppEmptyState(
                icon: lastSync == null ? Icons.cloud_outlined : Icons.cloud_done_outlined,
                title: lastSync == null ? 'Not Synced Yet' : 'Nothing Is Waiting',
                message: lastSync == null
                    ? 'Sign in to keep your data in the cloud.'
                    : 'Last synced ${_time(lastSync)}.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
              sliver: SliverAppGroup(
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  return AppRow(
                    icon: _icon(item.entityType),
                    title: item.title,
                    subtitle: [
                      [
                        item.recordTypeLabel,
                        if (item.operation == 'delete') 'deleted',
                        _time(item.updatedAtMs),
                      ].join(' · '),
                      if (item.isFailed) 'Not sent yet. It is tried again.',
                    ].join('\n'),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
