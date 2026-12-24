import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/services/sync_outbox_writer.dart';
import 'package:ironlog/domain/entities/user_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/repositories/repositories.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Stream<UserProfileEntity?> watchProfile() {
    return (_db.select(_db.userProfiles)
          ..where((t) => t.id.equals(AppDatabase.defaultProfileId)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : _mapProfile(row));
  }

  @override
  Future<UserProfileEntity> ensureProfile() async {
    final existing =
        await (_db.select(_db.userProfiles)
              ..where((t) => t.id.equals(AppDatabase.defaultProfileId)))
            .getSingleOrNull();
    if (existing != null) return _mapProfile(existing);

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.userProfiles)
        .insert(
          UserProfilesCompanion.insert(
            id: AppDatabase.defaultProfileId,
            displayName: 'Athlete',
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final created = await (_db.select(
      _db.userProfiles,
    )..where((t) => t.id.equals(AppDatabase.defaultProfileId))).getSingle();
    return _mapProfile(created);
  }

  @override
  Future<void> saveProfile(UserProfileEntity profile) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      await _db
          .into(_db.userProfiles)
          .insertOnConflictUpdate(
            UserProfilesCompanion(
              id: Value(profile.id),
              displayName: Value(
                profile.displayName.trim().isEmpty
                    ? 'Athlete'
                    : profile.displayName.trim(),
              ),
              gender: Value(profile.gender.dbValue),
              dobMs: Value(profile.dobMs),
              heightMm: Value(profile.heightMm),
              currentWeightGrams: Value(profile.currentWeightGrams),
              targetWeightGrams: Value(profile.targetWeightGrams),
              weeklyWorkoutGoal: Value(profile.weeklyWorkoutGoal.clamp(1, 14)),
              onboardingCompleted: Value(profile.onboardingCompleted),
              createdAtMs: Value(profile.createdAtMs),
              updatedAtMs: Value(now),
            ),
          );
      // Keep anatomical model setting synchronized with general user gender.
      await (_db.update(
        _db.userSettings,
      )..where((t) => t.id.equals(AppDatabase.defaultSettingsId))).write(
        UserSettingsCompanion(
          bodyModel: Value(profile.gender.dbValue),
          updatedAtMs: Value(now),
        ),
      );

      // Synchronize bodyweight changes from Profile Setup / Edit Profile into BodyMeasurements history,
      // while leaving historical completed workouts' snapshots untouched.
      if (profile.currentWeightGrams != null && profile.currentWeightGrams! > 0) {
        final latestBw =
            await (_db.select(_db.bodyMeasurements)
                  ..where((t) => t.bodyWeightGrams.isNotNull())
                  ..orderBy([(t) => OrderingTerm.desc(t.measuredAtMs)])
                  ..limit(1))
                .getSingleOrNull();
        if (latestBw == null ||
            latestBw.bodyWeightGrams != profile.currentWeightGrams) {
          await _db
              .into(_db.bodyMeasurements)
              .insert(
                BodyMeasurementsCompanion.insert(
                  id: 'bw-sync-$now',
                  measuredAtMs: now,
                  bodyWeightGrams: Value(profile.currentWeightGrams),
                  notes: const Value('Synced from profile'),
                  createdAtMs: now,
                  updatedAtMs: now,
                ),
              );
        }

        // Attach bodyweight snapshot to any active in-progress workout that started without one,
        // while keeping completed historical snapshots untouched.
        await (_db.update(_db.workouts)..where(
              (t) =>
                  t.status.equals(WorkoutStatus.inProgress.dbValue) &
                  t.bodyweightGramsSnapshot.isNull(),
            ))
            .write(
              WorkoutsCompanion(
                bodyweightGramsSnapshot: Value(profile.currentWeightGrams),
              ),
            );
      }
      await SyncOutboxWriter(_db).enqueueUpsert(
        entityType: 'profile',
        entityId: profile.id,
        payload: SyncOutboxWriter.serializeProfile(profile),
        recordUpdatedAtMs: now,
      );
    });
  }

  @override
  Stream<UserSettingsEntity> watchSettings() {
    return (_db.select(_db.userSettings)
          ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
        .watchSingleOrNull()
        .asyncMap((row) async {
          if (row != null) return _mapSettings(row);
          return getSettings();
        });
  }

  @override
  Future<UserSettingsEntity> getSettings() async {
    final row =
        await (_db.select(_db.userSettings)
              ..where((t) => t.id.equals(AppDatabase.defaultSettingsId)))
            .getSingleOrNull();
    if (row != null) return _mapSettings(row);

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.userSettings)
        .insert(
          UserSettingsCompanion.insert(
            id: AppDatabase.defaultSettingsId,
            updatedAtMs: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
    final created = await (_db.select(
      _db.userSettings,
    )..where((t) => t.id.equals(AppDatabase.defaultSettingsId))).getSingle();
    return _mapSettings(created);
  }

  @override
  Future<void> saveSettings(UserSettingsEntity settings) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final stored =
          await (_db.select(_db.userSettings)
                ..where((t) => t.id.equals(settings.id)))
              .getSingleOrNull();
      await _db
          .into(_db.userSettings)
          .insertOnConflictUpdate(
            UserSettingsCompanion(
              id: Value(settings.id),
              themeMode: Value(settings.themeMode.dbValue),
              themeVariant: Value(settings.themeVariant.dbValue),
              weightUnit: Value(settings.weightUnit.dbValue),
              distanceUnit: Value(settings.distanceUnit.dbValue),
              measurementUnit: Value(settings.measurementUnit.dbValue),
              weekStartDay: Value(settings.weekStartDay.clamp(1, 7)),
              defaultRestSeconds: Value(
                settings.defaultRestSeconds.clamp(15, 600),
              ),
              betweenExercisesRestSeconds: Value(
                settings.betweenExercisesRestSeconds.clamp(15, 600),
              ),
              timerSoundEnabled: Value(settings.timerSoundEnabled),
              timerSoundKey: Value(settings.timerSoundKey),
              timerVolume: Value(settings.timerVolume.clamp(0, 100)),
              showRpe: const Value(false),
              previousValueMode: Value(settings.previousValueMode.dbValue),
              keepScreenAwake: Value(settings.keepScreenAwake),
              smartSupersetScrolling: Value(settings.smartSupersetScrolling),
              hapticFeedback: Value(settings.hapticFeedback),
              prNotifications: Value(settings.prNotifications),
              prSoundKey: Value(settings.prSoundKey),
              prSoundEnabled: Value(settings.prSoundEnabled),
              prSoundVolume: Value(settings.prSoundVolume.clamp(0, 100)),
              includeWarmupsInPr: Value(settings.includeWarmupsInPr),
              restTimerEnabled: Value(settings.restTimerEnabled),
              restTimerMode: Value(settings.restTimerMode.dbValue),
              bodyModel: Value(settings.bodyModel.dbValue),
              restCompletionNotification:
                  Value(settings.restCompletionNotification),
              vibrationPattern: Value(settings.vibrationPattern.dbValue),
              activeSplitId: Value(settings.activeSplitId),
              activeSplitFolderId: Value(settings.activeSplitFolderId),
              updatedAtMs: Value(now),
            ),
          );
      await (_db.update(
        _db.userProfiles,
      )..where((t) => t.id.equals(AppDatabase.defaultProfileId))).write(
        UserProfilesCompanion(
          gender: Value(settings.bodyModel.dbValue),
          updatedAtMs: Value(now),
        ),
      );
      final updated = settings.copyWith(updatedAtMs: now);
      await SyncOutboxWriter(_db).enqueueUpsert(
        entityType: 'user_settings',
        entityId: updated.id,
        payload: SyncOutboxWriter.serializeUserSettings(updated),
        recordUpdatedAtMs: updated.updatedAtMs,
      );
      // The records of the workouts already done follow this setting as well.
      if ((stored?.includeWarmupsInPr ?? false) !=
          settings.includeWarmupsInPr) {
        await PersonalRecordRepositoryImpl(_db).recalculateAllRecords();
      }
    });
  }

  UserProfileEntity _mapProfile(UserProfile row) {
    return UserProfileEntity(
      id: row.id,
      displayName: row.displayName,
      gender: BodyModelPreference.fromDb(row.gender),
      dobMs: row.dobMs,
      heightMm: row.heightMm,
      currentWeightGrams: row.currentWeightGrams,
      targetWeightGrams: row.targetWeightGrams,
      weeklyWorkoutGoal: row.weeklyWorkoutGoal,
      onboardingCompleted: row.onboardingCompleted,
      createdAtMs: row.createdAtMs,
      updatedAtMs: row.updatedAtMs,
    );
  }

  UserSettingsEntity _mapSettings(UserSetting row) {
    return UserSettingsEntity(
      id: row.id,
      themeMode: AppThemePreference.fromDb(row.themeMode),
      themeVariant: AppThemeVariant.fromDb(row.themeVariant),
      weightUnit: WeightUnit.fromDb(row.weightUnit),
      distanceUnit: DistanceUnit.fromDb(row.distanceUnit),
      measurementUnit: BodyMeasurementUnit.fromDb(row.measurementUnit),
      weekStartDay: row.weekStartDay,
      defaultRestSeconds: row.defaultRestSeconds,
      betweenExercisesRestSeconds: row.betweenExercisesRestSeconds,
      timerSoundEnabled: row.timerSoundEnabled,
      timerSoundKey: row.timerSoundKey,
      timerVolume: row.timerVolume,
      previousValueMode: PreviousValueMode.fromDb(row.previousValueMode),
      keepScreenAwake: row.keepScreenAwake,
      smartSupersetScrolling: row.smartSupersetScrolling,
      hapticFeedback: row.hapticFeedback,
      prNotifications: row.prNotifications,
      prSoundKey: row.prSoundKey,
      prSoundEnabled: row.prSoundEnabled,
      prSoundVolume: row.prSoundVolume,
      includeWarmupsInPr: row.includeWarmupsInPr,
      restTimerEnabled: row.restTimerEnabled,
      restTimerMode: RestTimerMode.fromDb(row.restTimerMode),
      bodyModel: BodyModelPreference.fromDb(row.bodyModel),
      restCompletionNotification: row.restCompletionNotification,
      vibrationPattern: RestVibrationPattern.fromDb(row.vibrationPattern),
      activeSplitId: row.activeSplitId,
      activeSplitFolderId: row.activeSplitFolderId,
      updatedAtMs: row.updatedAtMs,
    );
  }
}
