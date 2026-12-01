import 'package:flutter/foundation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

@immutable
class MuscleGroupEntity {
  const MuscleGroupEntity({
    required this.id,
    required this.slug,
    required this.name,
    required this.bodyRegion,
    required this.sortOrder,
  });

  final String id;
  final String slug;
  final String name;
  final String bodyRegion;
  final int sortOrder;
}

@immutable
class ExerciseEntity {
  const ExerciseEntity({
    required this.id,
    required this.name,
    this.description = '',
    required this.equipment,
    required this.primaryMuscleId,
    required this.exerciseType,
    this.instructions = '',
    this.defaultIncrementGrams = 2500,
    this.isCustom = false,
    this.isFavorite = false,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.archivedAtMs,
    this.primaryMuscleName,
    this.primaryMuscleSlug,
    this.secondaryMuscleIds = const [],
    this.mediaAssetPath,
  });

  final String id;
  final String name;
  final String description;
  final EquipmentType equipment;
  final String primaryMuscleId;
  final ExerciseType exerciseType;
  final String instructions;
  final int defaultIncrementGrams;
  final bool isCustom;
  final bool isFavorite;
  final int createdAtMs;
  final int updatedAtMs;
  final int? archivedAtMs;
  final String? primaryMuscleName;
  final String? primaryMuscleSlug;
  final List<String> secondaryMuscleIds;
  final String? mediaAssetPath;

  bool get isArchived => archivedAtMs != null;

  ExerciseEntity copyWith({
    String? name,
    String? description,
    EquipmentType? equipment,
    String? primaryMuscleId,
    ExerciseType? exerciseType,
    String? instructions,
    int? defaultIncrementGrams,
    bool? isCustom,
    bool? isFavorite,
    int? updatedAtMs,
    int? archivedAtMs,
    String? primaryMuscleName,
    String? primaryMuscleSlug,
    List<String>? secondaryMuscleIds,
    String? mediaAssetPath,
  }) {
    return ExerciseEntity(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      equipment: equipment ?? this.equipment,
      primaryMuscleId: primaryMuscleId ?? this.primaryMuscleId,
      exerciseType: exerciseType ?? this.exerciseType,
      instructions: instructions ?? this.instructions,
      defaultIncrementGrams:
          defaultIncrementGrams ?? this.defaultIncrementGrams,
      isCustom: isCustom ?? this.isCustom,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      archivedAtMs: archivedAtMs ?? this.archivedAtMs,
      primaryMuscleName: primaryMuscleName ?? this.primaryMuscleName,
      primaryMuscleSlug: primaryMuscleSlug ?? this.primaryMuscleSlug,
      secondaryMuscleIds: secondaryMuscleIds ?? this.secondaryMuscleIds,
      mediaAssetPath: mediaAssetPath ?? this.mediaAssetPath,
    );
  }
}

@immutable
class ExerciseNoteEntity {
  const ExerciseNoteEntity({
    required this.id,
    required this.exerciseId,
    required this.note,
    this.isPinned = false,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final String id;
  final String exerciseId;
  final String note;
  final bool isPinned;
  final int createdAtMs;
  final int updatedAtMs;
}

@immutable
class ExerciseHistorySetItem {
  const ExerciseHistorySetItem({
    required this.setOrder,
    required this.setType,
    this.weightGrams,
    this.reps,
    this.durationSeconds,
    this.distanceMm,
    this.rpeTenths,
  });

  final int setOrder;
  final SetType setType;
  final int? weightGrams;
  final int? reps;
  final int? durationSeconds;
  final int? distanceMm;
  final int? rpeTenths;
}

@immutable
class ExerciseHistoryEntry {
  const ExerciseHistoryEntry({
    required this.workoutId,
    required this.workoutName,
    required this.performedAtMs,
    required this.totalVolumeGramReps,
    required this.sets,
  });

  final String workoutId;
  final String workoutName;
  final int performedAtMs;
  final int totalVolumeGramReps;
  final List<ExerciseHistorySetItem> sets;
}

@immutable
class ExerciseFilter {
  const ExerciseFilter({
    this.query = '',
    this.muscleGroupId,
    this.equipment,
    this.exerciseType,
    this.favoritesOnly = false,
    this.customOnly = false,
    this.includeArchived = false,
  });

  final String query;
  final String? muscleGroupId;
  final EquipmentType? equipment;
  final ExerciseType? exerciseType;
  final bool favoritesOnly;
  final bool customOnly;
  final bool includeArchived;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      muscleGroupId != null ||
      equipment != null ||
      exerciseType != null ||
      favoritesOnly ||
      customOnly;

  ExerciseFilter copyWith({
    String? query,
    String? Function()? muscleGroupId,
    EquipmentType? Function()? equipment,
    ExerciseType? Function()? exerciseType,
    bool? favoritesOnly,
    bool? customOnly,
    bool? includeArchived,
  }) {
    return ExerciseFilter(
      query: query ?? this.query,
      muscleGroupId: muscleGroupId != null
          ? muscleGroupId()
          : this.muscleGroupId,
      equipment: equipment != null ? equipment() : this.equipment,
      exerciseType: exerciseType != null ? exerciseType() : this.exerciseType,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      customOnly: customOnly ?? this.customOnly,
      includeArchived: includeArchived ?? this.includeArchived,
    );
  }
}

@immutable
class ExerciseDetailEntity {
  const ExerciseDetailEntity({
    required this.exercise,
    required this.secondaryMuscles,
    required this.notes,
    this.mediaAssetPath,
    required this.totalWorkouts,
    required this.totalVolumeGramReps,
    this.heaviestWeightGrams,
    this.bestEstimated1RmGrams,
    this.bestSetWeightGrams,
    this.bestSetReps,
    this.bestDurationSeconds,
    this.bestDistanceMm,
    required this.history,
  });

  final ExerciseEntity exercise;
  final List<MuscleGroupEntity> secondaryMuscles;
  final List<ExerciseNoteEntity> notes;
  final String? mediaAssetPath;
  final int totalWorkouts;
  final int totalVolumeGramReps;
  final int? heaviestWeightGrams;
  final int? bestEstimated1RmGrams;
  final int? bestSetWeightGrams;
  final int? bestSetReps;
  final int? bestDurationSeconds;
  final int? bestDistanceMm;
  final List<ExerciseHistoryEntry> history;
}
