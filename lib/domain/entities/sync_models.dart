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

/// Live local synchronization health & queue summary shown in Settings.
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
  });

  final int pendingCount;
  final int failedCount;
  final int localDataCount;
  final int? lastSyncAttemptMs;
  final int? lastSuccessfulSyncMs;
  final String? lastSyncError;
  final bool autoSyncNoonEnabled;
  final bool isSyncing;

  int get totalPendingOrFailed => pendingCount + failedCount;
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
