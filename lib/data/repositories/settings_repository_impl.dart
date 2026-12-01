import 'package:drift/drift.dart';
import 'package:ironlog/data/database/app_database.dart';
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
            heightMm: Value(profile.heightMm),
            targetWeightGrams: Value(profile.targetWeightGrams),
            weeklyWorkoutGoal: Value(profile.weeklyWorkoutGoal.clamp(1, 14)),
            onboardingCompleted: Value(profile.onboardingCompleted),
            createdAtMs: Value(profile.createdAtMs),
            updatedAtMs: Value(now),
          ),
        );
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
              settings.defaultRestSeconds.clamp(5, 600),
            ),
            timerSoundEnabled: Value(settings.timerSoundEnabled),
            timerSoundKey: Value(settings.timerSoundKey),
            timerVolume: Value(settings.timerVolume.clamp(0, 100)),
            showRpe: Value(settings.showRpe),
            previousValueMode: Value(settings.previousValueMode.dbValue),
            keepScreenAwake: Value(settings.keepScreenAwake),
            smartSupersetScrolling: Value(settings.smartSupersetScrolling),
            hapticFeedback: Value(settings.hapticFeedback),
            prNotifications: Value(settings.prNotifications),
            includeWarmupsInPr: Value(settings.includeWarmupsInPr),
            restTimerEnabled: Value(settings.restTimerEnabled),
            updatedAtMs: Value(now),
          ),
        );
  }

  UserProfileEntity _mapProfile(UserProfile row) {
    return UserProfileEntity(
      id: row.id,
      displayName: row.displayName,
      heightMm: row.heightMm,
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
      timerSoundEnabled: row.timerSoundEnabled,
      timerSoundKey: row.timerSoundKey,
      timerVolume: row.timerVolume,
      showRpe: row.showRpe,
      previousValueMode: PreviousValueMode.fromDb(row.previousValueMode),
      keepScreenAwake: row.keepScreenAwake,
      smartSupersetScrolling: row.smartSupersetScrolling,
      hapticFeedback: row.hapticFeedback,
      prNotifications: row.prNotifications,
      includeWarmupsInPr: row.includeWarmupsInPr,
      restTimerEnabled: row.restTimerEnabled,
      updatedAtMs: row.updatedAtMs,
    );
  }
}
