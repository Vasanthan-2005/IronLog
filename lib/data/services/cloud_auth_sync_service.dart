import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/services/nutrition_vision_service.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:uuid/uuid.dart';

/// Offline-first Cloud Authentication, Outbox Queue Manager, and Daily Noon
/// Synchronization engine. Never uploads before an account exists or deletes local data.
class CloudAuthSyncService {
  CloudAuthSyncService(
    this._db, {
    this._connectivityProbe,
    this._httpClientFactory,
  });

  final AppDatabase _db;
  final Future<bool> Function()? _connectivityProbe;
  final HttpClient Function()? _httpClientFactory;

  static const _uuid = Uuid();
  static const MethodChannel _dailySyncChannel = MethodChannel(
    'com.ironlog.app/daily_sync',
  );

  final StreamController<bool> _syncActivityController =
      StreamController<bool>.broadcast();
  bool _isSyncing = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> hasInternetConnection() async {
    if (_connectivityProbe != null) return _connectivityProbe();
    try {
      final res = await InternetAddress.lookup(
        'example.com',
      ).timeout(const Duration(seconds: 4));
      return res.isNotEmpty && res.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<String> resolveBackendBaseUrl({String? overrideBaseUrl}) async {
    String? configured = overrideBaseUrl;
    if (configured == null || configured.trim().isEmpty) {
      final targetRow =
          await (_db.select(_db.nutritionTargets)
                ..where(
                  (t) => t.id.equals(AppDatabase.defaultNutritionTargetsId),
                ))
              .getSingleOrNull();
      configured = targetRow?.nutritionApiBaseUrl;
    }
    final raw = (configured?.trim().isNotEmpty == true)
        ? configured!.trim()
        : kCompiledNutritionApiBaseUrl.trim();
    if (raw.isEmpty) return '';
    var normalized = raw.replaceAll(RegExp(r'/+$'), '');
    normalized = normalized.replaceFirst(
      RegExp(r'/health$', caseSensitive: false),
      '',
    );
    final lower = normalized.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      final hostPart = normalized.split('/').first.split(':').first;
      final isLocal = _isLocalHost(hostPart);
      normalized = '${isLocal ? 'http' : 'https'}://$normalized';
    } else if (lower.startsWith('http://')) {
      final parsed = Uri.tryParse(normalized);
      if (parsed != null && !_isLocalHost(parsed.host)) {
        if (parsed.host.toLowerCase().endsWith('.onrender.com') ||
            !parsed.hasPort) {
          normalized = parsed.replace(scheme: 'https').toString();
        }
      }
    }
    return normalized;
  }

  static bool _isLocalHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' ||
        h == '127.0.0.1' ||
        h == '10.0.2.2' ||
        h.endsWith('.local')) {
      return true;
    }
    if (h.startsWith('192.168.') || h.startsWith('10.')) return true;
    final m172 = RegExp(r'^172\.(\d+)\.').firstMatch(h);
    if (m172 != null) {
      final second = int.tryParse(m172.group(1)!) ?? 0;
      if (second >= 16 && second <= 31) return true;
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Reactive Streams (SQLite-backed offline state)
  // ---------------------------------------------------------------------------

  AuthSessionEntity _mapSession(AuthSession row) => AuthSessionEntity(
    userId: row.userId,
    email: row.email,
    displayName: row.displayName,
    photoUrl: row.photoUrl,
    role: row.role,
    accessToken: row.accessToken,
    refreshToken: row.refreshToken,
    expiresAtMs: row.expiresAtMs,
    signedInAtMs: row.signedInAtMs,
    updatedAtMs: row.updatedAtMs,
  );

  Future<AuthSessionEntity?> getCurrentSession() async {
    final row = await (_db.select(
      _db.authSessions,
    )..where((t) => t.id.equals(AppDatabase.currentSessionId))).getSingleOrNull();
    return row == null ? null : _mapSession(row);
  }

  Stream<AuthSessionEntity?> watchCurrentSession() {
    return (_db.select(_db.authSessions)
          ..where((t) => t.id.equals(AppDatabase.currentSessionId)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapSession(row));
  }

  Future<int> _countMappableLocalRecords() async {
    final row = await _db
        .customSelect(
          '''
          SELECT (
            (SELECT COUNT(*) FROM workouts WHERE status = ?) +
            (SELECT COUNT(*) FROM food_entries) +
            (SELECT COUNT(*) FROM body_measurements) +
            (SELECT COUNT(*) FROM exercises WHERE is_custom = 1)
          ) AS cnt;
          ''',
          variables: [Variable.withString(WorkoutStatus.completed.dbValue)],
        )
        .getSingle();
    return row.read<int>('cnt');
  }

  Future<SyncStatusSnapshot> getSyncStatus({bool includeLocalCount = true}) async {
    final session = await getCurrentSession();
    final meta = await (_db.select(_db.syncMetadata)
          ..where((t) => t.id.equals(AppDatabase.globalSyncMetadataId)))
        .getSingleOrNull();
    if (session == null) {
      final localDataCount = includeLocalCount
          ? await _countMappableLocalRecords()
          : 0;
      return SyncStatusSnapshot(
        pendingCount: 0,
        failedCount: 0,
        localDataCount: localDataCount,
        lastSyncAttemptMs: meta?.lastSyncAttemptMs,
        lastSuccessfulSyncMs: meta?.lastSuccessfulSyncMs,
        lastSyncError: meta?.lastSyncError,
        autoSyncNoonEnabled: meta?.autoSyncNoonEnabled ?? true,
        isSyncing: _isSyncing,
      );
    }
    final queueRows = await _db.select(_db.syncQueue).get();
    var pending = 0;
    var failed = 0;
    for (final q in queueRows) {
      if (q.status == 'failed') {
        failed++;
      } else {
        pending++;
      }
    }
    return SyncStatusSnapshot(
      pendingCount: pending,
      failedCount: failed,
      localDataCount: 0,
      lastSyncAttemptMs: meta?.lastSyncAttemptMs,
      lastSuccessfulSyncMs: meta?.lastSuccessfulSyncMs,
      lastSyncError: meta?.lastSyncError,
      autoSyncNoonEnabled: meta?.autoSyncNoonEnabled ?? true,
      isSyncing: _isSyncing,
    );
  }

  Stream<SyncStatusSnapshot> watchSyncStatus() {
    final controller = StreamController<SyncStatusSnapshot>();
    StreamSubscription<dynamic>? subDb;
    StreamSubscription<bool>? subSync;

    Future<void> emitLatest() async {
      if (controller.isClosed) return;
      try {
        final snap = await getSyncStatus();
        if (!controller.isClosed) controller.add(snap);
      } catch (_) {}
    }

    subDb = _db
        .customSelect(
          'SELECT COUNT(*) AS cnt FROM sync_queue;',
          readsFrom: {_db.syncQueue, _db.syncMetadata, _db.authSessions},
        )
        .watch()
        .listen((_) => emitLatest());
    subSync = _syncActivityController.stream.listen((_) => emitLatest());

    controller.onListen = emitLatest;
    controller.onCancel = () async {
      await subDb?.cancel();
      await subSync?.cancel();
      await controller.close();
    };
    return controller.stream;
  }

  // ---------------------------------------------------------------------------
  // Manual Email/Password Registration & Login (No Cloud Upload Before Account)
  // ---------------------------------------------------------------------------

  Future<({AuthSessionEntity session, SyncRunResult initialSync})>
  registerAccount({
    required String email,
    required String password,
    String displayName = '',
    String? customBackendUrl,
    bool pushExistingDataImmediately = true,
  }) async {
    final normEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normEmail)) {
      throw const ValidationFailure('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const ValidationFailure(
        'Password must be at least 6 characters long.',
      );
    }

    final online = await hasInternetConnection();
    if (!online) {
      throw const OfflineConnectivityFailure(
        "You're offline. Creating a cloud account requires an internet connection, "
        'and all your local workouts & food logs stay safely saved offline.',
      );
    }

    final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
    if (baseUrl.isEmpty) {
      throw const ValidationFailure(
        'Configure your Backend Server URL in Nutrition Settings before creating an account.',
      );
    }

    final resp = await _postJson(
      uri: Uri.parse('$baseUrl/api/v1/auth/register'),
      body: {
        'email': normEmail,
        'password': password,
        'displayName': displayName.trim(),
      },
    );
    final session = await _persistAuthResponse(
      resp,
      fallbackDisplayName: displayName.trim(),
    );

    final initialSync = pushExistingDataImmediately
        ? await runDueSyncIfNeeded(
            forceImmediate: true,
            triggerSource: 'account_registration',
            customBackendUrl: customBackendUrl,
          )
        : SyncRunResult(
            success: true,
            syncedCount: 0,
            remainingPendingCount: (await getSyncStatus()).totalPendingOrFailed,
            message: 'Account created and local data mapped for sync.',
          );
    return (session: session, initialSync: initialSync);
  }

  Future<({AuthSessionEntity session, SyncRunResult initialSync})>
  signInWithEmailPassword({
    required String email,
    required String password,
    String? customBackendUrl,
    bool pushExistingDataImmediately = true,
  }) async {
    final normEmail = email.trim().toLowerCase();
    if (normEmail.isEmpty || password.isEmpty) {
      throw const ValidationFailure('Email and password are required.');
    }

    final online = await hasInternetConnection();
    if (!online) {
      throw const OfflineConnectivityFailure(
        "You're offline. Signing in requires an internet connection, "
        'but your workouts and nutrition continue working offline.',
      );
    }

    final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
    if (baseUrl.isEmpty) {
      throw const ValidationFailure(
        'Configure your Backend Server URL in Nutrition Settings before signing in.',
      );
    }

    final resp = await _postJson(
      uri: Uri.parse('$baseUrl/api/v1/auth/login'),
      body: {
        'email': normEmail,
        'password': password,
      },
    );
    final session = await _persistAuthResponse(resp);

    final initialSync = pushExistingDataImmediately
        ? await runDueSyncIfNeeded(
            forceImmediate: true,
            triggerSource: 'account_login',
            customBackendUrl: customBackendUrl,
          )
        : SyncRunResult(
            success: true,
            syncedCount: 0,
            remainingPendingCount: (await getSyncStatus()).totalPendingOrFailed,
            message: 'Signed in and local data mapped for sync.',
          );
    return (session: session, initialSync: initialSync);
  }

  Future<AuthSessionEntity> _persistAuthResponse(
    Map<String, dynamic> resp, {
    String fallbackDisplayName = '',
  }) async {
    final userMap = resp['user'] as Map<String, dynamic>? ?? const {};
    final userId = userMap['userId'] as String? ?? '';
    final email = userMap['email'] as String? ?? '';
    final displayName = (userMap['displayName'] as String?)?.trim().isNotEmpty == true
        ? (userMap['displayName'] as String).trim()
        : (fallbackDisplayName.isNotEmpty ? fallbackDisplayName : 'Athlete');
    final accessToken = resp['accessToken'] as String? ?? '';
    final refreshToken = resp['refreshToken'] as String? ?? '';
    final expiresAtMs = (resp['expiresAtMs'] as num?)?.toInt() ?? 0;

    if (userId.isEmpty || accessToken.isEmpty || refreshToken.isEmpty) {
      throw const NetworkApiFailure(
        'Invalid authentication response from server.',
      );
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await getCurrentSession();

    await _db
        .into(_db.authSessions)
        .insertOnConflictUpdate(
          AuthSessionsCompanion.insert(
            id: AppDatabase.currentSessionId,
            userId: userId,
            email: email,
            displayName: displayName,
            photoUrl: Value(userMap['photoUrl'] as String?),
            role: Value(userMap['role'] as String? ?? 'user'),
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAtMs: expiresAtMs,
            signedInAtMs: existing?.signedInAtMs ?? now,
            updatedAtMs: now,
          ),
        );

    await enqueueExistingBaselineIfNeeded(userId: userId);
    await configurePlatformNoonSync();

    final saved = await getCurrentSession();
    return saved!;
  }

  Future<void> signOut({String? customBackendUrl}) async {
    final session = await getCurrentSession();
    if (session != null) {
      try {
        final baseUrl =
            await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
        if (baseUrl.isNotEmpty && await hasInternetConnection()) {
          await _postJson(
            uri: Uri.parse('$baseUrl/api/v1/auth/logout'),
            body: {'refreshToken': session.refreshToken},
          );
        }
      } catch (_) {}
    }
    await (_db.delete(
      _db.authSessions,
    )..where((t) => t.id.equals(AppDatabase.currentSessionId))).go();
    // Clear un-synced queue and disarm background schedule until a user signs in again.
    await _db.delete(_db.syncQueue).go();
    await configurePlatformNoonSync();
  }

  Future<AuthSessionEntity?> _ensureValidAccessToken(String baseUrl) async {
    final session = await getCurrentSession();
    if (session == null) return null;
    if (!session.isAccessTokenExpired()) return session;

    try {
      final resp = await _postJson(
        uri: Uri.parse('$baseUrl/api/v1/auth/refresh'),
        body: {'refreshToken': session.refreshToken},
      );
      return await _persistAuthResponseForRefresh(resp, session);
    } on AppFailure catch (e) {
      await _recordSyncError('Session refresh failed: ${e.message}');
      rethrow;
    }
  }

  Future<AuthSessionEntity> _persistAuthResponseForRefresh(
    Map<String, dynamic> resp,
    AuthSessionEntity current,
  ) async {
    final accessToken = resp['accessToken'] as String? ?? '';
    final refreshToken = resp['refreshToken'] as String? ?? '';
    final expiresAtMs = (resp['expiresAtMs'] as num?)?.toInt() ?? 0;
    if (accessToken.isEmpty || refreshToken.isEmpty) {
      throw const NetworkApiFailure(
        'Invalid token refresh response from server.',
      );
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.authSessions)
        .insertOnConflictUpdate(
          AuthSessionsCompanion.insert(
            id: AppDatabase.currentSessionId,
            userId: current.userId,
            email: current.email,
            displayName: current.displayName,
            photoUrl: Value(current.photoUrl),
            role: Value(current.role),
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAtMs: expiresAtMs,
            signedInAtMs: current.signedInAtMs,
            updatedAtMs: now,
          ),
        );
    final saved = await getCurrentSession();
    return saved!;
  }

  // ---------------------------------------------------------------------------
  // Daily 12:00 PM Local Synchronization & Retry Engine
  // ---------------------------------------------------------------------------

  /// Returns today's or yesterday's most recent 12:00 PM boundary in local time.
  static DateTime mostRecentNoonBoundary(DateTime localNow) {
    final todayNoon = DateTime(localNow.year, localNow.month, localNow.day, 12);
    if (!localNow.isBefore(todayNoon)) {
      return todayNoon;
    }
    return DateTime(localNow.year, localNow.month, localNow.day - 1, 12);
  }

  static bool isDailyNoonSyncDue({
    required DateTime localNow,
    required int? lastSuccessfulSyncMs,
    required bool autoSyncEnabled,
    required int pendingOrFailedCount,
    int nativeDueFlagMs = 0,
  }) {
    if (!autoSyncEnabled) return false;
    if (pendingOrFailedCount <= 0 && nativeDueFlagMs <= 0) return false;
    if (nativeDueFlagMs > 0) return true;
    final boundaryMs =
        mostRecentNoonBoundary(localNow).toUtc().millisecondsSinceEpoch;
    return lastSuccessfulSyncMs == null || lastSuccessfulSyncMs < boundaryMs;
  }

  Future<void> configurePlatformNoonSync() async {
    final session = await getCurrentSession();
    final meta = await (_db.select(_db.syncMetadata)
          ..where((t) => t.id.equals(AppDatabase.globalSyncMetadataId)))
        .getSingleOrNull();
    final enabled = session != null && (meta?.autoSyncNoonEnabled ?? true);
    if (_isAndroid) {
      try {
        await _dailySyncChannel.invokeMethod<void>('scheduleNoonSync', {
          'enabled': enabled,
        });
      } catch (_) {}
    }
  }

  Future<void> setAutoNoonSyncEnabled(bool enabled) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            id: const Value(AppDatabase.globalSyncMetadataId),
            autoSyncNoonEnabled: Value(enabled),
            updatedAtMs: Value(now),
          ),
        );
    await configurePlatformNoonSync();
  }

  /// Enqueues and maps all existing local offline records exclusively once an
  /// account exists (`userId`) so prior workouts, exercises, foods & profile
  /// map cleanly to that cloud account without pre-account uploads.
  Future<int> enqueueExistingBaselineIfNeeded({String? userId}) async {
    final targetUserId = userId ?? (await getCurrentSession())?.userId;
    if (targetUserId == null || targetUserId.isEmpty) {
      return 0;
    }

    final outbox = SyncOutboxWriter(_db);
    await _db.delete(_db.syncQueue).go();
    var count = 0;

    final settingsRepo = SettingsRepositoryImpl(_db);
    final profile = await settingsRepo.ensureProfile();
    await outbox.enqueueMapped(
      userId: targetUserId,
      entityType: 'profile',
      entityId: profile.id,
      payload: SyncOutboxWriter.serializeProfile(profile),
      recordUpdatedAtMs: profile.updatedAtMs,
    );
    count++;

    final nutRepo = NutritionRepositoryImpl(_db);
    final targets = await nutRepo.getNutritionTargets();
    await outbox.enqueueMapped(
      userId: targetUserId,
      entityType: 'nutrition_targets',
      entityId: targets.id,
      payload: SyncOutboxWriter.serializeNutritionTargets(targets),
      recordUpdatedAtMs: targets.updatedAtMs,
    );
    count++;

    final customExRows = await (_db.select(_db.exercises)
          ..where((t) => t.isCustom.equals(true)))
        .get();
    for (final ex in customExRows) {
      await outbox.enqueueMapped(
        userId: targetUserId,
        entityType: 'exercise',
        entityId: ex.id,
        payload: {
          'id': ex.id,
          'name': ex.name,
          'exerciseType': ex.exerciseType,
          'equipment': ex.equipment,
          'primaryMuscleId': ex.primaryMuscleId,
          'isCustom': true,
        },
        recordUpdatedAtMs: ex.updatedAtMs,
      );
      count++;
    }

    final completedRows = await (_db.select(_db.workouts)
          ..where((t) => t.status.equals(WorkoutStatus.completed.dbValue)))
        .get();
    final workoutRepo = WorkoutRepositoryImpl(
      _db,
      PersonalRecordRepositoryImpl(_db),
    );
    for (final w in completedRows) {
      final detail = await workoutRepo.getWorkoutDetail(w.id);
      await outbox.enqueueMapped(
        userId: targetUserId,
        entityType: 'workout',
        entityId: w.id,
        payload: SyncOutboxWriter.serializeWorkoutDetail(detail),
        recordUpdatedAtMs: w.updatedAtMs,
      );
      count++;
    }

    final foodRows = await _db.select(_db.foodEntries).get();
    for (final f in foodRows) {
      await outbox.enqueueMapped(
        userId: targetUserId,
        entityType: 'food_entry',
        entityId: f.id,
        payload: {
          'id': f.id,
          'loggedDateKey': f.loggedDateKey,
          'loggedAtMs': f.loggedAtMs,
          'mealCategory': f.mealType,
          'foodId': f.foodId,
          'foodName': f.foodName,
          'quantity': f.quantity,
          'unit': f.unit,
          'estimatedGrams': f.estimatedGrams,
          'caloriesKcal': f.caloriesKcal,
          'proteinGrams': f.proteinGrams,
          'carbsGrams': f.carbsGrams,
          'fatGrams': f.fatGrams,
          'fiberGrams': f.fiberGrams,
          'source': f.source,
          'isEstimated': f.isEstimated,
          'notes': f.notes,
        },
        recordUpdatedAtMs: f.updatedAtMs,
      );
      count++;
    }

    final measRows = await _db.select(_db.bodyMeasurements).get();
    for (final m in measRows) {
      final dk = nutritionDateKey(
        DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal(),
      );
      await outbox.enqueueMapped(
        userId: targetUserId,
        entityType: 'daily_activity',
        entityId: dk,
        payload: {
          'dateKey': dk,
          'bodyWeightGrams': m.bodyWeightGrams,
          'notes': m.notes,
        },
        recordUpdatedAtMs: m.updatedAtMs,
      );
      count++;
    }

    _syncActivityController.add(false);
    return count;
  }

  Future<SyncRunResult> syncNow({String? customBackendUrl}) {
    return runDueSyncIfNeeded(
      forceImmediate: true,
      triggerSource: 'manual',
      customBackendUrl: customBackendUrl,
    );
  }

  Future<SyncRunResult> runDueSyncIfNeeded({
    bool forceImmediate = false,
    String triggerSource = 'daily_noon_schedule',
    DateTime? nowOverrideLocal,
    String? customBackendUrl,
  }) async {
    if (_isSyncing) {
      final status = await getSyncStatus();
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: status.totalPendingOrFailed,
        message: 'Synchronization already in progress.',
      );
    }

    // Strict pre-account gate: check auth session BEFORE contacting backend or syncing.
    final session = await getCurrentSession();
    if (session == null) {
      return const SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: 0,
        skippedUnauthenticated: true,
        message: 'Create an account or sign in under Settings to push data to cloud.',
      );
    }
    final statusBefore = await getSyncStatus(includeLocalCount: false);

    var nativeDueMs = 0;
    if (!forceImmediate && _isAndroid) {
      try {
        nativeDueMs =
            await _dailySyncChannel.invokeMethod<int>('consumeDueSyncFlagMs') ??
            0;
      } catch (_) {}
    }

    if (!forceImmediate &&
        !isDailyNoonSyncDue(
          localNow: nowOverrideLocal ?? DateTime.now(),
          lastSuccessfulSyncMs: statusBefore.lastSuccessfulSyncMs,
          autoSyncEnabled: statusBefore.autoSyncNoonEnabled,
          pendingOrFailedCount: statusBefore.totalPendingOrFailed,
          nativeDueFlagMs: nativeDueMs,
        )) {
      return SyncRunResult(
        success: true,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        message: 'Sync up to date.',
      );
    }

    final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
    if (baseUrl.isEmpty) {
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        message: 'Backend Server URL not configured.',
      );
    }

    if (!await hasInternetConnection()) {
      await _recordSyncAttemptOnly(
        error: 'Device offline; pending records queued safely in SQLite.',
      );
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        skippedOffline: true,
        message: 'Device offline. Records saved locally and will sync when online.',
      );
    }

    _isSyncing = true;
    _syncActivityController.add(true);
    try {
      final activeSession = await _ensureValidAccessToken(baseUrl);
      if (activeSession == null) {
        return SyncRunResult(
          success: false,
          syncedCount: 0,
          remainingPendingCount: statusBefore.totalPendingOrFailed,
          skippedUnauthenticated: true,
          message: 'No authenticated session.',
        );
      }

      String tzName = 'UTC';
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tzName = info.identifier;
      } catch (_) {}

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final eligible = await (_db.select(_db.syncQueue)
            ..where(
              (t) => forceImmediate
                  ? t.id.isNotNull()
                  : t.nextRetryAtMs.isSmallerOrEqualValue(nowMs),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
          .get();

      if (eligible.isEmpty) {
        await _recordSyncSuccess(nowMs);
        final after = await getSyncStatus();
        return SyncRunResult(
          success: true,
          syncedCount: 0,
          remainingPendingCount: after.totalPendingOrFailed,
          message: 'Cloud already synchronized.',
        );
      }

      var syncedTotal = 0;
      const chunkSize = 80;
      for (var i = 0; i < eligible.length; i += chunkSize) {
        final chunk = eligible.sublist(
          i,
          min(i + chunkSize, eligible.length),
        );
        final batchId = _uuid.v4();
        final recordsPayload = <Map<String, dynamic>>[];
        for (final row in chunk) {
          Map<String, dynamic> decoded = const {};
          try {
            final parsed = jsonDecode(row.payloadJson);
            if (parsed is Map<String, dynamic>) decoded = parsed;
          } catch (_) {}
          recordsPayload.add({
            'queueId': row.id,
            'entityType': row.entityType,
            'entityId': row.entityId,
            'operation': row.operation,
            'updatedAtMs': row.recordUpdatedAtMs,
            'payload': decoded,
          });
        }

        try {
          final res = await _postJson(
            uri: Uri.parse('$baseUrl/api/v1/sync/push'),
            bearerToken: activeSession.accessToken,
            body: {
              'syncBatchId': batchId,
              'timezone': tzName,
              'triggerSource': triggerSource,
              'records': recordsPayload,
            },
          );
          final acked = (res['ackedIds'] as List<dynamic>? ?? const [])
              .map((e) => '$e')
              .toSet();
          final removeIds = acked.isEmpty
              ? chunk.map((c) => c.id).toList()
              : chunk
                  .where((c) => acked.contains(c.id))
                  .map((c) => c.id)
                  .toList();
          if (removeIds.isNotEmpty) {
            await (_db.delete(_db.syncQueue)
                  ..where((t) => t.id.isIn(removeIds)))
                .go();
            syncedTotal += removeIds.length;
          }
          // Un-acked records in a partial response stay queued with backoff.
          final unacked = chunk.where((c) => !removeIds.contains(c.id)).toList();
          for (final item in unacked) {
            await _markRetryBackoff(item, 'Server skipped item in partial batch');
          }
        } catch (e) {
          for (final item in chunk) {
            await _markRetryBackoff(item, e.toString());
          }
          await _recordSyncError(e.toString());
          final after = await getSyncStatus();
          return SyncRunResult(
            success: false,
            syncedCount: syncedTotal,
            remainingPendingCount: after.totalPendingOrFailed,
            message: 'Sync interrupted: $e',
          );
        }
      }

      await _recordSyncSuccess(DateTime.now().toUtc().millisecondsSinceEpoch);
      final after = await getSyncStatus();
      return SyncRunResult(
        success: true,
        syncedCount: syncedTotal,
        remainingPendingCount: after.totalPendingOrFailed,
        message: 'Synced $syncedTotal record(s) to cloud.',
      );
    } finally {
      _isSyncing = false;
      _syncActivityController.add(false);
    }
  }

  Future<void> _markRetryBackoff(SyncQueueData item, String err) async {
    final nextAttempt = item.attemptCount + 1;
    final delaySec = min(6 * 3600, 60 * (1 << min(nextAttempt - 1, 9)));
    final nextRetryMs =
        DateTime.now().toUtc().millisecondsSinceEpoch + delaySec * 1000;
    await (_db.update(_db.syncQueue)..where((t) => t.id.equals(item.id))).write(
      SyncQueueCompanion(
        attemptCount: Value(nextAttempt),
        nextRetryAtMs: Value(nextRetryMs),
        lastError: Value(err.length > 240 ? err.substring(0, 240) : err),
        status: const Value('failed'),
      ),
    );
  }

  Future<void> _recordSyncSuccess(int nowMs) async {
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            id: const Value(AppDatabase.globalSyncMetadataId),
            lastSyncAttemptMs: Value(nowMs),
            lastSuccessfulSyncMs: Value(nowMs),
            lastSyncError: const Value(null),
            updatedAtMs: Value(nowMs),
          ),
        );
  }

  Future<void> _recordSyncAttemptOnly({String? error}) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            id: const Value(AppDatabase.globalSyncMetadataId),
            lastSyncAttemptMs: Value(nowMs),
            lastSyncError: Value(error),
            updatedAtMs: Value(nowMs),
          ),
        );
  }

  Future<void> _recordSyncError(String error) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.syncMetadata)
        .insertOnConflictUpdate(
          SyncMetadataCompanion(
            id: const Value(AppDatabase.globalSyncMetadataId),
            lastSyncAttemptMs: Value(nowMs),
            lastSyncError: Value(
              error.length > 240 ? error.substring(0, 240) : error,
            ),
            updatedAtMs: Value(nowMs),
          ),
        );
  }

  Future<Map<String, dynamic>> _postJson({
    required Uri uri,
    required Map<String, dynamic> body,
    String? bearerToken,
  }) async {
    final isLocal = _isLocalHost(uri.host);
    final connectTimeout = isLocal
        ? const Duration(seconds: 8)
        : const Duration(seconds: 20);
    final reqTimeout = isLocal
        ? const Duration(seconds: 15)
        : const Duration(seconds: 45);
    final client = (_httpClientFactory ?? () => HttpClient())()
      ..connectionTimeout = connectTimeout;

    try {
      Future<({int status, String body, Uri? redirectUri})> sendOnce(
        Uri target,
      ) async {
        final req = await client.postUrl(target).timeout(reqTimeout);
        req.followRedirects = false;
        req.headers.set('Content-Type', 'application/json; charset=utf-8');
        req.headers.set('Accept', 'application/json');
        if (bearerToken != null && bearerToken.isNotEmpty) {
          req.headers.set('Authorization', 'Bearer $bearerToken');
        }
        req.add(utf8.encode(jsonEncode(body)));
        final res = await req.close().timeout(reqTimeout);
        final raw = await utf8.decodeStream(res).timeout(reqTimeout);
        Uri? nextTarget;
        if (res.statusCode == 301 ||
            res.statusCode == 302 ||
            res.statusCode == 307 ||
            res.statusCode == 308) {
          final loc = res.headers.value(HttpHeaders.locationHeader);
          if (loc != null && loc.isNotEmpty) nextTarget = target.resolve(loc);
        }
        return (status: res.statusCode, body: raw, redirectUri: nextTarget);
      }

      var currentUri = uri;
      var resp = await sendOnce(currentUri);
      var hops = 0;
      while (resp.redirectUri != null && hops < 3) {
        currentUri = resp.redirectUri!;
        resp = await sendOnce(currentUri);
        hops++;
      }

      Map<String, dynamic> decoded = const {};
      if (resp.body.trim().isNotEmpty) {
        final parsed = jsonDecode(resp.body);
        if (parsed is Map<String, dynamic>) decoded = parsed;
      }
      if (resp.status >= 200 && resp.status < 300) {
        return decoded;
      }
      final msg =
          decoded['error'] as String? ?? 'Cloud service returned HTTP ${resp.status}.';
      if (resp.status == 401 || resp.status == 403) {
        throw ValidationFailure(msg);
      }
      throw NetworkApiFailure(msg);
    } on SocketException catch (e) {
      throw NetworkApiFailure('Cloud server unreachable: ${e.message}');
    } on TimeoutException {
      throw const NetworkApiFailure('Cloud request timed out.');
    } finally {
      client.close(force: true);
    }
  }
}
