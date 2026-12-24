import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show BytesBuilder;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:ironlog/core/config/app_env_config.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/services/cloud_record_sync.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/domain/entities/sync_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Offline-first Cloud Authentication, Multi-User Vault Manager, and
/// Event-Driven Synchronization engine. Never uploads before an account exists,
/// never relies on a 12 PM fixed schedule, and never discards local data.
class CloudAuthSyncService {
  CloudAuthSyncService(
    this._db, {
    this._connectivityProbe,
    this._httpClientFactory,
    this._documentsPath,
    bool? enableBackgroundTimers,
  }) : _backgroundTimersAllowed = enableBackgroundTimers ??
            (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST'));

  final AppDatabase _db;
  final Future<bool> Function()? _connectivityProbe;
  final HttpClient Function()? _httpClientFactory;
  final Future<String> Function()? _documentsPath;
  final bool _backgroundTimersAllowed;

  /// While the app is open, changes made on another phone show up within this time.
  static const _pullInterval = Duration(minutes: 5);
  static const _maxFileBytes = 12 * 1024 * 1024;

  late final CloudRecordSync _records = CloudRecordSync(_db);
  StreamSubscription<Set<TableUpdate>>? _tableSub;
  Timer? _scanTimer;
  Timer? _pullTimer;
  Completer<void>? _runInFlight;
  int _quietRetries = 0;
  int _offlineTries = 0;
  Future<void>? _platformPlan;
  bool _planAgain = false;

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
    if (_isAndroid) {
      _dailySyncChannel.setMethodCallHandler((call) async {
        if (call.method == 'online') onConnectionBack();
      });
    }
    _mutationSub = SyncOutboxWriter.mutationStream.listen((_) {
      scheduleEventDrivenSync();
    });
    if (_backgroundTimersAllowed) {
      // Whatever screen made a change, it is found and queued shortly after.
      _tableSub = _db.tableUpdates(TableUpdateQuery.onAllTables([
        _db.workouts,
        _db.exercises,
        _db.exerciseMuscles,
        _db.exerciseMedia,
        _db.exerciseNotes,
        _db.routineFolders,
        _db.routines,
        _db.routineExercises,
        _db.routineSets,
        _db.workoutSplits,
        _db.customFoods,
        _db.progressPhotos,
        _db.activityLogs,
        _db.userProfiles,
        _db.userSettings,
        _db.nutritionTargets,
      ])).listen((_) {
        _scanTimer?.cancel();
        _scanTimer = Timer(const Duration(milliseconds: 800), () => unawaited(_scanLocalChanges()));
      });
      _pullTimer = Timer.periodic(_pullInterval, (_) {
        unawaited(runDueSyncIfNeeded(triggerSource: 'periodic'));
      });
    }
    unawaited(configureEventDrivenPlatformSync());
  }

  Future<void> _scanLocalChanges() async {
    try {
      final session = await getCurrentSession();
      if (session == null || (await _db.getPullState()).restorePending) return;
      final queued = await _records.queueChanges(session.userId);
      if (queued == 0 && (await _records.unsettledFiles()).isNotEmpty) scheduleEventDrivenSync();
    } catch (_) {
      // The database was closed, or the next scan (before every sync) finds it.
    }
  }

  /// The phone has a connection again: what waited is sent now, not at the next retry.
  void onConnectionBack() {
    if (_disposed || _lastKnownOnline) return;
    _offlineTries = 0;
    scheduleEventDrivenSync(delay: const Duration(seconds: 1));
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
    _planPlatformSync();
  }

  /// Asked for with every queued record, and there can be thousands: one at a time,
  /// and once more when something was queued meanwhile.
  void _planPlatformSync() {
    if (_platformPlan != null) {
      _planAgain = true;
      return;
    }
    _platformPlan = configureEventDrivenPlatformSync().whenComplete(() {
      _platformPlan = null;
      if (!_planAgain || _disposed) return;
      _planAgain = false;
      _planPlatformSync();
    });
  }

  void _scheduleRetryTimerIfPending(SyncStatusSnapshot status) {
    _retryBackoffTimer?.cancel();
    if (_disposed ||
        !_backgroundTimersAllowed ||
        !status.isAuthenticated ||
        !status.autoSyncEnabled ||
        (status.totalPendingOrFailed <= 0 && !status.restorePending)) {
      _quietRetries = 0;
      return;
    }
    unawaited(_startRetryTimer());
  }

  /// Runs again when the first waiting change is due: right away for an edit made
  /// during the last sync, after its backoff for one that failed.
  Future<void> _startRetryTimer() async {
    final session = await getCurrentSession();
    if (session == null) return;
    final due = (await _db.customSelect(
      'SELECT MIN(next_retry_at_ms) AS due FROM sync_queue WHERE $_belongsToUser;',
      variables: _userVariables(session.userId),
    ).getSingle()).read<int?>('due');
    if (_disposed) return;
    final waitMs = !_lastKnownOnline
        // Without a connection every try is for nothing; [onConnectionBack] is faster.
        ? 5000 * (1 << min(_offlineTries++, 6))
        // Nothing queued but still work left: images, or data not restored yet.
        : due == null
        ? 15000 * (1 << min(_quietRetries++, 5))
        : due - DateTime.now().toUtc().millisecondsSinceEpoch;
    _retryBackoffTimer?.cancel();
    _retryBackoffTimer = Timer(Duration(milliseconds: waitMs.clamp(1000, 5 * 60 * 1000)), () {
      if (_disposed) return;
      unawaited(runDueSyncIfNeeded(triggerSource: 'event_retry'));
    });
  }

  /// Rows another account left on this phone wait for that account to sign in:
  /// they are neither sent, counted nor retried for the current one.
  static const _belongsToUser = '(instr(payload_json, ?) > 0 OR instr(payload_json, ?) > 0 OR instr(payload_json, ?) = 0)';

  static List<Variable> _userVariables(String userId) => [
    Variable.withString('"mappedUserId":"$userId"'),
    Variable.withString('"mappedUserId":""'),
    Variable.withString('"mappedUserId":"'),
  ];

  void _dropClient() {
    _sharedClient?.close(force: true);
    _sharedClient = null;
  }

  void dispose() {
    _disposed = true;
    _debounceSyncTimer?.cancel();
    _retryBackoffTimer?.cancel();
    _scanTimer?.cancel();
    _pullTimer?.cancel();
    _dropClient();
    unawaited(_mutationSub?.cancel());
    unawaited(_tableSub?.cancel());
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
            (SELECT COUNT(*) FROM activity_logs) +
            (SELECT COUNT(*) FROM routines) +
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
    final counts = await _db.customSelect(
      "SELECT COUNT(*) AS waiting, COALESCE(SUM(status = 'failed'), 0) AS failed FROM sync_queue WHERE $_belongsToUser;",
      variables: _userVariables(session.userId),
    ).getSingle();
    final failed = counts.read<int>('failed');
    var pending = counts.read<int>('waiting') - failed;
    pending += (await _records.unsettledFiles()).length;
    return SyncStatusSnapshot(
      restorePending: (await _db.getPullState()).restorePending,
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

    // Asked for with every change of the queue: while one answer is on its way, one more is enough.
    var isAsking = false, askAgain = false;
    Future<void> emitLatest() async {
      if (_disposed || controller.isClosed) return;
      if (isAsking) {
        askAgain = true;
        return;
      }
      isAsking = true;
      do {
        askAgain = false;
        try {
          final snap = await getSyncStatus();
          if (!_disposed && !controller.isClosed) controller.add(snap);
        } catch (_) {}
      } while (askAgain && !_disposed && !controller.isClosed);
      isAsking = false;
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
        final mealLabel = meal.isEmpty ? '' : ' · ${MealSlot.fromDb(meal).label}';
        title = fName.isNotEmpty ? fName : 'Food Log (${payload['loggedDateKey'] ?? ''})';
        subtitle = isDel
            ? 'Pending deletion'
            : '${kcal != null ? '$kcal kcal' : 'Calories'}$mealLabel';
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
      case 'routine' || 'routine_folder' || 'workout_split' || 'custom_food' || 'activity':
        typeLabel = switch (row.entityType) {
          'routine' => 'Routine',
          'routine_folder' => 'Routine Folder',
          'workout_split' => 'Workout Split',
          'custom_food' => 'Custom Food',
          _ => payload['kind'] == 'sport' ? 'Sport' : 'Cardio',
        };
        title = '${payload['name'] ?? typeLabel}';
        subtitle = isDel ? 'Pending deletion' : 'Queued update';
      case 'exercise_note' || 'exercise_pref' || 'progress_photo':
        typeLabel = switch (row.entityType) {
          'exercise_note' => 'Exercise Note',
          'exercise_pref' => 'Exercise Preference',
          _ => 'Progress Photo',
        };
        title = row.entityType == 'exercise_note' && !isDel ? '${payload['note']}' : typeLabel;
        subtitle = isDel ? 'Pending deletion' : 'Queued update';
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

    // Another account's data never stays readable: whatever it had not synced is
    // locked away for its owner before this account's data comes in.
    final lastActiveUser = await _db.getLastActiveUserId();
    if (lastActiveUser != userId) {
      if (lastActiveUser != null) {
        await _records.queueChanges(lastActiveUser);
        await _db.transaction(() async {
          await _db.saveUserVaultSnapshot(userId: lastActiveUser);
          await _db.clearActiveUserDataTables();
        });
      }
      await _db.restoreUserVaultIfPresent(userId);
      await _db.setPullState(cursorMs: 0, restorePending: pullRemoteAfterPersist);
      await _db.setLastActiveUserId(userId);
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

    authStatusListenable.value = true;

    if (pullRemoteAfterPersist && baseUrl != null && baseUrl.isNotEmpty) {
      try {
        await pullUserSnapshot(baseUrl: baseUrl, bearerToken: accessToken);
      } catch (e) {
        // Sign-in stands; the restore is shown as unfinished and retried, and no
        // default value is uploaded before it succeeds.
        await _recordSyncError('Your saved data could not be loaded yet: ${e is AppFailure ? e.message : e}');
      }
    }

    await enqueueExistingBaselineIfNeeded(userId: userId);
    await configurePlatformNoonSync();

    final saved = await getCurrentSession();
    return saved!;
  }

  /// Uploads what is pending, then removes this account's data from the phone. The
  /// cloud copy is never touched. If something could not be uploaded, nothing is
  /// removed unless [forceOfflinePreserve]: then it is locked for this account and
  /// comes back at its next sign-in.
  Future<LogoutOutcome> attemptSignOutSafely({
    bool forceOfflinePreserve = false,
    String? customBackendUrl,
  }) async {
    final session = await getCurrentSession();
    if (session == null) {
      authStatusListenable.value = false;
      return const LogoutOutcome(signedOut: true, message: 'Signed out.');
    }

    final unfinished = await _records.hasUnfinishedWorkout();
    if (!forceOfflinePreserve) {
      if (unfinished) {
        return const LogoutOutcome(
          signedOut: false,
          pendingBlocked: true,
          pendingPreservedCount: 1,
          message: 'You have a workout in progress. Finish or discard it to save it to the cloud.',
        );
      }
      await _runInFlight?.future;
      final synced = await runDueSyncIfNeeded(
        forceImmediate: true,
        triggerSource: 'logout_preflight',
        customBackendUrl: customBackendUrl,
      );
      final status = await getSyncStatus(includeLocalCount: false);
      if (status.totalPendingOrFailed > 0) {
        return LogoutOutcome(
          signedOut: false,
          pendingBlocked: true,
          pendingPreservedCount: status.totalPendingOrFailed,
          message: synced.success ? 'Some changes are not in the cloud yet.' : synced.message,
        );
      }
      try {
        final baseUrl = await resolveBackendBaseUrl(overrideBaseUrl: customBackendUrl);
        if (baseUrl.isNotEmpty && _lastKnownOnline) {
          await _postJson(
            uri: Uri.parse('$baseUrl/api/v1/auth/logout'),
            body: {'refreshToken': session.refreshToken},
          );
        }
      } catch (_) {}
    }

    _retryBackoffTimer?.cancel();
    _debounceSyncTimer?.cancel();
    _scanTimer?.cancel();
    final files = await _records.files();
    final preserved = await _db.transaction(() async {
      // Counted again here, so an edit made a moment ago is not lost.
      await _records.queueChanges(session.userId);
      final waiting = (await getSyncStatus(includeLocalCount: false)).totalPendingOrFailed + (unfinished ? 1 : 0);
      if (waiting > 0) {
        await _db.saveUserVaultSnapshot(
          userId: session.userId,
          email: session.email,
          displayName: session.displayName,
        );
      } else {
        await _db.deleteUserVault(session.userId);
      }
      await _db.clearActiveUserDataTables();
      await _db.setLastActiveUserId(null);
      await (_db.delete(_db.authSessions)..where((t) => t.id.equals(AppDatabase.currentSessionId))).go();
      return waiting;
    });
    if (preserved == 0) await _deleteUserFiles(files);
    authStatusListenable.value = false;
    await configurePlatformNoonSync();

    return LogoutOutcome(
      signedOut: true,
      pendingPreservedCount: preserved,
      message: preserved > 0
          ? 'Signed out. $preserved unsynced change(s) are locked on this phone until ${session.email} signs in again.'
          : 'Signed out. Your data is in the cloud and was removed from this phone.',
    );
  }

  Future<void> _deleteUserFiles(List<CloudFile> files) async {
    for (final f in files) {
      try {
        await File(f.path).delete();
      } on FileSystemException {
        // Already gone.
      }
    }
    try {
      // Backups and reports exported for sharing.
      await for (final f in (await getTemporaryDirectory()).list()) {
        if (f is File && p.basename(f.path).toLowerCase().startsWith('ironlog')) await f.delete();
      }
    } catch (_) {}
  }

  Future<String> _documentsDirectory() async =>
      _documentsPath != null ? await _documentsPath() : (await getApplicationDocumentsDirectory()).path;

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

  /// Brings in what changed in the cloud since the last pull (everything after a
  /// sign-in), keeping deletions and newer changes made on this phone.
  Future<void> pullUserSnapshot({String? baseUrl, String? bearerToken}) async {
    final resolvedBaseUrl = baseUrl ?? await resolveBackendBaseUrl();
    if (resolvedBaseUrl.isEmpty) return;
    final session = await _ensureValidAccessToken(resolvedBaseUrl);
    if (session == null) return;
    final state = await _db.getPullState();
    final since = state.restorePending ? 0 : state.cursorMs;
    final snapshot = await _authorized(resolvedBaseUrl, (token) => _getJson(
      uri: Uri.parse('$resolvedBaseUrl/api/v1/sync/pull?sinceMs=$since'),
      bearerToken: token,
      maxWakeRetries: 2,
    ), token: bearerToken);
    // Signed out, or switched account, while waiting for the answer.
    if ((await getCurrentSession())?.userId != session.userId) return;
    await _records.applySnapshot(
      snapshot,
      userId: session.userId,
      restoring: state.restorePending,
      documentsPath: await _documentsDirectory(),
    );
  }

  /// Runs [send] with a valid token, renewing it once if the server refuses it.
  Future<T> _authorized<T>(String baseUrl, Future<T> Function(String token) send, {String? token}) async {
    final current = token ?? (await _ensureValidAccessToken(baseUrl))?.accessToken;
    if (current == null) throw const ValidationFailure('Not signed in.');
    try {
      return await send(current);
    } on ValidationFailure {
      final renewed = await _ensureValidAccessToken(baseUrl, forceRefresh: true);
      if (renewed == null) rethrow;
      return send(renewed.accessToken);
    }
  }

  /// Queues everything on this phone that the cloud has not confirmed. Waits while a
  /// restore is unfinished, so placeholders cannot replace real cloud values.
  Future<int> enqueueExistingBaselineIfNeeded({String? userId}) async {
    final owner = userId ?? (await getCurrentSession())?.userId;
    if (owner == null || owner.isEmpty || (await _db.getPullState()).restorePending) return 0;
    final count = await _records.queueChanges(owner);
    _syncActivityController.add(false);
    return count;
  }

  /// Uploads new images and downloads the ones this phone lacks. Returns how many
  /// uploads failed.
  Future<int> _transferFiles(String baseUrl, {required bool retryAbsent}) async {
    var failed = 0;
    for (final f in await _records.unsettledFiles(includeAbsent: retryAbsent)) {
      final uri = Uri.parse('$baseUrl/api/v1/sync/photos/${Uri.encodeComponent(f.cloudId)}');
      final file = File(f.path);
      try {
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.length > _maxFileBytes) {
            throw const ValidationFailure('A photo is larger than 12 MB and cannot be uploaded.');
          }
          final stored = await _authorized(baseUrl, (token) => _sendBytes('PUT', uri, token, bytes, _imageType(f.path)));
          if (stored.status == 404) continue; // An older server: keep waiting.
          if (stored.status >= 300) throw NetworkApiFailure('Photo upload failed (HTTP ${stored.status}).');
          await _records.markFile(f, stored: true);
        } else {
          final res = await _authorized(baseUrl, (token) => _sendBytes('GET', uri, token));
          if (res.status == 200) {
            await file.parent.create(recursive: true);
            // Written aside first: a cut-off download must not look complete.
            final part = await File('${f.path}.part').writeAsBytes(res.body, flush: true);
            await part.rename(f.path);
          }
          if (res.status == 200 || res.status == 404) await _records.markFile(f, stored: res.status == 200);
        }
      } catch (e) {
        failed++;
        await _recordSyncError(e is AppFailure ? e.message : '$e');
      }
    }
    return failed;
  }

  static String _imageType(String path) => switch (p.extension(path).toLowerCase()) {
    '.png' => 'image/png',
    '.webp' => 'image/webp',
    '.heic' || '.heif' => 'image/heic',
    _ => 'image/jpeg',
  };

  Future<({int status, Uint8List body})> _sendBytes(
    String method,
    Uri uri,
    String token, [
    List<int>? bytes,
    String? contentType,
  ]) async {
    final client = _sharedClient ??= (_httpClientFactory ?? () => HttpClient())();
    try {
      const limit = Duration(seconds: 90);
      final req = await client.openUrl(method, uri).timeout(limit);
      req.headers.set('Authorization', 'Bearer $token');
      if (bytes != null) {
        req.headers.set('Content-Type', contentType!);
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(limit);
      final body = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(limit)) {
        body.add(chunk);
      }
      if (res.statusCode == 401 || res.statusCode == 403) throw const ValidationFailure('Session expired.');
      return (status: res.statusCode, body: body.takeBytes());
    } on IOException {
      _dropClient();
      throw const NetworkApiFailure('Cloud server unreachable.');
    } on TimeoutException {
      _dropClient();
      throw const NetworkApiFailure('The photo transfer timed out; it will be retried.');
    }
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
    if (_runInFlight != null) {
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
    final pullState = await _db.getPullState();
    if (!pullState.restorePending) await _records.queueChanges(session.userId);
    final statusBefore = await getSyncStatus(includeLocalCount: false);
    // Pushing alone cannot show what other phones changed, or prove the cloud still
    // holds what it once confirmed: that is checked regularly and on request.
    final fullCheck = onlyQueueIds == null &&
        (forceImmediate ||
            pullState.restorePending ||
            triggerSource == 'app_startup' ||
            triggerSource == 'app_resumed' ||
            DateTime.now().toUtc().millisecondsSinceEpoch - pullState.lastPullAtMs >= _pullInterval.inMilliseconds);

    if (!forceImmediate && !statusBefore.autoSyncEnabled) {
      return SyncRunResult(
        success: true,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        message: 'Automatic sync paused.',
      );
    }

    if (statusBefore.totalPendingOrFailed <= 0 && !fullCheck) {
      return const SyncRunResult(
        success: true,
        syncedCount: 0,
        remainingPendingCount: 0,
        message: 'Synced.',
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
        error: statusBefore.totalPendingOrFailed > 0 || pullState.restorePending
            ? 'Waiting for connection; pending records saved safely offline.'
            : null,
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

    _offlineTries = 0;
    // A second caller may have started while the checks above were running.
    if (_runInFlight != null) {
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: statusBefore.totalPendingOrFailed,
        message: 'Synchronization already in progress.',
      );
    }
    final run = _runInFlight = Completer<void>();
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
      Future<SyncRunResult> stopped(Object e, int synced) async {
        final message = e is AppFailure ? e.message : '$e';
        await _recordSyncError(message);
        final after = await getSyncStatus(includeLocalCount: false);
        await configureEventDrivenPlatformSync();
        _scheduleRetryTimerIfPending(after);
        return SyncRunResult(
          success: false,
          syncedCount: synced,
          remainingPendingCount: after.totalPendingOrFailed,
          message: 'Sync interrupted: $message',
        );
      }

      if (fullCheck) {
        try {
          await pullUserSnapshot(baseUrl: baseUrl, bearerToken: ensuredSession.accessToken);
        } catch (e) {
          return await stopped(e, 0);
        }
        await _records.queueChanges(session.userId);
      }

      var (pushed, problem) = await _pushQueue(
        baseUrl,
        ignoreBackoff: forceImmediate || triggerSource == 'app_startup' || triggerSource == 'app_resumed',
        triggerSource: triggerSource,
        wakeRetries: forceImmediate ? 2 : 1,
        onlyQueueIds: onlyQueueIds,
      );
      if (problem is! _Refused?) return await stopped(problem, pushed);

      final failedFiles = await _transferFiles(baseUrl, retryAbsent: fullCheck);
      if (failedFiles > 0) problem ??= _Refused('$failedFiles photo(s) could not be uploaded yet; they will be retried.');

      if (fullCheck) {
        try {
          Future<int> missing() async => _records.requeueMissing(
            await _authorized(baseUrl, (token) => _getJson(
              uri: Uri.parse('$baseUrl/api/v1/sync/inventory'),
              bearerToken: token,
            )),
            session.userId,
          );
          if (await missing() > 0) {
            // The cloud lost something it had confirmed: send it again, then look again.
            final (again, stillWrong) = await _pushQueue(
              baseUrl, ignoreBackoff: true, triggerSource: 'verification', wakeRetries: 1);
            pushed += again;
            await _transferFiles(baseUrl, retryAbsent: false);
            final left = stillWrong == null ? await missing() : 1;
            if (left > 0) problem ??= const _Refused('Some records are not in the cloud yet; they will be retried.');
          }
        } on NotFoundFailure {
          // An older server without this check: its acknowledgements are all there is.
        } catch (e) {
          return await stopped(e, pushed);
        }
      }

      final after = await getSyncStatus(includeLocalCount: false);
      final waiting = after.totalPendingOrFailed;
      if (problem != null) {
        await _recordSyncError('$problem');
      } else if (waiting == 0) {
        await _recordSyncSuccess(DateTime.now().toUtc().millisecondsSinceEpoch);
      } else if (after.failedCount == 0) {
        // Only changes made while this ran are left; they are sent next.
        await _recordSyncAttemptOnly();
      } // else: failed changes that are not due yet keep the reason they failed.
      await configureEventDrivenPlatformSync();
      _scheduleRetryTimerIfPending(after);
      return SyncRunResult(
        success: problem == null && (waiting == 0 || onlyQueueIds != null),
        syncedCount: pushed,
        remainingPendingCount: waiting,
        message: problem != null
            ? '$problem'
            : waiting > 0
            ? '$waiting change(s) are saved on this phone and waiting to upload.'
            : pushed > 0
            ? 'Synced $pushed record(s) to cloud.'
            : 'Synced.',
      );
    } catch (e) {
      await _recordSyncError(e is AppFailure ? e.message : '$e');
      final after = await getSyncStatus(includeLocalCount: false);
      _scheduleRetryTimerIfPending(after);
      return SyncRunResult(
        success: false,
        syncedCount: 0,
        remainingPendingCount: after.totalPendingOrFailed,
        message: 'Sync interrupted: ${e is AppFailure ? e.message : e}',
      );
    } finally {
      _isSyncing = false;
      _runInFlight = null;
      run.complete();
      if (!_syncActivityController.isClosed) _syncActivityController.add(false);
    }
  }

  /// Sends queued records. Returns how many the server stored, and what went wrong:
  /// [_Refused] when it answered but did not accept everything, any other error when
  /// it could not be reached.
  Future<(int, Object?)> _pushQueue(
    String baseUrl, {
    required bool ignoreBackoff,
    required String triggerSource,
    required int wakeRetries,
    List<String>? onlyQueueIds,
  }) async {
    final session = await getCurrentSession();
    if (session == null) return (0, const ValidationFailure('Not signed in.'));
      String tzName = 'UTC';
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tzName = info.identifier;
      } catch (_) {}

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final eligible = [
        for (final r in await _db.customSelect(
          'SELECT id FROM sync_queue WHERE $_belongsToUser'
          '${onlyQueueIds != null && onlyQueueIds.isNotEmpty
              ? ' AND id IN (SELECT value FROM json_each(?))'
              : ignoreBackoff ? '' : ' AND next_retry_at_ms <= ?'} ORDER BY created_at_ms;',
          variables: [
            ..._userVariables(session.userId),
            if (onlyQueueIds != null && onlyQueueIds.isNotEmpty)
              Variable.withString(jsonEncode(onlyQueueIds))
            else if (!ignoreBackoff)
              Variable.withInt(nowMs),
          ],
        ).get())
          r.read<String>('id'),
      ];
      var syncedTotal = 0;
      var anyUnacked = false;
      const chunkSize = 80;
      for (var i = 0; i < eligible.length; i += chunkSize) {
        final ids = eligible.sublist(i, min(i + chunkSize, eligible.length));
        final chunk = await (_db.select(_db.syncQueue)
              ..where((t) => t.id.isIn(ids))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
            .get();
        final batchId = _uuid.v4();
        // The payload is JSON already: reading it only to write it again would keep the screen waiting.
        final recordsPayload = [
          for (final row in chunk)
            '{"queueId":${jsonEncode(row.id)},"entityType":${jsonEncode(row.entityType)},'
                '"entityId":${jsonEncode(row.entityId)},"operation":${jsonEncode(row.operation)},'
                '"updatedAtMs":${row.recordUpdatedAtMs},"payload":${row.payloadJson.isEmpty ? '{}' : row.payloadJson}}',
        ];

        if (recordsPayload.isEmpty) continue;

        final chunkIds = chunk.map((c) => c.id).toList();
        await (_db.update(_db.syncQueue)..where((t) => t.id.isIn(chunkIds)))
            .write(const SyncQueueCompanion(status: Value('syncing')));
        _syncActivityController.add(true);

        try {
          final res = await _authorized(baseUrl, (token) => _postJson(
            uri: Uri.parse('$baseUrl/api/v1/sync/push'),
            bearerToken: token,
            maxWakeRetries: wakeRetries,
            json: '{"syncBatchId":${jsonEncode(batchId)},"timezone":${jsonEncode(tzName)},'
                '"triggerSource":${jsonEncode(triggerSource)},"records":[${recordsPayload.join(',')}]}',
          ));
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
              if (deleted > 0) {
                removeIds.add(c.id);
                await _records.confirm(c);
              }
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
          return (syncedTotal, e);
        }
      }
    return (
      syncedTotal,
      anyUnacked ? const _Refused('Some records are still waiting to sync; they will be retried.') : null,
    );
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

  /// Sends [body], or [json] that is written already.
  Future<Map<String, dynamic>> _postJson({
    required Uri uri,
    Map<String, dynamic> body = const {},
    String? json,
    String? bearerToken,
    int maxWakeRetries = 1,
  }) {
    return _requestJson(
      method: 'POST',
      uri: uri,
      json: json ?? jsonEncode(body),
      bearerToken: bearerToken,
      maxWakeRetries: maxWakeRetries,
    );
  }

  Future<Map<String, dynamic>> _requestJson({
    required String method,
    required Uri uri,
    String json = '{}',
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
            req.add(utf8.encode(json));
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
            // Years of training are several megabytes: read away from the screen.
            final parsed = resp.body.length > 200000 ? await compute(jsonDecode, resp.body) : jsonDecode(resp.body);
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
        if (resp.status == 404) throw NotFoundFailure(msg);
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

/// The server answered, but not everything is stored.
class _Refused {
  const _Refused(this.message);
  final String message;

  @override
  String toString() => message;
}
