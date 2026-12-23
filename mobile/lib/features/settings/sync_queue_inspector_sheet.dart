import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/sync_models.dart';

Future<void> showSyncQueueInspectorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const SyncQueueInspectorSheet(),
  );
}

class SyncQueueInspectorSheet extends ConsumerStatefulWidget {
  const SyncQueueInspectorSheet({super.key});

  @override
  ConsumerState<SyncQueueInspectorSheet> createState() =>
      _SyncQueueInspectorSheetState();
}

class _SyncQueueInspectorSheetState
    extends ConsumerState<SyncQueueInspectorSheet> {
  final Set<String> _retryingIds = {};
  bool _retryingAll = false;
  String? _bannerMsg;

  Future<void> _retryAll() async {
    setState(() {
      _retryingAll = true;
      _bannerMsg = null;
    });
    try {
      final res = await ref.read(cloudAuthSyncServiceProvider).syncNow();
      if (mounted) {
        setState(() => _bannerMsg = res.message);
      }
    } finally {
      if (mounted) setState(() => _retryingAll = false);
    }
  }

  Future<void> _retrySingle(SyncQueueItemInfo item) async {
    setState(() {
      _retryingIds.add(item.queueId);
      _bannerMsg = null;
    });
    try {
      final res = await ref
          .read(cloudAuthSyncServiceProvider)
          .retrySyncQueueItem(item.queueId);
      if (mounted) {
        setState(() => _bannerMsg = '${item.title}: ${res.message}');
      }
    } finally {
      if (mounted) setState(() => _retryingIds.remove(item.queueId));
    }
  }

  IconData _iconForType(String entityType) {
    return switch (entityType) {
      'workout' || 'workout_set' => Icons.fitness_center_rounded,
      'food_entry' || 'nutrition_targets' => Icons.restaurant_outlined,
      'body_measurement' || 'daily_activity' => Icons.monitor_weight_outlined,
      'profile' => Icons.person_outline_rounded,
      'user_settings' => Icons.tune_rounded,
      'exercise' => Icons.sports_gymnastics_rounded,
      _ => Icons.sync_alt_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status =
        ref.watch(syncStatusProvider).asData?.value ?? const SyncStatusSnapshot();
    final queueAsync = ref.watch(syncQueueItemsProvider);
    final items = queueAsync.asData?.value ?? const <SyncQueueItemInfo>[];
    final df = DateFormat('MMM d, y · h:mm a');

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(Icons.cloud_sync_outlined, color: scheme.primary),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pending Cloud Sync Queue',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${status.visualState.label} · ${items.length} queued record${items.length == 1 ? '' : 's'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: (_retryingAll || status.isSyncing || items.isEmpty)
                        ? null
                        : _retryAll,
                    icon: (_retryingAll || status.isSyncing)
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 17),
                    label: Text(
                      (_retryingAll || status.isSyncing)
                          ? 'Syncing'
                          : 'Retry Sync',
                    ),
                  ),
                ],
              ),
              if (_bannerMsg != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text(_bannerMsg!, style: theme.textTheme.bodySmall),
                ),
              ],
              if (!status.isOnline) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 16,
                        color: Colors.amber.shade700,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      const Expanded(
                        child: Text(
                          'Offline mode — records stay safe in SQLite and sync automatically once online.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              status.lastSuccessfulSyncMs != null ? Icons.cloud_done_rounded : Icons.cloud_queue_rounded,
                              size: 46,
                              color: status.lastSuccessfulSyncMs != null ? Colors.green.shade500 : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              status.lastSuccessfulSyncMs != null ? 'Nothing waiting to upload' : 'Not synced yet',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              status.lastSuccessfulSyncMs != null
                                  ? 'Last confirmed by the cloud ${df.format(DateTime.fromMillisecondsSinceEpoch(status.lastSuccessfulSyncMs!, isUtc: true).toLocal())}'
                                  : 'Sign in to save your data to the cloud.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, idx) {
                          final item = items[idx];
                          final dt = DateTime.fromMillisecondsSinceEpoch(
                            item.updatedAtMs,
                            isUtc: true,
                          ).toLocal();
                          final (statusLabel, statusColor) = switch (item.status) {
                            'syncing' => ('Syncing', scheme.primary),
                            'failed' => ('Failed', scheme.error),
                            'synced' => ('Synced', Colors.green.shade500),
                            _ => ('Pending', Colors.amber.shade600),
                          };
                          final itemRetrying =
                              _retryingIds.contains(item.queueId) ||
                              item.isSyncing;

                          return AppCard(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _iconForType(item.entityType),
                                      size: 18,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        border: Border.all(
                                          color: statusColor.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: statusColor,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item.recordTypeLabel} (${item.operation == 'delete' ? 'Delete' : 'Save'}) · ${item.subtitle}',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${df.format(dt)} · ID ${item.entityId.length > 10 ? '${item.entityId.substring(0, 10)}…' : item.entityId}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: itemRetrying || status.isSyncing
                                          ? null
                                          : () => _retrySingle(item),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 15,
                                      ),
                                      label: Text(
                                        itemRetrying ? 'Retrying' : 'Retry',
                                      ),
                                    ),
                                  ],
                                ),
                                if (item.lastError != null &&
                                    item.lastError!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: scheme.error.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                    ),
                                    child: Text(
                                      'Reason (attempt ${item.attemptCount}): ${item.lastError}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: scheme.error),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
