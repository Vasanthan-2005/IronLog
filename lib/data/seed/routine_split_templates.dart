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
}

class SplitExercisePreset {
  const SplitExercisePreset({
    required this.exerciseId,
    this.sets = const [
      SplitSetPreset(minReps: 8, maxReps: 12),
      SplitSetPreset(minReps: 8, maxReps: 12),
      SplitSetPreset(minReps: 8, maxReps: 12),
    ],
    this.restSeconds = 90,
  });

  final String exerciseId;
  final List<SplitSetPreset> sets;
  final int restSeconds;
}

class SplitDayTemplate {
  const SplitDayTemplate({
    required this.dayName,
    required this.notes,
    required this.exercises,
  });

  final String dayName;
  final String notes;
  final List<SplitExercisePreset> exercises;
}

class SplitProgramTemplate {
  const SplitProgramTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.daysPerWeek,
    required this.days,
  });

  final String id;
  final String title;
  final String subtitle;
  final int daysPerWeek;
  final List<SplitDayTemplate> days;
}

/// Curated general gym multi-day split templates matching standard 3/4/5/6-day splits
/// plus dynamic N-day generation so entering e.g. 5 days creates all 5 day routines.
abstract final class RoutineSplitTemplates {
  static String _id(int num) =>
      '10000000-0000-4000-8000-00000000${num.toString().padLeft(4, '0')}';

  static final SplitDayTemplate _pushDay = SplitDayTemplate(
    dayName: 'Day 1: Push (Chest, Shoulders & Triceps)',
    notes: 'Pressing compounds followed by lateral delt & triceps isolation.',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(1),
        restSeconds: 150,
      ), // Barbell Bench Press
      SplitExercisePreset(
        exerciseId: _id(5),
        restSeconds: 120,
      ), // Incline Dumbbell Press
      SplitExercisePreset(
        exerciseId: _id(33),
        restSeconds: 120,
      ), // Seated DB Shoulder Press
      SplitExercisePreset(
        exerciseId: _id(164),
        restSeconds: 60,
      ), // Lateral Raise (Dumbbell)
      SplitExercisePreset(
        exerciseId: _id(8),
        restSeconds: 60,
      ), // Cable Crossover Fly
      SplitExercisePreset(
        exerciseId: _id(162),
        restSeconds: 75,
      ), // Triceps Pushdown
    ],
  );

  static final SplitDayTemplate _pullDay = SplitDayTemplate(
    dayName: 'Day 2: Pull (Back, Rear Delts & Biceps)',
    notes: 'Vertical & horizontal pulling with rear delt & biceps focus.',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(25),
        restSeconds: 120,
      ), // Wide-Grip Lat Pulldown
      SplitExercisePreset(
        exerciseId: _id(157),
        restSeconds: 90,
      ), // Dumbbell Row
      SplitExercisePreset(
        exerciseId: _id(27),
        restSeconds: 90,
      ), // Seated Cable Row
      SplitExercisePreset(
        exerciseId: _id(41),
        restSeconds: 60,
      ), // Cable Face Pull
      SplitExercisePreset(
        exerciseId: _id(163),
        restSeconds: 60,
      ), // Bicep Curl (Dumbbell)
      SplitExercisePreset(
        exerciseId: _id(51),
        restSeconds: 60,
      ), // Dumbbell Hammer Curl
    ],
  );

  static final SplitDayTemplate _legsDay = SplitDayTemplate(
    dayName: 'Day 3: Legs (Quads, Hamstrings, Glutes & Calves)',
    notes: 'Squat + hip hinge compounds paired with leg curls & calves.',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(81),
        restSeconds: 180,
      ), // Barbell Back Squat
      SplitExercisePreset(
        exerciseId: _id(96),
        restSeconds: 150,
      ), // Barbell Romanian Deadlift
      SplitExercisePreset(
        exerciseId: _id(84),
        restSeconds: 120,
      ), // 45-Degree Leg Press
      SplitExercisePreset(
        exerciseId: _id(100),
        restSeconds: 75,
      ), // Seated Leg Curl
      SplitExercisePreset(
        exerciseId: _id(86),
        restSeconds: 75,
      ), // Seated Leg Extension
      SplitExercisePreset(
        exerciseId: _id(120),
        restSeconds: 60,
      ), // Standing Machine Calf Raise
    ],
  );

  static final SplitDayTemplate _upperDay = SplitDayTemplate(
    dayName: 'Upper Body Strength & Hypertrophy',
    notes: 'Balanced upper push and upper pull volume.',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(2),
        restSeconds: 120,
      ), // Incline Barbell Bench Press
      SplitExercisePreset(exerciseId: _id(165), restSeconds: 120), // Chin Up
      SplitExercisePreset(
        exerciseId: _id(158),
        restSeconds: 90,
      ), // Bent Over Row (Dumbbell)
      SplitExercisePreset(
        exerciseId: _id(161),
        restSeconds: 75,
      ), // Upright Row (Dumbbell)
      SplitExercisePreset(exerciseId: _id(48), restSeconds: 60), // EZ Bar Curl
      SplitExercisePreset(
        exerciseId: _id(63),
        restSeconds: 60,
      ), // Overhead Cable Rope Extension
    ],
  );

  static final SplitDayTemplate _lowerDay = SplitDayTemplate(
    dayName: 'Lower Body & Core',
    notes: 'Posterior chain & unilateral leg work plus core stability.',
    exercises: [
      SplitExercisePreset(
        exerciseId: _id(16),
        restSeconds: 180,
      ), // Conventional Deadlift
      SplitExercisePreset(
        exerciseId: _id(87),
        restSeconds: 120,
      ), // Bulgarian Split Squat
      SplitExercisePreset(
        exerciseId: _id(99),
        restSeconds: 75,
      ), // Lying Leg Curl
      SplitExercisePreset(
        exerciseId: _id(108),
        restSeconds: 120,
      ), // Barbell Hip Thrust
      SplitExercisePreset(
        exerciseId: _id(121),
        restSeconds: 60,
      ), // Seated Calf Raise
      SplitExercisePreset(
        exerciseId: _id(130),
        restSeconds: 60,
      ), // Hanging Leg Raise
    ],
  );

  static final SplitDayTemplate _fullBodyA = SplitDayTemplate(
    dayName: 'Full Body A',
    notes: 'Squat, horizontal push/pull, and arms.',
    exercises: [
      SplitExercisePreset(exerciseId: _id(81), restSeconds: 150),
      SplitExercisePreset(exerciseId: _id(1), restSeconds: 150),
      SplitExercisePreset(exerciseId: _id(157), restSeconds: 90),
      SplitExercisePreset(exerciseId: _id(164), restSeconds: 60),
      SplitExercisePreset(exerciseId: _id(163), restSeconds: 60),
    ],
  );

  static final SplitDayTemplate _fullBodyB = SplitDayTemplate(
    dayName: 'Full Body B',
    notes: 'Hinge, vertical push/pull, and core.',
    exercises: [
      SplitExercisePreset(exerciseId: _id(96), restSeconds: 150),
      SplitExercisePreset(exerciseId: _id(32), restSeconds: 120),
      SplitExercisePreset(exerciseId: _id(25), restSeconds: 90),
      SplitExercisePreset(exerciseId: _id(84), restSeconds: 90),
      SplitExercisePreset(exerciseId: _id(132), restSeconds: 60),
    ],
  );

  static final List<SplitProgramTemplate> presets = [
    SplitProgramTemplate(
      id: 'split-5-ppl-ul',
      title: '5-Day Power & Hypertrophy (PPL + Upper/Lower)',
      subtitle: 'Push, Pull, Legs, Upper, Lower — 5 complete gym sessions',
      daysPerWeek: 5,
      days: [
        _pushDay,
        _pullDay,
        _legsDay,
        SplitDayTemplate(
          dayName: 'Day 4: ${_upperDay.dayName}',
          notes: _upperDay.notes,
          exercises: _upperDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 5: ${_lowerDay.dayName}',
          notes: _lowerDay.notes,
          exercises: _lowerDay.exercises,
        ),
      ],
    ),
    SplitProgramTemplate(
      id: 'split-5-bro',
      title: '5-Day Classic Body-Part Split',
      subtitle: 'Chest, Back, Shoulders, Arms, Legs',
      daysPerWeek: 5,
      days: [
        SplitDayTemplate(
          dayName: 'Day 1: Chest',
          notes: 'Flat, incline, fly, and finisher volume.',
          exercises: [
            SplitExercisePreset(exerciseId: _id(1), restSeconds: 150),
            SplitExercisePreset(exerciseId: _id(5), restSeconds: 120),
            SplitExercisePreset(exerciseId: _id(160), restSeconds: 90),
            SplitExercisePreset(exerciseId: _id(11), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(8), restSeconds: 60),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 2: Back',
          notes: 'Lat width, mid-back thickness, and traps.',
          exercises: [
            SplitExercisePreset(exerciseId: _id(22), restSeconds: 120),
            SplitExercisePreset(exerciseId: _id(17), restSeconds: 120),
            SplitExercisePreset(exerciseId: _id(157), restSeconds: 90),
            SplitExercisePreset(exerciseId: _id(27), restSeconds: 90),
            SplitExercisePreset(exerciseId: _id(159), restSeconds: 60),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 3: Shoulders',
          notes: 'Anterior, lateral, and posterior deltoid balance.',
          exercises: [
            SplitExercisePreset(exerciseId: _id(33), restSeconds: 120),
            SplitExercisePreset(exerciseId: _id(164), restSeconds: 60),
            SplitExercisePreset(exerciseId: _id(161), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(39), restSeconds: 60),
            SplitExercisePreset(exerciseId: _id(41), restSeconds: 60),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 4: Arms & Forearms',
          notes: 'Biceps, triceps, and forearm curl work.',
          exercises: [
            SplitExercisePreset(exerciseId: _id(48), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(162), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(163), restSeconds: 60),
            SplitExercisePreset(exerciseId: _id(60), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(51), restSeconds: 60),
            SplitExercisePreset(exerciseId: _id(71), restSeconds: 45),
          ],
        ),
        SplitDayTemplate(
          dayName: 'Day 5: Legs & Core',
          notes: 'Quads, hamstrings, calves, and abs.',
          exercises: [
            SplitExercisePreset(exerciseId: _id(81), restSeconds: 180),
            SplitExercisePreset(exerciseId: _id(96), restSeconds: 150),
            SplitExercisePreset(exerciseId: _id(84), restSeconds: 120),
            SplitExercisePreset(exerciseId: _id(100), restSeconds: 75),
            SplitExercisePreset(exerciseId: _id(120), restSeconds: 60),
            SplitExercisePreset(exerciseId: _id(130), restSeconds: 60),
          ],
        ),
      ],
    ),
    SplitProgramTemplate(
      id: 'split-3-ppl',
      title: '3-Day Push / Pull / Legs',
      subtitle: 'Classic 3-day split hitting every major muscle group',
      daysPerWeek: 3,
      days: [_pushDay, _pullDay, _legsDay],
    ),
    SplitProgramTemplate(
      id: 'split-4-ul',
      title: '4-Day Upper / Lower',
      subtitle: 'Two upper and two lower sessions per week',
      daysPerWeek: 4,
      days: [
        SplitDayTemplate(
          dayName: 'Day 1: Upper A',
          notes: _upperDay.notes,
          exercises: _upperDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 2: Lower A',
          notes: _legsDay.notes,
          exercises: _legsDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 3: Upper B',
          notes: _pushDay.notes,
          exercises: _pushDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 4: Lower B',
          notes: _lowerDay.notes,
          exercises: _lowerDay.exercises,
        ),
      ],
    ),
    SplitProgramTemplate(
      id: 'split-6-ppl',
      title: '6-Day Push / Pull / Legs × 2',
      subtitle: 'High-frequency 6-day strength & hypertrophy split',
      daysPerWeek: 6,
      days: [
        _pushDay,
        _pullDay,
        _legsDay,
        SplitDayTemplate(
          dayName: 'Day 4: Push B (Incline & Delts)',
          notes: _pushDay.notes,
          exercises: _pushDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 5: Pull B (Rows & Arms)',
          notes: _pullDay.notes,
          exercises: _pullDay.exercises,
        ),
        SplitDayTemplate(
          dayName: 'Day 6: Legs B (Posterior Focus)',
          notes: _lowerDay.notes,
          exercises: _lowerDay.exercises,
        ),
      ],
    ),
  ];

  /// Returns a complete [SplitProgramTemplate] for any day count 1..7.
  static SplitProgramTemplate forDaysCount(int days) {
    final clamped = days.clamp(1, 7);
    final exactMatch = presets.where((p) => p.daysPerWeek == clamped).toList();
    if (exactMatch.isNotEmpty) return exactMatch.first;

    if (clamped == 1) {
      return SplitProgramTemplate(
        id: 'split-1-full',
        title: '1-Day Full Body Foundation',
        subtitle: 'Single complete full-body routine',
        daysPerWeek: 1,
        days: [_fullBodyA],
      );
    }
    if (clamped == 2) {
      return SplitProgramTemplate(
        id: 'split-2-full',
        title: '2-Day Full Body A/B',
        subtitle: 'Alternating full-body strength sessions',
        daysPerWeek: 2,
        days: [_fullBodyA, _fullBodyB],
      );
    }
    // 7-day rotation: 6-day PPL x2 + Day 7 Conditioning & Mobility
    return SplitProgramTemplate(
      id: 'split-7-full',
      title: '7-Day PPL × 2 + Active Conditioning',
      subtitle: 'Six strength days plus cardio & core conditioning',
      daysPerWeek: 7,
      days: [
        ...presets.last.days,
        SplitDayTemplate(
          dayName: 'Day 7: Cardio, Core & Mobility',
          notes: 'Zone 2 conditioning and core stability.',
          exercises: [
            SplitExercisePreset(
              exerciseId: _id(166),
              sets: const [SplitSetPreset(durationSeconds: 300)],
              restSeconds: 30,
            ),
            SplitExercisePreset(
              exerciseId: _id(146),
              sets: const [SplitSetPreset(durationSeconds: 1200)],
              restSeconds: 60,
            ),
            SplitExercisePreset(
              exerciseId: _id(135),
              sets: const [
                SplitSetPreset(durationSeconds: 60),
                SplitSetPreset(durationSeconds: 60),
              ],
              restSeconds: 45,
            ),
          ],
        ),
      ],
    );
  }
}
