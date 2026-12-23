import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/nutrition_repository_impl.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/settings_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:uuid/uuid.dart';

/// Offline-first Cloud Authentication, Multi-User Vault Manager, and
/// Event-Driven Synchronization engine. Never uploads before an account exists,
/// never relies on a 12 PM fixed schedule, and never discards local data.
class CloudAuthSyncService {
  CloudAuthSyncService(
    this._db, {
    this._connectivityProbe,
    this._httpClientFactory,
    bool? enableBackgroundTimers,
  }) : _backgroundTimersAllowed = enableBackgroundTimers ??
            (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST'));

  final AppDatabase _db;
  final Future<bool> Function()? _connectivityProbe;
  final HttpClient Function()? _httpClientFactory;
  final bool _backgroundTimersAllowed;

  static const _uuid = Uuid();
  static const MethodChannel _dailySyncChannel = MethodChannel(
    'com.ironlog.app/daily_sync',
  );

  final StreamController<bool> _syncActivityController =
      StreamController<bool>.broadcast();
  final ValueNotifier<bool?> authStatusListenable = ValueNotifier<bool?>(null);

  StreamSubscription<String>? _mutationSub;
  Timer? _debounceSyncTimer;
  Timer? _retryBackoffTimer;
  Future<AuthSessionEntity?>? _refreshInFlight;
  bool _isSyncing = false;
  bool _lastKnownOnline = true;
  bool _disposed = false;
  DateTime? _lastWakePingAt;
  Future<bool>? _wakeInFlight;
  HttpClient? _sharedClient;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Triggers a lightweight non-blocking backend wake + Mongo cache warm on app open/resume
  /// even before sign-in so Render free-tier cold starts complete in the background.
  Future<bool> wakeBackend({
    String? customBackendUrl,
    bool force = false,
  }) async {
    if (_disposed) return false;
    final now = DateTime.now();
    if (!force &&
        _lastWakePingAt != null &&
        now.difference(_lastWakePingAt!) < const Duration(seconds: 90)) {
      return _lastKnownOnline;
    }
    if (_wakeInFlight != null) {
      return _wakeInFlight!;
    }
    final completer = _performWakePing(customBackendUrl: customBackendUrl);
    _wakeInFlight = completer.whenComplete(() {
      if (identical(_wakeInFlight, completer)) {
        _wakeInFlight = null;
      }
    });
    return _wakeInFlight!;
  }

  Future<bool> _performWakePing({String? customBackendUrl}) async {
    try {
      final baseUrl = await resolveBackendBaseUrl(
        overrideBaseUrl: customBackendUrl,
      );
      if (baseUrl.isEmpty) return false;
      final uri = Uri.tryParse('$baseUrl/health?warm=1');
      if (uri == null || !uri.hasScheme) return false;
      if (!await hasInternetConnection()) return false;

      _lastWakePingAt = DateTime.now();
      final isLocal = AppEnvConfig.isPrivateOrLocalHost(uri.host);
      final maxAttempts = isLocal ? 1 : 2;
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        if (_disposed) return false;
        final client = (_httpClientFactory ?? () => HttpClient())()
          ..connectionTimeout = Duration(seconds: isLocal ? 5 : 22);
        try {
          final req = await client
              .getUrl(uri)
              .timeout(Duration(seconds: isLocal ? 5 : 24));
          req.followRedirects = true;
          req.headers.set('Accept', 'application/json');
          final res = await req.close().timeout(
            Duration(seconds: isLocal ? 5 : 28),
          );
          await res.drain<void>();
          if (res.statusCode >= 200 && res.statusCode < 300) {
            return true;
          }
          if ((res.statusCode == 502 ||
                  res.statusCode == 503 ||
                  res.statusCode == 504) &&
              attempt + 1 < maxAttempts) {
            await Future<void>.delayed(const Duration(seconds: 2));
            continue;
          }
          return false;
        } on TimeoutException {
          if (attempt + 1 < maxAttempts) {
            await Future<void>.delayed(const Duration(seconds: 2));
            continue;
          }
          return false;
        } catch (_) {
          return false;
        } finally {
          client.close(force: true);
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasInternetConnection() async {
    bool online;
    if (_connectivityProbe != null) {
      online = await _connectivityProbe();
    } else {
      try {
        final res = await InternetAddress.lookup(
          'example.com',
        ).timeout(const Duration(seconds: 4));
        online = res.isNotEmpty && res.first.rawAddress.isNotEmpty;
      } catch (_) {
        online = false;
      }
    }
    _lastKnownOnline = online;
    return online;
  }

  void startEventDrivenSync() {
    if (_disposed || _mutationSub != null) return;
    unawaited(ensureSessionStatusLoaded());
    _mutationSub = SyncOutboxWriter.mutationStream.listen((_) {
      scheduleEventDrivenSync();
    });
    unawaited(configureEventDrivenPlatformSync());
  }

  void scheduleEventDrivenSync({
    Duration delay = const Duration(milliseconds: 900),
  }) {
    if (_disposed || !_backgroundTimersAllowed) return;
    _debounceSyncTimer?.cancel();
    _debounceSyncTimer = Timer(delay, () {
      if (_disposed) return;
      unawaited(runDueSyncIfNeeded(triggerSource: 'event_driven'));
    });
    unawaited(configureEventDrivenPlatformSync());
  }

  void _scheduleRetryTimerIfPending(SyncStatusSnapshot status) {
    _retryBackoffTimer?.cancel();
    if (_disposed ||
        !_backgroundTimersAllowed ||
        !status.isAuthenticated ||
        !status.autoSyncEnabled ||
        status.totalPendingOrFailed <= 0) {
      return;
    }
    unawaited(_startRetryTimer());
  }

  /// Runs again when the first waiting change is due: right away for an edit made
  /// during the last sync, after its backoff for one that failed.
  Future<void> _startRetryTimer() async {
    final session = await getCurrentSession();
    if (session == null) return;
    final due = (await _db.select(_db.syncQueue).get())
        .where((q) => _belongsTo(q, session.userId))
        .map((q) => q.nextRetryAtMs);
    if (due.isEmpty || _disposed) return;
    final waitMs = due.reduce(min) - DateTime.now().toUtc().millisecondsSinceEpoch;
    _retryBackoffTimer?.cancel();
    _retryBackoffTimer = Timer(Duration(milliseconds: waitMs.clamp(1000, 5 * 60 * 1000)), () {
      if (_disposed) return;
      unawaited(runDueSyncIfNeeded(triggerSource: 'event_retry'));
    });
  }

  /// Rows another account left on this phone wait for that account to sign in:
  /// they are neither sent, counted nor retried for the current one.
  static bool _belongsTo(SyncQueueData row, String userId) {
    const field = '"mappedUserId":"';
    final payload = row.payloadJson;
    return !payload.contains(field) ||
        payload.contains('$field$userId"') ||
        payload.contains('$field"');
  }

  void _dropClient() {
    _sharedClient?.close(force: true);
    _sharedClient = null;
  }

  void dispose() {
    _disposed = true;
    _debounceSyncTimer?.cancel();
    _retryBackoffTimer?.cancel();
    _dropClient();
    unawaited(_mutationSub?.cancel());
    authStatusListenable.dispose();
    if (!_syncActivityController.isClosed) {
      unawaited(_syncActivityController.close());
    }
  }

  Future<bool> ensureSessionStatusLoaded() async {
    if (_disposed) return false;
    final session = await getCurrentSession();
    final hasSession = session != null && session.userId.isNotEmpty;
    if (!_disposed && authStatusListenable.value != hasSession) {
      authStatusListenable.value = hasSession;
    }
    return hasSession;
  }

  Future<String> resolveBackendBaseUrl({String? overrideBaseUrl}) async {
    String? savedSettingsUrl;
    if (overrideBaseUrl == null || overrideBaseUrl.trim().isEmpty) {
      final targetRow =
          await (_db.select(_db.nutritionTargets)
                ..where(
                  (t) => t.id.equals(AppDatabase.defaultNutritionTargetsId),
                ))
              .getSingleOrNull();
      savedSettingsUrl = targetRow?.nutritionApiBaseUrl;
    }
    return AppEnvConfig.resolveBackendBaseUrl(
      overrideBaseUrl: overrideBaseUrl,
      savedSettingsUrl: savedSettingsUrl,
    );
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
    if (_disposed) return null;
    final row = await (_db.select(
      _db.authSessions,
    )..where((t) => t.id.equals(AppDatabase.currentSessionId))).getSingleOrNull();
    final mapped = row == null ? null : _mapSession(row);
    final hasSession = mapped != null && mapped.userId.isNotEmpty;
    if (!_disposed && authStatusListenable.value != hasSession) {
      authStatusListenable.value = hasSession;
    }
    return mapped;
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
        isOnline: _lastKnownOnline,
        isAuthenticated: false,
      );
    }
    final queueRows = await _db.select(_db.syncQueue).get();
    var pending = 0;
    var failed = 0;
    for (final q in queueRows) {
      if (!_belongsTo(q, session.userId)) continue;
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
      isOnline: _lastKnownOnline,
      isAuthenticated: true,
    );
  }

  Stream<SyncStatusSnapshot> watchSyncStatus() {
    final controller = StreamController<SyncStatusSnapshot>();
    StreamSubscription<dynamic>? subDb;
    StreamSubscription<bool>? subSync;

    Future<void> emitLatest() async {
      if (_disposed || controller.isClosed) return;
      try {
        final snap = await getSyncStatus();
        if (!_disposed && !controller.isClosed) controller.add(snap);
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

  SyncQueueItemInfo _describeQueueRow(
    SyncQueueData row, {
    required bool isSyncingActive,
  }) {
    Map<String, dynamic> payload = const {};
    try {
      final decoded = jsonDecode(row.payloadJson);
      if (decoded is Map<String, dynamic>) payload = decoded;
    } catch (_) {}

    final isDel = row.operation == 'delete';
    late final String typeLabel;
    late final String title;
    late final String subtitle;

    switch (row.entityType) {
      case 'workout':
        typeLabel = 'Workout Session';
        final rawName = (payload['name'] as String?)?.trim() ?? '';
        title = rawName.isNotEmpty ? rawName : 'Workout ${row.entityId.substring(0, min(8, row.entityId.length))}';
        final exList = payload['exercises'] as List<dynamic>? ?? const [];
        subtitle = isDel
            ? 'Pending deletion'
            : '${exList.length} exercise${exList.length == 1 ? '' : 's'}';
      case 'workout_set':
        typeLabel = 'Workout Set';
        final exName = (payload['exerciseName'] as String?)?.trim() ?? '';
        final wGrams = (payload['weightGrams'] as num?)?.toInt();
        final reps = (payload['reps'] as num?)?.toInt();
        final dur = (payload['durationSeconds'] as num?)?.toInt();
        title = exName.isNotEmpty ? '$exName Set' : 'Set ${row.entityId.substring(0, min(8, row.entityId.length))}';
        if (isDel) {
          subtitle = 'Pending set deletion';
        } else if (dur != null && dur > 0) {
          subtitle = '${dur}s duration';
        } else if (wGrams != null && wGrams > 0 && reps != null) {
          subtitle = '${(wGrams / 1000).toStringAsFixed(1)} kg × $reps reps';
        } else if (reps != null) {
          subtitle = '$reps reps';
        } else {
          subtitle = 'Set update';
        }
      case 'food_entry':
        typeLabel = 'Nutrition Entry';
        final fName = (payload['foodName'] as String?)?.trim() ?? '';
        final kcal = (payload['caloriesKcal'] as num?)?.round();
        final meal = (payload['mealCategory'] as String?) ?? '';
        title = fName.isNotEmpty ? fName : 'Food Log (${payload['loggedDateKey'] ?? ''})';
        subtitle = isDel
            ? 'Pending deletion'
            : '${kcal != null ? '$kcal kcal' : 'Calories'}${meal.isNotEmpty ? ' · $meal' : ''}';
      case 'body_measurement':
        typeLabel = 'Body Measurement';
        final bwG = (payload['bodyWeightGrams'] as num?)?.toInt();
        title = bwG != null
            ? 'Bodyweight ${(bwG / 1000).toStringAsFixed(1)} kg'
            : 'Body Composition Log';
        subtitle = isDel ? 'Pending deletion' : 'Biometric update';
      case 'daily_activity':
        typeLabel = 'Daily Activity';
        title = 'Activity ${payload['dateKey'] ?? row.entityId}';
        subtitle = isDel ? 'Pending deletion' : 'Daily wellness sync';
      case 'profile':
        typeLabel = 'Athlete Profile';
        title = (payload['displayName'] as String?)?.trim().isNotEmpty == true
            ? '${payload['displayName']} (Profile)'
            : 'Profile Preferences';
        subtitle = 'Profile & body goals update';
      case 'user_settings':
        typeLabel = 'App Settings';
        title = 'Preferences & Theme';
        subtitle = 'Units, timer & appearance config';
      case 'nutrition_targets':
        typeLabel = 'Macro Targets';
        final kcalT = (payload['caloriesKcal'] as num?)?.round();
        title = kcalT != null ? 'Daily Target · $kcalT kcal' : 'Nutrition Targets';
        subtitle = 'Calories & macro goals';
      case 'exercise':
        typeLabel = 'Custom Exercise';
        title = (payload['name'] as String?)?.trim().isNotEmpty == true
            ? '${payload['name']}'
            : 'Exercise Definition';
        subtitle = isDel ? 'Pending deletion' : 'Exercise catalog entry';
      default:
        typeLabel = row.entityType;
        title = row.entityId;
        subtitle = isDel ? 'Pending deletion' : 'Queued update';
    }

    // Only records in the request being sent are "syncing"; a row left in that
    // state by an app that was closed mid-send is simply waiting again.
    final effectiveStatus =
        row.status == 'syncing' && !isSyncingActive ? 'pending' : row.status;

    return SyncQueueItemInfo(
      queueId: row.id,
      entityType: row.entityType,
      entityId: row.entityId,
      operation: row.operation,
      recordTypeLabel: typeLabel,
      title: title,
      subtitle: subtitle,
      status: effectiveStatus,
      updatedAtMs: row.recordUpdatedAtMs,
      createdAtMs: row.createdAtMs,
      attemptCount: row.attemptCount,
      nextRetryAtMs: row.nextRetryAtMs,
      lastError: row.lastError,
    );
  }

  Future<List<SyncQueueItemInfo>> listSyncQueueItems() async {
    final session = await getCurrentSession();
    final rows = await (_db.select(_db.syncQueue)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAtMs)]))
        .get();
    final out = <SyncQueueItemInfo>[];
    for (final row in rows) {
      if (session != null && row.payloadJson.isNotEmpty) {
        try {
          final parsed = jsonDecode(row.payloadJson);
          if (parsed is Map<String, dynamic>) {
            final mappedUid = parsed['mappedUserId'] as String?;
            if (mappedUid != null &&
                mappedUid.isNotEmpty &&
                mappedUid != session.userId) {
              continue;
            }
          }
        } catch (_) {}
      }
      out.add(_describeQueueRow(row, isSyncingActive: _isSyncing));
    }
    return out;
  }

  Stream<List<SyncQueueItemInfo>> watchSyncQueueItems() {
    final controller = StreamController<List<SyncQueueItemInfo>>();
    StreamSubscription<dynamic>? subDb;
    StreamSubscription<bool>? subSync;

    Future<void> emitLatest() async {
      if (_disposed || controller.isClosed) return;
      try {
        final items = await listSyncQueueItems();
        if (!_disposed && !controller.isClosed) controller.add(items);
      } catch (_) {}
    }

    subDb = (_db.select(_db.syncQueue)..orderBy([(t) => OrderingTerm.desc(t.createdAtMs)]))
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

  Future<SyncRunResult> retrySyncQueueItem(
    String queueId, {
    String? customBackendUrl,
  }) async {
    await (_db.update(_db.syncQueue)..where((t) => t.id.equals(queueId))).write(
      const SyncQueueCompanion(
        nextRetryAtMs: Value(0),
        lastError: Value(null),
        status: Value('pending'),
      ),
    );
    _syncActivityController.add(false);
    return runDueSyncIfNeeded(
      forceImmediate: true,
      triggerSource: 'manual_item_retry',
      customBackendUrl: customBackendUrl,
      onlyQueueIds: [queueId],
    );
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
      pullRemoteAfterPersist: false,
      baseUrl: baseUrl,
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
    final session = await _persistAuthResponse(
      resp,
      pullRemoteAfterPersist: true,
      baseUrl: baseUrl,
    );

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

  Future<({String verificationToken, int expiresAtMs})>
  verifyAdminForPasswordReset({
    required String adminIdentifier,
    required String adminPassword,
    String? customBackendUrl,
  }) async {
    final normAdmin = adminIdentifier.trim().toLowerCase();
    if (normAdmin.isEmpty || adminPassword.isEmpty) {
      throw const ValidationFailure(
        'Administrator email/ID and password are required.',
      );
    }
    if (!await hasInternetConnection()) {
      throw const OfflineConnectivityFailure(
        "You're offline. An internet connection is required to verify admin authorization.",
      );
    }
    final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
    if (baseUrl.isEmpty) {
      throw const ValidationFailure('Backend Server URL is not configured.');
    }
    final res = await _postJson(
      uri: Uri.parse('$baseUrl/api/v1/auth/forgot-password-verify-admin'),
      body: {
        'adminEmail': normAdmin,
        'adminPassword': adminPassword,
      },
      maxWakeRetries: 2,
    );
    final token = (res['verificationToken'] as String? ?? '').trim();
    if (token.isEmpty) {
      throw const NetworkApiFailure(
        'Administrator verification token missing from server.',
      );
    }
    final exp = (res['expiresAtMs'] as num?)?.toInt() ??
        (DateTime.now().toUtc().millisecondsSinceEpoch + 600000);
    return (verificationToken: token, expiresAtMs: exp);
  }

  Future<void> forgotPasswordAdminReset({
    required String verificationToken,
    required String userIdentifier,
    required String newPassword,
    required String confirmPassword,
    String? customBackendUrl,
  }) async {
    final normToken = verificationToken.trim();
    final normUser = userIdentifier.trim().toLowerCase();
    if (normToken.isEmpty) {
      throw const ValidationFailure(
        'Complete Step 1 administrator verification first.',
      );
    }
    if (normUser.isEmpty) {
      throw const ValidationFailure('Enter the user email or account ID.');
    }
    if (newPassword != confirmPassword) {
      throw const ValidationFailure('New password and confirmation do not match.');
    }
    final hasLetter = RegExp(r'[a-zA-Z]').hasMatch(newPassword);
    final hasDigit = RegExp(r'\d').hasMatch(newPassword);
    if (newPassword.length < 8 || !hasLetter || !hasDigit) {
      throw const ValidationFailure(
        'New password must be at least 8 characters and include letters and numbers.',
      );
    }
    if (!await hasInternetConnection()) {
      throw const OfflineConnectivityFailure(
        "You're offline. An internet connection is required to complete password reset.",
      );
    }
    final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
    if (baseUrl.isEmpty) {
      throw const ValidationFailure('Backend Server URL is not configured.');
    }
    await _postJson(
      uri: Uri.parse('$baseUrl/api/v1/auth/forgot-password-admin-reset'),
      body: {
        'verificationToken': normToken,
        'userIdentifier': normUser,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      maxWakeRetries: 2,
    );
  }

  Future<AuthSessionEntity> _persistAuthResponse(
    Map<String, dynamic> resp, {
    String fallbackDisplayName = '',
    bool pullRemoteAfterPersist = false,
    String? baseUrl,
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

    // Strict multi-user SQLite isolation: if switching from another user, vault their
    // active workspace + outbox first and restore or start clean for the incoming user.
    final lastActiveUser = await _db.getLastActiveUserId();
    if (lastActiveUser != null && lastActiveUser != userId) {
      await _db.saveUserVaultSnapshot(userId: lastActiveUser);
      await _db.clearActiveUserDataTables();
      await _db.restoreUserVaultIfPresent(userId);
    } else if (lastActiveUser == null) {
      final restored = await _db.restoreUserVaultIfPresent(userId);
      if (restored) {
        // Keep previously vaulted user data intact while claiming any offline items queued for this user.
      }
    }
    await _db.setLastActiveUserId(userId);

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

    authStatusListenable.value = true;

    if (pullRemoteAfterPersist && baseUrl != null && baseUrl.isNotEmpty) {
      try {
        await pullUserSnapshot(baseUrl: baseUrl, bearerToken: accessToken);
      } catch (_) {
        // Cloud pull failures must never block local sign-in or discard offline data.
      }
    }

    await enqueueExistingBaselineIfNeeded(userId: userId);
    await configurePlatformNoonSync();

    final saved = await getCurrentSession();
    return saved!;
  }

  /// Attempts to synchronize any pending local changes BEFORE signing out.
  /// Never discards unsynced records or clears SQLite if backend is unavailable.
  Future<LogoutOutcome> attemptSignOutSafely({
    bool forceOfflinePreserve = false,
    String? customBackendUrl,
  }) async {
    final session = await getCurrentSession();
    if (session == null) {
      authStatusListenable.value = false;
      return const LogoutOutcome(
        signedOut: true,
        message: 'Signed out.',
      );
    }

    final statusBefore = await getSyncStatus(includeLocalCount: false);
    if (statusBefore.totalPendingOrFailed > 0 && !forceOfflinePreserve) {
      final syncRes = await runDueSyncIfNeeded(
        forceImmediate: true,
        triggerSource: 'logout_preflight',
        customBackendUrl: customBackendUrl,
      );
      if (!syncRes.success && syncRes.remainingPendingCount > 0) {
        return LogoutOutcome(
          signedOut: false,
          pendingBlocked: true,
          pendingPreservedCount: syncRes.remainingPendingCount,
          message: syncRes.message,
        );
      }
    }

    if (!forceOfflinePreserve) {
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

    // Preserve complete user workspace + pending queue + tombstones keyed to userId
    // so offline pending data is never lost AND is restored strictly for this account.
    await _db.saveUserVaultSnapshot(
      userId: session.userId,
      email: session.email,
      displayName: session.displayName,
    );
    await _db.setLastActiveUserId(session.userId);

    final afterStatus = await getSyncStatus(includeLocalCount: false);
    final preserved = afterStatus.totalPendingOrFailed;

    await (_db.delete(
      _db.authSessions,
    )..where((t) => t.id.equals(AppDatabase.currentSessionId))).go();
    authStatusListenable.value = false;
    _retryBackoffTimer?.cancel();
    _debounceSyncTimer?.cancel();
    await configurePlatformNoonSync();

    return LogoutOutcome(
      signedOut: true,
      pendingPreservedCount: preserved,
      message: preserved > 0
          ? 'Signed out. $preserved pending record(s) remain safely stored offline for ${session.email}.'
          : 'Signed out safely after cloud sync.',
    );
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
      await _db.saveUserVaultSnapshot(
        userId: session.userId,
        email: session.email,
        displayName: session.displayName,
      );
    }
    await (_db.delete(
      _db.authSessions,
    )..where((t) => t.id.equals(AppDatabase.currentSessionId))).go();
    await _db.delete(_db.syncQueue).go();
    authStatusListenable.value = false;
    _retryBackoffTimer?.cancel();
    _debounceSyncTimer?.cancel();
    await configurePlatformNoonSync();
  }

  Future<AuthSessionEntity?> _ensureValidAccessToken(
    String baseUrl, {
    bool forceRefresh = false,
  }) async {
    final session = await getCurrentSession();
    if (session == null) return null;
    if (!forceRefresh && !session.isAccessTokenExpired()) return session;

    final inflight = _refreshInFlight;
    if (inflight != null) {
      return inflight;
    }

    final future = () async {
      try {
        final resp = await _postJson(
          uri: Uri.parse('$baseUrl/api/v1/auth/refresh'),
          body: {'refreshToken': session.refreshToken},
          maxWakeRetries: 2,
        );
        return await _persistAuthResponseForRefresh(resp, session);
      } on ValidationFailure catch (e) {
        // Keep the local authenticated session intact until explicit Logout (Requirement #5);
        // record sync error cleanly so pending data remains safely queued for re-auth/retry.
        await _recordSyncError('Cloud sync paused (${e.message})');
        rethrow;
      } on AppFailure catch (e) {
        // Backend sleeping or transient network outage: preserve persistent session & retry later.
        await _recordSyncError('Session refresh deferred: ${e.message}');
        rethrow;
      }
    }();
    _refreshInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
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
  // Event-Driven Cloud Synchronization, Snapshot Pull & Retry Engine
  // ---------------------------------------------------------------------------

  Future<void> configureEventDrivenPlatformSync() async {
    if (_disposed) return;
    final session = await getCurrentSession();
    if (_disposed) return;
    final meta = await (_db.select(_db.syncMetadata)
          ..where((t) => t.id.equals(AppDatabase.globalSyncMetadataId)))
        .getSingleOrNull();
    final queueCountRow = await _db
        .customSelect('SELECT COUNT(*) AS cnt FROM sync_queue;')
        .getSingle();
    final pendingCount = queueCountRow.read<int>('cnt');
    final enabled =
        session != null && (meta?.autoSyncNoonEnabled ?? true) && pendingCount > 0;
    if (_isAndroid) {
      try {
        await _dailySyncChannel.invokeMethod<void>('scheduleEventSync', {
          'enabled': enabled,
        });
      } catch (_) {
        try {
          await _dailySyncChannel.invokeMethod<void>('scheduleNoonSync', {
            'enabled': false,
          });
        } catch (_) {}
      }
    }
  }

  /// Compatibility alias updating Android background connectivity sync instead of 12 PM alarms.
  Future<void> configurePlatformNoonSync() => configureEventDrivenPlatformSync();

  Future<void> setAutoSyncEnabled(bool enabled) async {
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
    await configureEventDrivenPlatformSync();
    if (enabled) {
      scheduleEventDrivenSync(delay: const Duration(milliseconds: 250));
    }
  }

  Future<void> setAutoNoonSyncEnabled(bool enabled) => setAutoSyncEnabled(enabled);

  /// Pulls and merges the authenticated user's remote MongoDB snapshot into SQLite,
  /// respecting local deletion tombstones and newer local pending changes.
  Future<void> pullUserSnapshot({
    String? baseUrl,
    String? bearerToken,
  }) async {
    final resolvedBaseUrl = baseUrl ?? await resolveBackendBaseUrl();
    if (resolvedBaseUrl.isEmpty) return;
    final resolvedSession = await _ensureValidAccessToken(resolvedBaseUrl);
    final token = bearerToken ?? resolvedSession?.accessToken;
    if (token == null || token.isEmpty) return;

    Map<String, dynamic> snapshot;
    try {
      snapshot = await _getJson(
        uri: Uri.parse('$resolvedBaseUrl/api/v1/sync/pull'),
        bearerToken: token,
        maxWakeRetries: 2,
      );
    } on ValidationFailure {
      final refreshed = await _ensureValidAccessToken(
        resolvedBaseUrl,
        forceRefresh: true,
      );
      if (refreshed == null) rethrow;
      snapshot = await _getJson(
        uri: Uri.parse('$resolvedBaseUrl/api/v1/sync/pull'),
        bearerToken: refreshed.accessToken,
        maxWakeRetries: 1,
      );
    }

    final tombstones = await _db.listDeletedEntityKeys();
    final existingQueueRows = await _db.select(_db.syncQueue).get();
    final queuedEntityKeys = existingQueueRows.map((q) => q.id).toSet();

    // Ensure locally tombstoned items never linger even if tombstoned directly.
    for (final tk in tombstones) {
      final sep = tk.indexOf('::');
      if (sep <= 0) continue;
      final tType = tk.substring(0, sep);
      final tId = tk.substring(sep + 2);
      if (tType == 'workout') {
        await (_db.delete(_db.workouts)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'workout_set') {
        await (_db.delete(_db.workoutSets)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'food_entry') {
        await (_db.delete(_db.foodEntries)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'body_measurement') {
        await (_db.delete(_db.bodyMeasurements)..where((t) => t.id.equals(tId))).go();
      }
    }

    // Apply remote tombstones locally if newer than local records.
    final remoteTombstones = snapshot['tombstones'] as List<dynamic>? ?? const [];
    for (final rawT in remoteTombstones) {
      if (rawT is! Map) continue;
      final tType = '${rawT['entityType'] ?? ''}';
      final tId = '${rawT['entityId'] ?? ''}';
      final deletedAt = (rawT['deletedAtMs'] as num?)?.toInt() ?? 0;
      if (tType.isEmpty || tId.isEmpty) continue;
      await _db.recordDeletedTombstone(
        entityType: tType,
        entityId: tId,
        userId: resolvedSession?.userId ?? '',
        deletedAtMs: deletedAt,
      );
      tombstones.add('$tType::$tId');
      if (tType == 'workout') {
        await (_db.delete(_db.workouts)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'workout_set') {
        await (_db.delete(_db.workoutSets)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'food_entry') {
        await (_db.delete(_db.foodEntries)..where((t) => t.id.equals(tId))).go();
      } else if (tType == 'body_measurement') {
        await (_db.delete(_db.bodyMeasurements)..where((t) => t.id.equals(tId))).go();
      }
    }

    await _db.transaction(() async {
      // 1. Custom exercises
      final remoteExercises = snapshot['exercises'] as List<dynamic>? ?? const [];
      for (final rawEx in remoteExercises) {
        if (rawEx is! Map) continue;
        final exId = '${rawEx['id'] ?? ''}';
        if (exId.isEmpty || tombstones.contains('exercise::$exId')) continue;
        if (queuedEntityKeys.contains('exercise::$exId')) continue;
        final updatedAt = (rawEx['updatedAtMs'] as num?)?.toInt() ??
            DateTime.now().toUtc().millisecondsSinceEpoch;
        await _db.into(_db.exercises).insertOnConflictUpdate(
          ExercisesCompanion(
            id: Value(exId),
            name: Value('${rawEx['name'] ?? 'Custom Exercise'}'),
            equipment: Value('${rawEx['equipment'] ?? 'other'}'),
            primaryMuscleId: Value('${rawEx['primaryMuscleId'] ?? 'chest'}'),
            exerciseType: Value('${rawEx['exerciseType'] ?? 'weight_reps'}'),
            isCustom: const Value(true),
            createdAtMs: Value(updatedAt),
            updatedAtMs: Value(updatedAt),
          ),
        );
      }

      // 2. Profile
      final p = snapshot['profile'];
      if (p is Map<String, dynamic> && !queuedEntityKeys.contains('profile::${AppDatabase.defaultProfileId}')) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final localHasData = await _db.hasUnclaimedLocalData();
        await _db.into(_db.userProfiles).insertOnConflictUpdate(
          UserProfilesCompanion(
            id: const Value(AppDatabase.defaultProfileId),
            displayName: Value('${p['displayName'] ?? 'Athlete'}'),
            gender: Value('${p['gender'] ?? 'male'}'),
            dobMs: Value((p['dobMs'] as num?)?.toInt()),
            heightMm: Value((p['heightMm'] as num?)?.toInt()),
            currentWeightGrams: Value((p['currentWeightGrams'] as num?)?.toInt()),
            targetWeightGrams: Value((p['targetWeightGrams'] as num?)?.toInt()),
            weeklyWorkoutGoal: Value((p['weeklyWorkoutGoal'] as num?)?.toInt() ?? 4),
            onboardingCompleted: Value(
              localHasData ||
                  (snapshot['workouts'] as List<dynamic>? ?? const []).isNotEmpty ||
                  (p['heightMm'] != null || p['currentWeightGrams'] != null),
            ),
            createdAtMs: Value(now),
            updatedAtMs: Value(now),
          ),
        );
      }

      // 3. Settings
      final s = snapshot['settings'];
      if (s is Map<String, dynamic> &&
          s.isNotEmpty &&
          !queuedEntityKeys.contains('user_settings::${AppDatabase.defaultSettingsId}')) {
        final now = (s['updatedAtMs'] as num?)?.toInt() ??
            DateTime.now().toUtc().millisecondsSinceEpoch;
        await _db.into(_db.userSettings).insertOnConflictUpdate(
          UserSettingsCompanion(
            id: const Value(AppDatabase.defaultSettingsId),
            themeMode: Value('${s['themeMode'] ?? 'dark'}'),
            themeVariant: Value('${s['themeVariant'] ?? 'obsidian_orange'}'),
            weightUnit: Value('${s['weightUnit'] ?? 'kg'}'),
            distanceUnit: Value('${s['distanceUnit'] ?? 'km'}'),
            measurementUnit: Value('${s['measurementUnit'] ?? 'cm'}'),
            weekStartDay: Value((s['weekStartDay'] as num?)?.toInt() ?? 7),
            defaultRestSeconds: Value((s['defaultRestSeconds'] as num?)?.toInt() ?? 90),
            betweenExercisesRestSeconds: Value(
              (s['betweenExercisesRestSeconds'] as num?)?.toInt() ?? 120,
            ),
            timerSoundEnabled: Value(s['timerSoundEnabled'] != false),
            timerSoundKey: Value('${s['timerSoundKey'] ?? 'ping'}'),
            timerVolume: Value((s['timerVolume'] as num?)?.toInt() ?? 80),
            showRpe: const Value(false),
            previousValueMode: Value('${s['previousValueMode'] ?? 'last_session'}'),
            keepScreenAwake: Value(s['keepScreenAwake'] == true),
            smartSupersetScrolling: Value(s['smartSupersetScrolling'] != false),
            hapticFeedback: Value(s['hapticFeedback'] != false),
            prNotifications: Value(s['prNotifications'] != false),
            prSoundKey: Value('${s['prSoundKey'] ?? 'champion'}'),
            prSoundEnabled: Value(s['prSoundEnabled'] != false),
            prSoundVolume: Value((s['prSoundVolume'] as num?)?.toInt() ?? 85),
            includeWarmupsInPr: Value(s['includeWarmupsInPr'] == true),
            restTimerEnabled: Value(s['restTimerEnabled'] != false),
            restTimerMode: Value('${s['restTimerMode'] ?? 'in_app_and_notification'}'),
            bodyModel: Value('${s['bodyModel'] ?? 'male'}'),
            restCompletionNotification: Value(s['restCompletionNotification'] != false),
            vibrationPattern: Value('${s['vibrationPattern'] ?? 'medium'}'),
            activeSplitId: Value(s['activeSplitId'] as String?),
            activeSplitFolderId: Value(s['activeSplitFolderId'] as String?),
            updatedAtMs: Value(now),
          ),
        );
      }

      // 4. Nutrition targets
      final nt = snapshot['nutritionTargets'];
      if (nt is Map<String, dynamic> &&
          nt.isNotEmpty &&
          !queuedEntityKeys.contains(
            'nutrition_targets::${AppDatabase.defaultNutritionTargetsId}',
          )) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await _db.into(_db.nutritionTargets).insertOnConflictUpdate(
          NutritionTargetsCompanion(
            id: const Value(AppDatabase.defaultNutritionTargetsId),
            caloriesKcal: Value((nt['caloriesKcal'] as num?)?.round() ?? 2200),
            proteinGrams: Value((nt['proteinGrams'] as num?)?.toDouble() ?? 140),
            carbsGrams: Value((nt['carbsGrams'] as num?)?.toDouble() ?? 240),
            fatGrams: Value((nt['fatGrams'] as num?)?.toDouble() ?? 70),
            fiberGrams: Value((nt['fiberGrams'] as num?)?.toDouble() ?? 30),
            updatedAtMs: Value(now),
          ),
        );
      }

      // 5. Workouts, workout exercises & sets
      final remoteWorkouts = snapshot['workouts'] as List<dynamic>? ?? const [];
      for (final rawW in remoteWorkouts) {
        if (rawW is! Map<String, dynamic>) continue;
        final wId = '${rawW['id'] ?? ''}';
        if (wId.isEmpty || tombstones.contains('workout::$wId')) continue;
        if (queuedEntityKeys.contains('workout::$wId')) continue;

        final startedAt = (rawW['startedAtMs'] as num?)?.toInt() ?? 0;
        final updatedAt = (rawW['updatedAtMs'] as num?)?.toInt() ?? startedAt;
        final existingW = await (_db.select(_db.workouts)
              ..where((t) => t.id.equals(wId)))
            .getSingleOrNull();
        // Equal timestamps mean the local copy is the one the server has: re-applying
        // it would only overwrite local-only detail with less complete server data.
        if (existingW != null && existingW.updatedAtMs >= updatedAt) continue;

        await _db.into(_db.workouts).insertOnConflictUpdate(
          WorkoutsCompanion(
            id: Value(wId),
            name: Value('${rawW['name'] ?? 'Workout'}'),
            notes: Value('${rawW['notes'] ?? ''}'),
            status: Value('${rawW['status'] ?? 'completed'}'),
            startedAtMs: Value(startedAt),
            endedAtMs: Value((rawW['endedAtMs'] as num?)?.toInt()),
            durationSeconds: Value((rawW['durationSeconds'] as num?)?.toInt() ?? 0),
            warmupMinutes: Value((rawW['warmupMinutes'] as num?)?.toInt() ?? 0),
            cooldownMinutes: Value((rawW['cooldownMinutes'] as num?)?.toInt() ?? 0),
            bodyweightGramsSnapshot: Value(
              (rawW['bodyweightGramsSnapshot'] as num?)?.toInt(),
            ),
            createdAtMs: Value(existingW?.createdAtMs ?? startedAt),
            updatedAtMs: Value(updatedAt),
          ),
        );

        final wExercises = rawW['exercises'] as List<dynamic>? ?? const [];
        for (var exIdx = 0; exIdx < wExercises.length; exIdx++) {
          final rawEx = wExercises[exIdx];
          if (rawEx is! Map<String, dynamic>) continue;
          final weId = '${rawEx['id'] ?? ''}';
          final exId = '${rawEx['exerciseId'] ?? ''}';
          if (weId.isEmpty || exId.isEmpty) continue;

          // Ensure referenced exercise exists so FK constraint succeeds cleanly.
          final refEx = await (_db.select(_db.exercises)
                ..where((t) => t.id.equals(exId)))
              .getSingleOrNull();
          if (refEx == null) {
            await _db.into(_db.exercises).insertOnConflictUpdate(
              ExercisesCompanion(
                id: Value(exId),
                name: Value('${rawEx['exerciseName'] ?? exId}'),
                equipment: Value('${rawEx['equipment'] ?? 'other'}'),
                primaryMuscleId: Value('${rawEx['primaryMuscleId'] ?? 'chest'}'),
                exerciseType: Value('${rawEx['exerciseType'] ?? 'weight_reps'}'),
                isCustom: const Value(true),
                createdAtMs: Value(updatedAt),
                updatedAtMs: Value(updatedAt),
              ),
            );
          }

          await _db.into(_db.workoutExercises).insertOnConflictUpdate(
            WorkoutExercisesCompanion.insert(
              id: weId,
              workoutId: wId,
              exerciseId: exId,
              exerciseNameSnapshot:
                  '${rawEx['exerciseName'] ?? refEx?.name ?? exId}',
              exerciseTypeSnapshot:
                  '${rawEx['exerciseType'] ?? refEx?.exerciseType ?? 'weighted_reps'}',
              equipmentSnapshot:
                  '${rawEx['equipment'] ?? refEx?.equipment ?? 'other'}',
              primaryMuscleIdSnapshot:
                  '${rawEx['primaryMuscleId'] ?? refEx?.primaryMuscleId ?? 'chest'}',
              sortOrder: (rawEx['sortOrder'] as num?)?.toInt() ?? exIdx,
              // Only overwrite fields the server actually has; never replace local
              // values with hard-coded defaults.
              restSeconds: rawEx.containsKey('restSeconds')
                  ? Value((rawEx['restSeconds'] as num?)?.toInt() ?? 90)
                  : const Value.absent(),
              notes: rawEx.containsKey('notes') ? Value('${rawEx['notes'] ?? ''}') : const Value.absent(),
              supersetGroupId: rawEx.containsKey('supersetGroupId')
                  ? Value(rawEx['supersetGroupId'] as String?)
                  : const Value.absent(),
              supersetOrder: rawEx.containsKey('supersetOrder')
                  ? Value((rawEx['supersetOrder'] as num?)?.toInt())
                  : const Value.absent(),
              loadInputMode: rawEx['loadInputMode'] is String
                  ? Value(rawEx['loadInputMode'] as String)
                  : const Value.absent(),
            ),
          );

          final setsList = rawEx['sets'] as List<dynamic>? ?? const [];
          for (var sIdx = 0; sIdx < setsList.length; sIdx++) {
            final rawS = setsList[sIdx];
            if (rawS is! Map<String, dynamic>) continue;
            final setId = '${rawS['id'] ?? ''}';
            if (setId.isEmpty || tombstones.contains('workout_set::$setId')) {
              continue;
            }
            await _db.into(_db.workoutSets).insertOnConflictUpdate(
              WorkoutSetsCompanion.insert(
                id: setId,
                workoutExerciseId: weId,
                sortOrder: (rawS['sortOrder'] as num?)?.toInt() ?? sIdx,
                setType: Value('${rawS['setType'] ?? 'normal'}'),
                weightGrams: Value((rawS['weightGrams'] as num?)?.toInt()),
                reps: Value((rawS['reps'] as num?)?.toInt()),
                durationSeconds: Value((rawS['durationSeconds'] as num?)?.toInt()),
                distanceMm: Value((rawS['distanceMm'] as num?)?.toInt()),
                isCompleted: Value(rawS['isCompleted'] == true),
                completedAtMs: Value((rawS['completedAtMs'] as num?)?.toInt()),
                rpeTenths: rawS.containsKey('rpeTenths')
                    ? Value((rawS['rpeTenths'] as num?)?.toInt())
                    : const Value.absent(),
                notes: rawS.containsKey('notes') ? Value('${rawS['notes'] ?? ''}') : const Value.absent(),
                assistanceGrams: rawS.containsKey('assistanceGrams')
                    ? Value((rawS['assistanceGrams'] as num?)?.toInt())
                    : const Value.absent(),
                manualEffectiveLoadGrams: rawS.containsKey('manualEffectiveLoadGrams')
                    ? Value((rawS['manualEffectiveLoadGrams'] as num?)?.toInt())
                    : const Value.absent(),
              ),
            );
          }
        }
      }

      // 6. Food entries
      final remoteFoods = snapshot['foodEntries'] as List<dynamic>? ?? const [];
      for (final rawF in remoteFoods) {
        if (rawF is! Map<String, dynamic>) continue;
        final fId = '${rawF['id'] ?? ''}';
        if (fId.isEmpty || tombstones.contains('food_entry::$fId')) continue;
        if (queuedEntityKeys.contains('food_entry::$fId')) continue;
        final loggedAt = (rawF['loggedAtMs'] as num?)?.toInt() ?? 0;
        final updatedAt = (rawF['updatedAtMs'] as num?)?.toInt() ?? loggedAt;
        final existingF = await (_db.select(_db.foodEntries)
              ..where((t) => t.id.equals(fId)))
            .getSingleOrNull();
        if (existingF != null && existingF.updatedAtMs > updatedAt) continue;
        await _db.into(_db.foodEntries).insertOnConflictUpdate(
          FoodEntriesCompanion(
            id: Value(fId),
            loggedDateKey: Value('${rawF['loggedDateKey'] ?? ''}'),
            loggedAtMs: Value(loggedAt),
            mealType: Value('${rawF['mealCategory'] ?? 'lunch'}'),
            foodId: Value(rawF['foodId'] as String?),
            foodName: Value('${rawF['foodName'] ?? 'Food'}'),
            quantity: Value((rawF['quantity'] as num?)?.toDouble() ?? 1),
            unit: Value('${rawF['unit'] ?? 'serving'}'),
            estimatedGrams: Value((rawF['estimatedGrams'] as num?)?.toDouble()),
            caloriesKcal: Value((rawF['caloriesKcal'] as num?)?.toDouble() ?? 0),
            proteinGrams: Value((rawF['proteinGrams'] as num?)?.toDouble() ?? 0),
            carbsGrams: Value((rawF['carbsGrams'] as num?)?.toDouble() ?? 0),
            fatGrams: Value((rawF['fatGrams'] as num?)?.toDouble() ?? 0),
            fiberGrams: Value((rawF['fiberGrams'] as num?)?.toDouble()),
            source: Value('${rawF['source'] ?? 'manual_catalog'}'),
            isEstimated: Value(rawF['isEstimated'] == true),
            notes: Value('${rawF['notes'] ?? ''}'),
            createdAtMs: Value(existingF?.createdAtMs ?? updatedAt),
            updatedAtMs: Value(updatedAt),
          ),
        );
      }

      // 7. Body measurements
      final remoteMeas = snapshot['bodyMeasurements'] as List<dynamic>? ?? const [];
      for (final rawM in remoteMeas) {
        if (rawM is! Map<String, dynamic>) continue;
        final mId = '${rawM['id'] ?? ''}';
        if (mId.isEmpty || tombstones.contains('body_measurement::$mId')) {
          continue;
        }
        if (queuedEntityKeys.contains('body_measurement::$mId')) continue;
        final measuredAt = (rawM['measuredAtMs'] as num?)?.toInt() ?? 0;
        final updatedAt = (rawM['updatedAtMs'] as num?)?.toInt() ?? measuredAt;
        final existingM = await (_db.select(_db.bodyMeasurements)
              ..where((t) => t.id.equals(mId)))
            .getSingleOrNull();
        if (existingM != null && existingM.updatedAtMs > updatedAt) continue;
        await _db.into(_db.bodyMeasurements).insertOnConflictUpdate(
          BodyMeasurementsCompanion(
            id: Value(mId),
            measuredAtMs: Value(measuredAt),
            bodyWeightGrams: Value((rawM['bodyWeightGrams'] as num?)?.toInt()),
            bodyFatBasisPoints: Value(
              (rawM['bodyFatBasisPoints'] as num?)?.toInt(),
            ),
            neckMm: Value((rawM['neckMm'] as num?)?.toInt()),
            shouldersMm: Value((rawM['shouldersMm'] as num?)?.toInt()),
            chestMm: Value((rawM['chestMm'] as num?)?.toInt()),
            leftBicepsMm: Value((rawM['leftBicepsMm'] as num?)?.toInt()),
            rightBicepsMm: Value((rawM['rightBicepsMm'] as num?)?.toInt()),
            leftForearmMm: Value((rawM['leftForearmMm'] as num?)?.toInt()),
            rightForearmMm: Value((rawM['rightForearmMm'] as num?)?.toInt()),
            waistMm: Value((rawM['waistMm'] as num?)?.toInt()),
            abdomenMm: Value((rawM['abdomenMm'] as num?)?.toInt()),
            hipsMm: Value((rawM['hipsMm'] as num?)?.toInt()),
            leftThighMm: Value((rawM['leftThighMm'] as num?)?.toInt()),
            rightThighMm: Value((rawM['rightThighMm'] as num?)?.toInt()),
            leftCalfMm: Value((rawM['leftCalfMm'] as num?)?.toInt()),
            rightCalfMm: Value((rawM['rightCalfMm'] as num?)?.toInt()),
            notes: Value('${rawM['notes'] ?? ''}'),
            createdAtMs: Value(
              existingM?.createdAtMs ?? (rawM['createdAtMs'] as num?)?.toInt() ?? updatedAt,
            ),
            updatedAtMs: Value(updatedAt),
          ),
        );
      }
    });
  }

  /// Enqueues and maps existing local offline records once an account exists
  /// while preserving pending deletion tombstones & un-synced edits.
  Future<int> enqueueExistingBaselineIfNeeded({String? userId}) async {
    final targetUserId = userId ?? (await getCurrentSession())?.userId;
    if (targetUserId == null || targetUserId.isEmpty) {
      return 0;
    }

    final outbox = SyncOutboxWriter(_db);
    final existingQueue = await _db.select(_db.syncQueue).get();
    final existingKeys = existingQueue.map((q) => q.id).toSet();
    final tombstones = await _db.listDeletedEntityKeys();
    var count = 0;

    Future<void> enqueueIfAbsent({
      required String entityType,
      required String entityId,
      required Map<String, dynamic> payload,
      required int recordUpdatedAtMs,
    }) async {
      final key = '$entityType::$entityId';
      if (existingKeys.contains(key) || tombstones.contains(key)) return;
      await outbox.enqueueMapped(
        userId: targetUserId,
        entityType: entityType,
        entityId: entityId,
        payload: payload,
        recordUpdatedAtMs: recordUpdatedAtMs,
      );
      count++;
    }

    final settingsRepo = SettingsRepositoryImpl(_db);
    final profile = await settingsRepo.ensureProfile();
    await enqueueIfAbsent(
      entityType: 'profile',
      entityId: profile.id,
      payload: SyncOutboxWriter.serializeProfile(profile),
      recordUpdatedAtMs: profile.updatedAtMs,
    );

    final settings = await settingsRepo.getSettings();
    await enqueueIfAbsent(
      entityType: 'user_settings',
      entityId: settings.id,
      payload: SyncOutboxWriter.serializeUserSettings(settings),
      recordUpdatedAtMs: settings.updatedAtMs,
    );

    final nutRepo = NutritionRepositoryImpl(_db);
    final targets = await nutRepo.getNutritionTargets();
    await enqueueIfAbsent(
      entityType: 'nutrition_targets',
      entityId: targets.id,
      payload: SyncOutboxWriter.serializeNutritionTargets(targets),
      recordUpdatedAtMs: targets.updatedAtMs,
    );

    final customExRows = await (_db.select(_db.exercises)
          ..where((t) => t.isCustom.equals(true)))
        .get();
    for (final ex in customExRows) {
      await enqueueIfAbsent(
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
      await enqueueIfAbsent(
        entityType: 'workout',
        entityId: w.id,
        payload: SyncOutboxWriter.serializeWorkoutDetail(detail),
        recordUpdatedAtMs: w.updatedAtMs,
      );
    }

    final foodRows = await _db.select(_db.foodEntries).get();
    for (final f in foodRows) {
      await enqueueIfAbsent(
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
    }

    final measRows = await _db.select(_db.bodyMeasurements).get();
    for (final m in measRows) {
      final dk = nutritionDateKey(
        DateTime.fromMillisecondsSinceEpoch(m.measuredAtMs, isUtc: true).toLocal(),
      );
      await enqueueIfAbsent(
        entityType: 'body_measurement',
        entityId: m.id,
        payload: {
          'id': m.id,
          'measuredAtMs': m.measuredAtMs,
          'bodyWeightGrams': m.bodyWeightGrams,
          'bodyFatBasisPoints': m.bodyFatBasisPoints,
          'neckMm': m.neckMm,
          'shouldersMm': m.shouldersMm,
          'chestMm': m.chestMm,
          'leftBicepsMm': m.leftBicepsMm,
          'rightBicepsMm': m.rightBicepsMm,
          'leftForearmMm': m.leftForearmMm,
          'rightForearmMm': m.rightForearmMm,
          'waistMm': m.waistMm,
          'abdomenMm': m.abdomenMm,
          'hipsMm': m.hipsMm,
          'leftThighMm': m.leftThighMm,
          'rightThighMm': m.rightThighMm,
          'leftCalfMm': m.leftCalfMm,
          'rightCalfMm': m.rightCalfMm,
          'notes': m.notes,
          'createdAtMs': m.createdAtMs,
          'updatedAtMs': m.updatedAtMs,
        },
        recordUpdatedAtMs: m.updatedAtMs,
      );
      await enqueueIfAbsent(
        entityType: 'daily_activity',
        entityId: dk,
        payload: {
          'dateKey': dk,
          'bodyWeightGrams': m.bodyWeightGrams,
          'notes': m.notes,
        },
        recordUpdatedAtMs: m.updatedAtMs,
      );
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
    String triggerSource = 'event_driven',
    DateTime? nowOverrideLocal,
    String? customBackendUrl,
    List<String>? onlyQueueIds,
  }) async {
    if (_disposed) {
      return const SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: 0,
        message: 'Sync service disposed.',
      );
    }
    if (_isSyncing) {
      final status = await getSyncStatus();
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: status.totalPendingOrFailed,
        message: 'Synchronization already in progress.',
      );
    }

    // Strict pre-account gate: never upload before authenticated.
    final session = await getCurrentSession();
    if (session == null) {
      return const SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: 0,
        skippedUnauthenticated: true,
        message: 'Sign in or create an account to synchronize data to cloud.',
      );
    }
    final statusBefore = await getSyncStatus(includeLocalCount: false);

    if (!forceImmediate && !statusBefore.autoSyncEnabled) {
      return SyncRunResult(
        success: true,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        message: 'Automatic sync paused.',
      );
    }

    if (statusBefore.totalPendingOrFailed <= 0) {
      _retryBackoffTimer?.cancel();
      return SyncRunResult(
        success: true,
        syncedCount: 0,
        remainingPendingCount: 0,
        message: 'Synced successfully.',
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
        error: 'Waiting for connection; pending records saved safely offline.',
      );
      _scheduleRetryTimerIfPending(await getSyncStatus(includeLocalCount: false));
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        skippedOffline: true,
        message: 'Waiting for connection. Changes saved locally.',
      );
    }

    _isSyncing = true;
    _syncActivityController.add(true);
    try {
      var ensuredSession = await _ensureValidAccessToken(baseUrl);
      if (ensuredSession == null) {
        return SyncRunResult(
          success: false,
          syncedCount: 0,
          remainingPendingCount: statusBefore.totalPendingOrFailed,
          skippedUnauthenticated: true,
          message: 'No authenticated session.',
        );
      }
      var activeSession = ensuredSession;

      String tzName = 'UTC';
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tzName = info.identifier;
      } catch (_) {}

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      // Opening the app is a fresh chance to connect, however long the last wait was.
      final ignoreBackoff = forceImmediate ||
          triggerSource == 'app_startup' ||
          triggerSource == 'app_resumed';
      final eligible = (await (_db.select(_db.syncQueue)
            ..where((t) {
              if (onlyQueueIds != null && onlyQueueIds.isNotEmpty) {
                return t.id.isIn(onlyQueueIds);
              }
              return ignoreBackoff
                  ? t.id.isNotNull()
                  : t.nextRetryAtMs.isSmallerOrEqualValue(nowMs);
            })
            ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
          .get())
          .where((row) => _belongsTo(row, activeSession.userId))
          .toList();

      if (eligible.isEmpty) {
        // Everything left is waiting for its retry time: not a success to report.
        final after = await getSyncStatus();
        await configureEventDrivenPlatformSync();
        _scheduleRetryTimerIfPending(after);
        return SyncRunResult(
          success: true,
          syncedCount: 0,
          remainingPendingCount: after.totalPendingOrFailed,
          message: after.totalPendingOrFailed == 0
              ? 'Cloud already synchronized.'
              : 'Waiting to retry ${after.totalPendingOrFailed} record(s).',
        );
      }

      var syncedTotal = 0;
      var anyUnacked = false;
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
          // Scope protection: ignore any orphaned row belonging to a different user.
          final mappedUid = decoded['mappedUserId'] as String?;
          if (mappedUid != null &&
              mappedUid.isNotEmpty &&
              mappedUid != activeSession.userId) {
            continue;
          }
          recordsPayload.add({
            'queueId': row.id,
            'entityType': row.entityType,
            'entityId': row.entityId,
            'operation': row.operation,
            'updatedAtMs': row.recordUpdatedAtMs,
            'payload': decoded,
          });
        }

        if (recordsPayload.isEmpty) continue;

        final chunkIds = chunk.map((c) => c.id).toList();
        await (_db.update(_db.syncQueue)..where((t) => t.id.isIn(chunkIds)))
            .write(const SyncQueueCompanion(status: Value('syncing')));
        _syncActivityController.add(true);

        try {
          Map<String, dynamic> res;
          try {
            res = await _postJson(
              uri: Uri.parse('$baseUrl/api/v1/sync/push'),
              bearerToken: activeSession.accessToken,
              maxWakeRetries: forceImmediate ? 2 : 1,
              body: {
                'syncBatchId': batchId,
                'timezone': tzName,
                'triggerSource': triggerSource,
                'records': recordsPayload,
              },
            );
          } on ValidationFailure {
            final refreshed = await _ensureValidAccessToken(
              baseUrl,
              forceRefresh: true,
            );
            if (refreshed == null) rethrow;
            activeSession = refreshed;
            res = await _postJson(
              uri: Uri.parse('$baseUrl/api/v1/sync/push'),
              bearerToken: refreshed.accessToken,
              maxWakeRetries: 1,
              body: {
                'syncBatchId': batchId,
                'timezone': tzName,
                'triggerSource': triggerSource,
                'records': recordsPayload,
              },
            );
          }
          final acked = (res['ackedIds'] as List<dynamic>? ?? const [])
              .map((e) => '$e')
              .toSet();
          // Only rows the server explicitly acknowledged are removed (an empty
          // list means nothing was stored), and only if they were not re-queued
          // after being sent: a newer edit made mid-push stays in the queue.
          final removeIds = <String>[];
          await _db.transaction(() async {
            for (final c in chunk.where((c) => acked.contains(c.id))) {
              final deleted = await (_db.delete(_db.syncQueue)
                    ..where((t) => t.id.equals(c.id) & t.createdAtMs.equals(c.createdAtMs)))
                  .go();
              if (deleted > 0) removeIds.add(c.id);
            }
          });
          syncedTotal += removeIds.length;
          final failedById = <String, String>{
            for (final f in (res['failed'] as List<dynamic>? ?? const []))
              if (f is Map && f['queueId'] != null) '${f['queueId']}': '${f['error'] ?? 'rejected'}',
          };
          final unacked = chunk.where((c) => !acked.contains(c.id)).toList();
          for (final item in unacked) {
            anyUnacked = true;
            await _markRetryBackoff(item, failedById[item.id] ?? 'Not acknowledged by server; will retry');
          }
        } catch (e) {
          await _db.transaction(() async {
            for (final item in chunk) {
              await _markRetryBackoff(item, e.toString(), serverUnreachable: e is NetworkApiFailure);
            }
          });
          await _recordSyncError(e.toString());
          final after = await getSyncStatus();
          await configureEventDrivenPlatformSync();
          _scheduleRetryTimerIfPending(after);
          return SyncRunResult(
            success: false,
            syncedCount: syncedTotal,
            remainingPendingCount: after.totalPendingOrFailed,
            message: 'Sync interrupted: $e',
          );
        }
      }

      if (anyUnacked) {
        // Don't report "Synced successfully" while some records are still waiting.
        await _recordSyncError('Some records are still waiting to sync; they will be retried.');
      } else {
        await _recordSyncSuccess(DateTime.now().toUtc().millisecondsSinceEpoch);
      }
      final after = await getSyncStatus();
      await configureEventDrivenPlatformSync();
      _scheduleRetryTimerIfPending(after);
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

  Future<void> _markRetryBackoff(
    SyncQueueData item,
    String err, {
    bool serverUnreachable = false,
  }) async {
    final nextAttempt = item.attemptCount + 1;
    // A sleeping or unreachable server says nothing about the record: try again
    // soon. Only records the server itself refused wait for hours.
    final delaySec = serverUnreachable
        ? min(300, 10 * (1 << min(nextAttempt - 1, 5)))
        : min(6 * 3600, 60 * (1 << min(nextAttempt - 1, 9)));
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

  Future<Map<String, dynamic>> _getJson({
    required Uri uri,
    String? bearerToken,
    int maxWakeRetries = 1,
  }) {
    return _requestJson(
      method: 'GET',
      uri: uri,
      bearerToken: bearerToken,
      maxWakeRetries: maxWakeRetries,
    );
  }

  Future<Map<String, dynamic>> _postJson({
    required Uri uri,
    required Map<String, dynamic> body,
    String? bearerToken,
    int maxWakeRetries = 1,
  }) {
    return _requestJson(
      method: 'POST',
      uri: uri,
      body: body,
      bearerToken: bearerToken,
      maxWakeRetries: maxWakeRetries,
    );
  }

  Future<Map<String, dynamic>> _requestJson({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    String? bearerToken,
    int maxWakeRetries = 1,
  }) async {
    final isLocal = AppEnvConfig.isPrivateOrLocalHost(uri.host);
    final connectTimeout = isLocal
        ? const Duration(seconds: 8)
        : const Duration(seconds: 25);
    final reqTimeout = isLocal
        ? const Duration(seconds: 15)
        : const Duration(seconds: 55);

    for (var attempt = 0; attempt <= maxWakeRetries; attempt++) {
      // Kept open between requests: a new TLS handshake each time doubles the wait.
      final client = (_sharedClient ??= (_httpClientFactory ?? () => HttpClient())())
        ..connectionTimeout = connectTimeout;
      try {
        Future<({int status, String body, Uri? redirectUri})> sendOnce(
          Uri target,
        ) async {
          final req = method == 'GET'
              ? await client.getUrl(target).timeout(reqTimeout)
              : await client.postUrl(target).timeout(reqTimeout);
          req.followRedirects = false;
          req.headers.set('Accept', 'application/json');
          if (bearerToken != null && bearerToken.isNotEmpty) {
            req.headers.set('Authorization', 'Bearer $bearerToken');
          }
          if (method == 'POST') {
            req.headers.set('Content-Type', 'application/json; charset=utf-8');
            req.add(utf8.encode(jsonEncode(body ?? const {})));
          }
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
          try {
            final parsed = jsonDecode(resp.body);
            if (parsed is Map<String, dynamic>) decoded = parsed;
          } catch (_) {}
        }

        if (resp.status >= 200 && resp.status < 300) {
          return decoded;
        }

        // Render free-tier cold start returns 502/503/504 briefly while waking up.
        final isWakeStatus =
            resp.status == 502 || resp.status == 503 || resp.status == 504;
        if (isWakeStatus && attempt < maxWakeRetries) {
          await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
          continue;
        }

        final msg = decoded['error'] as String? ??
            'Cloud service returned HTTP ${resp.status}.';
        if (resp.status == 429) {
          throw NetworkApiFailure(msg);
        }
        if (resp.status == 401 || resp.status == 403) {
          throw ValidationFailure(msg);
        }
        throw NetworkApiFailure(msg);
      } on IOException catch (e) {
        _dropClient();
        if (attempt < maxWakeRetries && !isLocal) {
          await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
          continue;
        }
        final reason = switch (e) {
          SocketException(:final message) => message,
          HttpException(:final message) => message,
          TlsException(:final message) => message,
          _ => 'connection failed',
        };
        throw NetworkApiFailure('Cloud server unreachable: $reason');
      } on TimeoutException {
        _dropClient();
        if (attempt < maxWakeRetries && !isLocal) {
          await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
          continue;
        }
        throw const NetworkApiFailure(
          'Cloud server is waking up or timed out. Your local data remains safely saved.',
        );
      }
    }
    throw const NetworkApiFailure('Cloud request failed after wake retries.');
  }
}
