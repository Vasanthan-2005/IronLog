import 'package:flutter/foundation.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

@immutable
class RoutineFolderEntity {
  const RoutineFolderEntity({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String name;
  final int sortOrder;
  final int createdAtMs;
  final int updatedAtMs;
}

@immutable
class RoutineSetEntity {
  const RoutineSetEntity({
    required this.id,
    required this.routineExerciseId,
    required this.sortOrder,
    this.setType = SetType.normal,
    this.targetWeightGrams,
    this.targetReps,
    this.minReps,
    this.maxReps,
    this.targetDurationSeconds,
    this.targetDistanceMm,
    this.restSeconds,
  });

  final String id;
  final String routineExerciseId;
  final int sortOrder;
  final SetType setType;
  final int? targetWeightGrams;
  final int? targetReps;
  final int? minReps;
  final int? maxReps;
  final int? targetDurationSeconds;
  final int? targetDistanceMm;
  final int? restSeconds;

  RoutineSetEntity copyWith({
    int? sortOrder,
    SetType? setType,
    int? Function()? targetWeightGrams,
    int? Function()? targetReps,
    int? Function()? minReps,
    int? Function()? maxReps,
    int? Function()? targetDurationSeconds,
    int? Function()? targetDistanceMm,
    int? Function()? restSeconds,
  }) {
    return RoutineSetEntity(
      id: id,
      routineExerciseId: routineExerciseId,
      sortOrder: sortOrder ?? this.sortOrder,
      setType: setType ?? this.setType,
      targetWeightGrams: targetWeightGrams != null
          ? targetWeightGrams()
          : this.targetWeightGrams,
      targetReps: targetReps != null ? targetReps() : this.targetReps,
      minReps: minReps != null ? minReps() : this.minReps,
      maxReps: maxReps != null ? maxReps() : this.maxReps,
      targetDurationSeconds: targetDurationSeconds != null
          ? targetDurationSeconds()
          : this.targetDurationSeconds,
      targetDistanceMm: targetDistanceMm != null
          ? targetDistanceMm()
          : this.targetDistanceMm,
      restSeconds: restSeconds != null ? restSeconds() : this.restSeconds,
    );
  }
}

@immutable
class RoutineExerciseEntity {
  const RoutineExerciseEntity({
    required this.id,
    required this.routineId,
    required this.exerciseId,
    required this.exercise,
    required this.sortOrder,
    this.supersetGroupId,
    this.supersetOrder,
    this.restSeconds = 90,
    this.notes = '',
    this.targetIncrementGrams,
    this.sets = const [],
  });

  final String id;
  final String routineId;
  final String exerciseId;
  final ExerciseEntity exercise;
  final int sortOrder;
  final String? supersetGroupId;
  final int? supersetOrder;
  final int restSeconds;
  final String notes;
  final int? targetIncrementGrams;
  final List<RoutineSetEntity> sets;

  RoutineExerciseEntity copyWith({
    String? exerciseId,
    ExerciseEntity? exercise,
    int? sortOrder,
    String? Function()? supersetGroupId,
    int? Function()? supersetOrder,
    int? restSeconds,
    String? notes,
    int? Function()? targetIncrementGrams,
    List<RoutineSetEntity>? sets,
  }) {
    return RoutineExerciseEntity(
      id: id,
      routineId: routineId,
      exerciseId: exerciseId ?? this.exerciseId,
      exercise: exercise ?? this.exercise,
      sortOrder: sortOrder ?? this.sortOrder,
      supersetGroupId: supersetGroupId != null
          ? supersetGroupId()
          : this.supersetGroupId,
      supersetOrder: supersetOrder != null
          ? supersetOrder()
          : this.supersetOrder,
      restSeconds: restSeconds ?? this.restSeconds,
      notes: notes ?? this.notes,
      targetIncrementGrams: targetIncrementGrams != null
          ? targetIncrementGrams()
          : this.targetIncrementGrams,
      sets: sets ?? this.sets,
    );
  }
}

@immutable
class RoutineEntity {
  const RoutineEntity({
    required this.id,
    this.folderId,
    required this.name,
    this.notes = '',
    required this.sortOrder,
    this.isArchived = false,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.exerciseCount = 0,
    this.setCount = 0,
  });

  final String id;
  final String? folderId;
  final String name;
  final String notes;
  final int sortOrder;
  final bool isArchived;
  final int createdAtMs;
  final int updatedAtMs;
  final int exerciseCount;
  final int setCount;
}

@immutable
class RoutineDetailEntity {
  const RoutineDetailEntity({required this.routine, required this.exercises});

  final RoutineEntity routine;
  final List<RoutineExerciseEntity> exercises;
}

@immutable
class WorkoutSplitEntity {
  const WorkoutSplitEntity({
    required this.id,
    required this.name,
    this.description = '',
    this.goal = 'Hypertrophy & Strength',
    this.frequencyLabel = '',
    this.days = const [],
    this.folderId,
    this.isBuiltIn = false,
    this.sortOrder = 0,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String name;
  final String description;
  final String goal;
  final String frequencyLabel;
  final List<SplitDayTemplate> days;
  final String? folderId;
  final bool isBuiltIn;
  final int sortOrder;
  final int createdAtMs;
  final int updatedAtMs;

  int get trainingDayCount => days.where((d) => !d.isRestDay).length;
  int get restDayCount => days.where((d) => d.isRestDay).length;

  WorkoutSplitEntity copyWith({
    String? name,
    String? description,
    String? goal,
    String? frequencyLabel,
    List<SplitDayTemplate>? days,
    String? Function()? folderId,
    bool? isBuiltIn,
    int? sortOrder,
    int? updatedAtMs,
  }) {
    return WorkoutSplitEntity(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      goal: goal ?? this.goal,
      frequencyLabel: frequencyLabel ?? this.frequencyLabel,
      days: days ?? this.days,
      folderId: folderId != null ? folderId() : this.folderId,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}
