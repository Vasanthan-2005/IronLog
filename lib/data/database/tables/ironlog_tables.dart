import 'package:drift/drift.dart';

/// 1. UserProfiles
class UserProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text()();
  IntColumn get heightMm => integer().nullable()();
  IntColumn get targetWeightGrams => integer().nullable()();
  IntColumn get weeklyWorkoutGoal => integer().withDefault(const Constant(4))();
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 2. UserSettings
class UserSettings extends Table {
  TextColumn get id => text()();
  TextColumn get themeMode => text().withDefault(const Constant('dark'))();
  TextColumn get themeVariant =>
      text().withDefault(const Constant('obsidian_orange'))();
  TextColumn get weightUnit => text().withDefault(const Constant('kg'))();
  TextColumn get distanceUnit => text().withDefault(const Constant('km'))();
  TextColumn get measurementUnit => text().withDefault(const Constant('cm'))();
  IntColumn get weekStartDay => integer().withDefault(const Constant(1))();
  IntColumn get defaultRestSeconds =>
      integer().withDefault(const Constant(90))();
  BoolColumn get timerSoundEnabled =>
      boolean().withDefault(const Constant(true))();
  TextColumn get timerSoundKey => text().withDefault(const Constant('chime'))();
  IntColumn get timerVolume => integer().withDefault(const Constant(80))();
  BoolColumn get showRpe => boolean().withDefault(const Constant(true))();
  TextColumn get previousValueMode =>
      text().withDefault(const Constant('all_routines'))();
  BoolColumn get keepScreenAwake =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get smartSupersetScrolling =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get hapticFeedback =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get prNotifications =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get includeWarmupsInPr =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get restTimerEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 3. MuscleGroups
@TableIndex(name: 'idx_muscle_groups_slug', columns: {#slug}, unique: true)
class MuscleGroups extends Table {
  TextColumn get id => text()();
  TextColumn get slug => text()();
  TextColumn get name => text()();
  TextColumn get bodyRegion => text()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 4. Exercises
@TableIndex(name: 'idx_exercises_name', columns: {#name})
@TableIndex(name: 'idx_exercises_primary_muscle', columns: {#primaryMuscleId})
@TableIndex(name: 'idx_exercises_equipment', columns: {#equipment})
@TableIndex(name: 'idx_exercises_type', columns: {#exerciseType})
class Exercises extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get equipment => text()();
  TextColumn get primaryMuscleId =>
      text().references(MuscleGroups, #id, onDelete: KeyAction.restrict)();
  TextColumn get exerciseType => text()();
  TextColumn get instructions => text().withDefault(const Constant(''))();
  IntColumn get defaultIncrementGrams =>
      integer().withDefault(const Constant(2500))();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  IntColumn get archivedAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 5. ExerciseMuscles
class ExerciseMuscles extends Table {
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get muscleGroupId =>
      text().references(MuscleGroups, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => text().withDefault(const Constant('secondary'))();

  @override
  Set<Column> get primaryKey => {exerciseId, muscleGroupId};
}

/// 6. ExerciseMedia
@TableIndex(name: 'idx_exercise_media_exercise', columns: {#exerciseId})
class ExerciseMedia extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get mediaType => text()();
  TextColumn get assetPath => text()();
  TextColumn get caption => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 7. ExerciseNotes
@TableIndex(name: 'idx_exercise_notes_exercise', columns: {#exerciseId})
class ExerciseNotes extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get note => text()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 8. RoutineFolders
class RoutineFolders extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 9. Routines
@TableIndex(name: 'idx_routines_folder', columns: {#folderId})
class Routines extends Table {
  TextColumn get id => text()();
  TextColumn get folderId => text().nullable().references(
    RoutineFolders,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 10. RoutineExercises
@TableIndex(name: 'idx_routine_exercises_routine', columns: {#routineId})
class RoutineExercises extends Table {
  TextColumn get id => text()();
  TextColumn get routineId =>
      text().references(Routines, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get sortOrder => integer()();
  TextColumn get supersetGroupId => text().nullable()();
  IntColumn get supersetOrder => integer().nullable()();
  IntColumn get restSeconds => integer().withDefault(const Constant(90))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get targetIncrementGrams => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 11. RoutineSets
@TableIndex(name: 'idx_routine_sets_exercise', columns: {#routineExerciseId})
class RoutineSets extends Table {
  TextColumn get id => text()();
  TextColumn get routineExerciseId =>
      text().references(RoutineExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get setType => text().withDefault(const Constant('normal'))();
  IntColumn get targetWeightGrams => integer().nullable()();
  IntColumn get targetReps => integer().nullable()();
  IntColumn get minReps => integer().nullable()();
  IntColumn get maxReps => integer().nullable()();
  IntColumn get targetDurationSeconds => integer().nullable()();
  IntColumn get targetDistanceMm => integer().nullable()();
  IntColumn get restSeconds => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 12. Workouts
@TableIndex(name: 'idx_workouts_status', columns: {#status})
@TableIndex(name: 'idx_workouts_started', columns: {#startedAtMs})
@TableIndex(name: 'idx_workouts_routine', columns: {#routineId})
class Workouts extends Table {
  TextColumn get id => text()();
  TextColumn get routineId => text().nullable().references(
    Routines,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text()();
  IntColumn get startedAtMs => integer()();
  IntColumn get endedAtMs => integer().nullable()();
  IntColumn get pausedAtMs => integer().nullable()();
  IntColumn get accumulatedPausedMs =>
      integer().withDefault(const Constant(0))();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('in_progress'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get activeTimerStartedAtMs => integer().nullable()();
  IntColumn get activeTimerDurationSeconds => integer().nullable()();
  IntColumn get activeTimerRemainingSeconds => integer().nullable()();
  BoolColumn get activeTimerPaused =>
      boolean().withDefault(const Constant(false))();
  TextColumn get activeTimerExerciseId => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 13. WorkoutExercises
@TableIndex(name: 'idx_workout_exercises_workout', columns: {#workoutId})
@TableIndex(name: 'idx_workout_exercises_exercise', columns: {#exerciseId})
class WorkoutExercises extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  TextColumn get exerciseNameSnapshot => text()();
  TextColumn get exerciseTypeSnapshot => text()();
  TextColumn get equipmentSnapshot => text()();
  TextColumn get primaryMuscleIdSnapshot => text()();
  IntColumn get sortOrder => integer()();
  TextColumn get supersetGroupId => text().nullable()();
  IntColumn get supersetOrder => integer().nullable()();
  IntColumn get restSeconds => integer().withDefault(const Constant(90))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 14. WorkoutSets
@TableIndex(name: 'idx_workout_sets_exercise', columns: {#workoutExerciseId})
@TableIndex(name: 'idx_workout_sets_completed', columns: {#isCompleted})
class WorkoutSets extends Table {
  TextColumn get id => text()();
  TextColumn get workoutExerciseId =>
      text().references(WorkoutExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortOrder => integer()();
  TextColumn get setType => text().withDefault(const Constant('normal'))();
  IntColumn get weightGrams => integer().nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSeconds => integer().nullable()();
  IntColumn get distanceMm => integer().nullable()();
  IntColumn get rpeTenths => integer().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get completedAtMs => integer().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 15. PersonalRecords
@TableIndex(name: 'idx_pr_exercise_type', columns: {#exerciseId, #recordType})
@TableIndex(name: 'idx_pr_workout', columns: {#workoutId})
class PersonalRecords extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get workoutSetId => text().nullable().references(
    WorkoutSets,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get recordType => text()();
  IntColumn get valuePrimary => integer()();
  IntColumn get valueSecondary => integer().nullable()();
  IntColumn get achievedAtMs => integer()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 16. BodyMeasurements
@TableIndex(name: 'idx_measurements_date', columns: {#measuredAtMs})
class BodyMeasurements extends Table {
  TextColumn get id => text()();
  IntColumn get measuredAtMs => integer()();
  IntColumn get bodyWeightGrams => integer().nullable()();
  IntColumn get bodyFatBasisPoints => integer().nullable()();
  IntColumn get neckMm => integer().nullable()();
  IntColumn get shouldersMm => integer().nullable()();
  IntColumn get chestMm => integer().nullable()();
  IntColumn get leftBicepsMm => integer().nullable()();
  IntColumn get rightBicepsMm => integer().nullable()();
  IntColumn get leftForearmMm => integer().nullable()();
  IntColumn get rightForearmMm => integer().nullable()();
  IntColumn get waistMm => integer().nullable()();
  IntColumn get abdomenMm => integer().nullable()();
  IntColumn get hipsMm => integer().nullable()();
  IntColumn get leftThighMm => integer().nullable()();
  IntColumn get rightThighMm => integer().nullable()();
  IntColumn get leftCalfMm => integer().nullable()();
  IntColumn get rightCalfMm => integer().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 17. ProgressPhotos
@TableIndex(name: 'idx_progress_photos_date', columns: {#takenAtMs})
class ProgressPhotos extends Table {
  TextColumn get id => text()();
  TextColumn get measurementId => text().nullable().references(
    BodyMeasurements,
    #id,
    onDelete: KeyAction.setNull,
  )();
  IntColumn get takenAtMs => integer()();
  TextColumn get poseCategory => text().withDefault(const Constant('front'))();
  TextColumn get filePath => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 18. WorkoutTags
@TableIndex(name: 'idx_workout_tags_name', columns: {#name}, unique: true)
class WorkoutTags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get colorHex => text().withDefault(const Constant('#FF5A2C'))();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 19. WorkoutTagLinks
class WorkoutTagLinks extends Table {
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get tagId =>
      text().references(WorkoutTags, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {workoutId, tagId};
}

/// 20. WorkoutEvents
@TableIndex(name: 'idx_workout_events_workout', columns: {#workoutId})
class WorkoutEvents extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get eventType => text()();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  IntColumn get occurredAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 21. BackupMetadata
class BackupMetadata extends Table {
  TextColumn get id => text()();
  IntColumn get backupVersion => integer()();
  IntColumn get exportedAtMs => integer()();
  TextColumn get sourcePlatform =>
      text().withDefault(const Constant('android'))();
  TextColumn get recordCountsJson => text().withDefault(const Constant('{}'))();
  TextColumn get checksum => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}
