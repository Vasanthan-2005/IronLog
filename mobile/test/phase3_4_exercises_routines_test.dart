import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/errors/app_failure.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/exercise_repository_impl.dart';
import 'package:ironlog/data/repositories/routine_repository_impl.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

void main() {
  group('Phase 3 & 4 Exercise Library and Routine Builder', () {
    test(
      'search, combined filters, and custom exercise validation work',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final exRepo = ExerciseRepositoryImpl(db);

        // Combined query + equipment + muscle filter.
        final filtered = await exRepo
            .watchExercises(
              const ExerciseFilter(
                query: 'press',
                muscleGroupId: ExerciseSeedCatalog.mgChest,
                equipment: EquipmentType.barbell,
              ),
            )
            .first;
        expect(filtered, isNotEmpty);
        expect(
          filtered.every((e) => e.equipment == EquipmentType.barbell),
          isTrue,
        );

        // Validation rejects empty name.
        await expectLater(
          () => exRepo.createCustomExercise(
            name: '   ',
            description: '',
            equipment: EquipmentType.dumbbell,
            primaryMuscleId: ExerciseSeedCatalog.mgChest,
            secondaryMuscleIds: const [],
            exerciseType: ExerciseType.weightedReps,
            instructions: '',
          ),
          throwsA(isA<ValidationFailure>()),
        );

        final custom = await exRepo.createCustomExercise(
          name: 'Guillotine Dumbbell Press',
          description: 'Custom chest stretch press',
          equipment: EquipmentType.dumbbell,
          primaryMuscleId: ExerciseSeedCatalog.mgChest,
          secondaryMuscleIds: const [ExerciseSeedCatalog.mgTriceps],
          exerciseType: ExerciseType.weightedReps,
          instructions: 'Flare slightly and pause.',
          initialNote: 'Seat notch 2',
        );
        await exRepo.toggleFavorite(custom.id);

        final favs = await exRepo
            .watchExercises(const ExerciseFilter(favoritesOnly: true))
            .first;
        expect(favs.any((e) => e.id == custom.id), isTrue);

        final detail = await exRepo.getExerciseDetail(custom.id);
        expect(detail.notes.length, 1);
        expect(detail.notes.first.isPinned, isTrue);
      },
    );

    test(
      'routine folders, reordering, and superset group invariants persist',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final exRepo = ExerciseRepositoryImpl(db);
        final routineRepo = RoutineRepositoryImpl(db);

        final f1 = await routineRepo.createFolder('Hypertrophy');
        final f2 = await routineRepo.createFolder('Strength');
        await routineRepo.reorderFolders([f2.id, f1.id]);
        final folders = await routineRepo.watchFolders().first;
        expect(folders.map((f) => f.id).toList(), [f2.id, f1.id]);

        final r = await routineRepo.createRoutine(
          name: 'Upper Push/Pull',
          folderId: f1.id,
        );

        final ex1 = await exRepo.getExerciseDetail(
          ExerciseSeedCatalog.exercises[0].id,
        );
        final ex2 = await exRepo.getExerciseDetail(
          ExerciseSeedCatalog.exercises[16].id,
        );
        final ex3 = await exRepo.getExerciseDetail(
          ExerciseSeedCatalog.exercises[34].id,
        );

        // Save 3 exercises: first two in superset, third standalone (plus test giant set).
        await routineRepo.saveRoutineStructure(
          routineId: r.id,
          name: 'Upper Push/Pull',
          notes: 'A1/A2 superset',
          exercises: [
            RoutineExerciseEntity(
              id: 're-a',
              routineId: r.id,
              exerciseId: ex1.exercise.id,
              exercise: ex1.exercise,
              sortOrder: 0,
              supersetGroupId: 'ss-1',
              sets: const [
                RoutineSetEntity(
                  id: 's-1',
                  routineExerciseId: 're-a',
                  sortOrder: 0,
                  minReps: 6,
                  maxReps: 10,
                ),
              ],
            ),
            RoutineExerciseEntity(
              id: 're-b',
              routineId: r.id,
              exerciseId: ex2.exercise.id,
              exercise: ex2.exercise,
              sortOrder: 1,
              supersetGroupId: 'ss-1',
              sets: const [
                RoutineSetEntity(
                  id: 's-2',
                  routineExerciseId: 're-b',
                  sortOrder: 0,
                  targetReps: 10,
                ),
              ],
            ),
            RoutineExerciseEntity(
              id: 're-c',
              routineId: r.id,
              exerciseId: ex3.exercise.id,
              exercise: ex3.exercise,
              sortOrder: 2,
              supersetGroupId: 'orphan-group-must-dissolve',
            ),
          ],
        );

        final reloaded = await routineRepo.getRoutineDetail(r.id);
        expect(reloaded.exercises.length, 3);
        expect(reloaded.exercises[0].supersetGroupId, 'ss-1');
        expect(reloaded.exercises[1].supersetGroupId, 'ss-1');
        // Single-exercise superset group must automatically dissolve.
        expect(reloaded.exercises[2].supersetGroupId, isNull);

        final dup = await routineRepo.duplicateRoutine(r.id);
        final dupDetail = await routineRepo.getRoutineDetail(dup.id);
        expect(dupDetail.exercises.length, 3);
        expect(
          dupDetail.exercises[0].supersetGroupId,
          dupDetail.exercises[1].supersetGroupId,
        );
        expect(dupDetail.exercises[0].supersetGroupId, isNot('ss-1'));
      },
    );

    test(
      'createSplitProgram creates a complete 5-day routine split atomically',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final routineRepo = RoutineRepositoryImpl(db);

        final template = RoutineSplitTemplates.forDaysCount(5);
        final trainingDays = template.days.where((d) => !d.isRestDay).toList();
        expect(template.days.length, 7);
        expect(trainingDays.length, 5);

        final folder = await routineRepo.createSplitProgram(
          folderName: template.title,
          days: template.days,
        );
        expect(folder.name, template.title);

        final routines = await routineRepo.watchRoutines().first;
        final createdDays = routines
            .where((r) => r.folderId == folder.id)
            .toList();
        expect(createdDays.length, 5);
        for (var i = 0; i < 5; i++) {
          expect(createdDays[i].name, trainingDays[i].dayName);
          final detail = await routineRepo.getRoutineDetail(createdDays[i].id);
          expect(detail.exercises.length, trainingDays[i].exercises.length);
          expect(detail.exercises.first.sets, isNotEmpty);
        }
      },
    );
  });
}
