class SplitSetPreset {
  const SplitSetPreset({
    this.reps = 10,
    this.minReps,
    this.maxReps,
    this.durationSeconds,
  });

  final int? reps;
  final int? minReps;
  final int? maxReps;
  final int? durationSeconds;

  Map<String, dynamic> toJson() => {
    'reps': reps,
    'minReps': minReps,
    'maxReps': maxReps,
    'durationSeconds': durationSeconds,
  };

  factory SplitSetPreset.fromJson(Map<String, dynamic> json) => SplitSetPreset(
    reps: json['reps'] as int?,
    minReps: json['minReps'] as int?,
    maxReps: json['maxReps'] as int?,
    durationSeconds: json['durationSeconds'] as int?,
  );

  SplitSetPreset copyWith({
    int? Function()? reps,
    int? Function()? minReps,
    int? Function()? maxReps,
    int? Function()? durationSeconds,
  }) {
    return SplitSetPreset(
      reps: reps != null ? reps() : this.reps,
      minReps: minReps != null ? minReps() : this.minReps,
      maxReps: maxReps != null ? maxReps() : this.maxReps,
      durationSeconds: durationSeconds != null
          ? durationSeconds()
          : this.durationSeconds,
    );
  }
}

class SplitExercisePreset {
  const SplitExercisePreset({
    required this.exerciseId,
    this.sets = const [
      SplitSetPreset(reps: 10, minReps: 8, maxReps: 12),
      SplitSetPreset(reps: 10, minReps: 8, maxReps: 12),
      SplitSetPreset(reps: 10, minReps: 8, maxReps: 12),
    ],
    this.restSeconds = 90,
  });

  final String exerciseId;
  final List<SplitSetPreset> sets;
  final int restSeconds;

  Map<String, dynamic> toJson() => {
    'exerciseId': exerciseId,
    'sets': sets.map((s) => s.toJson()).toList(),
    'restSeconds': restSeconds,
  };

  factory SplitExercisePreset.fromJson(Map<String, dynamic> json) =>
      SplitExercisePreset(
        exerciseId: json['exerciseId'] as String? ?? '',
        sets: (json['sets'] as List<dynamic>? ?? const [])
            .map((e) => SplitSetPreset.fromJson(e as Map<String, dynamic>))
            .toList(),
        restSeconds: json['restSeconds'] as int? ?? 90,
      );

  SplitExercisePreset copyWith({
    String? exerciseId,
    List<SplitSetPreset>? sets,
    int? restSeconds,
  }) {
    return SplitExercisePreset(
      exerciseId: exerciseId ?? this.exerciseId,
      sets: sets ?? this.sets,
      restSeconds: restSeconds ?? this.restSeconds,
    );
  }
}

class SplitDayTemplate {
  const SplitDayTemplate({
    required this.dayName,
    required this.notes,
    required this.exercises,
    this.isRestDay = false,
    this.targetMuscles = const [],
    this.recommendedRestSummary = '',
    this.linkedRoutineId,
  });

  final String dayName;
  final String notes;
  final List<SplitExercisePreset> exercises;
  final bool isRestDay;
  final List<String> targetMuscles;
  final String recommendedRestSummary;
  final String? linkedRoutineId;

  Map<String, dynamic> toJson() => {
    'dayName': dayName,
    'notes': notes,
    'exercises': exercises.map((e) => e.toJson()).toList(),
    'isRestDay': isRestDay,
    'targetMuscles': targetMuscles,
    'recommendedRestSummary': recommendedRestSummary,
    'linkedRoutineId': linkedRoutineId,
  };

  factory SplitDayTemplate.fromJson(Map<String, dynamic> json) =>
      SplitDayTemplate(
        dayName: json['dayName'] as String? ?? 'Training Day',
        notes: json['notes'] as String? ?? '',
        exercises: (json['exercises'] as List<dynamic>? ?? const [])
            .map(
              (e) => SplitExercisePreset.fromJson(e as Map<String, dynamic>),
            )
            .toList(),
        isRestDay: json['isRestDay'] as bool? ?? false,
        targetMuscles:
            (json['targetMuscles'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        recommendedRestSummary:
            json['recommendedRestSummary'] as String? ?? '',
        linkedRoutineId: json['linkedRoutineId'] as String?,
      );

  SplitDayTemplate copyWith({
    String? dayName,
    String? notes,
    List<SplitExercisePreset>? exercises,
    bool? isRestDay,
    List<String>? targetMuscles,
    String? recommendedRestSummary,
    String? Function()? linkedRoutineId,
  }) {
    return SplitDayTemplate(
      dayName: dayName ?? this.dayName,
      notes: notes ?? this.notes,
      exercises: exercises ?? this.exercises,
      isRestDay: isRestDay ?? this.isRestDay,
      targetMuscles: targetMuscles ?? this.targetMuscles,
      recommendedRestSummary:
          recommendedRestSummary ?? this.recommendedRestSummary,
      linkedRoutineId: linkedRoutineId != null
          ? linkedRoutineId()
          : this.linkedRoutineId,
    );
  }
}

class SplitProgramTemplate {
  const SplitProgramTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.daysPerWeek,
    required this.days,
    this.description = '',
    this.goal = 'Hypertrophy & Strength',
    this.frequencyLabel = '',
  });

  final String id;
  final String title;
  final String subtitle;
  final int daysPerWeek;
  final List<SplitDayTemplate> days;
  final String description;
  final String goal;
  final String frequencyLabel;

  int get trainingDayCount => days.where((d) => !d.isRestDay).length;
  int get restDayCount => days.where((d) => d.isRestDay).length;
}

abstract final class RoutineSplitTemplates {
  static String _id(int num) =>
      '10000000-0000-4000-8000-00000000${num.toString().padLeft(4, '0')}';

  static List<SplitSetPreset> _sets(int count, int minR, int maxR) {
    final mid = ((minR + maxR) / 2).round();
    return List.generate(
      count,
      (_) => SplitSetPreset(reps: mid, minReps: minR, maxReps: maxR),
    );
  }

  static const SplitDayTemplate restDay = SplitDayTemplate(
    dayName: 'Rest & Recovery',
    notes: 'Active recovery walk, mobility work, hydration, and sleep focus.',
    exercises: [],
    isRestDay: true,
    targetMuscles: ['Recovery'],
    recommendedRestSummary: 'Full nervous & muscular recovery day',
  );

  // Shared days for 7-day schedules
  static final SplitDayTemplate _pushA = SplitDayTemplate(
    dayName: 'Push A (Heavy Chest & Delts)',
    notes: 'Horizontal press priority followed by vertical press and triceps.',
    targetMuscles: ['Chest', 'Shoulders', 'Triceps'],
    recommendedRestSummary: '3 min compounds · 65-90s isolations',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(1),
        restSeconds: 180,
        sets: _sets(4, 6, 8),
      ), // Barbell Bench Press
      SplitExercisePreset(
        exerciseId: _id(32),
        restSeconds: 180,
        sets: _sets(3, 6, 8),
      ), // Barbell Overhead Press
      SplitExercisePreset(
        exerciseId: _id(5),
        restSeconds: 135,
        sets: _sets(3, 8, 12),
      ), // Incline DB Press
      SplitExercisePreset(
        exerciseId: _id(164),
        restSeconds: 65,
        sets: _sets(4, 12, 15),
      ), // DB Lateral Raise
      SplitExercisePreset(
        exerciseId: _id(61),
        restSeconds: 75,
        sets: _sets(3, 10, 14),
      ), // Cable Rope Pushdown
      SplitExercisePreset(
        exerciseId: _id(63),
        restSeconds: 75,
        sets: _sets(3, 10, 14),
      ), // Overhead Cable Rope Ext
    ],
  );

  static final SplitDayTemplate _pullA = SplitDayTemplate(
    dayName: 'Pull A (Width, Thickness & Biceps)',
    notes: 'Vertical pull paired with horizontal row, rear delts, and arms.',
    targetMuscles: ['Back', 'Biceps', 'Shoulders'],
    recommendedRestSummary: '2.5-3 min rows & pulls · 75s arms',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(22),
        restSeconds: 150,
        sets: _sets(4, 6, 10),
      ), // Pull-Up
      SplitExercisePreset(
        exerciseId: _id(17),
        restSeconds: 180,
        sets: _sets(4, 6, 10),
      ), // Barbell Bent-Over Row
      SplitExercisePreset(
        exerciseId: _id(27),
        restSeconds: 105,
        sets: _sets(3, 10, 12),
      ), // Seated Cable Row
      SplitExercisePreset(
        exerciseId: _id(41),
        restSeconds: 65,
        sets: _sets(3, 12, 15),
      ), // Cable Face Pull
      SplitExercisePreset(
        exerciseId: _id(47),
        restSeconds: 75,
        sets: _sets(3, 8, 12),
      ), // Barbell Curl
      SplitExercisePreset(
        exerciseId: _id(51),
        restSeconds: 75,
        sets: _sets(3, 10, 12),
      ), // Hammer Curl
    ],
  );

  static final SplitDayTemplate _legsA = SplitDayTemplate(
    dayName: 'Legs A (Quad & Posterior Strength)',
    notes: 'Back squat strength followed by hinge mechanics and calves/core.',
    targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves', 'Core'],
    recommendedRestSummary: '3.5 min squats · 2-3 min hinges · 60s calves',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(81),
        restSeconds: 210,
        sets: _sets(4, 5, 8),
      ), // Barbell Back Squat
      SplitExercisePreset(
        exerciseId: _id(96),
        restSeconds: 180,
        sets: _sets(3, 8, 10),
      ), // Barbell RDL
      SplitExercisePreset(
        exerciseId: _id(84),
        restSeconds: 135,
        sets: _sets(3, 10, 12),
      ), // Leg Press
      SplitExercisePreset(
        exerciseId: _id(99),
        restSeconds: 90,
        sets: _sets(3, 10, 14),
      ), // Lying Leg Curl
      SplitExercisePreset(
        exerciseId: _id(120),
        restSeconds: 60,
        sets: _sets(4, 12, 16),
      ), // Standing Calf Raise
      SplitExercisePreset(
        exerciseId: _id(130),
        restSeconds: 60,
        sets: _sets(3, 10, 15),
      ), // Hanging Leg Raise
    ],
  );

  static final SplitDayTemplate _pushB = SplitDayTemplate(
    dayName: 'Push B (Incline & Arnold Focus)',
    notes: 'Upper pec hypertrophy, Arnold press rotation, and triceps volume.',
    targetMuscles: ['Chest', 'Shoulders', 'Triceps'],
    recommendedRestSummary: '2-2.5 min presses · 65-90s isolations',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(2),
        restSeconds: 180,
        sets: _sets(4, 8, 10),
      ), // Incline Barbell Bench
      SplitExercisePreset(
        exerciseId: _id(34),
        restSeconds: 135,
        sets: _sets(3, 8, 12),
      ), // Arnold Press
      SplitExercisePreset(
        exerciseId: _id(8),
        restSeconds: 90,
        sets: _sets(3, 12, 15),
      ), // Cable Crossover
      SplitExercisePreset(
        exerciseId: _id(36),
        restSeconds: 65,
        sets: _sets(4, 12, 16),
      ), // Cable Lateral Raise
      SplitExercisePreset(
        exerciseId: _id(60),
        restSeconds: 90,
        sets: _sets(3, 8, 12),
      ), // EZ Bar Skullcrusher
      SplitExercisePreset(
        exerciseId: _id(13),
        restSeconds: 120,
        sets: _sets(3, 8, 12),
      ), // Chest Dip
    ],
  );

  static final SplitDayTemplate _pullB = SplitDayTemplate(
    dayName: 'Pull B (Lats, Traps & Brachialis)',
    notes: 'Lat pulldowns, dumbbell rows, shrugs, rear delts, and preacher curl.',
    targetMuscles: ['Back', 'Biceps', 'Forearms', 'Shoulders'],
    recommendedRestSummary: '2 min rows & pulldowns · 75s arms',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(25),
        restSeconds: 120,
        sets: _sets(4, 8, 12),
      ), // Wide-Grip Lat Pulldown
      SplitExercisePreset(
        exerciseId: _id(157),
        restSeconds: 120,
        sets: _sets(4, 8, 12),
      ), // Dumbbell Row
      SplitExercisePreset(
        exerciseId: _id(28),
        restSeconds: 75,
        sets: _sets(3, 12, 15),
      ), // Straight-Arm Pulldown
      SplitExercisePreset(
        exerciseId: _id(39),
        restSeconds: 65,
        sets: _sets(3, 12, 15),
      ), // Reverse Pec Deck Fly
      SplitExercisePreset(
        exerciseId: _id(30),
        restSeconds: 75,
        sets: _sets(3, 10, 12),
      ), // Barbell Shrug
      SplitExercisePreset(
        exerciseId: _id(52),
        restSeconds: 75,
        sets: _sets(3, 10, 12),
      ), // Preacher Curl
    ],
  );

  static final SplitDayTemplate _legsB = SplitDayTemplate(
    dayName: 'Legs B (Front Squat, Glutes & Calves)',
    notes: 'Unilateral stability, hip thrust posterior emphasis, and seated calves.',
    targetMuscles: ['Quadriceps', 'Glutes', 'Hamstrings', 'Calves', 'Core'],
    recommendedRestSummary: '2.5-3 min compounds · 60-90s accessories',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(82),
        restSeconds: 180,
        sets: _sets(3, 6, 10),
      ), // Barbell Front Squat
      SplitExercisePreset(
        exerciseId: _id(108),
        restSeconds: 150,
        sets: _sets(4, 8, 12),
      ), // Barbell Hip Thrust
      SplitExercisePreset(
        exerciseId: _id(87),
        restSeconds: 135,
        sets: _sets(3, 8, 12),
      ), // Bulgarian Split Squat
      SplitExercisePreset(
        exerciseId: _id(86),
        restSeconds: 90,
        sets: _sets(3, 12, 15),
      ), // Leg Extension
      SplitExercisePreset(
        exerciseId: _id(100),
        restSeconds: 90,
        sets: _sets(3, 10, 14),
      ), // Seated Leg Curl
      SplitExercisePreset(
        exerciseId: _id(121),
        restSeconds: 60,
        sets: _sets(4, 12, 16),
      ), // Seated Calf Raise
    ],
  );

  // 7 Complete Scientifically Established Resistance-Training Splits
  static final List<SplitProgramTemplate> presets = [
    // 1. Push / Pull / Legs (PPL)
    SplitProgramTemplate(
      id: 'ppl',
      title: 'Push / Pull / Legs (PPL)',
      subtitle: '6 days/week · Twice-weekly muscle stimulus',
      frequencyLabel: '6 days / week · 2x muscle frequency',
      daysPerWeek: 6,
      goal: 'Maximum Hypertrophy & Balanced Strength',
      description:
          'Groups biomechanically synergistic movement patterns—chest/shoulders/triceps on Push, back/biceps on Pull, and quads/hamstrings/glutes/calves on Legs—allowing every muscle group high quality volume twice per week with optimal joint recovery.',
      days: [
        _pushA,
        _pullA,
        _legsA,
        _pushB,
        _pullB,
        _legsB,
        restDay,
      ],
    ),

    // 2. Upper / Lower
    SplitProgramTemplate(
      id: 'upper_lower',
      title: 'Upper / Lower',
      subtitle: '4 days/week · Optimal strength-to-recovery ratio',
      frequencyLabel: '4 days / week · 2x muscle frequency',
      daysPerWeek: 4,
      goal: 'Strength & Lean Muscle Hypertrophy',
      description:
          'Alternates upper-body and lower-body sessions with three strategic rest days weekly. Clinically validated frequency of twice weekly per muscle while keeping per-session fatigue manageable.',
      days: [
        SplitDayTemplate(
          dayName: 'Upper A (Strength Push & Pull)',
          notes: 'Antagonist upper compounds followed by delts and arms.',
          targetMuscles: ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '3 min barbell compounds · 65-90s accessories',
          exercises: [
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 180, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 180, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(33), restSeconds: 135, sets: _sets(3, 8, 10)),
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(49), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(3, 10, 12)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Lower A (Squat & Posterior)',
          notes: 'Bilateral squat lead paired with RDL, leg press, and calves.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves', 'Core'],
          recommendedRestSummary: '3.5 min squats · 2-3 min hinges',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 210, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(96), restSeconds: 180, sets: _sets(3, 8, 10)),
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(99), restSeconds: 90, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(4, 12, 16)),
            SplitExercisePreset(exerciseId: _id(132), restSeconds: 60, sets: _sets(3, 12, 15)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Upper B (Hypertrophy Angles)',
          notes: 'Incline DB press, chin-ups, Arnold press, and cable arms.',
          targetMuscles: ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '2-2.5 min compounds · 65-90s isolations',
          exercises: [
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 150, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(165), restSeconds: 150, sets: _sets(4, 6, 10)),
            SplitExercisePreset(exerciseId: _id(34), restSeconds: 135, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 105, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(60), restSeconds: 90, sets: _sets(3, 10, 12)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Lower B (Deadlift & Unilateral)',
          notes: 'Deadlift focus followed by split squats, extensions, and core.',
          targetMuscles: ['Hamstrings', 'Quadriceps', 'Glutes', 'Calves', 'Core'],
          recommendedRestSummary: '4 min deadlifts · 2 min split squats',
          exercises: [
            SplitExercisePreset(exerciseId: _id(16), restSeconds: 240, sets: _sets(3, 5, 6)),
            SplitExercisePreset(exerciseId: _id(87), restSeconds: 135, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(100), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(121), restSeconds: 60, sets: _sets(4, 12, 16)),
            SplitExercisePreset(
              exerciseId: _id(135),
              restSeconds: 50,
              sets: const [
                SplitSetPreset(reps: null, durationSeconds: 45),
                SplitSetPreset(reps: null, durationSeconds: 45),
                SplitSetPreset(reps: null, durationSeconds: 45),
              ],
            ),
          ],
        ),
        restDay,
        restDay,
      ],
    ),

    // 3. Full Body
    SplitProgramTemplate(
      id: 'full_body',
      title: 'Full Body',
      subtitle: '3 days/week · High-efficiency 3x muscle frequency',
      frequencyLabel: '3 days / week · Non-consecutive training',
      daysPerWeek: 3,
      goal: 'Foundational Strength & Time-Efficient Muscle Growth',
      description:
          'Trains every major movement pattern—squat, hinge, horizontal push, vertical pull, and core—three non-consecutive days per week for superior motor learning and metabolic recovery.',
      days: [
        SplitDayTemplate(
          dayName: 'Full Body A (Squat & Bench Focus)',
          notes: 'Classic big three foundation plus lat pulldown & curls.',
          targetMuscles: ['Quadriceps', 'Chest', 'Back', 'Shoulders', 'Biceps'],
          recommendedRestSummary: '3-3.5 min compounds · 65-90s isolation',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 210, sets: _sets(3, 6, 8)),
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 180, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(49), restSeconds: 75, sets: _sets(2, 10, 12)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Full Body B (Deadlift & Overhead Focus)',
          notes: 'Posterior chain deadlift, vertical press, lunge, and triceps.',
          targetMuscles: ['Hamstrings', 'Back', 'Shoulders', 'Quadriceps', 'Triceps'],
          recommendedRestSummary: '4 min deadlifts · 3 min overhead press',
          exercises: [
            SplitExercisePreset(exerciseId: _id(16), restSeconds: 240, sets: _sets(3, 5, 6)),
            SplitExercisePreset(exerciseId: _id(32), restSeconds: 180, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 105, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(88), restSeconds: 150, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(2, 12, 15)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Full Body C (Hypertrophy Balance)',
          notes: 'Leg press, incline DB press, rows, RDL, and calves/abs.',
          targetMuscles: ['Chest', 'Back', 'Hamstrings', 'Quadriceps', 'Core'],
          recommendedRestSummary: '2-3 min compounds · 60s core & calves',
          exercises: [
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 150, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 180, sets: _sets(3, 8, 10)),
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(97), restSeconds: 150, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(3, 12, 16)),
            SplitExercisePreset(exerciseId: _id(130), restSeconds: 60, sets: _sets(3, 10, 15)),
          ],
        ),
        restDay,
        restDay,
      ],
    ),

    // 4. Bro Split
    SplitProgramTemplate(
      id: 'bro_split',
      title: 'Bro Split',
      subtitle: '5 days/week · Dedicated muscle-group focus',
      frequencyLabel: '5 days / week · High single-session focus',
      daysPerWeek: 5,
      goal: 'Peak Local Volume & Mind-Muscle Connection',
      description:
          'Classic bodybuilding split dedicating an entire training session to one major muscle area—Chest, Back, Shoulders, Legs, and Arms—enabling multi-angle saturation with generous 7-day systemic recovery.',
      days: [
        SplitDayTemplate(
          dayName: 'Day 1: Chest Focus',
          notes: 'Flat, incline, decline, dips, and pec isolation angles.',
          targetMuscles: ['Chest', 'Triceps'],
          recommendedRestSummary: '3 min barbell · 90s flies & machines',
          exercises: [
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 180, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 150, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(10), restSeconds: 105, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(8), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(13), restSeconds: 120, sets: _sets(3, 8, 12)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 2: Back Thickness & Width',
          notes: 'Heavy rows, pulldowns, pullovers, and traps.',
          targetMuscles: ['Back', 'Biceps'],
          recommendedRestSummary: '3 min heavy rows · 90-120s pulldowns',
          exercises: [
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 180, sets: _sets(4, 6, 10)),
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(19), restSeconds: 150, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(28), restSeconds: 75, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(30), restSeconds: 75, sets: _sets(3, 10, 12)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Day 4: Shoulders & Traps',
          notes: '3D deltoid build hitting anterior, lateral, and posterior heads.',
          targetMuscles: ['Shoulders', 'Upper Traps'],
          recommendedRestSummary: '2.5 min OHP & Arnold press · 65s raises',
          exercises: [
            SplitExercisePreset(exerciseId: _id(32), restSeconds: 180, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(34), restSeconds: 135, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(4, 12, 15)),
            SplitExercisePreset(exerciseId: _id(40), restSeconds: 65, sets: _sets(4, 12, 15)),
            SplitExercisePreset(exerciseId: _id(41), restSeconds: 65, sets: _sets(3, 12, 15)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 5: Legs Complete',
          notes: 'Full lower-body stimulus across quads, hamstrings, calves & core.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves'],
          recommendedRestSummary: '3.5 min squats · 90-135s leg press & curls',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 210, sets: _sets(4, 6, 8)),
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(96), restSeconds: 180, sets: _sets(3, 8, 10)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(99), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(4, 12, 16)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 6: Arms & Forearms',
          notes: 'Biceps, brachialis, all three triceps heads, and grip.',
          targetMuscles: ['Biceps', 'Triceps', 'Forearms'],
          recommendedRestSummary: '75-90s arms · 60s forearms',
          exercises: [
            SplitExercisePreset(exerciseId: _id(47), restSeconds: 75, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(60), restSeconds: 90, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(50), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(51), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(71), restSeconds: 60, sets: _sets(3, 15, 20)),
          ],
        ),
        restDay,
      ],
    ),

    // 5. Arnold Split
    SplitProgramTemplate(
      id: 'arnold_split',
      title: 'Arnold Split',
      subtitle: '6 days/week · Classic antagonist torso/limb pairing',
      frequencyLabel: '6 days / week · High-volume 2x frequency',
      daysPerWeek: 6,
      goal: 'Classic Bodybuilding Aesthetics & Antagonist Pump',
      description:
          'Alternates Chest+Back antagonist days, Shoulders+Arms specialization days, and Legs+Core days twice weekly, encouraging blood flow and synergistic antagonist strength balance.',
      days: [
        SplitDayTemplate(
          dayName: 'Chest & Back A',
          notes: 'Antagonist push-pull torso day.',
          targetMuscles: ['Chest', 'Back'],
          recommendedRestSummary: '2.5-3 min compounds · 90s isolation',
          exercises: [
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 180, sets: _sets(4, 6, 10)),
            SplitExercisePreset(exerciseId: _id(22), restSeconds: 150, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 150, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 180, sets: _sets(4, 8, 10)),
            SplitExercisePreset(exerciseId: _id(6), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 105, sets: _sets(3, 10, 12)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Shoulders & Arms A',
          notes: 'Arnold press signature shoulder + dedicated arm volume.',
          targetMuscles: ['Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '2 min overhead · 65-90s raises & arms',
          exercises: [
            SplitExercisePreset(exerciseId: _id(34), restSeconds: 135, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(4, 12, 15)),
            SplitExercisePreset(exerciseId: _id(40), restSeconds: 65, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(47), restSeconds: 75, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(59), restSeconds: 150, sets: _sets(3, 8, 10)),
            SplitExercisePreset(exerciseId: _id(64), restSeconds: 90, sets: _sets(3, 10, 12)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Legs & Core A',
          notes: 'Squats, RDL, calves, and weighted core flexions.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Calves', 'Core'],
          recommendedRestSummary: '3.5 min squats · 2.5 min RDL · 60s core',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 210, sets: _sets(4, 6, 10)),
            SplitExercisePreset(exerciseId: _id(96), restSeconds: 180, sets: _sets(4, 8, 10)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(99), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(4, 12, 16)),
            SplitExercisePreset(exerciseId: _id(130), restSeconds: 60, sets: _sets(4, 10, 15)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Chest & Back B',
          notes: 'Incline barbell, wide pulldowns, cable crossover & T-bar row.',
          targetMuscles: ['Chest', 'Back'],
          recommendedRestSummary: '2.5-3 min compounds · 90s isolation',
          exercises: [
            SplitExercisePreset(exerciseId: _id(2), restSeconds: 180, sets: _sets(4, 8, 10)),
            SplitExercisePreset(exerciseId: _id(19), restSeconds: 150, sets: _sets(4, 8, 10)),
            SplitExercisePreset(exerciseId: _id(4), restSeconds: 150, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(8), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(28), restSeconds: 75, sets: _sets(3, 12, 15)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Shoulders & Arms B',
          notes: 'Barbell OHP, upright rows, concentration & cable arms.',
          targetMuscles: ['Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '2.5 min OHP · 65-90s raises & arms',
          exercises: [
            SplitExercisePreset(exerciseId: _id(32), restSeconds: 180, sets: _sets(4, 6, 10)),
            SplitExercisePreset(exerciseId: _id(161), restSeconds: 90, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(41), restSeconds: 65, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(50), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(53), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(4, 10, 14)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Legs & Core B',
          notes: 'Front squat, walking lunges, seated calf, and Russian twists.',
          targetMuscles: ['Quadriceps', 'Glutes', 'Hamstrings', 'Calves', 'Core'],
          recommendedRestSummary: '2.5-3 min squats & lunges · 60s calves/core',
          exercises: [
            SplitExercisePreset(exerciseId: _id(82), restSeconds: 180, sets: _sets(4, 8, 10)),
            SplitExercisePreset(exerciseId: _id(88), restSeconds: 150, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(108), restSeconds: 150, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(100), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(121), restSeconds: 60, sets: _sets(4, 12, 16)),
            SplitExercisePreset(exerciseId: _id(140), restSeconds: 60, sets: _sets(3, 16, 24)),
          ],
        ),
        restDay,
      ],
    ),

    // 6. PHUL – Power Hypertrophy Upper Lower
    SplitProgramTemplate(
      id: 'phul',
      title: 'PHUL – Power Hypertrophy Upper Lower',
      subtitle: '4 days/week · Dual power & hypertrophy progression',
      frequencyLabel: '4 days / week · 2 Power + 2 Hypertrophy',
      daysPerWeek: 4,
      goal: 'Simultaneous Maximal Strength & Muscle Hypertrophy',
      description:
          'Combines early-week heavy compound strength sessions (3–5 reps, 3–4+ minute rest) with late-week higher-rep hypertrophy sessions (8–15 reps, 65–135s rest) for comprehensive myofibrillar and sarcoplasmic adaptation.',
      days: [
        SplitDayTemplate(
          dayName: 'Day 1: Upper Power',
          notes: 'Heavy barbell press/row focus at low reps with 3-4 min rest.',
          targetMuscles: ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '3.5 min heavy power compounds · 90s arms',
          exercises: [
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 210, sets: _sets(4, 3, 5)),
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 150, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 210, sets: _sets(4, 3, 5)),
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(32), restSeconds: 180, sets: _sets(3, 5, 8)),
            SplitExercisePreset(exerciseId: _id(47), restSeconds: 90, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(60), restSeconds: 90, sets: _sets(3, 6, 10)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 2: Lower Power',
          notes: 'Heavy barbell squat and conventional deadlift with full recovery.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves'],
          recommendedRestSummary: '4-4.5 min heavy squat & deadlift',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 240, sets: _sets(4, 3, 5)),
            SplitExercisePreset(exerciseId: _id(16), restSeconds: 270, sets: _sets(3, 3, 5)),
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(99), restSeconds: 90, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(4, 8, 12)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Day 4: Upper Hypertrophy',
          notes: 'Moderate-load, higher-rep time under tension across upper torso.',
          targetMuscles: ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '90-135s hypertrophy · 65-75s isolations',
          exercises: [
            SplitExercisePreset(exerciseId: _id(2), restSeconds: 135, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(8), restSeconds: 90, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 105, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(157), restSeconds: 105, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(4, 12, 15)),
            SplitExercisePreset(exerciseId: _id(50), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(3, 10, 14)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 5: Lower Hypertrophy',
          notes: 'Leg volume focus: front squat, lunges, RDL, leg ext/curl, calves.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves'],
          recommendedRestSummary: '2-2.5 min compounds · 60-90s machines',
          exercises: [
            SplitExercisePreset(exerciseId: _id(82), restSeconds: 150, sets: _sets(4, 8, 12)),
            SplitExercisePreset(exerciseId: _id(88), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(97), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(100), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(121), restSeconds: 60, sets: _sets(4, 12, 16)),
          ],
        ),
        restDay,
        restDay,
      ],
    ),

    // 7. PHAT – Power Hypertrophy Adaptive Training
    SplitProgramTemplate(
      id: 'phat',
      title: 'PHAT – Power Hypertrophy Adaptive Training',
      subtitle: '5 days/week · Layne Norton periodized strength & volume',
      frequencyLabel: '5 days / week · 2 Power + 3 Hypertrophy',
      daysPerWeek: 5,
      goal: 'Elite Combined Powerlifting & Bodybuilding Adaptation',
      description:
          'Pairs two early-week Heavy Upper and Lower Power sessions (3–5 rep maximal tension) with three specialized late-week Hypertrophy days (Back/Shoulders, Lower Body, Chest/Arms) after a mid-week recovery day.',
      days: [
        SplitDayTemplate(
          dayName: 'Day 1: Upper Body Power',
          notes: 'Heavy rows, weighted pulls, flat bench, OHP, and arms.',
          targetMuscles: ['Back', 'Chest', 'Shoulders', 'Biceps', 'Triceps'],
          recommendedRestSummary: '3.5 min power sets · 90s arm work',
          exercises: [
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 210, sets: _sets(3, 3, 5)),
            SplitExercisePreset(exerciseId: _id(22), restSeconds: 150, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 210, sets: _sets(3, 3, 5)),
            SplitExercisePreset(exerciseId: _id(33), restSeconds: 150, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(48), restSeconds: 90, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(60), restSeconds: 90, sets: _sets(3, 6, 10)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 2: Lower Body Power',
          notes: 'Low-rep heavy squat, hack squat, RDL, and heavy calves.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Calves', 'Core'],
          recommendedRestSummary: '4 min heavy squats · 3 min RDL',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 240, sets: _sets(3, 3, 5)),
            SplitExercisePreset(exerciseId: _id(85), restSeconds: 150, sets: _sets(3, 6, 10)),
            SplitExercisePreset(exerciseId: _id(96), restSeconds: 210, sets: _sets(3, 5, 8)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(2, 8, 12)),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60, sets: _sets(3, 8, 12)),
          ],
        ),
        restDay,
        SplitDayTemplate(
          dayName: 'Day 4: Back & Shoulders Hypertrophy',
          notes: 'Speed pulls/rows, pulldowns, Arnold press, and rear/side delts.',
          targetMuscles: ['Back', 'Shoulders'],
          recommendedRestSummary: '90-120s speed & hypertrophy sets',
          exercises: [
            SplitExercisePreset(exerciseId: _id(25), restSeconds: 120, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 105, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(157), restSeconds: 105, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(34), restSeconds: 120, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 65, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(41), restSeconds: 65, sets: _sets(3, 12, 15)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 5: Lower Body Hypertrophy',
          notes: 'High-rep quad & hamstring hypertrophy plus calves.',
          targetMuscles: ['Quadriceps', 'Hamstrings', 'Glutes', 'Calves'],
          recommendedRestSummary: '90-135s hypertrophy leg volume',
          exercises: [
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 135, sets: _sets(3, 10, 15)),
            SplitExercisePreset(exerciseId: _id(87), restSeconds: 135, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(86), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(99), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(108), restSeconds: 135, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(121), restSeconds: 60, sets: _sets(4, 12, 20)),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 6: Chest & Arms Hypertrophy',
          notes: 'Incline DB, machine press, flies, preacher/hammer curl & triceps.',
          targetMuscles: ['Chest', 'Biceps', 'Triceps'],
          recommendedRestSummary: '90-120s chest · 75s arms',
          exercises: [
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 135, sets: _sets(3, 8, 12)),
            SplitExercisePreset(exerciseId: _id(10), restSeconds: 105, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(8), restSeconds: 90, sets: _sets(3, 12, 15)),
            SplitExercisePreset(exerciseId: _id(52), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(51), restSeconds: 75, sets: _sets(3, 10, 12)),
            SplitExercisePreset(exerciseId: _id(61), restSeconds: 75, sets: _sets(3, 10, 14)),
            SplitExercisePreset(exerciseId: _id(63), restSeconds: 75, sets: _sets(3, 12, 15)),
          ],
        ),
        restDay,
      ],
    ),
  ];

  static SplitProgramTemplate forDaysCount(int days) {
    final clamped = days.clamp(1, 7);
    final exactMatch = presets.where((p) => p.daysPerWeek == clamped).toList();
    if (exactMatch.isNotEmpty) return exactMatch.first;
    return presets.first;
  }
}
