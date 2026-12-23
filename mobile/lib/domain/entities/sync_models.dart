import 'package:flutter/foundation.dart';

/// Persisted signed-in user session stored locally in SQLite so the app works
/// 100% offline once authenticated without repeated logins.
@immutable
class AuthSessionEntity {
  const AuthSessionEntity({
    required this.userId,
    required this.email,
    required this.displayName,
    this.photoUrl,
    this.role = 'user',
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAtMs,
    required this.signedInAtMs,
    required this.updatedAtMs,
  });

  final String userId;
  final String email;
  final String displayName;
  final String? photoUrl;
  final String role;
  final String accessToken;
  final String refreshToken;
  final int expiresAtMs;
  final int signedInAtMs;
  final int updatedAtMs;

  bool isAccessTokenExpired({int bufferMs = 60000}) {
    return DateTime.now().toUtc().millisecondsSinceEpoch + bufferMs >=
        expiresAtMs;
  }

  AuthSessionEntity copyWith({
    String? displayName,
    String? Function()? photoUrl,
    String? accessToken,
    String? refreshToken,
    int? expiresAtMs,
    int? updatedAtMs,
  }) {
    return AuthSessionEntity(
      userId: userId,
      email: email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
      role: role,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresAtMs: expiresAtMs ?? this.expiresAtMs,
      signedInAtMs: signedInAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// Explicit user-visible synchronization states required for resilient offline-first UI.
enum CloudSyncVisualState {
  savedLocally('Pending'),
  syncing('Syncing'),
  synced('Synced'),
  waitingForConnection('Pending'),
  syncFailed('Failed');

  const CloudSyncVisualState(this.label);
  final String label;
}

/// Live local synchronization health & queue summary shown in Settings & shell banners.
@immutable
class SyncStatusSnapshot {
  const SyncStatusSnapshot({
    this.pendingCount = 0,
    this.failedCount = 0,
    this.localDataCount = 0,
    this.lastSyncAttemptMs,
    this.lastSuccessfulSyncMs,
    this.lastSyncError,
    this.autoSyncNoonEnabled = true,
    this.isSyncing = false,
    this.isOnline = true,
    this.isAuthenticated = true,
    this.restorePending = false,
  });

  final int pendingCount;
  final int failedCount;
  final int localDataCount;
  final int? lastSyncAttemptMs;
  final int? lastSuccessfulSyncMs;
  final String? lastSyncError;
  final bool autoSyncNoonEnabled;
  final bool isSyncing;
  final bool isOnline;
  final bool isAuthenticated;

  /// Signed in, but the account's cloud data has not been loaded completely yet.
  final bool restorePending;

  bool get autoSyncEnabled => autoSyncNoonEnabled;

  int get totalPendingOrFailed => pendingCount + failedCount;

  CloudSyncVisualState get visualState {
    if (isSyncing) return CloudSyncVisualState.syncing;
    if (!isAuthenticated) return CloudSyncVisualState.savedLocally;
    if (!isOnline && totalPendingOrFailed > 0) {
      return CloudSyncVisualState.waitingForConnection;
    }
    if (restorePending) {
      if (!isOnline) return CloudSyncVisualState.waitingForConnection;
      return lastSyncError != null ? CloudSyncVisualState.syncFailed : CloudSyncVisualState.savedLocally;
    }
    if (failedCount > 0) {
      return CloudSyncVisualState.syncFailed;
    }
    if (pendingCount > 0) {
      return CloudSyncVisualState.savedLocally;
    }
    if (lastSyncError != null &&
        lastSyncError!.trim().isNotEmpty) {
      return CloudSyncVisualState.syncFailed;
    }
    if (lastSuccessfulSyncMs != null) {
      return CloudSyncVisualState.synced;
    }
    return CloudSyncVisualState.savedLocally;
  }
}

/// Result of attempting safe pre-logout synchronization.
@immutable
class LogoutOutcome {
  const LogoutOutcome({
    required this.signedOut,
    this.pendingBlocked = false,
    this.pendingPreservedCount = 0,
    this.message = '',
  });

  final bool signedOut;
  final bool pendingBlocked;
  final int pendingPreservedCount;
  final String message;
}

/// Detailed view model of an individual offline outbox record in SQLite `sync_queue`.
@immutable
class SyncQueueItemInfo {
  const SyncQueueItemInfo({
    required this.queueId,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.recordTypeLabel,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.updatedAtMs,
    required this.createdAtMs,
    this.attemptCount = 0,
    this.nextRetryAtMs = 0,
    this.lastError,
  });

  final String queueId;
  final String entityType;
  final String entityId;
  final String operation;
  final String recordTypeLabel;
  final String title;
  final String subtitle;
  final String status; // 'pending' | 'syncing' | 'failed' | 'synced'
  final int updatedAtMs;
  final int createdAtMs;
  final int attemptCount;
  final int nextRetryAtMs;
  final String? lastError;

  bool get isFailed => status == 'failed';
  bool get isSyncing => status == 'syncing';
}

/// Outcome of a scheduled or manual cloud synchronization cycle.
@immutable
class SyncRunResult {
  const SyncRunResult({
    required this.success,
    required this.syncedCount,
    required this.remainingPendingCount,
    this.skippedOffline = false,
    this.skippedUnauthenticated = false,
    this.message = '',
  });

  final bool success;
  final int syncedCount;
  final int remainingPendingCount;
  final bool skippedOffline;
  final bool skippedUnauthenticated;
  final String message;
}
