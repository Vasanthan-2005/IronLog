// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $UserProfilesTable extends UserProfiles
    with TableInfo<$UserProfilesTable, UserProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMmMeta = const VerificationMeta(
    'heightMm',
  );
  @override
  late final GeneratedColumn<int> heightMm = GeneratedColumn<int>(
    'height_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetWeightGramsMeta = const VerificationMeta(
    'targetWeightGrams',
  );
  @override
  late final GeneratedColumn<int> targetWeightGrams = GeneratedColumn<int>(
    'target_weight_grams',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weeklyWorkoutGoalMeta = const VerificationMeta(
    'weeklyWorkoutGoal',
  );
  @override
  late final GeneratedColumn<int> weeklyWorkoutGoal = GeneratedColumn<int>(
    'weekly_workout_goal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(4),
  );
  static const VerificationMeta _onboardingCompletedMeta =
      const VerificationMeta('onboardingCompleted');
  @override
  late final GeneratedColumn<bool> onboardingCompleted = GeneratedColumn<bool>(
    'onboarding_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("onboarding_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    displayName,
    heightMm,
    targetWeightGrams,
    weeklyWorkoutGoal,
    onboardingCompleted,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('height_mm')) {
      context.handle(
        _heightMmMeta,
        heightMm.isAcceptableOrUnknown(data['height_mm']!, _heightMmMeta),
      );
    }
    if (data.containsKey('target_weight_grams')) {
      context.handle(
        _targetWeightGramsMeta,
        targetWeightGrams.isAcceptableOrUnknown(
          data['target_weight_grams']!,
          _targetWeightGramsMeta,
        ),
      );
    }
    if (data.containsKey('weekly_workout_goal')) {
      context.handle(
        _weeklyWorkoutGoalMeta,
        weeklyWorkoutGoal.isAcceptableOrUnknown(
          data['weekly_workout_goal']!,
          _weeklyWorkoutGoalMeta,
        ),
      );
    }
    if (data.containsKey('onboarding_completed')) {
      context.handle(
        _onboardingCompletedMeta,
        onboardingCompleted.isAcceptableOrUnknown(
          data['onboarding_completed']!,
          _onboardingCompletedMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserProfile(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      heightMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height_mm'],
      ),
      targetWeightGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_weight_grams'],
      ),
      weeklyWorkoutGoal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekly_workout_goal'],
      )!,
      onboardingCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}onboarding_completed'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $UserProfilesTable createAlias(String alias) {
    return $UserProfilesTable(attachedDatabase, alias);
  }
}

class UserProfile extends DataClass implements Insertable<UserProfile> {
  final String id;
  final String displayName;
  final int? heightMm;
  final int? targetWeightGrams;
  final int weeklyWorkoutGoal;
  final bool onboardingCompleted;
  final int createdAtMs;
  final int updatedAtMs;
  const UserProfile({
    required this.id,
    required this.displayName,
    this.heightMm,
    this.targetWeightGrams,
    required this.weeklyWorkoutGoal,
    required this.onboardingCompleted,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['display_name'] = Variable<String>(displayName);
    if (!nullToAbsent || heightMm != null) {
      map['height_mm'] = Variable<int>(heightMm);
    }
    if (!nullToAbsent || targetWeightGrams != null) {
      map['target_weight_grams'] = Variable<int>(targetWeightGrams);
    }
    map['weekly_workout_goal'] = Variable<int>(weeklyWorkoutGoal);
    map['onboarding_completed'] = Variable<bool>(onboardingCompleted);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  UserProfilesCompanion toCompanion(bool nullToAbsent) {
    return UserProfilesCompanion(
      id: Value(id),
      displayName: Value(displayName),
      heightMm: heightMm == null && nullToAbsent
          ? const Value.absent()
          : Value(heightMm),
      targetWeightGrams: targetWeightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(targetWeightGrams),
      weeklyWorkoutGoal: Value(weeklyWorkoutGoal),
      onboardingCompleted: Value(onboardingCompleted),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory UserProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserProfile(
      id: serializer.fromJson<String>(json['id']),
      displayName: serializer.fromJson<String>(json['displayName']),
      heightMm: serializer.fromJson<int?>(json['heightMm']),
      targetWeightGrams: serializer.fromJson<int?>(json['targetWeightGrams']),
      weeklyWorkoutGoal: serializer.fromJson<int>(json['weeklyWorkoutGoal']),
      onboardingCompleted: serializer.fromJson<bool>(
        json['onboardingCompleted'],
      ),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'displayName': serializer.toJson<String>(displayName),
      'heightMm': serializer.toJson<int?>(heightMm),
      'targetWeightGrams': serializer.toJson<int?>(targetWeightGrams),
      'weeklyWorkoutGoal': serializer.toJson<int>(weeklyWorkoutGoal),
      'onboardingCompleted': serializer.toJson<bool>(onboardingCompleted),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  UserProfile copyWith({
    String? id,
    String? displayName,
    Value<int?> heightMm = const Value.absent(),
    Value<int?> targetWeightGrams = const Value.absent(),
    int? weeklyWorkoutGoal,
    bool? onboardingCompleted,
    int? createdAtMs,
    int? updatedAtMs,
  }) => UserProfile(
    id: id ?? this.id,
    displayName: displayName ?? this.displayName,
    heightMm: heightMm.present ? heightMm.value : this.heightMm,
    targetWeightGrams: targetWeightGrams.present
        ? targetWeightGrams.value
        : this.targetWeightGrams,
    weeklyWorkoutGoal: weeklyWorkoutGoal ?? this.weeklyWorkoutGoal,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  UserProfile copyWithCompanion(UserProfilesCompanion data) {
    return UserProfile(
      id: data.id.present ? data.id.value : this.id,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      heightMm: data.heightMm.present ? data.heightMm.value : this.heightMm,
      targetWeightGrams: data.targetWeightGrams.present
          ? data.targetWeightGrams.value
          : this.targetWeightGrams,
      weeklyWorkoutGoal: data.weeklyWorkoutGoal.present
          ? data.weeklyWorkoutGoal.value
          : this.weeklyWorkoutGoal,
      onboardingCompleted: data.onboardingCompleted.present
          ? data.onboardingCompleted.value
          : this.onboardingCompleted,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserProfile(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('heightMm: $heightMm, ')
          ..write('targetWeightGrams: $targetWeightGrams, ')
          ..write('weeklyWorkoutGoal: $weeklyWorkoutGoal, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    displayName,
    heightMm,
    targetWeightGrams,
    weeklyWorkoutGoal,
    onboardingCompleted,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserProfile &&
          other.id == this.id &&
          other.displayName == this.displayName &&
          other.heightMm == this.heightMm &&
          other.targetWeightGrams == this.targetWeightGrams &&
          other.weeklyWorkoutGoal == this.weeklyWorkoutGoal &&
          other.onboardingCompleted == this.onboardingCompleted &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class UserProfilesCompanion extends UpdateCompanion<UserProfile> {
  final Value<String> id;
  final Value<String> displayName;
  final Value<int?> heightMm;
  final Value<int?> targetWeightGrams;
  final Value<int> weeklyWorkoutGoal;
  final Value<bool> onboardingCompleted;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const UserProfilesCompanion({
    this.id = const Value.absent(),
    this.displayName = const Value.absent(),
    this.heightMm = const Value.absent(),
    this.targetWeightGrams = const Value.absent(),
    this.weeklyWorkoutGoal = const Value.absent(),
    this.onboardingCompleted = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserProfilesCompanion.insert({
    required String id,
    required String displayName,
    this.heightMm = const Value.absent(),
    this.targetWeightGrams = const Value.absent(),
    this.weeklyWorkoutGoal = const Value.absent(),
    this.onboardingCompleted = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       displayName = Value(displayName),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<UserProfile> custom({
    Expression<String>? id,
    Expression<String>? displayName,
    Expression<int>? heightMm,
    Expression<int>? targetWeightGrams,
    Expression<int>? weeklyWorkoutGoal,
    Expression<bool>? onboardingCompleted,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayName != null) 'display_name': displayName,
      if (heightMm != null) 'height_mm': heightMm,
      if (targetWeightGrams != null) 'target_weight_grams': targetWeightGrams,
      if (weeklyWorkoutGoal != null) 'weekly_workout_goal': weeklyWorkoutGoal,
      if (onboardingCompleted != null)
        'onboarding_completed': onboardingCompleted,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? displayName,
    Value<int?>? heightMm,
    Value<int?>? targetWeightGrams,
    Value<int>? weeklyWorkoutGoal,
    Value<bool>? onboardingCompleted,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return UserProfilesCompanion(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      heightMm: heightMm ?? this.heightMm,
      targetWeightGrams: targetWeightGrams ?? this.targetWeightGrams,
      weeklyWorkoutGoal: weeklyWorkoutGoal ?? this.weeklyWorkoutGoal,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (heightMm.present) {
      map['height_mm'] = Variable<int>(heightMm.value);
    }
    if (targetWeightGrams.present) {
      map['target_weight_grams'] = Variable<int>(targetWeightGrams.value);
    }
    if (weeklyWorkoutGoal.present) {
      map['weekly_workout_goal'] = Variable<int>(weeklyWorkoutGoal.value);
    }
    if (onboardingCompleted.present) {
      map['onboarding_completed'] = Variable<bool>(onboardingCompleted.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserProfilesCompanion(')
          ..write('id: $id, ')
          ..write('displayName: $displayName, ')
          ..write('heightMm: $heightMm, ')
          ..write('targetWeightGrams: $targetWeightGrams, ')
          ..write('weeklyWorkoutGoal: $weeklyWorkoutGoal, ')
          ..write('onboardingCompleted: $onboardingCompleted, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserSettingsTable extends UserSettings
    with TableInfo<$UserSettingsTable, UserSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _themeModeMeta = const VerificationMeta(
    'themeMode',
  );
  @override
  late final GeneratedColumn<String> themeMode = GeneratedColumn<String>(
    'theme_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('dark'),
  );
  static const VerificationMeta _themeVariantMeta = const VerificationMeta(
    'themeVariant',
  );
  @override
  late final GeneratedColumn<String> themeVariant = GeneratedColumn<String>(
    'theme_variant',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('obsidian_orange'),
  );
  static const VerificationMeta _weightUnitMeta = const VerificationMeta(
    'weightUnit',
  );
  @override
  late final GeneratedColumn<String> weightUnit = GeneratedColumn<String>(
    'weight_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('kg'),
  );
  static const VerificationMeta _distanceUnitMeta = const VerificationMeta(
    'distanceUnit',
  );
  @override
  late final GeneratedColumn<String> distanceUnit = GeneratedColumn<String>(
    'distance_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('km'),
  );
  static const VerificationMeta _measurementUnitMeta = const VerificationMeta(
    'measurementUnit',
  );
  @override
  late final GeneratedColumn<String> measurementUnit = GeneratedColumn<String>(
    'measurement_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('cm'),
  );
  static const VerificationMeta _weekStartDayMeta = const VerificationMeta(
    'weekStartDay',
  );
  @override
  late final GeneratedColumn<int> weekStartDay = GeneratedColumn<int>(
    'week_start_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _defaultRestSecondsMeta =
      const VerificationMeta('defaultRestSeconds');
  @override
  late final GeneratedColumn<int> defaultRestSeconds = GeneratedColumn<int>(
    'default_rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(90),
  );
  static const VerificationMeta _timerSoundEnabledMeta = const VerificationMeta(
    'timerSoundEnabled',
  );
  @override
  late final GeneratedColumn<bool> timerSoundEnabled = GeneratedColumn<bool>(
    'timer_sound_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("timer_sound_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _timerSoundKeyMeta = const VerificationMeta(
    'timerSoundKey',
  );
  @override
  late final GeneratedColumn<String> timerSoundKey = GeneratedColumn<String>(
    'timer_sound_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('chime'),
  );
  static const VerificationMeta _timerVolumeMeta = const VerificationMeta(
    'timerVolume',
  );
  @override
  late final GeneratedColumn<int> timerVolume = GeneratedColumn<int>(
    'timer_volume',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(80),
  );
  static const VerificationMeta _showRpeMeta = const VerificationMeta(
    'showRpe',
  );
  @override
  late final GeneratedColumn<bool> showRpe = GeneratedColumn<bool>(
    'show_rpe',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_rpe" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _previousValueModeMeta = const VerificationMeta(
    'previousValueMode',
  );
  @override
  late final GeneratedColumn<String> previousValueMode =
      GeneratedColumn<String>(
        'previous_value_mode',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('all_routines'),
      );
  static const VerificationMeta _keepScreenAwakeMeta = const VerificationMeta(
    'keepScreenAwake',
  );
  @override
  late final GeneratedColumn<bool> keepScreenAwake = GeneratedColumn<bool>(
    'keep_screen_awake',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("keep_screen_awake" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _smartSupersetScrollingMeta =
      const VerificationMeta('smartSupersetScrolling');
  @override
  late final GeneratedColumn<bool> smartSupersetScrolling =
      GeneratedColumn<bool>(
        'smart_superset_scrolling',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("smart_superset_scrolling" IN (0, 1))',
        ),
        defaultValue: const Constant(true),
      );
  static const VerificationMeta _hapticFeedbackMeta = const VerificationMeta(
    'hapticFeedback',
  );
  @override
  late final GeneratedColumn<bool> hapticFeedback = GeneratedColumn<bool>(
    'haptic_feedback',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("haptic_feedback" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _prNotificationsMeta = const VerificationMeta(
    'prNotifications',
  );
  @override
  late final GeneratedColumn<bool> prNotifications = GeneratedColumn<bool>(
    'pr_notifications',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pr_notifications" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _includeWarmupsInPrMeta =
      const VerificationMeta('includeWarmupsInPr');
  @override
  late final GeneratedColumn<bool> includeWarmupsInPr = GeneratedColumn<bool>(
    'include_warmups_in_pr',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("include_warmups_in_pr" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _restTimerEnabledMeta = const VerificationMeta(
    'restTimerEnabled',
  );
  @override
  late final GeneratedColumn<bool> restTimerEnabled = GeneratedColumn<bool>(
    'rest_timer_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("rest_timer_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    themeMode,
    themeVariant,
    weightUnit,
    distanceUnit,
    measurementUnit,
    weekStartDay,
    defaultRestSeconds,
    timerSoundEnabled,
    timerSoundKey,
    timerVolume,
    showRpe,
    previousValueMode,
    keepScreenAwake,
    smartSupersetScrolling,
    hapticFeedback,
    prNotifications,
    includeWarmupsInPr,
    restTimerEnabled,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('theme_mode')) {
      context.handle(
        _themeModeMeta,
        themeMode.isAcceptableOrUnknown(data['theme_mode']!, _themeModeMeta),
      );
    }
    if (data.containsKey('theme_variant')) {
      context.handle(
        _themeVariantMeta,
        themeVariant.isAcceptableOrUnknown(
          data['theme_variant']!,
          _themeVariantMeta,
        ),
      );
    }
    if (data.containsKey('weight_unit')) {
      context.handle(
        _weightUnitMeta,
        weightUnit.isAcceptableOrUnknown(data['weight_unit']!, _weightUnitMeta),
      );
    }
    if (data.containsKey('distance_unit')) {
      context.handle(
        _distanceUnitMeta,
        distanceUnit.isAcceptableOrUnknown(
          data['distance_unit']!,
          _distanceUnitMeta,
        ),
      );
    }
    if (data.containsKey('measurement_unit')) {
      context.handle(
        _measurementUnitMeta,
        measurementUnit.isAcceptableOrUnknown(
          data['measurement_unit']!,
          _measurementUnitMeta,
        ),
      );
    }
    if (data.containsKey('week_start_day')) {
      context.handle(
        _weekStartDayMeta,
        weekStartDay.isAcceptableOrUnknown(
          data['week_start_day']!,
          _weekStartDayMeta,
        ),
      );
    }
    if (data.containsKey('default_rest_seconds')) {
      context.handle(
        _defaultRestSecondsMeta,
        defaultRestSeconds.isAcceptableOrUnknown(
          data['default_rest_seconds']!,
          _defaultRestSecondsMeta,
        ),
      );
    }
    if (data.containsKey('timer_sound_enabled')) {
      context.handle(
        _timerSoundEnabledMeta,
        timerSoundEnabled.isAcceptableOrUnknown(
          data['timer_sound_enabled']!,
          _timerSoundEnabledMeta,
        ),
      );
    }
    if (data.containsKey('timer_sound_key')) {
      context.handle(
        _timerSoundKeyMeta,
        timerSoundKey.isAcceptableOrUnknown(
          data['timer_sound_key']!,
          _timerSoundKeyMeta,
        ),
      );
    }
    if (data.containsKey('timer_volume')) {
      context.handle(
        _timerVolumeMeta,
        timerVolume.isAcceptableOrUnknown(
          data['timer_volume']!,
          _timerVolumeMeta,
        ),
      );
    }
    if (data.containsKey('show_rpe')) {
      context.handle(
        _showRpeMeta,
        showRpe.isAcceptableOrUnknown(data['show_rpe']!, _showRpeMeta),
      );
    }
    if (data.containsKey('previous_value_mode')) {
      context.handle(
        _previousValueModeMeta,
        previousValueMode.isAcceptableOrUnknown(
          data['previous_value_mode']!,
          _previousValueModeMeta,
        ),
      );
    }
    if (data.containsKey('keep_screen_awake')) {
      context.handle(
        _keepScreenAwakeMeta,
        keepScreenAwake.isAcceptableOrUnknown(
          data['keep_screen_awake']!,
          _keepScreenAwakeMeta,
        ),
      );
    }
    if (data.containsKey('smart_superset_scrolling')) {
      context.handle(
        _smartSupersetScrollingMeta,
        smartSupersetScrolling.isAcceptableOrUnknown(
          data['smart_superset_scrolling']!,
          _smartSupersetScrollingMeta,
        ),
      );
    }
    if (data.containsKey('haptic_feedback')) {
      context.handle(
        _hapticFeedbackMeta,
        hapticFeedback.isAcceptableOrUnknown(
          data['haptic_feedback']!,
          _hapticFeedbackMeta,
        ),
      );
    }
    if (data.containsKey('pr_notifications')) {
      context.handle(
        _prNotificationsMeta,
        prNotifications.isAcceptableOrUnknown(
          data['pr_notifications']!,
          _prNotificationsMeta,
        ),
      );
    }
    if (data.containsKey('include_warmups_in_pr')) {
      context.handle(
        _includeWarmupsInPrMeta,
        includeWarmupsInPr.isAcceptableOrUnknown(
          data['include_warmups_in_pr']!,
          _includeWarmupsInPrMeta,
        ),
      );
    }
    if (data.containsKey('rest_timer_enabled')) {
      context.handle(
        _restTimerEnabledMeta,
        restTimerEnabled.isAcceptableOrUnknown(
          data['rest_timer_enabled']!,
          _restTimerEnabledMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      themeMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_mode'],
      )!,
      themeVariant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_variant'],
      )!,
      weightUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}weight_unit'],
      )!,
      distanceUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}distance_unit'],
      )!,
      measurementUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}measurement_unit'],
      )!,
      weekStartDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}week_start_day'],
      )!,
      defaultRestSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}default_rest_seconds'],
      )!,
      timerSoundEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}timer_sound_enabled'],
      )!,
      timerSoundKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timer_sound_key'],
      )!,
      timerVolume: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timer_volume'],
      )!,
      showRpe: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_rpe'],
      )!,
      previousValueMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}previous_value_mode'],
      )!,
      keepScreenAwake: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}keep_screen_awake'],
      )!,
      smartSupersetScrolling: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}smart_superset_scrolling'],
      )!,
      hapticFeedback: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}haptic_feedback'],
      )!,
      prNotifications: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pr_notifications'],
      )!,
      includeWarmupsInPr: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_warmups_in_pr'],
      )!,
      restTimerEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}rest_timer_enabled'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $UserSettingsTable createAlias(String alias) {
    return $UserSettingsTable(attachedDatabase, alias);
  }
}

class UserSetting extends DataClass implements Insertable<UserSetting> {
  final String id;
  final String themeMode;
  final String themeVariant;
  final String weightUnit;
  final String distanceUnit;
  final String measurementUnit;
  final int weekStartDay;
  final int defaultRestSeconds;
  final bool timerSoundEnabled;
  final String timerSoundKey;
  final int timerVolume;
  final bool showRpe;
  final String previousValueMode;
  final bool keepScreenAwake;
  final bool smartSupersetScrolling;
  final bool hapticFeedback;
  final bool prNotifications;
  final bool includeWarmupsInPr;
  final bool restTimerEnabled;
  final int updatedAtMs;
  const UserSetting({
    required this.id,
    required this.themeMode,
    required this.themeVariant,
    required this.weightUnit,
    required this.distanceUnit,
    required this.measurementUnit,
    required this.weekStartDay,
    required this.defaultRestSeconds,
    required this.timerSoundEnabled,
    required this.timerSoundKey,
    required this.timerVolume,
    required this.showRpe,
    required this.previousValueMode,
    required this.keepScreenAwake,
    required this.smartSupersetScrolling,
    required this.hapticFeedback,
    required this.prNotifications,
    required this.includeWarmupsInPr,
    required this.restTimerEnabled,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['theme_mode'] = Variable<String>(themeMode);
    map['theme_variant'] = Variable<String>(themeVariant);
    map['weight_unit'] = Variable<String>(weightUnit);
    map['distance_unit'] = Variable<String>(distanceUnit);
    map['measurement_unit'] = Variable<String>(measurementUnit);
    map['week_start_day'] = Variable<int>(weekStartDay);
    map['default_rest_seconds'] = Variable<int>(defaultRestSeconds);
    map['timer_sound_enabled'] = Variable<bool>(timerSoundEnabled);
    map['timer_sound_key'] = Variable<String>(timerSoundKey);
    map['timer_volume'] = Variable<int>(timerVolume);
    map['show_rpe'] = Variable<bool>(showRpe);
    map['previous_value_mode'] = Variable<String>(previousValueMode);
    map['keep_screen_awake'] = Variable<bool>(keepScreenAwake);
    map['smart_superset_scrolling'] = Variable<bool>(smartSupersetScrolling);
    map['haptic_feedback'] = Variable<bool>(hapticFeedback);
    map['pr_notifications'] = Variable<bool>(prNotifications);
    map['include_warmups_in_pr'] = Variable<bool>(includeWarmupsInPr);
    map['rest_timer_enabled'] = Variable<bool>(restTimerEnabled);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  UserSettingsCompanion toCompanion(bool nullToAbsent) {
    return UserSettingsCompanion(
      id: Value(id),
      themeMode: Value(themeMode),
      themeVariant: Value(themeVariant),
      weightUnit: Value(weightUnit),
      distanceUnit: Value(distanceUnit),
      measurementUnit: Value(measurementUnit),
      weekStartDay: Value(weekStartDay),
      defaultRestSeconds: Value(defaultRestSeconds),
      timerSoundEnabled: Value(timerSoundEnabled),
      timerSoundKey: Value(timerSoundKey),
      timerVolume: Value(timerVolume),
      showRpe: Value(showRpe),
      previousValueMode: Value(previousValueMode),
      keepScreenAwake: Value(keepScreenAwake),
      smartSupersetScrolling: Value(smartSupersetScrolling),
      hapticFeedback: Value(hapticFeedback),
      prNotifications: Value(prNotifications),
      includeWarmupsInPr: Value(includeWarmupsInPr),
      restTimerEnabled: Value(restTimerEnabled),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory UserSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserSetting(
      id: serializer.fromJson<String>(json['id']),
      themeMode: serializer.fromJson<String>(json['themeMode']),
      themeVariant: serializer.fromJson<String>(json['themeVariant']),
      weightUnit: serializer.fromJson<String>(json['weightUnit']),
      distanceUnit: serializer.fromJson<String>(json['distanceUnit']),
      measurementUnit: serializer.fromJson<String>(json['measurementUnit']),
      weekStartDay: serializer.fromJson<int>(json['weekStartDay']),
      defaultRestSeconds: serializer.fromJson<int>(json['defaultRestSeconds']),
      timerSoundEnabled: serializer.fromJson<bool>(json['timerSoundEnabled']),
      timerSoundKey: serializer.fromJson<String>(json['timerSoundKey']),
      timerVolume: serializer.fromJson<int>(json['timerVolume']),
      showRpe: serializer.fromJson<bool>(json['showRpe']),
      previousValueMode: serializer.fromJson<String>(json['previousValueMode']),
      keepScreenAwake: serializer.fromJson<bool>(json['keepScreenAwake']),
      smartSupersetScrolling: serializer.fromJson<bool>(
        json['smartSupersetScrolling'],
      ),
      hapticFeedback: serializer.fromJson<bool>(json['hapticFeedback']),
      prNotifications: serializer.fromJson<bool>(json['prNotifications']),
      includeWarmupsInPr: serializer.fromJson<bool>(json['includeWarmupsInPr']),
      restTimerEnabled: serializer.fromJson<bool>(json['restTimerEnabled']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'themeMode': serializer.toJson<String>(themeMode),
      'themeVariant': serializer.toJson<String>(themeVariant),
      'weightUnit': serializer.toJson<String>(weightUnit),
      'distanceUnit': serializer.toJson<String>(distanceUnit),
      'measurementUnit': serializer.toJson<String>(measurementUnit),
      'weekStartDay': serializer.toJson<int>(weekStartDay),
      'defaultRestSeconds': serializer.toJson<int>(defaultRestSeconds),
      'timerSoundEnabled': serializer.toJson<bool>(timerSoundEnabled),
      'timerSoundKey': serializer.toJson<String>(timerSoundKey),
      'timerVolume': serializer.toJson<int>(timerVolume),
      'showRpe': serializer.toJson<bool>(showRpe),
      'previousValueMode': serializer.toJson<String>(previousValueMode),
      'keepScreenAwake': serializer.toJson<bool>(keepScreenAwake),
      'smartSupersetScrolling': serializer.toJson<bool>(smartSupersetScrolling),
      'hapticFeedback': serializer.toJson<bool>(hapticFeedback),
      'prNotifications': serializer.toJson<bool>(prNotifications),
      'includeWarmupsInPr': serializer.toJson<bool>(includeWarmupsInPr),
      'restTimerEnabled': serializer.toJson<bool>(restTimerEnabled),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  UserSetting copyWith({
    String? id,
    String? themeMode,
    String? themeVariant,
    String? weightUnit,
    String? distanceUnit,
    String? measurementUnit,
    int? weekStartDay,
    int? defaultRestSeconds,
    bool? timerSoundEnabled,
    String? timerSoundKey,
    int? timerVolume,
    bool? showRpe,
    String? previousValueMode,
    bool? keepScreenAwake,
    bool? smartSupersetScrolling,
    bool? hapticFeedback,
    bool? prNotifications,
    bool? includeWarmupsInPr,
    bool? restTimerEnabled,
    int? updatedAtMs,
  }) => UserSetting(
    id: id ?? this.id,
    themeMode: themeMode ?? this.themeMode,
    themeVariant: themeVariant ?? this.themeVariant,
    weightUnit: weightUnit ?? this.weightUnit,
    distanceUnit: distanceUnit ?? this.distanceUnit,
    measurementUnit: measurementUnit ?? this.measurementUnit,
    weekStartDay: weekStartDay ?? this.weekStartDay,
    defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
    timerSoundEnabled: timerSoundEnabled ?? this.timerSoundEnabled,
    timerSoundKey: timerSoundKey ?? this.timerSoundKey,
    timerVolume: timerVolume ?? this.timerVolume,
    showRpe: showRpe ?? this.showRpe,
    previousValueMode: previousValueMode ?? this.previousValueMode,
    keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
    smartSupersetScrolling:
        smartSupersetScrolling ?? this.smartSupersetScrolling,
    hapticFeedback: hapticFeedback ?? this.hapticFeedback,
    prNotifications: prNotifications ?? this.prNotifications,
    includeWarmupsInPr: includeWarmupsInPr ?? this.includeWarmupsInPr,
    restTimerEnabled: restTimerEnabled ?? this.restTimerEnabled,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  UserSetting copyWithCompanion(UserSettingsCompanion data) {
    return UserSetting(
      id: data.id.present ? data.id.value : this.id,
      themeMode: data.themeMode.present ? data.themeMode.value : this.themeMode,
      themeVariant: data.themeVariant.present
          ? data.themeVariant.value
          : this.themeVariant,
      weightUnit: data.weightUnit.present
          ? data.weightUnit.value
          : this.weightUnit,
      distanceUnit: data.distanceUnit.present
          ? data.distanceUnit.value
          : this.distanceUnit,
      measurementUnit: data.measurementUnit.present
          ? data.measurementUnit.value
          : this.measurementUnit,
      weekStartDay: data.weekStartDay.present
          ? data.weekStartDay.value
          : this.weekStartDay,
      defaultRestSeconds: data.defaultRestSeconds.present
          ? data.defaultRestSeconds.value
          : this.defaultRestSeconds,
      timerSoundEnabled: data.timerSoundEnabled.present
          ? data.timerSoundEnabled.value
          : this.timerSoundEnabled,
      timerSoundKey: data.timerSoundKey.present
          ? data.timerSoundKey.value
          : this.timerSoundKey,
      timerVolume: data.timerVolume.present
          ? data.timerVolume.value
          : this.timerVolume,
      showRpe: data.showRpe.present ? data.showRpe.value : this.showRpe,
      previousValueMode: data.previousValueMode.present
          ? data.previousValueMode.value
          : this.previousValueMode,
      keepScreenAwake: data.keepScreenAwake.present
          ? data.keepScreenAwake.value
          : this.keepScreenAwake,
      smartSupersetScrolling: data.smartSupersetScrolling.present
          ? data.smartSupersetScrolling.value
          : this.smartSupersetScrolling,
      hapticFeedback: data.hapticFeedback.present
          ? data.hapticFeedback.value
          : this.hapticFeedback,
      prNotifications: data.prNotifications.present
          ? data.prNotifications.value
          : this.prNotifications,
      includeWarmupsInPr: data.includeWarmupsInPr.present
          ? data.includeWarmupsInPr.value
          : this.includeWarmupsInPr,
      restTimerEnabled: data.restTimerEnabled.present
          ? data.restTimerEnabled.value
          : this.restTimerEnabled,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserSetting(')
          ..write('id: $id, ')
          ..write('themeMode: $themeMode, ')
          ..write('themeVariant: $themeVariant, ')
          ..write('weightUnit: $weightUnit, ')
          ..write('distanceUnit: $distanceUnit, ')
          ..write('measurementUnit: $measurementUnit, ')
          ..write('weekStartDay: $weekStartDay, ')
          ..write('defaultRestSeconds: $defaultRestSeconds, ')
          ..write('timerSoundEnabled: $timerSoundEnabled, ')
          ..write('timerSoundKey: $timerSoundKey, ')
          ..write('timerVolume: $timerVolume, ')
          ..write('showRpe: $showRpe, ')
          ..write('previousValueMode: $previousValueMode, ')
          ..write('keepScreenAwake: $keepScreenAwake, ')
          ..write('smartSupersetScrolling: $smartSupersetScrolling, ')
          ..write('hapticFeedback: $hapticFeedback, ')
          ..write('prNotifications: $prNotifications, ')
          ..write('includeWarmupsInPr: $includeWarmupsInPr, ')
          ..write('restTimerEnabled: $restTimerEnabled, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    themeMode,
    themeVariant,
    weightUnit,
    distanceUnit,
    measurementUnit,
    weekStartDay,
    defaultRestSeconds,
    timerSoundEnabled,
    timerSoundKey,
    timerVolume,
    showRpe,
    previousValueMode,
    keepScreenAwake,
    smartSupersetScrolling,
    hapticFeedback,
    prNotifications,
    includeWarmupsInPr,
    restTimerEnabled,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserSetting &&
          other.id == this.id &&
          other.themeMode == this.themeMode &&
          other.themeVariant == this.themeVariant &&
          other.weightUnit == this.weightUnit &&
          other.distanceUnit == this.distanceUnit &&
          other.measurementUnit == this.measurementUnit &&
          other.weekStartDay == this.weekStartDay &&
          other.defaultRestSeconds == this.defaultRestSeconds &&
          other.timerSoundEnabled == this.timerSoundEnabled &&
          other.timerSoundKey == this.timerSoundKey &&
          other.timerVolume == this.timerVolume &&
          other.showRpe == this.showRpe &&
          other.previousValueMode == this.previousValueMode &&
          other.keepScreenAwake == this.keepScreenAwake &&
          other.smartSupersetScrolling == this.smartSupersetScrolling &&
          other.hapticFeedback == this.hapticFeedback &&
          other.prNotifications == this.prNotifications &&
          other.includeWarmupsInPr == this.includeWarmupsInPr &&
          other.restTimerEnabled == this.restTimerEnabled &&
          other.updatedAtMs == this.updatedAtMs);
}

class UserSettingsCompanion extends UpdateCompanion<UserSetting> {
  final Value<String> id;
  final Value<String> themeMode;
  final Value<String> themeVariant;
  final Value<String> weightUnit;
  final Value<String> distanceUnit;
  final Value<String> measurementUnit;
  final Value<int> weekStartDay;
  final Value<int> defaultRestSeconds;
  final Value<bool> timerSoundEnabled;
  final Value<String> timerSoundKey;
  final Value<int> timerVolume;
  final Value<bool> showRpe;
  final Value<String> previousValueMode;
  final Value<bool> keepScreenAwake;
  final Value<bool> smartSupersetScrolling;
  final Value<bool> hapticFeedback;
  final Value<bool> prNotifications;
  final Value<bool> includeWarmupsInPr;
  final Value<bool> restTimerEnabled;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const UserSettingsCompanion({
    this.id = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.themeVariant = const Value.absent(),
    this.weightUnit = const Value.absent(),
    this.distanceUnit = const Value.absent(),
    this.measurementUnit = const Value.absent(),
    this.weekStartDay = const Value.absent(),
    this.defaultRestSeconds = const Value.absent(),
    this.timerSoundEnabled = const Value.absent(),
    this.timerSoundKey = const Value.absent(),
    this.timerVolume = const Value.absent(),
    this.showRpe = const Value.absent(),
    this.previousValueMode = const Value.absent(),
    this.keepScreenAwake = const Value.absent(),
    this.smartSupersetScrolling = const Value.absent(),
    this.hapticFeedback = const Value.absent(),
    this.prNotifications = const Value.absent(),
    this.includeWarmupsInPr = const Value.absent(),
    this.restTimerEnabled = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserSettingsCompanion.insert({
    required String id,
    this.themeMode = const Value.absent(),
    this.themeVariant = const Value.absent(),
    this.weightUnit = const Value.absent(),
    this.distanceUnit = const Value.absent(),
    this.measurementUnit = const Value.absent(),
    this.weekStartDay = const Value.absent(),
    this.defaultRestSeconds = const Value.absent(),
    this.timerSoundEnabled = const Value.absent(),
    this.timerSoundKey = const Value.absent(),
    this.timerVolume = const Value.absent(),
    this.showRpe = const Value.absent(),
    this.previousValueMode = const Value.absent(),
    this.keepScreenAwake = const Value.absent(),
    this.smartSupersetScrolling = const Value.absent(),
    this.hapticFeedback = const Value.absent(),
    this.prNotifications = const Value.absent(),
    this.includeWarmupsInPr = const Value.absent(),
    this.restTimerEnabled = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<UserSetting> custom({
    Expression<String>? id,
    Expression<String>? themeMode,
    Expression<String>? themeVariant,
    Expression<String>? weightUnit,
    Expression<String>? distanceUnit,
    Expression<String>? measurementUnit,
    Expression<int>? weekStartDay,
    Expression<int>? defaultRestSeconds,
    Expression<bool>? timerSoundEnabled,
    Expression<String>? timerSoundKey,
    Expression<int>? timerVolume,
    Expression<bool>? showRpe,
    Expression<String>? previousValueMode,
    Expression<bool>? keepScreenAwake,
    Expression<bool>? smartSupersetScrolling,
    Expression<bool>? hapticFeedback,
    Expression<bool>? prNotifications,
    Expression<bool>? includeWarmupsInPr,
    Expression<bool>? restTimerEnabled,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (themeMode != null) 'theme_mode': themeMode,
      if (themeVariant != null) 'theme_variant': themeVariant,
      if (weightUnit != null) 'weight_unit': weightUnit,
      if (distanceUnit != null) 'distance_unit': distanceUnit,
      if (measurementUnit != null) 'measurement_unit': measurementUnit,
      if (weekStartDay != null) 'week_start_day': weekStartDay,
      if (defaultRestSeconds != null)
        'default_rest_seconds': defaultRestSeconds,
      if (timerSoundEnabled != null) 'timer_sound_enabled': timerSoundEnabled,
      if (timerSoundKey != null) 'timer_sound_key': timerSoundKey,
      if (timerVolume != null) 'timer_volume': timerVolume,
      if (showRpe != null) 'show_rpe': showRpe,
      if (previousValueMode != null) 'previous_value_mode': previousValueMode,
      if (keepScreenAwake != null) 'keep_screen_awake': keepScreenAwake,
      if (smartSupersetScrolling != null)
        'smart_superset_scrolling': smartSupersetScrolling,
      if (hapticFeedback != null) 'haptic_feedback': hapticFeedback,
      if (prNotifications != null) 'pr_notifications': prNotifications,
      if (includeWarmupsInPr != null)
        'include_warmups_in_pr': includeWarmupsInPr,
      if (restTimerEnabled != null) 'rest_timer_enabled': restTimerEnabled,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserSettingsCompanion copyWith({
    Value<String>? id,
    Value<String>? themeMode,
    Value<String>? themeVariant,
    Value<String>? weightUnit,
    Value<String>? distanceUnit,
    Value<String>? measurementUnit,
    Value<int>? weekStartDay,
    Value<int>? defaultRestSeconds,
    Value<bool>? timerSoundEnabled,
    Value<String>? timerSoundKey,
    Value<int>? timerVolume,
    Value<bool>? showRpe,
    Value<String>? previousValueMode,
    Value<bool>? keepScreenAwake,
    Value<bool>? smartSupersetScrolling,
    Value<bool>? hapticFeedback,
    Value<bool>? prNotifications,
    Value<bool>? includeWarmupsInPr,
    Value<bool>? restTimerEnabled,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return UserSettingsCompanion(
      id: id ?? this.id,
      themeMode: themeMode ?? this.themeMode,
      themeVariant: themeVariant ?? this.themeVariant,
      weightUnit: weightUnit ?? this.weightUnit,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      measurementUnit: measurementUnit ?? this.measurementUnit,
      weekStartDay: weekStartDay ?? this.weekStartDay,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      timerSoundEnabled: timerSoundEnabled ?? this.timerSoundEnabled,
      timerSoundKey: timerSoundKey ?? this.timerSoundKey,
      timerVolume: timerVolume ?? this.timerVolume,
      showRpe: showRpe ?? this.showRpe,
      previousValueMode: previousValueMode ?? this.previousValueMode,
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
      smartSupersetScrolling:
          smartSupersetScrolling ?? this.smartSupersetScrolling,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      prNotifications: prNotifications ?? this.prNotifications,
      includeWarmupsInPr: includeWarmupsInPr ?? this.includeWarmupsInPr,
      restTimerEnabled: restTimerEnabled ?? this.restTimerEnabled,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (themeMode.present) {
      map['theme_mode'] = Variable<String>(themeMode.value);
    }
    if (themeVariant.present) {
      map['theme_variant'] = Variable<String>(themeVariant.value);
    }
    if (weightUnit.present) {
      map['weight_unit'] = Variable<String>(weightUnit.value);
    }
    if (distanceUnit.present) {
      map['distance_unit'] = Variable<String>(distanceUnit.value);
    }
    if (measurementUnit.present) {
      map['measurement_unit'] = Variable<String>(measurementUnit.value);
    }
    if (weekStartDay.present) {
      map['week_start_day'] = Variable<int>(weekStartDay.value);
    }
    if (defaultRestSeconds.present) {
      map['default_rest_seconds'] = Variable<int>(defaultRestSeconds.value);
    }
    if (timerSoundEnabled.present) {
      map['timer_sound_enabled'] = Variable<bool>(timerSoundEnabled.value);
    }
    if (timerSoundKey.present) {
      map['timer_sound_key'] = Variable<String>(timerSoundKey.value);
    }
    if (timerVolume.present) {
      map['timer_volume'] = Variable<int>(timerVolume.value);
    }
    if (showRpe.present) {
      map['show_rpe'] = Variable<bool>(showRpe.value);
    }
    if (previousValueMode.present) {
      map['previous_value_mode'] = Variable<String>(previousValueMode.value);
    }
    if (keepScreenAwake.present) {
      map['keep_screen_awake'] = Variable<bool>(keepScreenAwake.value);
    }
    if (smartSupersetScrolling.present) {
      map['smart_superset_scrolling'] = Variable<bool>(
        smartSupersetScrolling.value,
      );
    }
    if (hapticFeedback.present) {
      map['haptic_feedback'] = Variable<bool>(hapticFeedback.value);
    }
    if (prNotifications.present) {
      map['pr_notifications'] = Variable<bool>(prNotifications.value);
    }
    if (includeWarmupsInPr.present) {
      map['include_warmups_in_pr'] = Variable<bool>(includeWarmupsInPr.value);
    }
    if (restTimerEnabled.present) {
      map['rest_timer_enabled'] = Variable<bool>(restTimerEnabled.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserSettingsCompanion(')
          ..write('id: $id, ')
          ..write('themeMode: $themeMode, ')
          ..write('themeVariant: $themeVariant, ')
          ..write('weightUnit: $weightUnit, ')
          ..write('distanceUnit: $distanceUnit, ')
          ..write('measurementUnit: $measurementUnit, ')
          ..write('weekStartDay: $weekStartDay, ')
          ..write('defaultRestSeconds: $defaultRestSeconds, ')
          ..write('timerSoundEnabled: $timerSoundEnabled, ')
          ..write('timerSoundKey: $timerSoundKey, ')
          ..write('timerVolume: $timerVolume, ')
          ..write('showRpe: $showRpe, ')
          ..write('previousValueMode: $previousValueMode, ')
          ..write('keepScreenAwake: $keepScreenAwake, ')
          ..write('smartSupersetScrolling: $smartSupersetScrolling, ')
          ..write('hapticFeedback: $hapticFeedback, ')
          ..write('prNotifications: $prNotifications, ')
          ..write('includeWarmupsInPr: $includeWarmupsInPr, ')
          ..write('restTimerEnabled: $restTimerEnabled, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MuscleGroupsTable extends MuscleGroups
    with TableInfo<$MuscleGroupsTable, MuscleGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MuscleGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _slugMeta = const VerificationMeta('slug');
  @override
  late final GeneratedColumn<String> slug = GeneratedColumn<String>(
    'slug',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyRegionMeta = const VerificationMeta(
    'bodyRegion',
  );
  @override
  late final GeneratedColumn<String> bodyRegion = GeneratedColumn<String>(
    'body_region',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, slug, name, bodyRegion, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'muscle_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<MuscleGroup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('slug')) {
      context.handle(
        _slugMeta,
        slug.isAcceptableOrUnknown(data['slug']!, _slugMeta),
      );
    } else if (isInserting) {
      context.missing(_slugMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('body_region')) {
      context.handle(
        _bodyRegionMeta,
        bodyRegion.isAcceptableOrUnknown(data['body_region']!, _bodyRegionMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyRegionMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MuscleGroup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MuscleGroup(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      slug: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slug'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      bodyRegion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_region'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $MuscleGroupsTable createAlias(String alias) {
    return $MuscleGroupsTable(attachedDatabase, alias);
  }
}

class MuscleGroup extends DataClass implements Insertable<MuscleGroup> {
  final String id;
  final String slug;
  final String name;
  final String bodyRegion;
  final int sortOrder;
  const MuscleGroup({
    required this.id,
    required this.slug,
    required this.name,
    required this.bodyRegion,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['slug'] = Variable<String>(slug);
    map['name'] = Variable<String>(name);
    map['body_region'] = Variable<String>(bodyRegion);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  MuscleGroupsCompanion toCompanion(bool nullToAbsent) {
    return MuscleGroupsCompanion(
      id: Value(id),
      slug: Value(slug),
      name: Value(name),
      bodyRegion: Value(bodyRegion),
      sortOrder: Value(sortOrder),
    );
  }

  factory MuscleGroup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MuscleGroup(
      id: serializer.fromJson<String>(json['id']),
      slug: serializer.fromJson<String>(json['slug']),
      name: serializer.fromJson<String>(json['name']),
      bodyRegion: serializer.fromJson<String>(json['bodyRegion']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'slug': serializer.toJson<String>(slug),
      'name': serializer.toJson<String>(name),
      'bodyRegion': serializer.toJson<String>(bodyRegion),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  MuscleGroup copyWith({
    String? id,
    String? slug,
    String? name,
    String? bodyRegion,
    int? sortOrder,
  }) => MuscleGroup(
    id: id ?? this.id,
    slug: slug ?? this.slug,
    name: name ?? this.name,
    bodyRegion: bodyRegion ?? this.bodyRegion,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  MuscleGroup copyWithCompanion(MuscleGroupsCompanion data) {
    return MuscleGroup(
      id: data.id.present ? data.id.value : this.id,
      slug: data.slug.present ? data.slug.value : this.slug,
      name: data.name.present ? data.name.value : this.name,
      bodyRegion: data.bodyRegion.present
          ? data.bodyRegion.value
          : this.bodyRegion,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MuscleGroup(')
          ..write('id: $id, ')
          ..write('slug: $slug, ')
          ..write('name: $name, ')
          ..write('bodyRegion: $bodyRegion, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, slug, name, bodyRegion, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MuscleGroup &&
          other.id == this.id &&
          other.slug == this.slug &&
          other.name == this.name &&
          other.bodyRegion == this.bodyRegion &&
          other.sortOrder == this.sortOrder);
}

class MuscleGroupsCompanion extends UpdateCompanion<MuscleGroup> {
  final Value<String> id;
  final Value<String> slug;
  final Value<String> name;
  final Value<String> bodyRegion;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const MuscleGroupsCompanion({
    this.id = const Value.absent(),
    this.slug = const Value.absent(),
    this.name = const Value.absent(),
    this.bodyRegion = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MuscleGroupsCompanion.insert({
    required String id,
    required String slug,
    required String name,
    required String bodyRegion,
    required int sortOrder,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       slug = Value(slug),
       name = Value(name),
       bodyRegion = Value(bodyRegion),
       sortOrder = Value(sortOrder);
  static Insertable<MuscleGroup> custom({
    Expression<String>? id,
    Expression<String>? slug,
    Expression<String>? name,
    Expression<String>? bodyRegion,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (slug != null) 'slug': slug,
      if (name != null) 'name': name,
      if (bodyRegion != null) 'body_region': bodyRegion,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MuscleGroupsCompanion copyWith({
    Value<String>? id,
    Value<String>? slug,
    Value<String>? name,
    Value<String>? bodyRegion,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return MuscleGroupsCompanion(
      id: id ?? this.id,
      slug: slug ?? this.slug,
      name: name ?? this.name,
      bodyRegion: bodyRegion ?? this.bodyRegion,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (slug.present) {
      map['slug'] = Variable<String>(slug.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (bodyRegion.present) {
      map['body_region'] = Variable<String>(bodyRegion.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MuscleGroupsCompanion(')
          ..write('id: $id, ')
          ..write('slug: $slug, ')
          ..write('name: $name, ')
          ..write('bodyRegion: $bodyRegion, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExercisesTable extends Exercises
    with TableInfo<$ExercisesTable, Exercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _equipmentMeta = const VerificationMeta(
    'equipment',
  );
  @override
  late final GeneratedColumn<String> equipment = GeneratedColumn<String>(
    'equipment',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _primaryMuscleIdMeta = const VerificationMeta(
    'primaryMuscleId',
  );
  @override
  late final GeneratedColumn<String> primaryMuscleId = GeneratedColumn<String>(
    'primary_muscle_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES muscle_groups (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _exerciseTypeMeta = const VerificationMeta(
    'exerciseType',
  );
  @override
  late final GeneratedColumn<String> exerciseType = GeneratedColumn<String>(
    'exercise_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _instructionsMeta = const VerificationMeta(
    'instructions',
  );
  @override
  late final GeneratedColumn<String> instructions = GeneratedColumn<String>(
    'instructions',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _defaultIncrementGramsMeta =
      const VerificationMeta('defaultIncrementGrams');
  @override
  late final GeneratedColumn<int> defaultIncrementGrams = GeneratedColumn<int>(
    'default_increment_grams',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2500),
  );
  static const VerificationMeta _isCustomMeta = const VerificationMeta(
    'isCustom',
  );
  @override
  late final GeneratedColumn<bool> isCustom = GeneratedColumn<bool>(
    'is_custom',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_custom" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _archivedAtMsMeta = const VerificationMeta(
    'archivedAtMs',
  );
  @override
  late final GeneratedColumn<int> archivedAtMs = GeneratedColumn<int>(
    'archived_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    description,
    equipment,
    primaryMuscleId,
    exerciseType,
    instructions,
    defaultIncrementGrams,
    isCustom,
    isFavorite,
    createdAtMs,
    updatedAtMs,
    archivedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<Exercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('equipment')) {
      context.handle(
        _equipmentMeta,
        equipment.isAcceptableOrUnknown(data['equipment']!, _equipmentMeta),
      );
    } else if (isInserting) {
      context.missing(_equipmentMeta);
    }
    if (data.containsKey('primary_muscle_id')) {
      context.handle(
        _primaryMuscleIdMeta,
        primaryMuscleId.isAcceptableOrUnknown(
          data['primary_muscle_id']!,
          _primaryMuscleIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_primaryMuscleIdMeta);
    }
    if (data.containsKey('exercise_type')) {
      context.handle(
        _exerciseTypeMeta,
        exerciseType.isAcceptableOrUnknown(
          data['exercise_type']!,
          _exerciseTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_exerciseTypeMeta);
    }
    if (data.containsKey('instructions')) {
      context.handle(
        _instructionsMeta,
        instructions.isAcceptableOrUnknown(
          data['instructions']!,
          _instructionsMeta,
        ),
      );
    }
    if (data.containsKey('default_increment_grams')) {
      context.handle(
        _defaultIncrementGramsMeta,
        defaultIncrementGrams.isAcceptableOrUnknown(
          data['default_increment_grams']!,
          _defaultIncrementGramsMeta,
        ),
      );
    }
    if (data.containsKey('is_custom')) {
      context.handle(
        _isCustomMeta,
        isCustom.isAcceptableOrUnknown(data['is_custom']!, _isCustomMeta),
      );
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('archived_at_ms')) {
      context.handle(
        _archivedAtMsMeta,
        archivedAtMs.isAcceptableOrUnknown(
          data['archived_at_ms']!,
          _archivedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Exercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Exercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      equipment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment'],
      )!,
      primaryMuscleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_muscle_id'],
      )!,
      exerciseType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_type'],
      )!,
      instructions: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instructions'],
      )!,
      defaultIncrementGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}default_increment_grams'],
      )!,
      isCustom: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_custom'],
      )!,
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      archivedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}archived_at_ms'],
      ),
    );
  }

  @override
  $ExercisesTable createAlias(String alias) {
    return $ExercisesTable(attachedDatabase, alias);
  }
}

class Exercise extends DataClass implements Insertable<Exercise> {
  final String id;
  final String name;
  final String description;
  final String equipment;
  final String primaryMuscleId;
  final String exerciseType;
  final String instructions;
  final int defaultIncrementGrams;
  final bool isCustom;
  final bool isFavorite;
  final int createdAtMs;
  final int updatedAtMs;
  final int? archivedAtMs;
  const Exercise({
    required this.id,
    required this.name,
    required this.description,
    required this.equipment,
    required this.primaryMuscleId,
    required this.exerciseType,
    required this.instructions,
    required this.defaultIncrementGrams,
    required this.isCustom,
    required this.isFavorite,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.archivedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['equipment'] = Variable<String>(equipment);
    map['primary_muscle_id'] = Variable<String>(primaryMuscleId);
    map['exercise_type'] = Variable<String>(exerciseType);
    map['instructions'] = Variable<String>(instructions);
    map['default_increment_grams'] = Variable<int>(defaultIncrementGrams);
    map['is_custom'] = Variable<bool>(isCustom);
    map['is_favorite'] = Variable<bool>(isFavorite);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    if (!nullToAbsent || archivedAtMs != null) {
      map['archived_at_ms'] = Variable<int>(archivedAtMs);
    }
    return map;
  }

  ExercisesCompanion toCompanion(bool nullToAbsent) {
    return ExercisesCompanion(
      id: Value(id),
      name: Value(name),
      description: Value(description),
      equipment: Value(equipment),
      primaryMuscleId: Value(primaryMuscleId),
      exerciseType: Value(exerciseType),
      instructions: Value(instructions),
      defaultIncrementGrams: Value(defaultIncrementGrams),
      isCustom: Value(isCustom),
      isFavorite: Value(isFavorite),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      archivedAtMs: archivedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedAtMs),
    );
  }

  factory Exercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Exercise(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      equipment: serializer.fromJson<String>(json['equipment']),
      primaryMuscleId: serializer.fromJson<String>(json['primaryMuscleId']),
      exerciseType: serializer.fromJson<String>(json['exerciseType']),
      instructions: serializer.fromJson<String>(json['instructions']),
      defaultIncrementGrams: serializer.fromJson<int>(
        json['defaultIncrementGrams'],
      ),
      isCustom: serializer.fromJson<bool>(json['isCustom']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      archivedAtMs: serializer.fromJson<int?>(json['archivedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'equipment': serializer.toJson<String>(equipment),
      'primaryMuscleId': serializer.toJson<String>(primaryMuscleId),
      'exerciseType': serializer.toJson<String>(exerciseType),
      'instructions': serializer.toJson<String>(instructions),
      'defaultIncrementGrams': serializer.toJson<int>(defaultIncrementGrams),
      'isCustom': serializer.toJson<bool>(isCustom),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'archivedAtMs': serializer.toJson<int?>(archivedAtMs),
    };
  }

  Exercise copyWith({
    String? id,
    String? name,
    String? description,
    String? equipment,
    String? primaryMuscleId,
    String? exerciseType,
    String? instructions,
    int? defaultIncrementGrams,
    bool? isCustom,
    bool? isFavorite,
    int? createdAtMs,
    int? updatedAtMs,
    Value<int?> archivedAtMs = const Value.absent(),
  }) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    equipment: equipment ?? this.equipment,
    primaryMuscleId: primaryMuscleId ?? this.primaryMuscleId,
    exerciseType: exerciseType ?? this.exerciseType,
    instructions: instructions ?? this.instructions,
    defaultIncrementGrams: defaultIncrementGrams ?? this.defaultIncrementGrams,
    isCustom: isCustom ?? this.isCustom,
    isFavorite: isFavorite ?? this.isFavorite,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    archivedAtMs: archivedAtMs.present ? archivedAtMs.value : this.archivedAtMs,
  );
  Exercise copyWithCompanion(ExercisesCompanion data) {
    return Exercise(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      equipment: data.equipment.present ? data.equipment.value : this.equipment,
      primaryMuscleId: data.primaryMuscleId.present
          ? data.primaryMuscleId.value
          : this.primaryMuscleId,
      exerciseType: data.exerciseType.present
          ? data.exerciseType.value
          : this.exerciseType,
      instructions: data.instructions.present
          ? data.instructions.value
          : this.instructions,
      defaultIncrementGrams: data.defaultIncrementGrams.present
          ? data.defaultIncrementGrams.value
          : this.defaultIncrementGrams,
      isCustom: data.isCustom.present ? data.isCustom.value : this.isCustom,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      archivedAtMs: data.archivedAtMs.present
          ? data.archivedAtMs.value
          : this.archivedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Exercise(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('equipment: $equipment, ')
          ..write('primaryMuscleId: $primaryMuscleId, ')
          ..write('exerciseType: $exerciseType, ')
          ..write('instructions: $instructions, ')
          ..write('defaultIncrementGrams: $defaultIncrementGrams, ')
          ..write('isCustom: $isCustom, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('archivedAtMs: $archivedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    equipment,
    primaryMuscleId,
    exerciseType,
    instructions,
    defaultIncrementGrams,
    isCustom,
    isFavorite,
    createdAtMs,
    updatedAtMs,
    archivedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Exercise &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.equipment == this.equipment &&
          other.primaryMuscleId == this.primaryMuscleId &&
          other.exerciseType == this.exerciseType &&
          other.instructions == this.instructions &&
          other.defaultIncrementGrams == this.defaultIncrementGrams &&
          other.isCustom == this.isCustom &&
          other.isFavorite == this.isFavorite &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.archivedAtMs == this.archivedAtMs);
}

class ExercisesCompanion extends UpdateCompanion<Exercise> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> description;
  final Value<String> equipment;
  final Value<String> primaryMuscleId;
  final Value<String> exerciseType;
  final Value<String> instructions;
  final Value<int> defaultIncrementGrams;
  final Value<bool> isCustom;
  final Value<bool> isFavorite;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int?> archivedAtMs;
  final Value<int> rowid;
  const ExercisesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.equipment = const Value.absent(),
    this.primaryMuscleId = const Value.absent(),
    this.exerciseType = const Value.absent(),
    this.instructions = const Value.absent(),
    this.defaultIncrementGrams = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.archivedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExercisesCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    required String equipment,
    required String primaryMuscleId,
    required String exerciseType,
    this.instructions = const Value.absent(),
    this.defaultIncrementGrams = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isFavorite = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.archivedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       equipment = Value(equipment),
       primaryMuscleId = Value(primaryMuscleId),
       exerciseType = Value(exerciseType),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<Exercise> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? equipment,
    Expression<String>? primaryMuscleId,
    Expression<String>? exerciseType,
    Expression<String>? instructions,
    Expression<int>? defaultIncrementGrams,
    Expression<bool>? isCustom,
    Expression<bool>? isFavorite,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? archivedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (equipment != null) 'equipment': equipment,
      if (primaryMuscleId != null) 'primary_muscle_id': primaryMuscleId,
      if (exerciseType != null) 'exercise_type': exerciseType,
      if (instructions != null) 'instructions': instructions,
      if (defaultIncrementGrams != null)
        'default_increment_grams': defaultIncrementGrams,
      if (isCustom != null) 'is_custom': isCustom,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (archivedAtMs != null) 'archived_at_ms': archivedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExercisesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? description,
    Value<String>? equipment,
    Value<String>? primaryMuscleId,
    Value<String>? exerciseType,
    Value<String>? instructions,
    Value<int>? defaultIncrementGrams,
    Value<bool>? isCustom,
    Value<bool>? isFavorite,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int?>? archivedAtMs,
    Value<int>? rowid,
  }) {
    return ExercisesCompanion(
      id: id ?? this.id,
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
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      archivedAtMs: archivedAtMs ?? this.archivedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (equipment.present) {
      map['equipment'] = Variable<String>(equipment.value);
    }
    if (primaryMuscleId.present) {
      map['primary_muscle_id'] = Variable<String>(primaryMuscleId.value);
    }
    if (exerciseType.present) {
      map['exercise_type'] = Variable<String>(exerciseType.value);
    }
    if (instructions.present) {
      map['instructions'] = Variable<String>(instructions.value);
    }
    if (defaultIncrementGrams.present) {
      map['default_increment_grams'] = Variable<int>(
        defaultIncrementGrams.value,
      );
    }
    if (isCustom.present) {
      map['is_custom'] = Variable<bool>(isCustom.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (archivedAtMs.present) {
      map['archived_at_ms'] = Variable<int>(archivedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExercisesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('equipment: $equipment, ')
          ..write('primaryMuscleId: $primaryMuscleId, ')
          ..write('exerciseType: $exerciseType, ')
          ..write('instructions: $instructions, ')
          ..write('defaultIncrementGrams: $defaultIncrementGrams, ')
          ..write('isCustom: $isCustom, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('archivedAtMs: $archivedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExerciseMusclesTable extends ExerciseMuscles
    with TableInfo<$ExerciseMusclesTable, ExerciseMuscle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExerciseMusclesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _muscleGroupIdMeta = const VerificationMeta(
    'muscleGroupId',
  );
  @override
  late final GeneratedColumn<String> muscleGroupId = GeneratedColumn<String>(
    'muscle_group_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES muscle_groups (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('secondary'),
  );
  @override
  List<GeneratedColumn> get $columns => [exerciseId, muscleGroupId, role];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercise_muscles';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExerciseMuscle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('muscle_group_id')) {
      context.handle(
        _muscleGroupIdMeta,
        muscleGroupId.isAcceptableOrUnknown(
          data['muscle_group_id']!,
          _muscleGroupIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_muscleGroupIdMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {exerciseId, muscleGroupId};
  @override
  ExerciseMuscle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExerciseMuscle(
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      muscleGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}muscle_group_id'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
    );
  }

  @override
  $ExerciseMusclesTable createAlias(String alias) {
    return $ExerciseMusclesTable(attachedDatabase, alias);
  }
}

class ExerciseMuscle extends DataClass implements Insertable<ExerciseMuscle> {
  final String exerciseId;
  final String muscleGroupId;
  final String role;
  const ExerciseMuscle({
    required this.exerciseId,
    required this.muscleGroupId,
    required this.role,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exercise_id'] = Variable<String>(exerciseId);
    map['muscle_group_id'] = Variable<String>(muscleGroupId);
    map['role'] = Variable<String>(role);
    return map;
  }

  ExerciseMusclesCompanion toCompanion(bool nullToAbsent) {
    return ExerciseMusclesCompanion(
      exerciseId: Value(exerciseId),
      muscleGroupId: Value(muscleGroupId),
      role: Value(role),
    );
  }

  factory ExerciseMuscle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExerciseMuscle(
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      muscleGroupId: serializer.fromJson<String>(json['muscleGroupId']),
      role: serializer.fromJson<String>(json['role']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'exerciseId': serializer.toJson<String>(exerciseId),
      'muscleGroupId': serializer.toJson<String>(muscleGroupId),
      'role': serializer.toJson<String>(role),
    };
  }

  ExerciseMuscle copyWith({
    String? exerciseId,
    String? muscleGroupId,
    String? role,
  }) => ExerciseMuscle(
    exerciseId: exerciseId ?? this.exerciseId,
    muscleGroupId: muscleGroupId ?? this.muscleGroupId,
    role: role ?? this.role,
  );
  ExerciseMuscle copyWithCompanion(ExerciseMusclesCompanion data) {
    return ExerciseMuscle(
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      muscleGroupId: data.muscleGroupId.present
          ? data.muscleGroupId.value
          : this.muscleGroupId,
      role: data.role.present ? data.role.value : this.role,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseMuscle(')
          ..write('exerciseId: $exerciseId, ')
          ..write('muscleGroupId: $muscleGroupId, ')
          ..write('role: $role')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(exerciseId, muscleGroupId, role);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExerciseMuscle &&
          other.exerciseId == this.exerciseId &&
          other.muscleGroupId == this.muscleGroupId &&
          other.role == this.role);
}

class ExerciseMusclesCompanion extends UpdateCompanion<ExerciseMuscle> {
  final Value<String> exerciseId;
  final Value<String> muscleGroupId;
  final Value<String> role;
  final Value<int> rowid;
  const ExerciseMusclesCompanion({
    this.exerciseId = const Value.absent(),
    this.muscleGroupId = const Value.absent(),
    this.role = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExerciseMusclesCompanion.insert({
    required String exerciseId,
    required String muscleGroupId,
    this.role = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : exerciseId = Value(exerciseId),
       muscleGroupId = Value(muscleGroupId);
  static Insertable<ExerciseMuscle> custom({
    Expression<String>? exerciseId,
    Expression<String>? muscleGroupId,
    Expression<String>? role,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (muscleGroupId != null) 'muscle_group_id': muscleGroupId,
      if (role != null) 'role': role,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExerciseMusclesCompanion copyWith({
    Value<String>? exerciseId,
    Value<String>? muscleGroupId,
    Value<String>? role,
    Value<int>? rowid,
  }) {
    return ExerciseMusclesCompanion(
      exerciseId: exerciseId ?? this.exerciseId,
      muscleGroupId: muscleGroupId ?? this.muscleGroupId,
      role: role ?? this.role,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (muscleGroupId.present) {
      map['muscle_group_id'] = Variable<String>(muscleGroupId.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseMusclesCompanion(')
          ..write('exerciseId: $exerciseId, ')
          ..write('muscleGroupId: $muscleGroupId, ')
          ..write('role: $role, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExerciseMediaTable extends ExerciseMedia
    with TableInfo<$ExerciseMediaTable, ExerciseMediaData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExerciseMediaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _mediaTypeMeta = const VerificationMeta(
    'mediaType',
  );
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
    'media_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _assetPathMeta = const VerificationMeta(
    'assetPath',
  );
  @override
  late final GeneratedColumn<String> assetPath = GeneratedColumn<String>(
    'asset_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _captionMeta = const VerificationMeta(
    'caption',
  );
  @override
  late final GeneratedColumn<String> caption = GeneratedColumn<String>(
    'caption',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    exerciseId,
    mediaType,
    assetPath,
    caption,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercise_media';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExerciseMediaData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('media_type')) {
      context.handle(
        _mediaTypeMeta,
        mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaTypeMeta);
    }
    if (data.containsKey('asset_path')) {
      context.handle(
        _assetPathMeta,
        assetPath.isAcceptableOrUnknown(data['asset_path']!, _assetPathMeta),
      );
    } else if (isInserting) {
      context.missing(_assetPathMeta);
    }
    if (data.containsKey('caption')) {
      context.handle(
        _captionMeta,
        caption.isAcceptableOrUnknown(data['caption']!, _captionMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExerciseMediaData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExerciseMediaData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      mediaType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_type'],
      )!,
      assetPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_path'],
      )!,
      caption: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}caption'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ExerciseMediaTable createAlias(String alias) {
    return $ExerciseMediaTable(attachedDatabase, alias);
  }
}

class ExerciseMediaData extends DataClass
    implements Insertable<ExerciseMediaData> {
  final String id;
  final String exerciseId;
  final String mediaType;
  final String assetPath;
  final String caption;
  final int sortOrder;
  const ExerciseMediaData({
    required this.id,
    required this.exerciseId,
    required this.mediaType,
    required this.assetPath,
    required this.caption,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['media_type'] = Variable<String>(mediaType);
    map['asset_path'] = Variable<String>(assetPath);
    map['caption'] = Variable<String>(caption);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  ExerciseMediaCompanion toCompanion(bool nullToAbsent) {
    return ExerciseMediaCompanion(
      id: Value(id),
      exerciseId: Value(exerciseId),
      mediaType: Value(mediaType),
      assetPath: Value(assetPath),
      caption: Value(caption),
      sortOrder: Value(sortOrder),
    );
  }

  factory ExerciseMediaData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExerciseMediaData(
      id: serializer.fromJson<String>(json['id']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      mediaType: serializer.fromJson<String>(json['mediaType']),
      assetPath: serializer.fromJson<String>(json['assetPath']),
      caption: serializer.fromJson<String>(json['caption']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'mediaType': serializer.toJson<String>(mediaType),
      'assetPath': serializer.toJson<String>(assetPath),
      'caption': serializer.toJson<String>(caption),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  ExerciseMediaData copyWith({
    String? id,
    String? exerciseId,
    String? mediaType,
    String? assetPath,
    String? caption,
    int? sortOrder,
  }) => ExerciseMediaData(
    id: id ?? this.id,
    exerciseId: exerciseId ?? this.exerciseId,
    mediaType: mediaType ?? this.mediaType,
    assetPath: assetPath ?? this.assetPath,
    caption: caption ?? this.caption,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ExerciseMediaData copyWithCompanion(ExerciseMediaCompanion data) {
    return ExerciseMediaData(
      id: data.id.present ? data.id.value : this.id,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      assetPath: data.assetPath.present ? data.assetPath.value : this.assetPath,
      caption: data.caption.present ? data.caption.value : this.caption,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseMediaData(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('mediaType: $mediaType, ')
          ..write('assetPath: $assetPath, ')
          ..write('caption: $caption, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, exerciseId, mediaType, assetPath, caption, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExerciseMediaData &&
          other.id == this.id &&
          other.exerciseId == this.exerciseId &&
          other.mediaType == this.mediaType &&
          other.assetPath == this.assetPath &&
          other.caption == this.caption &&
          other.sortOrder == this.sortOrder);
}

class ExerciseMediaCompanion extends UpdateCompanion<ExerciseMediaData> {
  final Value<String> id;
  final Value<String> exerciseId;
  final Value<String> mediaType;
  final Value<String> assetPath;
  final Value<String> caption;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const ExerciseMediaCompanion({
    this.id = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.assetPath = const Value.absent(),
    this.caption = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExerciseMediaCompanion.insert({
    required String id,
    required String exerciseId,
    required String mediaType,
    required String assetPath,
    this.caption = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       exerciseId = Value(exerciseId),
       mediaType = Value(mediaType),
       assetPath = Value(assetPath);
  static Insertable<ExerciseMediaData> custom({
    Expression<String>? id,
    Expression<String>? exerciseId,
    Expression<String>? mediaType,
    Expression<String>? assetPath,
    Expression<String>? caption,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (mediaType != null) 'media_type': mediaType,
      if (assetPath != null) 'asset_path': assetPath,
      if (caption != null) 'caption': caption,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExerciseMediaCompanion copyWith({
    Value<String>? id,
    Value<String>? exerciseId,
    Value<String>? mediaType,
    Value<String>? assetPath,
    Value<String>? caption,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return ExerciseMediaCompanion(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      mediaType: mediaType ?? this.mediaType,
      assetPath: assetPath ?? this.assetPath,
      caption: caption ?? this.caption,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
    }
    if (assetPath.present) {
      map['asset_path'] = Variable<String>(assetPath.value);
    }
    if (caption.present) {
      map['caption'] = Variable<String>(caption.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseMediaCompanion(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('mediaType: $mediaType, ')
          ..write('assetPath: $assetPath, ')
          ..write('caption: $caption, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExerciseNotesTable extends ExerciseNotes
    with TableInfo<$ExerciseNotesTable, ExerciseNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExerciseNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta(
    'isPinned',
  );
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    exerciseId,
    note,
    isPinned,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercise_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExerciseNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('is_pinned')) {
      context.handle(
        _isPinnedMeta,
        isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExerciseNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExerciseNote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      isPinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $ExerciseNotesTable createAlias(String alias) {
    return $ExerciseNotesTable(attachedDatabase, alias);
  }
}

class ExerciseNote extends DataClass implements Insertable<ExerciseNote> {
  final String id;
  final String exerciseId;
  final String note;
  final bool isPinned;
  final int createdAtMs;
  final int updatedAtMs;
  const ExerciseNote({
    required this.id,
    required this.exerciseId,
    required this.note,
    required this.isPinned,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['note'] = Variable<String>(note);
    map['is_pinned'] = Variable<bool>(isPinned);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  ExerciseNotesCompanion toCompanion(bool nullToAbsent) {
    return ExerciseNotesCompanion(
      id: Value(id),
      exerciseId: Value(exerciseId),
      note: Value(note),
      isPinned: Value(isPinned),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory ExerciseNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExerciseNote(
      id: serializer.fromJson<String>(json['id']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      note: serializer.fromJson<String>(json['note']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'note': serializer.toJson<String>(note),
      'isPinned': serializer.toJson<bool>(isPinned),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  ExerciseNote copyWith({
    String? id,
    String? exerciseId,
    String? note,
    bool? isPinned,
    int? createdAtMs,
    int? updatedAtMs,
  }) => ExerciseNote(
    id: id ?? this.id,
    exerciseId: exerciseId ?? this.exerciseId,
    note: note ?? this.note,
    isPinned: isPinned ?? this.isPinned,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  ExerciseNote copyWithCompanion(ExerciseNotesCompanion data) {
    return ExerciseNote(
      id: data.id.present ? data.id.value : this.id,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      note: data.note.present ? data.note.value : this.note,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseNote(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('note: $note, ')
          ..write('isPinned: $isPinned, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, exerciseId, note, isPinned, createdAtMs, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExerciseNote &&
          other.id == this.id &&
          other.exerciseId == this.exerciseId &&
          other.note == this.note &&
          other.isPinned == this.isPinned &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class ExerciseNotesCompanion extends UpdateCompanion<ExerciseNote> {
  final Value<String> id;
  final Value<String> exerciseId;
  final Value<String> note;
  final Value<bool> isPinned;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const ExerciseNotesCompanion({
    this.id = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.note = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExerciseNotesCompanion.insert({
    required String id,
    required String exerciseId,
    required String note,
    this.isPinned = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       exerciseId = Value(exerciseId),
       note = Value(note),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<ExerciseNote> custom({
    Expression<String>? id,
    Expression<String>? exerciseId,
    Expression<String>? note,
    Expression<bool>? isPinned,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (note != null) 'note': note,
      if (isPinned != null) 'is_pinned': isPinned,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExerciseNotesCompanion copyWith({
    Value<String>? id,
    Value<String>? exerciseId,
    Value<String>? note,
    Value<bool>? isPinned,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return ExerciseNotesCompanion(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      note: note ?? this.note,
      isPinned: isPinned ?? this.isPinned,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExerciseNotesCompanion(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('note: $note, ')
          ..write('isPinned: $isPinned, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutineFoldersTable extends RoutineFolders
    with TableInfo<$RoutineFoldersTable, RoutineFolder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineFoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    sortOrder,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineFolder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineFolder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineFolder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $RoutineFoldersTable createAlias(String alias) {
    return $RoutineFoldersTable(attachedDatabase, alias);
  }
}

class RoutineFolder extends DataClass implements Insertable<RoutineFolder> {
  final String id;
  final String name;
  final int sortOrder;
  final int createdAtMs;
  final int updatedAtMs;
  const RoutineFolder({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  RoutineFoldersCompanion toCompanion(bool nullToAbsent) {
    return RoutineFoldersCompanion(
      id: Value(id),
      name: Value(name),
      sortOrder: Value(sortOrder),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory RoutineFolder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineFolder(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  RoutineFolder copyWith({
    String? id,
    String? name,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) => RoutineFolder(
    id: id ?? this.id,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  RoutineFolder copyWithCompanion(RoutineFoldersCompanion data) {
    return RoutineFolder(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineFolder(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, sortOrder, createdAtMs, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineFolder &&
          other.id == this.id &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class RoutineFoldersCompanion extends UpdateCompanion<RoutineFolder> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> sortOrder;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const RoutineFoldersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutineFoldersCompanion.insert({
    required String id,
    required String name,
    required int sortOrder,
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sortOrder = Value(sortOrder),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<RoutineFolder> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? sortOrder,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutineFoldersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? sortOrder,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return RoutineFoldersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineFoldersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutinesTable extends Routines with TableInfo<$RoutinesTable, Routine> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES routine_folders (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    name,
    notes,
    sortOrder,
    isArchived,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routines';
  @override
  VerificationContext validateIntegrity(
    Insertable<Routine> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Routine map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Routine(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $RoutinesTable createAlias(String alias) {
    return $RoutinesTable(attachedDatabase, alias);
  }
}

class Routine extends DataClass implements Insertable<Routine> {
  final String id;
  final String? folderId;
  final String name;
  final String notes;
  final int sortOrder;
  final bool isArchived;
  final int createdAtMs;
  final int updatedAtMs;
  const Routine({
    required this.id,
    this.folderId,
    required this.name,
    required this.notes,
    required this.sortOrder,
    required this.isArchived,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || folderId != null) {
      map['folder_id'] = Variable<String>(folderId);
    }
    map['name'] = Variable<String>(name);
    map['notes'] = Variable<String>(notes);
    map['sort_order'] = Variable<int>(sortOrder);
    map['is_archived'] = Variable<bool>(isArchived);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  RoutinesCompanion toCompanion(bool nullToAbsent) {
    return RoutinesCompanion(
      id: Value(id),
      folderId: folderId == null && nullToAbsent
          ? const Value.absent()
          : Value(folderId),
      name: Value(name),
      notes: Value(notes),
      sortOrder: Value(sortOrder),
      isArchived: Value(isArchived),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory Routine.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Routine(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String?>(json['folderId']),
      name: serializer.fromJson<String>(json['name']),
      notes: serializer.fromJson<String>(json['notes']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String?>(folderId),
      'name': serializer.toJson<String>(name),
      'notes': serializer.toJson<String>(notes),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'isArchived': serializer.toJson<bool>(isArchived),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  Routine copyWith({
    String? id,
    Value<String?> folderId = const Value.absent(),
    String? name,
    String? notes,
    int? sortOrder,
    bool? isArchived,
    int? createdAtMs,
    int? updatedAtMs,
  }) => Routine(
    id: id ?? this.id,
    folderId: folderId.present ? folderId.value : this.folderId,
    name: name ?? this.name,
    notes: notes ?? this.notes,
    sortOrder: sortOrder ?? this.sortOrder,
    isArchived: isArchived ?? this.isArchived,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  Routine copyWithCompanion(RoutinesCompanion data) {
    return Routine(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      name: data.name.present ? data.name.value : this.name,
      notes: data.notes.present ? data.notes.value : this.notes,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Routine(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('notes: $notes, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    folderId,
    name,
    notes,
    sortOrder,
    isArchived,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Routine &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.name == this.name &&
          other.notes == this.notes &&
          other.sortOrder == this.sortOrder &&
          other.isArchived == this.isArchived &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class RoutinesCompanion extends UpdateCompanion<Routine> {
  final Value<String> id;
  final Value<String?> folderId;
  final Value<String> name;
  final Value<String> notes;
  final Value<int> sortOrder;
  final Value<bool> isArchived;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const RoutinesCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.name = const Value.absent(),
    this.notes = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutinesCompanion.insert({
    required String id,
    this.folderId = const Value.absent(),
    required String name,
    this.notes = const Value.absent(),
    required int sortOrder,
    this.isArchived = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sortOrder = Value(sortOrder),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<Routine> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? name,
    Expression<String>? notes,
    Expression<int>? sortOrder,
    Expression<bool>? isArchived,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (name != null) 'name': name,
      if (notes != null) 'notes': notes,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isArchived != null) 'is_archived': isArchived,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutinesCompanion copyWith({
    Value<String>? id,
    Value<String?>? folderId,
    Value<String>? name,
    Value<String>? notes,
    Value<int>? sortOrder,
    Value<bool>? isArchived,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return RoutinesCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      name: name ?? this.name,
      notes: notes ?? this.notes,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutinesCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('notes: $notes, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isArchived: $isArchived, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutineExercisesTable extends RoutineExercises
    with TableInfo<$RoutineExercisesTable, RoutineExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<String> routineId = GeneratedColumn<String>(
    'routine_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES routines (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _supersetGroupIdMeta = const VerificationMeta(
    'supersetGroupId',
  );
  @override
  late final GeneratedColumn<String> supersetGroupId = GeneratedColumn<String>(
    'superset_group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supersetOrderMeta = const VerificationMeta(
    'supersetOrder',
  );
  @override
  late final GeneratedColumn<int> supersetOrder = GeneratedColumn<int>(
    'superset_order',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(90),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _targetIncrementGramsMeta =
      const VerificationMeta('targetIncrementGrams');
  @override
  late final GeneratedColumn<int> targetIncrementGrams = GeneratedColumn<int>(
    'target_increment_grams',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routineId,
    exerciseId,
    sortOrder,
    supersetGroupId,
    supersetOrder,
    restSeconds,
    notes,
    targetIncrementGrams,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineExercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routineIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('superset_group_id')) {
      context.handle(
        _supersetGroupIdMeta,
        supersetGroupId.isAcceptableOrUnknown(
          data['superset_group_id']!,
          _supersetGroupIdMeta,
        ),
      );
    }
    if (data.containsKey('superset_order')) {
      context.handle(
        _supersetOrderMeta,
        supersetOrder.isAcceptableOrUnknown(
          data['superset_order']!,
          _supersetOrderMeta,
        ),
      );
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('target_increment_grams')) {
      context.handle(
        _targetIncrementGramsMeta,
        targetIncrementGrams.isAcceptableOrUnknown(
          data['target_increment_grams']!,
          _targetIncrementGramsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineExercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routine_id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      supersetGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}superset_group_id'],
      ),
      supersetOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}superset_order'],
      ),
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      targetIncrementGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_increment_grams'],
      ),
    );
  }

  @override
  $RoutineExercisesTable createAlias(String alias) {
    return $RoutineExercisesTable(attachedDatabase, alias);
  }
}

class RoutineExercise extends DataClass implements Insertable<RoutineExercise> {
  final String id;
  final String routineId;
  final String exerciseId;
  final int sortOrder;
  final String? supersetGroupId;
  final int? supersetOrder;
  final int restSeconds;
  final String notes;
  final int? targetIncrementGrams;
  const RoutineExercise({
    required this.id,
    required this.routineId,
    required this.exerciseId,
    required this.sortOrder,
    this.supersetGroupId,
    this.supersetOrder,
    required this.restSeconds,
    required this.notes,
    this.targetIncrementGrams,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['routine_id'] = Variable<String>(routineId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || supersetGroupId != null) {
      map['superset_group_id'] = Variable<String>(supersetGroupId);
    }
    if (!nullToAbsent || supersetOrder != null) {
      map['superset_order'] = Variable<int>(supersetOrder);
    }
    map['rest_seconds'] = Variable<int>(restSeconds);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || targetIncrementGrams != null) {
      map['target_increment_grams'] = Variable<int>(targetIncrementGrams);
    }
    return map;
  }

  RoutineExercisesCompanion toCompanion(bool nullToAbsent) {
    return RoutineExercisesCompanion(
      id: Value(id),
      routineId: Value(routineId),
      exerciseId: Value(exerciseId),
      sortOrder: Value(sortOrder),
      supersetGroupId: supersetGroupId == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetGroupId),
      supersetOrder: supersetOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetOrder),
      restSeconds: Value(restSeconds),
      notes: Value(notes),
      targetIncrementGrams: targetIncrementGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(targetIncrementGrams),
    );
  }

  factory RoutineExercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineExercise(
      id: serializer.fromJson<String>(json['id']),
      routineId: serializer.fromJson<String>(json['routineId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      supersetGroupId: serializer.fromJson<String?>(json['supersetGroupId']),
      supersetOrder: serializer.fromJson<int?>(json['supersetOrder']),
      restSeconds: serializer.fromJson<int>(json['restSeconds']),
      notes: serializer.fromJson<String>(json['notes']),
      targetIncrementGrams: serializer.fromJson<int?>(
        json['targetIncrementGrams'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routineId': serializer.toJson<String>(routineId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'supersetGroupId': serializer.toJson<String?>(supersetGroupId),
      'supersetOrder': serializer.toJson<int?>(supersetOrder),
      'restSeconds': serializer.toJson<int>(restSeconds),
      'notes': serializer.toJson<String>(notes),
      'targetIncrementGrams': serializer.toJson<int?>(targetIncrementGrams),
    };
  }

  RoutineExercise copyWith({
    String? id,
    String? routineId,
    String? exerciseId,
    int? sortOrder,
    Value<String?> supersetGroupId = const Value.absent(),
    Value<int?> supersetOrder = const Value.absent(),
    int? restSeconds,
    String? notes,
    Value<int?> targetIncrementGrams = const Value.absent(),
  }) => RoutineExercise(
    id: id ?? this.id,
    routineId: routineId ?? this.routineId,
    exerciseId: exerciseId ?? this.exerciseId,
    sortOrder: sortOrder ?? this.sortOrder,
    supersetGroupId: supersetGroupId.present
        ? supersetGroupId.value
        : this.supersetGroupId,
    supersetOrder: supersetOrder.present
        ? supersetOrder.value
        : this.supersetOrder,
    restSeconds: restSeconds ?? this.restSeconds,
    notes: notes ?? this.notes,
    targetIncrementGrams: targetIncrementGrams.present
        ? targetIncrementGrams.value
        : this.targetIncrementGrams,
  );
  RoutineExercise copyWithCompanion(RoutineExercisesCompanion data) {
    return RoutineExercise(
      id: data.id.present ? data.id.value : this.id,
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      supersetGroupId: data.supersetGroupId.present
          ? data.supersetGroupId.value
          : this.supersetGroupId,
      supersetOrder: data.supersetOrder.present
          ? data.supersetOrder.value
          : this.supersetOrder,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
      notes: data.notes.present ? data.notes.value : this.notes,
      targetIncrementGrams: data.targetIncrementGrams.present
          ? data.targetIncrementGrams.value
          : this.targetIncrementGrams,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineExercise(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('supersetGroupId: $supersetGroupId, ')
          ..write('supersetOrder: $supersetOrder, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('notes: $notes, ')
          ..write('targetIncrementGrams: $targetIncrementGrams')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routineId,
    exerciseId,
    sortOrder,
    supersetGroupId,
    supersetOrder,
    restSeconds,
    notes,
    targetIncrementGrams,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineExercise &&
          other.id == this.id &&
          other.routineId == this.routineId &&
          other.exerciseId == this.exerciseId &&
          other.sortOrder == this.sortOrder &&
          other.supersetGroupId == this.supersetGroupId &&
          other.supersetOrder == this.supersetOrder &&
          other.restSeconds == this.restSeconds &&
          other.notes == this.notes &&
          other.targetIncrementGrams == this.targetIncrementGrams);
}

class RoutineExercisesCompanion extends UpdateCompanion<RoutineExercise> {
  final Value<String> id;
  final Value<String> routineId;
  final Value<String> exerciseId;
  final Value<int> sortOrder;
  final Value<String?> supersetGroupId;
  final Value<int?> supersetOrder;
  final Value<int> restSeconds;
  final Value<String> notes;
  final Value<int?> targetIncrementGrams;
  final Value<int> rowid;
  const RoutineExercisesCompanion({
    this.id = const Value.absent(),
    this.routineId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.supersetGroupId = const Value.absent(),
    this.supersetOrder = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.notes = const Value.absent(),
    this.targetIncrementGrams = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutineExercisesCompanion.insert({
    required String id,
    required String routineId,
    required String exerciseId,
    required int sortOrder,
    this.supersetGroupId = const Value.absent(),
    this.supersetOrder = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.notes = const Value.absent(),
    this.targetIncrementGrams = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       routineId = Value(routineId),
       exerciseId = Value(exerciseId),
       sortOrder = Value(sortOrder);
  static Insertable<RoutineExercise> custom({
    Expression<String>? id,
    Expression<String>? routineId,
    Expression<String>? exerciseId,
    Expression<int>? sortOrder,
    Expression<String>? supersetGroupId,
    Expression<int>? supersetOrder,
    Expression<int>? restSeconds,
    Expression<String>? notes,
    Expression<int>? targetIncrementGrams,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineId != null) 'routine_id': routineId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (supersetGroupId != null) 'superset_group_id': supersetGroupId,
      if (supersetOrder != null) 'superset_order': supersetOrder,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (notes != null) 'notes': notes,
      if (targetIncrementGrams != null)
        'target_increment_grams': targetIncrementGrams,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutineExercisesCompanion copyWith({
    Value<String>? id,
    Value<String>? routineId,
    Value<String>? exerciseId,
    Value<int>? sortOrder,
    Value<String?>? supersetGroupId,
    Value<int?>? supersetOrder,
    Value<int>? restSeconds,
    Value<String>? notes,
    Value<int?>? targetIncrementGrams,
    Value<int>? rowid,
  }) {
    return RoutineExercisesCompanion(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      exerciseId: exerciseId ?? this.exerciseId,
      sortOrder: sortOrder ?? this.sortOrder,
      supersetGroupId: supersetGroupId ?? this.supersetGroupId,
      supersetOrder: supersetOrder ?? this.supersetOrder,
      restSeconds: restSeconds ?? this.restSeconds,
      notes: notes ?? this.notes,
      targetIncrementGrams: targetIncrementGrams ?? this.targetIncrementGrams,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routineId.present) {
      map['routine_id'] = Variable<String>(routineId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (supersetGroupId.present) {
      map['superset_group_id'] = Variable<String>(supersetGroupId.value);
    }
    if (supersetOrder.present) {
      map['superset_order'] = Variable<int>(supersetOrder.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (targetIncrementGrams.present) {
      map['target_increment_grams'] = Variable<int>(targetIncrementGrams.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineExercisesCompanion(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('supersetGroupId: $supersetGroupId, ')
          ..write('supersetOrder: $supersetOrder, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('notes: $notes, ')
          ..write('targetIncrementGrams: $targetIncrementGrams, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutineSetsTable extends RoutineSets
    with TableInfo<$RoutineSetsTable, RoutineSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routineExerciseIdMeta = const VerificationMeta(
    'routineExerciseId',
  );
  @override
  late final GeneratedColumn<String> routineExerciseId =
      GeneratedColumn<String>(
        'routine_exercise_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES routine_exercises (id) ON DELETE CASCADE',
        ),
      );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _setTypeMeta = const VerificationMeta(
    'setType',
  );
  @override
  late final GeneratedColumn<String> setType = GeneratedColumn<String>(
    'set_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('normal'),
  );
  static const VerificationMeta _targetWeightGramsMeta = const VerificationMeta(
    'targetWeightGrams',
  );
  @override
  late final GeneratedColumn<int> targetWeightGrams = GeneratedColumn<int>(
    'target_weight_grams',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetRepsMeta = const VerificationMeta(
    'targetReps',
  );
  @override
  late final GeneratedColumn<int> targetReps = GeneratedColumn<int>(
    'target_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minRepsMeta = const VerificationMeta(
    'minReps',
  );
  @override
  late final GeneratedColumn<int> minReps = GeneratedColumn<int>(
    'min_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxRepsMeta = const VerificationMeta(
    'maxReps',
  );
  @override
  late final GeneratedColumn<int> maxReps = GeneratedColumn<int>(
    'max_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetDurationSecondsMeta =
      const VerificationMeta('targetDurationSeconds');
  @override
  late final GeneratedColumn<int> targetDurationSeconds = GeneratedColumn<int>(
    'target_duration_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetDistanceMmMeta = const VerificationMeta(
    'targetDistanceMm',
  );
  @override
  late final GeneratedColumn<int> targetDistanceMm = GeneratedColumn<int>(
    'target_distance_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routineExerciseId,
    sortOrder,
    setType,
    targetWeightGrams,
    targetReps,
    minReps,
    maxReps,
    targetDurationSeconds,
    targetDistanceMm,
    restSeconds,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('routine_exercise_id')) {
      context.handle(
        _routineExerciseIdMeta,
        routineExerciseId.isAcceptableOrUnknown(
          data['routine_exercise_id']!,
          _routineExerciseIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_routineExerciseIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('set_type')) {
      context.handle(
        _setTypeMeta,
        setType.isAcceptableOrUnknown(data['set_type']!, _setTypeMeta),
      );
    }
    if (data.containsKey('target_weight_grams')) {
      context.handle(
        _targetWeightGramsMeta,
        targetWeightGrams.isAcceptableOrUnknown(
          data['target_weight_grams']!,
          _targetWeightGramsMeta,
        ),
      );
    }
    if (data.containsKey('target_reps')) {
      context.handle(
        _targetRepsMeta,
        targetReps.isAcceptableOrUnknown(data['target_reps']!, _targetRepsMeta),
      );
    }
    if (data.containsKey('min_reps')) {
      context.handle(
        _minRepsMeta,
        minReps.isAcceptableOrUnknown(data['min_reps']!, _minRepsMeta),
      );
    }
    if (data.containsKey('max_reps')) {
      context.handle(
        _maxRepsMeta,
        maxReps.isAcceptableOrUnknown(data['max_reps']!, _maxRepsMeta),
      );
    }
    if (data.containsKey('target_duration_seconds')) {
      context.handle(
        _targetDurationSecondsMeta,
        targetDurationSeconds.isAcceptableOrUnknown(
          data['target_duration_seconds']!,
          _targetDurationSecondsMeta,
        ),
      );
    }
    if (data.containsKey('target_distance_mm')) {
      context.handle(
        _targetDistanceMmMeta,
        targetDistanceMm.isAcceptableOrUnknown(
          data['target_distance_mm']!,
          _targetDistanceMmMeta,
        ),
      );
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineSet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routineExerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routine_exercise_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      setType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_type'],
      )!,
      targetWeightGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_weight_grams'],
      ),
      targetReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_reps'],
      ),
      minReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}min_reps'],
      ),
      maxReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}max_reps'],
      ),
      targetDurationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_duration_seconds'],
      ),
      targetDistanceMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_distance_mm'],
      ),
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      ),
    );
  }

  @override
  $RoutineSetsTable createAlias(String alias) {
    return $RoutineSetsTable(attachedDatabase, alias);
  }
}

class RoutineSet extends DataClass implements Insertable<RoutineSet> {
  final String id;
  final String routineExerciseId;
  final int sortOrder;
  final String setType;
  final int? targetWeightGrams;
  final int? targetReps;
  final int? minReps;
  final int? maxReps;
  final int? targetDurationSeconds;
  final int? targetDistanceMm;
  final int? restSeconds;
  const RoutineSet({
    required this.id,
    required this.routineExerciseId,
    required this.sortOrder,
    required this.setType,
    this.targetWeightGrams,
    this.targetReps,
    this.minReps,
    this.maxReps,
    this.targetDurationSeconds,
    this.targetDistanceMm,
    this.restSeconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['routine_exercise_id'] = Variable<String>(routineExerciseId);
    map['sort_order'] = Variable<int>(sortOrder);
    map['set_type'] = Variable<String>(setType);
    if (!nullToAbsent || targetWeightGrams != null) {
      map['target_weight_grams'] = Variable<int>(targetWeightGrams);
    }
    if (!nullToAbsent || targetReps != null) {
      map['target_reps'] = Variable<int>(targetReps);
    }
    if (!nullToAbsent || minReps != null) {
      map['min_reps'] = Variable<int>(minReps);
    }
    if (!nullToAbsent || maxReps != null) {
      map['max_reps'] = Variable<int>(maxReps);
    }
    if (!nullToAbsent || targetDurationSeconds != null) {
      map['target_duration_seconds'] = Variable<int>(targetDurationSeconds);
    }
    if (!nullToAbsent || targetDistanceMm != null) {
      map['target_distance_mm'] = Variable<int>(targetDistanceMm);
    }
    if (!nullToAbsent || restSeconds != null) {
      map['rest_seconds'] = Variable<int>(restSeconds);
    }
    return map;
  }

  RoutineSetsCompanion toCompanion(bool nullToAbsent) {
    return RoutineSetsCompanion(
      id: Value(id),
      routineExerciseId: Value(routineExerciseId),
      sortOrder: Value(sortOrder),
      setType: Value(setType),
      targetWeightGrams: targetWeightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(targetWeightGrams),
      targetReps: targetReps == null && nullToAbsent
          ? const Value.absent()
          : Value(targetReps),
      minReps: minReps == null && nullToAbsent
          ? const Value.absent()
          : Value(minReps),
      maxReps: maxReps == null && nullToAbsent
          ? const Value.absent()
          : Value(maxReps),
      targetDurationSeconds: targetDurationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(targetDurationSeconds),
      targetDistanceMm: targetDistanceMm == null && nullToAbsent
          ? const Value.absent()
          : Value(targetDistanceMm),
      restSeconds: restSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(restSeconds),
    );
  }

  factory RoutineSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineSet(
      id: serializer.fromJson<String>(json['id']),
      routineExerciseId: serializer.fromJson<String>(json['routineExerciseId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      setType: serializer.fromJson<String>(json['setType']),
      targetWeightGrams: serializer.fromJson<int?>(json['targetWeightGrams']),
      targetReps: serializer.fromJson<int?>(json['targetReps']),
      minReps: serializer.fromJson<int?>(json['minReps']),
      maxReps: serializer.fromJson<int?>(json['maxReps']),
      targetDurationSeconds: serializer.fromJson<int?>(
        json['targetDurationSeconds'],
      ),
      targetDistanceMm: serializer.fromJson<int?>(json['targetDistanceMm']),
      restSeconds: serializer.fromJson<int?>(json['restSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routineExerciseId': serializer.toJson<String>(routineExerciseId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'setType': serializer.toJson<String>(setType),
      'targetWeightGrams': serializer.toJson<int?>(targetWeightGrams),
      'targetReps': serializer.toJson<int?>(targetReps),
      'minReps': serializer.toJson<int?>(minReps),
      'maxReps': serializer.toJson<int?>(maxReps),
      'targetDurationSeconds': serializer.toJson<int?>(targetDurationSeconds),
      'targetDistanceMm': serializer.toJson<int?>(targetDistanceMm),
      'restSeconds': serializer.toJson<int?>(restSeconds),
    };
  }

  RoutineSet copyWith({
    String? id,
    String? routineExerciseId,
    int? sortOrder,
    String? setType,
    Value<int?> targetWeightGrams = const Value.absent(),
    Value<int?> targetReps = const Value.absent(),
    Value<int?> minReps = const Value.absent(),
    Value<int?> maxReps = const Value.absent(),
    Value<int?> targetDurationSeconds = const Value.absent(),
    Value<int?> targetDistanceMm = const Value.absent(),
    Value<int?> restSeconds = const Value.absent(),
  }) => RoutineSet(
    id: id ?? this.id,
    routineExerciseId: routineExerciseId ?? this.routineExerciseId,
    sortOrder: sortOrder ?? this.sortOrder,
    setType: setType ?? this.setType,
    targetWeightGrams: targetWeightGrams.present
        ? targetWeightGrams.value
        : this.targetWeightGrams,
    targetReps: targetReps.present ? targetReps.value : this.targetReps,
    minReps: minReps.present ? minReps.value : this.minReps,
    maxReps: maxReps.present ? maxReps.value : this.maxReps,
    targetDurationSeconds: targetDurationSeconds.present
        ? targetDurationSeconds.value
        : this.targetDurationSeconds,
    targetDistanceMm: targetDistanceMm.present
        ? targetDistanceMm.value
        : this.targetDistanceMm,
    restSeconds: restSeconds.present ? restSeconds.value : this.restSeconds,
  );
  RoutineSet copyWithCompanion(RoutineSetsCompanion data) {
    return RoutineSet(
      id: data.id.present ? data.id.value : this.id,
      routineExerciseId: data.routineExerciseId.present
          ? data.routineExerciseId.value
          : this.routineExerciseId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      setType: data.setType.present ? data.setType.value : this.setType,
      targetWeightGrams: data.targetWeightGrams.present
          ? data.targetWeightGrams.value
          : this.targetWeightGrams,
      targetReps: data.targetReps.present
          ? data.targetReps.value
          : this.targetReps,
      minReps: data.minReps.present ? data.minReps.value : this.minReps,
      maxReps: data.maxReps.present ? data.maxReps.value : this.maxReps,
      targetDurationSeconds: data.targetDurationSeconds.present
          ? data.targetDurationSeconds.value
          : this.targetDurationSeconds,
      targetDistanceMm: data.targetDistanceMm.present
          ? data.targetDistanceMm.value
          : this.targetDistanceMm,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineSet(')
          ..write('id: $id, ')
          ..write('routineExerciseId: $routineExerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('setType: $setType, ')
          ..write('targetWeightGrams: $targetWeightGrams, ')
          ..write('targetReps: $targetReps, ')
          ..write('minReps: $minReps, ')
          ..write('maxReps: $maxReps, ')
          ..write('targetDurationSeconds: $targetDurationSeconds, ')
          ..write('targetDistanceMm: $targetDistanceMm, ')
          ..write('restSeconds: $restSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routineExerciseId,
    sortOrder,
    setType,
    targetWeightGrams,
    targetReps,
    minReps,
    maxReps,
    targetDurationSeconds,
    targetDistanceMm,
    restSeconds,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineSet &&
          other.id == this.id &&
          other.routineExerciseId == this.routineExerciseId &&
          other.sortOrder == this.sortOrder &&
          other.setType == this.setType &&
          other.targetWeightGrams == this.targetWeightGrams &&
          other.targetReps == this.targetReps &&
          other.minReps == this.minReps &&
          other.maxReps == this.maxReps &&
          other.targetDurationSeconds == this.targetDurationSeconds &&
          other.targetDistanceMm == this.targetDistanceMm &&
          other.restSeconds == this.restSeconds);
}

class RoutineSetsCompanion extends UpdateCompanion<RoutineSet> {
  final Value<String> id;
  final Value<String> routineExerciseId;
  final Value<int> sortOrder;
  final Value<String> setType;
  final Value<int?> targetWeightGrams;
  final Value<int?> targetReps;
  final Value<int?> minReps;
  final Value<int?> maxReps;
  final Value<int?> targetDurationSeconds;
  final Value<int?> targetDistanceMm;
  final Value<int?> restSeconds;
  final Value<int> rowid;
  const RoutineSetsCompanion({
    this.id = const Value.absent(),
    this.routineExerciseId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.setType = const Value.absent(),
    this.targetWeightGrams = const Value.absent(),
    this.targetReps = const Value.absent(),
    this.minReps = const Value.absent(),
    this.maxReps = const Value.absent(),
    this.targetDurationSeconds = const Value.absent(),
    this.targetDistanceMm = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RoutineSetsCompanion.insert({
    required String id,
    required String routineExerciseId,
    required int sortOrder,
    this.setType = const Value.absent(),
    this.targetWeightGrams = const Value.absent(),
    this.targetReps = const Value.absent(),
    this.minReps = const Value.absent(),
    this.maxReps = const Value.absent(),
    this.targetDurationSeconds = const Value.absent(),
    this.targetDistanceMm = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       routineExerciseId = Value(routineExerciseId),
       sortOrder = Value(sortOrder);
  static Insertable<RoutineSet> custom({
    Expression<String>? id,
    Expression<String>? routineExerciseId,
    Expression<int>? sortOrder,
    Expression<String>? setType,
    Expression<int>? targetWeightGrams,
    Expression<int>? targetReps,
    Expression<int>? minReps,
    Expression<int>? maxReps,
    Expression<int>? targetDurationSeconds,
    Expression<int>? targetDistanceMm,
    Expression<int>? restSeconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineExerciseId != null) 'routine_exercise_id': routineExerciseId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (setType != null) 'set_type': setType,
      if (targetWeightGrams != null) 'target_weight_grams': targetWeightGrams,
      if (targetReps != null) 'target_reps': targetReps,
      if (minReps != null) 'min_reps': minReps,
      if (maxReps != null) 'max_reps': maxReps,
      if (targetDurationSeconds != null)
        'target_duration_seconds': targetDurationSeconds,
      if (targetDistanceMm != null) 'target_distance_mm': targetDistanceMm,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RoutineSetsCompanion copyWith({
    Value<String>? id,
    Value<String>? routineExerciseId,
    Value<int>? sortOrder,
    Value<String>? setType,
    Value<int?>? targetWeightGrams,
    Value<int?>? targetReps,
    Value<int?>? minReps,
    Value<int?>? maxReps,
    Value<int?>? targetDurationSeconds,
    Value<int?>? targetDistanceMm,
    Value<int?>? restSeconds,
    Value<int>? rowid,
  }) {
    return RoutineSetsCompanion(
      id: id ?? this.id,
      routineExerciseId: routineExerciseId ?? this.routineExerciseId,
      sortOrder: sortOrder ?? this.sortOrder,
      setType: setType ?? this.setType,
      targetWeightGrams: targetWeightGrams ?? this.targetWeightGrams,
      targetReps: targetReps ?? this.targetReps,
      minReps: minReps ?? this.minReps,
      maxReps: maxReps ?? this.maxReps,
      targetDurationSeconds:
          targetDurationSeconds ?? this.targetDurationSeconds,
      targetDistanceMm: targetDistanceMm ?? this.targetDistanceMm,
      restSeconds: restSeconds ?? this.restSeconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routineExerciseId.present) {
      map['routine_exercise_id'] = Variable<String>(routineExerciseId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (setType.present) {
      map['set_type'] = Variable<String>(setType.value);
    }
    if (targetWeightGrams.present) {
      map['target_weight_grams'] = Variable<int>(targetWeightGrams.value);
    }
    if (targetReps.present) {
      map['target_reps'] = Variable<int>(targetReps.value);
    }
    if (minReps.present) {
      map['min_reps'] = Variable<int>(minReps.value);
    }
    if (maxReps.present) {
      map['max_reps'] = Variable<int>(maxReps.value);
    }
    if (targetDurationSeconds.present) {
      map['target_duration_seconds'] = Variable<int>(
        targetDurationSeconds.value,
      );
    }
    if (targetDistanceMm.present) {
      map['target_distance_mm'] = Variable<int>(targetDistanceMm.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineSetsCompanion(')
          ..write('id: $id, ')
          ..write('routineExerciseId: $routineExerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('setType: $setType, ')
          ..write('targetWeightGrams: $targetWeightGrams, ')
          ..write('targetReps: $targetReps, ')
          ..write('minReps: $minReps, ')
          ..write('maxReps: $maxReps, ')
          ..write('targetDurationSeconds: $targetDurationSeconds, ')
          ..write('targetDistanceMm: $targetDistanceMm, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutsTable extends Workouts with TableInfo<$WorkoutsTable, Workout> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<String> routineId = GeneratedColumn<String>(
    'routine_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES routines (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMsMeta = const VerificationMeta(
    'startedAtMs',
  );
  @override
  late final GeneratedColumn<int> startedAtMs = GeneratedColumn<int>(
    'started_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMsMeta = const VerificationMeta(
    'endedAtMs',
  );
  @override
  late final GeneratedColumn<int> endedAtMs = GeneratedColumn<int>(
    'ended_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausedAtMsMeta = const VerificationMeta(
    'pausedAtMs',
  );
  @override
  late final GeneratedColumn<int> pausedAtMs = GeneratedColumn<int>(
    'paused_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accumulatedPausedMsMeta =
      const VerificationMeta('accumulatedPausedMs');
  @override
  late final GeneratedColumn<int> accumulatedPausedMs = GeneratedColumn<int>(
    'accumulated_paused_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('in_progress'),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _activeTimerStartedAtMsMeta =
      const VerificationMeta('activeTimerStartedAtMs');
  @override
  late final GeneratedColumn<int> activeTimerStartedAtMs = GeneratedColumn<int>(
    'active_timer_started_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeTimerDurationSecondsMeta =
      const VerificationMeta('activeTimerDurationSeconds');
  @override
  late final GeneratedColumn<int> activeTimerDurationSeconds =
      GeneratedColumn<int>(
        'active_timer_duration_seconds',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _activeTimerRemainingSecondsMeta =
      const VerificationMeta('activeTimerRemainingSeconds');
  @override
  late final GeneratedColumn<int> activeTimerRemainingSeconds =
      GeneratedColumn<int>(
        'active_timer_remaining_seconds',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _activeTimerPausedMeta = const VerificationMeta(
    'activeTimerPaused',
  );
  @override
  late final GeneratedColumn<bool> activeTimerPaused = GeneratedColumn<bool>(
    'active_timer_paused',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active_timer_paused" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _activeTimerExerciseIdMeta =
      const VerificationMeta('activeTimerExerciseId');
  @override
  late final GeneratedColumn<String> activeTimerExerciseId =
      GeneratedColumn<String>(
        'active_timer_exercise_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routineId,
    name,
    startedAtMs,
    endedAtMs,
    pausedAtMs,
    accumulatedPausedMs,
    durationSeconds,
    status,
    notes,
    activeTimerStartedAtMs,
    activeTimerDurationSeconds,
    activeTimerRemainingSeconds,
    activeTimerPaused,
    activeTimerExerciseId,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workouts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Workout> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('started_at_ms')) {
      context.handle(
        _startedAtMsMeta,
        startedAtMs.isAcceptableOrUnknown(
          data['started_at_ms']!,
          _startedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_startedAtMsMeta);
    }
    if (data.containsKey('ended_at_ms')) {
      context.handle(
        _endedAtMsMeta,
        endedAtMs.isAcceptableOrUnknown(data['ended_at_ms']!, _endedAtMsMeta),
      );
    }
    if (data.containsKey('paused_at_ms')) {
      context.handle(
        _pausedAtMsMeta,
        pausedAtMs.isAcceptableOrUnknown(
          data['paused_at_ms']!,
          _pausedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('accumulated_paused_ms')) {
      context.handle(
        _accumulatedPausedMsMeta,
        accumulatedPausedMs.isAcceptableOrUnknown(
          data['accumulated_paused_ms']!,
          _accumulatedPausedMsMeta,
        ),
      );
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('active_timer_started_at_ms')) {
      context.handle(
        _activeTimerStartedAtMsMeta,
        activeTimerStartedAtMs.isAcceptableOrUnknown(
          data['active_timer_started_at_ms']!,
          _activeTimerStartedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('active_timer_duration_seconds')) {
      context.handle(
        _activeTimerDurationSecondsMeta,
        activeTimerDurationSeconds.isAcceptableOrUnknown(
          data['active_timer_duration_seconds']!,
          _activeTimerDurationSecondsMeta,
        ),
      );
    }
    if (data.containsKey('active_timer_remaining_seconds')) {
      context.handle(
        _activeTimerRemainingSecondsMeta,
        activeTimerRemainingSeconds.isAcceptableOrUnknown(
          data['active_timer_remaining_seconds']!,
          _activeTimerRemainingSecondsMeta,
        ),
      );
    }
    if (data.containsKey('active_timer_paused')) {
      context.handle(
        _activeTimerPausedMeta,
        activeTimerPaused.isAcceptableOrUnknown(
          data['active_timer_paused']!,
          _activeTimerPausedMeta,
        ),
      );
    }
    if (data.containsKey('active_timer_exercise_id')) {
      context.handle(
        _activeTimerExerciseIdMeta,
        activeTimerExerciseId.isAcceptableOrUnknown(
          data['active_timer_exercise_id']!,
          _activeTimerExerciseIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Workout map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Workout(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}routine_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      startedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at_ms'],
      )!,
      endedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ended_at_ms'],
      ),
      pausedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_at_ms'],
      ),
      accumulatedPausedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}accumulated_paused_ms'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      activeTimerStartedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_timer_started_at_ms'],
      ),
      activeTimerDurationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_timer_duration_seconds'],
      ),
      activeTimerRemainingSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}active_timer_remaining_seconds'],
      ),
      activeTimerPaused: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active_timer_paused'],
      )!,
      activeTimerExerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_timer_exercise_id'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $WorkoutsTable createAlias(String alias) {
    return $WorkoutsTable(attachedDatabase, alias);
  }
}

class Workout extends DataClass implements Insertable<Workout> {
  final String id;
  final String? routineId;
  final String name;
  final int startedAtMs;
  final int? endedAtMs;
  final int? pausedAtMs;
  final int accumulatedPausedMs;
  final int durationSeconds;
  final String status;
  final String notes;
  final int? activeTimerStartedAtMs;
  final int? activeTimerDurationSeconds;
  final int? activeTimerRemainingSeconds;
  final bool activeTimerPaused;
  final String? activeTimerExerciseId;
  final int createdAtMs;
  final int updatedAtMs;
  const Workout({
    required this.id,
    this.routineId,
    required this.name,
    required this.startedAtMs,
    this.endedAtMs,
    this.pausedAtMs,
    required this.accumulatedPausedMs,
    required this.durationSeconds,
    required this.status,
    required this.notes,
    this.activeTimerStartedAtMs,
    this.activeTimerDurationSeconds,
    this.activeTimerRemainingSeconds,
    required this.activeTimerPaused,
    this.activeTimerExerciseId,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || routineId != null) {
      map['routine_id'] = Variable<String>(routineId);
    }
    map['name'] = Variable<String>(name);
    map['started_at_ms'] = Variable<int>(startedAtMs);
    if (!nullToAbsent || endedAtMs != null) {
      map['ended_at_ms'] = Variable<int>(endedAtMs);
    }
    if (!nullToAbsent || pausedAtMs != null) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs);
    }
    map['accumulated_paused_ms'] = Variable<int>(accumulatedPausedMs);
    map['duration_seconds'] = Variable<int>(durationSeconds);
    map['status'] = Variable<String>(status);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || activeTimerStartedAtMs != null) {
      map['active_timer_started_at_ms'] = Variable<int>(activeTimerStartedAtMs);
    }
    if (!nullToAbsent || activeTimerDurationSeconds != null) {
      map['active_timer_duration_seconds'] = Variable<int>(
        activeTimerDurationSeconds,
      );
    }
    if (!nullToAbsent || activeTimerRemainingSeconds != null) {
      map['active_timer_remaining_seconds'] = Variable<int>(
        activeTimerRemainingSeconds,
      );
    }
    map['active_timer_paused'] = Variable<bool>(activeTimerPaused);
    if (!nullToAbsent || activeTimerExerciseId != null) {
      map['active_timer_exercise_id'] = Variable<String>(activeTimerExerciseId);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  WorkoutsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutsCompanion(
      id: Value(id),
      routineId: routineId == null && nullToAbsent
          ? const Value.absent()
          : Value(routineId),
      name: Value(name),
      startedAtMs: Value(startedAtMs),
      endedAtMs: endedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAtMs),
      pausedAtMs: pausedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedAtMs),
      accumulatedPausedMs: Value(accumulatedPausedMs),
      durationSeconds: Value(durationSeconds),
      status: Value(status),
      notes: Value(notes),
      activeTimerStartedAtMs: activeTimerStartedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(activeTimerStartedAtMs),
      activeTimerDurationSeconds:
          activeTimerDurationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(activeTimerDurationSeconds),
      activeTimerRemainingSeconds:
          activeTimerRemainingSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(activeTimerRemainingSeconds),
      activeTimerPaused: Value(activeTimerPaused),
      activeTimerExerciseId: activeTimerExerciseId == null && nullToAbsent
          ? const Value.absent()
          : Value(activeTimerExerciseId),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory Workout.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Workout(
      id: serializer.fromJson<String>(json['id']),
      routineId: serializer.fromJson<String?>(json['routineId']),
      name: serializer.fromJson<String>(json['name']),
      startedAtMs: serializer.fromJson<int>(json['startedAtMs']),
      endedAtMs: serializer.fromJson<int?>(json['endedAtMs']),
      pausedAtMs: serializer.fromJson<int?>(json['pausedAtMs']),
      accumulatedPausedMs: serializer.fromJson<int>(
        json['accumulatedPausedMs'],
      ),
      durationSeconds: serializer.fromJson<int>(json['durationSeconds']),
      status: serializer.fromJson<String>(json['status']),
      notes: serializer.fromJson<String>(json['notes']),
      activeTimerStartedAtMs: serializer.fromJson<int?>(
        json['activeTimerStartedAtMs'],
      ),
      activeTimerDurationSeconds: serializer.fromJson<int?>(
        json['activeTimerDurationSeconds'],
      ),
      activeTimerRemainingSeconds: serializer.fromJson<int?>(
        json['activeTimerRemainingSeconds'],
      ),
      activeTimerPaused: serializer.fromJson<bool>(json['activeTimerPaused']),
      activeTimerExerciseId: serializer.fromJson<String?>(
        json['activeTimerExerciseId'],
      ),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'routineId': serializer.toJson<String?>(routineId),
      'name': serializer.toJson<String>(name),
      'startedAtMs': serializer.toJson<int>(startedAtMs),
      'endedAtMs': serializer.toJson<int?>(endedAtMs),
      'pausedAtMs': serializer.toJson<int?>(pausedAtMs),
      'accumulatedPausedMs': serializer.toJson<int>(accumulatedPausedMs),
      'durationSeconds': serializer.toJson<int>(durationSeconds),
      'status': serializer.toJson<String>(status),
      'notes': serializer.toJson<String>(notes),
      'activeTimerStartedAtMs': serializer.toJson<int?>(activeTimerStartedAtMs),
      'activeTimerDurationSeconds': serializer.toJson<int?>(
        activeTimerDurationSeconds,
      ),
      'activeTimerRemainingSeconds': serializer.toJson<int?>(
        activeTimerRemainingSeconds,
      ),
      'activeTimerPaused': serializer.toJson<bool>(activeTimerPaused),
      'activeTimerExerciseId': serializer.toJson<String?>(
        activeTimerExerciseId,
      ),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  Workout copyWith({
    String? id,
    Value<String?> routineId = const Value.absent(),
    String? name,
    int? startedAtMs,
    Value<int?> endedAtMs = const Value.absent(),
    Value<int?> pausedAtMs = const Value.absent(),
    int? accumulatedPausedMs,
    int? durationSeconds,
    String? status,
    String? notes,
    Value<int?> activeTimerStartedAtMs = const Value.absent(),
    Value<int?> activeTimerDurationSeconds = const Value.absent(),
    Value<int?> activeTimerRemainingSeconds = const Value.absent(),
    bool? activeTimerPaused,
    Value<String?> activeTimerExerciseId = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
  }) => Workout(
    id: id ?? this.id,
    routineId: routineId.present ? routineId.value : this.routineId,
    name: name ?? this.name,
    startedAtMs: startedAtMs ?? this.startedAtMs,
    endedAtMs: endedAtMs.present ? endedAtMs.value : this.endedAtMs,
    pausedAtMs: pausedAtMs.present ? pausedAtMs.value : this.pausedAtMs,
    accumulatedPausedMs: accumulatedPausedMs ?? this.accumulatedPausedMs,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    status: status ?? this.status,
    notes: notes ?? this.notes,
    activeTimerStartedAtMs: activeTimerStartedAtMs.present
        ? activeTimerStartedAtMs.value
        : this.activeTimerStartedAtMs,
    activeTimerDurationSeconds: activeTimerDurationSeconds.present
        ? activeTimerDurationSeconds.value
        : this.activeTimerDurationSeconds,
    activeTimerRemainingSeconds: activeTimerRemainingSeconds.present
        ? activeTimerRemainingSeconds.value
        : this.activeTimerRemainingSeconds,
    activeTimerPaused: activeTimerPaused ?? this.activeTimerPaused,
    activeTimerExerciseId: activeTimerExerciseId.present
        ? activeTimerExerciseId.value
        : this.activeTimerExerciseId,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  Workout copyWithCompanion(WorkoutsCompanion data) {
    return Workout(
      id: data.id.present ? data.id.value : this.id,
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      name: data.name.present ? data.name.value : this.name,
      startedAtMs: data.startedAtMs.present
          ? data.startedAtMs.value
          : this.startedAtMs,
      endedAtMs: data.endedAtMs.present ? data.endedAtMs.value : this.endedAtMs,
      pausedAtMs: data.pausedAtMs.present
          ? data.pausedAtMs.value
          : this.pausedAtMs,
      accumulatedPausedMs: data.accumulatedPausedMs.present
          ? data.accumulatedPausedMs.value
          : this.accumulatedPausedMs,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      status: data.status.present ? data.status.value : this.status,
      notes: data.notes.present ? data.notes.value : this.notes,
      activeTimerStartedAtMs: data.activeTimerStartedAtMs.present
          ? data.activeTimerStartedAtMs.value
          : this.activeTimerStartedAtMs,
      activeTimerDurationSeconds: data.activeTimerDurationSeconds.present
          ? data.activeTimerDurationSeconds.value
          : this.activeTimerDurationSeconds,
      activeTimerRemainingSeconds: data.activeTimerRemainingSeconds.present
          ? data.activeTimerRemainingSeconds.value
          : this.activeTimerRemainingSeconds,
      activeTimerPaused: data.activeTimerPaused.present
          ? data.activeTimerPaused.value
          : this.activeTimerPaused,
      activeTimerExerciseId: data.activeTimerExerciseId.present
          ? data.activeTimerExerciseId.value
          : this.activeTimerExerciseId,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Workout(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('name: $name, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('pausedAtMs: $pausedAtMs, ')
          ..write('accumulatedPausedMs: $accumulatedPausedMs, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('status: $status, ')
          ..write('notes: $notes, ')
          ..write('activeTimerStartedAtMs: $activeTimerStartedAtMs, ')
          ..write('activeTimerDurationSeconds: $activeTimerDurationSeconds, ')
          ..write('activeTimerRemainingSeconds: $activeTimerRemainingSeconds, ')
          ..write('activeTimerPaused: $activeTimerPaused, ')
          ..write('activeTimerExerciseId: $activeTimerExerciseId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routineId,
    name,
    startedAtMs,
    endedAtMs,
    pausedAtMs,
    accumulatedPausedMs,
    durationSeconds,
    status,
    notes,
    activeTimerStartedAtMs,
    activeTimerDurationSeconds,
    activeTimerRemainingSeconds,
    activeTimerPaused,
    activeTimerExerciseId,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Workout &&
          other.id == this.id &&
          other.routineId == this.routineId &&
          other.name == this.name &&
          other.startedAtMs == this.startedAtMs &&
          other.endedAtMs == this.endedAtMs &&
          other.pausedAtMs == this.pausedAtMs &&
          other.accumulatedPausedMs == this.accumulatedPausedMs &&
          other.durationSeconds == this.durationSeconds &&
          other.status == this.status &&
          other.notes == this.notes &&
          other.activeTimerStartedAtMs == this.activeTimerStartedAtMs &&
          other.activeTimerDurationSeconds == this.activeTimerDurationSeconds &&
          other.activeTimerRemainingSeconds ==
              this.activeTimerRemainingSeconds &&
          other.activeTimerPaused == this.activeTimerPaused &&
          other.activeTimerExerciseId == this.activeTimerExerciseId &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class WorkoutsCompanion extends UpdateCompanion<Workout> {
  final Value<String> id;
  final Value<String?> routineId;
  final Value<String> name;
  final Value<int> startedAtMs;
  final Value<int?> endedAtMs;
  final Value<int?> pausedAtMs;
  final Value<int> accumulatedPausedMs;
  final Value<int> durationSeconds;
  final Value<String> status;
  final Value<String> notes;
  final Value<int?> activeTimerStartedAtMs;
  final Value<int?> activeTimerDurationSeconds;
  final Value<int?> activeTimerRemainingSeconds;
  final Value<bool> activeTimerPaused;
  final Value<String?> activeTimerExerciseId;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const WorkoutsCompanion({
    this.id = const Value.absent(),
    this.routineId = const Value.absent(),
    this.name = const Value.absent(),
    this.startedAtMs = const Value.absent(),
    this.endedAtMs = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.accumulatedPausedMs = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.status = const Value.absent(),
    this.notes = const Value.absent(),
    this.activeTimerStartedAtMs = const Value.absent(),
    this.activeTimerDurationSeconds = const Value.absent(),
    this.activeTimerRemainingSeconds = const Value.absent(),
    this.activeTimerPaused = const Value.absent(),
    this.activeTimerExerciseId = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutsCompanion.insert({
    required String id,
    this.routineId = const Value.absent(),
    required String name,
    required int startedAtMs,
    this.endedAtMs = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.accumulatedPausedMs = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.status = const Value.absent(),
    this.notes = const Value.absent(),
    this.activeTimerStartedAtMs = const Value.absent(),
    this.activeTimerDurationSeconds = const Value.absent(),
    this.activeTimerRemainingSeconds = const Value.absent(),
    this.activeTimerPaused = const Value.absent(),
    this.activeTimerExerciseId = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       startedAtMs = Value(startedAtMs),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<Workout> custom({
    Expression<String>? id,
    Expression<String>? routineId,
    Expression<String>? name,
    Expression<int>? startedAtMs,
    Expression<int>? endedAtMs,
    Expression<int>? pausedAtMs,
    Expression<int>? accumulatedPausedMs,
    Expression<int>? durationSeconds,
    Expression<String>? status,
    Expression<String>? notes,
    Expression<int>? activeTimerStartedAtMs,
    Expression<int>? activeTimerDurationSeconds,
    Expression<int>? activeTimerRemainingSeconds,
    Expression<bool>? activeTimerPaused,
    Expression<String>? activeTimerExerciseId,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineId != null) 'routine_id': routineId,
      if (name != null) 'name': name,
      if (startedAtMs != null) 'started_at_ms': startedAtMs,
      if (endedAtMs != null) 'ended_at_ms': endedAtMs,
      if (pausedAtMs != null) 'paused_at_ms': pausedAtMs,
      if (accumulatedPausedMs != null)
        'accumulated_paused_ms': accumulatedPausedMs,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (status != null) 'status': status,
      if (notes != null) 'notes': notes,
      if (activeTimerStartedAtMs != null)
        'active_timer_started_at_ms': activeTimerStartedAtMs,
      if (activeTimerDurationSeconds != null)
        'active_timer_duration_seconds': activeTimerDurationSeconds,
      if (activeTimerRemainingSeconds != null)
        'active_timer_remaining_seconds': activeTimerRemainingSeconds,
      if (activeTimerPaused != null) 'active_timer_paused': activeTimerPaused,
      if (activeTimerExerciseId != null)
        'active_timer_exercise_id': activeTimerExerciseId,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutsCompanion copyWith({
    Value<String>? id,
    Value<String?>? routineId,
    Value<String>? name,
    Value<int>? startedAtMs,
    Value<int?>? endedAtMs,
    Value<int?>? pausedAtMs,
    Value<int>? accumulatedPausedMs,
    Value<int>? durationSeconds,
    Value<String>? status,
    Value<String>? notes,
    Value<int?>? activeTimerStartedAtMs,
    Value<int?>? activeTimerDurationSeconds,
    Value<int?>? activeTimerRemainingSeconds,
    Value<bool>? activeTimerPaused,
    Value<String?>? activeTimerExerciseId,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return WorkoutsCompanion(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      name: name ?? this.name,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      endedAtMs: endedAtMs ?? this.endedAtMs,
      pausedAtMs: pausedAtMs ?? this.pausedAtMs,
      accumulatedPausedMs: accumulatedPausedMs ?? this.accumulatedPausedMs,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      activeTimerStartedAtMs:
          activeTimerStartedAtMs ?? this.activeTimerStartedAtMs,
      activeTimerDurationSeconds:
          activeTimerDurationSeconds ?? this.activeTimerDurationSeconds,
      activeTimerRemainingSeconds:
          activeTimerRemainingSeconds ?? this.activeTimerRemainingSeconds,
      activeTimerPaused: activeTimerPaused ?? this.activeTimerPaused,
      activeTimerExerciseId:
          activeTimerExerciseId ?? this.activeTimerExerciseId,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (routineId.present) {
      map['routine_id'] = Variable<String>(routineId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (startedAtMs.present) {
      map['started_at_ms'] = Variable<int>(startedAtMs.value);
    }
    if (endedAtMs.present) {
      map['ended_at_ms'] = Variable<int>(endedAtMs.value);
    }
    if (pausedAtMs.present) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs.value);
    }
    if (accumulatedPausedMs.present) {
      map['accumulated_paused_ms'] = Variable<int>(accumulatedPausedMs.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (activeTimerStartedAtMs.present) {
      map['active_timer_started_at_ms'] = Variable<int>(
        activeTimerStartedAtMs.value,
      );
    }
    if (activeTimerDurationSeconds.present) {
      map['active_timer_duration_seconds'] = Variable<int>(
        activeTimerDurationSeconds.value,
      );
    }
    if (activeTimerRemainingSeconds.present) {
      map['active_timer_remaining_seconds'] = Variable<int>(
        activeTimerRemainingSeconds.value,
      );
    }
    if (activeTimerPaused.present) {
      map['active_timer_paused'] = Variable<bool>(activeTimerPaused.value);
    }
    if (activeTimerExerciseId.present) {
      map['active_timer_exercise_id'] = Variable<String>(
        activeTimerExerciseId.value,
      );
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutsCompanion(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('name: $name, ')
          ..write('startedAtMs: $startedAtMs, ')
          ..write('endedAtMs: $endedAtMs, ')
          ..write('pausedAtMs: $pausedAtMs, ')
          ..write('accumulatedPausedMs: $accumulatedPausedMs, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('status: $status, ')
          ..write('notes: $notes, ')
          ..write('activeTimerStartedAtMs: $activeTimerStartedAtMs, ')
          ..write('activeTimerDurationSeconds: $activeTimerDurationSeconds, ')
          ..write('activeTimerRemainingSeconds: $activeTimerRemainingSeconds, ')
          ..write('activeTimerPaused: $activeTimerPaused, ')
          ..write('activeTimerExerciseId: $activeTimerExerciseId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutExercisesTable extends WorkoutExercises
    with TableInfo<$WorkoutExercisesTable, WorkoutExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workouts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _exerciseNameSnapshotMeta =
      const VerificationMeta('exerciseNameSnapshot');
  @override
  late final GeneratedColumn<String> exerciseNameSnapshot =
      GeneratedColumn<String>(
        'exercise_name_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _exerciseTypeSnapshotMeta =
      const VerificationMeta('exerciseTypeSnapshot');
  @override
  late final GeneratedColumn<String> exerciseTypeSnapshot =
      GeneratedColumn<String>(
        'exercise_type_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _equipmentSnapshotMeta = const VerificationMeta(
    'equipmentSnapshot',
  );
  @override
  late final GeneratedColumn<String> equipmentSnapshot =
      GeneratedColumn<String>(
        'equipment_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _primaryMuscleIdSnapshotMeta =
      const VerificationMeta('primaryMuscleIdSnapshot');
  @override
  late final GeneratedColumn<String> primaryMuscleIdSnapshot =
      GeneratedColumn<String>(
        'primary_muscle_id_snapshot',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _supersetGroupIdMeta = const VerificationMeta(
    'supersetGroupId',
  );
  @override
  late final GeneratedColumn<String> supersetGroupId = GeneratedColumn<String>(
    'superset_group_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supersetOrderMeta = const VerificationMeta(
    'supersetOrder',
  );
  @override
  late final GeneratedColumn<int> supersetOrder = GeneratedColumn<int>(
    'superset_order',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(90),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    workoutId,
    exerciseId,
    exerciseNameSnapshot,
    exerciseTypeSnapshot,
    equipmentSnapshot,
    primaryMuscleIdSnapshot,
    sortOrder,
    supersetGroupId,
    supersetOrder,
    restSeconds,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutExercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    } else if (isInserting) {
      context.missing(_workoutIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('exercise_name_snapshot')) {
      context.handle(
        _exerciseNameSnapshotMeta,
        exerciseNameSnapshot.isAcceptableOrUnknown(
          data['exercise_name_snapshot']!,
          _exerciseNameSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_exerciseNameSnapshotMeta);
    }
    if (data.containsKey('exercise_type_snapshot')) {
      context.handle(
        _exerciseTypeSnapshotMeta,
        exerciseTypeSnapshot.isAcceptableOrUnknown(
          data['exercise_type_snapshot']!,
          _exerciseTypeSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_exerciseTypeSnapshotMeta);
    }
    if (data.containsKey('equipment_snapshot')) {
      context.handle(
        _equipmentSnapshotMeta,
        equipmentSnapshot.isAcceptableOrUnknown(
          data['equipment_snapshot']!,
          _equipmentSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_equipmentSnapshotMeta);
    }
    if (data.containsKey('primary_muscle_id_snapshot')) {
      context.handle(
        _primaryMuscleIdSnapshotMeta,
        primaryMuscleIdSnapshot.isAcceptableOrUnknown(
          data['primary_muscle_id_snapshot']!,
          _primaryMuscleIdSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_primaryMuscleIdSnapshotMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('superset_group_id')) {
      context.handle(
        _supersetGroupIdMeta,
        supersetGroupId.isAcceptableOrUnknown(
          data['superset_group_id']!,
          _supersetGroupIdMeta,
        ),
      );
    }
    if (data.containsKey('superset_order')) {
      context.handle(
        _supersetOrderMeta,
        supersetOrder.isAcceptableOrUnknown(
          data['superset_order']!,
          _supersetOrderMeta,
        ),
      );
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutExercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      exerciseNameSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_name_snapshot'],
      )!,
      exerciseTypeSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_type_snapshot'],
      )!,
      equipmentSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_snapshot'],
      )!,
      primaryMuscleIdSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_muscle_id_snapshot'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      supersetGroupId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}superset_group_id'],
      ),
      supersetOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}superset_order'],
      ),
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
    );
  }

  @override
  $WorkoutExercisesTable createAlias(String alias) {
    return $WorkoutExercisesTable(attachedDatabase, alias);
  }
}

class WorkoutExercise extends DataClass implements Insertable<WorkoutExercise> {
  final String id;
  final String workoutId;
  final String exerciseId;
  final String exerciseNameSnapshot;
  final String exerciseTypeSnapshot;
  final String equipmentSnapshot;
  final String primaryMuscleIdSnapshot;
  final int sortOrder;
  final String? supersetGroupId;
  final int? supersetOrder;
  final int restSeconds;
  final String notes;
  const WorkoutExercise({
    required this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.exerciseNameSnapshot,
    required this.exerciseTypeSnapshot,
    required this.equipmentSnapshot,
    required this.primaryMuscleIdSnapshot,
    required this.sortOrder,
    this.supersetGroupId,
    this.supersetOrder,
    required this.restSeconds,
    required this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['workout_id'] = Variable<String>(workoutId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['exercise_name_snapshot'] = Variable<String>(exerciseNameSnapshot);
    map['exercise_type_snapshot'] = Variable<String>(exerciseTypeSnapshot);
    map['equipment_snapshot'] = Variable<String>(equipmentSnapshot);
    map['primary_muscle_id_snapshot'] = Variable<String>(
      primaryMuscleIdSnapshot,
    );
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || supersetGroupId != null) {
      map['superset_group_id'] = Variable<String>(supersetGroupId);
    }
    if (!nullToAbsent || supersetOrder != null) {
      map['superset_order'] = Variable<int>(supersetOrder);
    }
    map['rest_seconds'] = Variable<int>(restSeconds);
    map['notes'] = Variable<String>(notes);
    return map;
  }

  WorkoutExercisesCompanion toCompanion(bool nullToAbsent) {
    return WorkoutExercisesCompanion(
      id: Value(id),
      workoutId: Value(workoutId),
      exerciseId: Value(exerciseId),
      exerciseNameSnapshot: Value(exerciseNameSnapshot),
      exerciseTypeSnapshot: Value(exerciseTypeSnapshot),
      equipmentSnapshot: Value(equipmentSnapshot),
      primaryMuscleIdSnapshot: Value(primaryMuscleIdSnapshot),
      sortOrder: Value(sortOrder),
      supersetGroupId: supersetGroupId == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetGroupId),
      supersetOrder: supersetOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetOrder),
      restSeconds: Value(restSeconds),
      notes: Value(notes),
    );
  }

  factory WorkoutExercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutExercise(
      id: serializer.fromJson<String>(json['id']),
      workoutId: serializer.fromJson<String>(json['workoutId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      exerciseNameSnapshot: serializer.fromJson<String>(
        json['exerciseNameSnapshot'],
      ),
      exerciseTypeSnapshot: serializer.fromJson<String>(
        json['exerciseTypeSnapshot'],
      ),
      equipmentSnapshot: serializer.fromJson<String>(json['equipmentSnapshot']),
      primaryMuscleIdSnapshot: serializer.fromJson<String>(
        json['primaryMuscleIdSnapshot'],
      ),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      supersetGroupId: serializer.fromJson<String?>(json['supersetGroupId']),
      supersetOrder: serializer.fromJson<int?>(json['supersetOrder']),
      restSeconds: serializer.fromJson<int>(json['restSeconds']),
      notes: serializer.fromJson<String>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'workoutId': serializer.toJson<String>(workoutId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'exerciseNameSnapshot': serializer.toJson<String>(exerciseNameSnapshot),
      'exerciseTypeSnapshot': serializer.toJson<String>(exerciseTypeSnapshot),
      'equipmentSnapshot': serializer.toJson<String>(equipmentSnapshot),
      'primaryMuscleIdSnapshot': serializer.toJson<String>(
        primaryMuscleIdSnapshot,
      ),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'supersetGroupId': serializer.toJson<String?>(supersetGroupId),
      'supersetOrder': serializer.toJson<int?>(supersetOrder),
      'restSeconds': serializer.toJson<int>(restSeconds),
      'notes': serializer.toJson<String>(notes),
    };
  }

  WorkoutExercise copyWith({
    String? id,
    String? workoutId,
    String? exerciseId,
    String? exerciseNameSnapshot,
    String? exerciseTypeSnapshot,
    String? equipmentSnapshot,
    String? primaryMuscleIdSnapshot,
    int? sortOrder,
    Value<String?> supersetGroupId = const Value.absent(),
    Value<int?> supersetOrder = const Value.absent(),
    int? restSeconds,
    String? notes,
  }) => WorkoutExercise(
    id: id ?? this.id,
    workoutId: workoutId ?? this.workoutId,
    exerciseId: exerciseId ?? this.exerciseId,
    exerciseNameSnapshot: exerciseNameSnapshot ?? this.exerciseNameSnapshot,
    exerciseTypeSnapshot: exerciseTypeSnapshot ?? this.exerciseTypeSnapshot,
    equipmentSnapshot: equipmentSnapshot ?? this.equipmentSnapshot,
    primaryMuscleIdSnapshot:
        primaryMuscleIdSnapshot ?? this.primaryMuscleIdSnapshot,
    sortOrder: sortOrder ?? this.sortOrder,
    supersetGroupId: supersetGroupId.present
        ? supersetGroupId.value
        : this.supersetGroupId,
    supersetOrder: supersetOrder.present
        ? supersetOrder.value
        : this.supersetOrder,
    restSeconds: restSeconds ?? this.restSeconds,
    notes: notes ?? this.notes,
  );
  WorkoutExercise copyWithCompanion(WorkoutExercisesCompanion data) {
    return WorkoutExercise(
      id: data.id.present ? data.id.value : this.id,
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      exerciseNameSnapshot: data.exerciseNameSnapshot.present
          ? data.exerciseNameSnapshot.value
          : this.exerciseNameSnapshot,
      exerciseTypeSnapshot: data.exerciseTypeSnapshot.present
          ? data.exerciseTypeSnapshot.value
          : this.exerciseTypeSnapshot,
      equipmentSnapshot: data.equipmentSnapshot.present
          ? data.equipmentSnapshot.value
          : this.equipmentSnapshot,
      primaryMuscleIdSnapshot: data.primaryMuscleIdSnapshot.present
          ? data.primaryMuscleIdSnapshot.value
          : this.primaryMuscleIdSnapshot,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      supersetGroupId: data.supersetGroupId.present
          ? data.supersetGroupId.value
          : this.supersetGroupId,
      supersetOrder: data.supersetOrder.present
          ? data.supersetOrder.value
          : this.supersetOrder,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutExercise(')
          ..write('id: $id, ')
          ..write('workoutId: $workoutId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('exerciseNameSnapshot: $exerciseNameSnapshot, ')
          ..write('exerciseTypeSnapshot: $exerciseTypeSnapshot, ')
          ..write('equipmentSnapshot: $equipmentSnapshot, ')
          ..write('primaryMuscleIdSnapshot: $primaryMuscleIdSnapshot, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('supersetGroupId: $supersetGroupId, ')
          ..write('supersetOrder: $supersetOrder, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    workoutId,
    exerciseId,
    exerciseNameSnapshot,
    exerciseTypeSnapshot,
    equipmentSnapshot,
    primaryMuscleIdSnapshot,
    sortOrder,
    supersetGroupId,
    supersetOrder,
    restSeconds,
    notes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutExercise &&
          other.id == this.id &&
          other.workoutId == this.workoutId &&
          other.exerciseId == this.exerciseId &&
          other.exerciseNameSnapshot == this.exerciseNameSnapshot &&
          other.exerciseTypeSnapshot == this.exerciseTypeSnapshot &&
          other.equipmentSnapshot == this.equipmentSnapshot &&
          other.primaryMuscleIdSnapshot == this.primaryMuscleIdSnapshot &&
          other.sortOrder == this.sortOrder &&
          other.supersetGroupId == this.supersetGroupId &&
          other.supersetOrder == this.supersetOrder &&
          other.restSeconds == this.restSeconds &&
          other.notes == this.notes);
}

class WorkoutExercisesCompanion extends UpdateCompanion<WorkoutExercise> {
  final Value<String> id;
  final Value<String> workoutId;
  final Value<String> exerciseId;
  final Value<String> exerciseNameSnapshot;
  final Value<String> exerciseTypeSnapshot;
  final Value<String> equipmentSnapshot;
  final Value<String> primaryMuscleIdSnapshot;
  final Value<int> sortOrder;
  final Value<String?> supersetGroupId;
  final Value<int?> supersetOrder;
  final Value<int> restSeconds;
  final Value<String> notes;
  final Value<int> rowid;
  const WorkoutExercisesCompanion({
    this.id = const Value.absent(),
    this.workoutId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.exerciseNameSnapshot = const Value.absent(),
    this.exerciseTypeSnapshot = const Value.absent(),
    this.equipmentSnapshot = const Value.absent(),
    this.primaryMuscleIdSnapshot = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.supersetGroupId = const Value.absent(),
    this.supersetOrder = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutExercisesCompanion.insert({
    required String id,
    required String workoutId,
    required String exerciseId,
    required String exerciseNameSnapshot,
    required String exerciseTypeSnapshot,
    required String equipmentSnapshot,
    required String primaryMuscleIdSnapshot,
    required int sortOrder,
    this.supersetGroupId = const Value.absent(),
    this.supersetOrder = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       workoutId = Value(workoutId),
       exerciseId = Value(exerciseId),
       exerciseNameSnapshot = Value(exerciseNameSnapshot),
       exerciseTypeSnapshot = Value(exerciseTypeSnapshot),
       equipmentSnapshot = Value(equipmentSnapshot),
       primaryMuscleIdSnapshot = Value(primaryMuscleIdSnapshot),
       sortOrder = Value(sortOrder);
  static Insertable<WorkoutExercise> custom({
    Expression<String>? id,
    Expression<String>? workoutId,
    Expression<String>? exerciseId,
    Expression<String>? exerciseNameSnapshot,
    Expression<String>? exerciseTypeSnapshot,
    Expression<String>? equipmentSnapshot,
    Expression<String>? primaryMuscleIdSnapshot,
    Expression<int>? sortOrder,
    Expression<String>? supersetGroupId,
    Expression<int>? supersetOrder,
    Expression<int>? restSeconds,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (workoutId != null) 'workout_id': workoutId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (exerciseNameSnapshot != null)
        'exercise_name_snapshot': exerciseNameSnapshot,
      if (exerciseTypeSnapshot != null)
        'exercise_type_snapshot': exerciseTypeSnapshot,
      if (equipmentSnapshot != null) 'equipment_snapshot': equipmentSnapshot,
      if (primaryMuscleIdSnapshot != null)
        'primary_muscle_id_snapshot': primaryMuscleIdSnapshot,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (supersetGroupId != null) 'superset_group_id': supersetGroupId,
      if (supersetOrder != null) 'superset_order': supersetOrder,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutExercisesCompanion copyWith({
    Value<String>? id,
    Value<String>? workoutId,
    Value<String>? exerciseId,
    Value<String>? exerciseNameSnapshot,
    Value<String>? exerciseTypeSnapshot,
    Value<String>? equipmentSnapshot,
    Value<String>? primaryMuscleIdSnapshot,
    Value<int>? sortOrder,
    Value<String?>? supersetGroupId,
    Value<int?>? supersetOrder,
    Value<int>? restSeconds,
    Value<String>? notes,
    Value<int>? rowid,
  }) {
    return WorkoutExercisesCompanion(
      id: id ?? this.id,
      workoutId: workoutId ?? this.workoutId,
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseNameSnapshot: exerciseNameSnapshot ?? this.exerciseNameSnapshot,
      exerciseTypeSnapshot: exerciseTypeSnapshot ?? this.exerciseTypeSnapshot,
      equipmentSnapshot: equipmentSnapshot ?? this.equipmentSnapshot,
      primaryMuscleIdSnapshot:
          primaryMuscleIdSnapshot ?? this.primaryMuscleIdSnapshot,
      sortOrder: sortOrder ?? this.sortOrder,
      supersetGroupId: supersetGroupId ?? this.supersetGroupId,
      supersetOrder: supersetOrder ?? this.supersetOrder,
      restSeconds: restSeconds ?? this.restSeconds,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (exerciseNameSnapshot.present) {
      map['exercise_name_snapshot'] = Variable<String>(
        exerciseNameSnapshot.value,
      );
    }
    if (exerciseTypeSnapshot.present) {
      map['exercise_type_snapshot'] = Variable<String>(
        exerciseTypeSnapshot.value,
      );
    }
    if (equipmentSnapshot.present) {
      map['equipment_snapshot'] = Variable<String>(equipmentSnapshot.value);
    }
    if (primaryMuscleIdSnapshot.present) {
      map['primary_muscle_id_snapshot'] = Variable<String>(
        primaryMuscleIdSnapshot.value,
      );
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (supersetGroupId.present) {
      map['superset_group_id'] = Variable<String>(supersetGroupId.value);
    }
    if (supersetOrder.present) {
      map['superset_order'] = Variable<int>(supersetOrder.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutExercisesCompanion(')
          ..write('id: $id, ')
          ..write('workoutId: $workoutId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('exerciseNameSnapshot: $exerciseNameSnapshot, ')
          ..write('exerciseTypeSnapshot: $exerciseTypeSnapshot, ')
          ..write('equipmentSnapshot: $equipmentSnapshot, ')
          ..write('primaryMuscleIdSnapshot: $primaryMuscleIdSnapshot, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('supersetGroupId: $supersetGroupId, ')
          ..write('supersetOrder: $supersetOrder, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutSetsTable extends WorkoutSets
    with TableInfo<$WorkoutSetsTable, WorkoutSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workoutExerciseIdMeta = const VerificationMeta(
    'workoutExerciseId',
  );
  @override
  late final GeneratedColumn<String> workoutExerciseId =
      GeneratedColumn<String>(
        'workout_exercise_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES workout_exercises (id) ON DELETE CASCADE',
        ),
      );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _setTypeMeta = const VerificationMeta(
    'setType',
  );
  @override
  late final GeneratedColumn<String> setType = GeneratedColumn<String>(
    'set_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('normal'),
  );
  static const VerificationMeta _weightGramsMeta = const VerificationMeta(
    'weightGrams',
  );
  @override
  late final GeneratedColumn<int> weightGrams = GeneratedColumn<int>(
    'weight_grams',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
    'reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMmMeta = const VerificationMeta(
    'distanceMm',
  );
  @override
  late final GeneratedColumn<int> distanceMm = GeneratedColumn<int>(
    'distance_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rpeTenthsMeta = const VerificationMeta(
    'rpeTenths',
  );
  @override
  late final GeneratedColumn<int> rpeTenths = GeneratedColumn<int>(
    'rpe_tenths',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isCompletedMeta = const VerificationMeta(
    'isCompleted',
  );
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
    'is_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _completedAtMsMeta = const VerificationMeta(
    'completedAtMs',
  );
  @override
  late final GeneratedColumn<int> completedAtMs = GeneratedColumn<int>(
    'completed_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    workoutExerciseId,
    sortOrder,
    setType,
    weightGrams,
    reps,
    durationSeconds,
    distanceMm,
    rpeTenths,
    isCompleted,
    completedAtMs,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('workout_exercise_id')) {
      context.handle(
        _workoutExerciseIdMeta,
        workoutExerciseId.isAcceptableOrUnknown(
          data['workout_exercise_id']!,
          _workoutExerciseIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_workoutExerciseIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('set_type')) {
      context.handle(
        _setTypeMeta,
        setType.isAcceptableOrUnknown(data['set_type']!, _setTypeMeta),
      );
    }
    if (data.containsKey('weight_grams')) {
      context.handle(
        _weightGramsMeta,
        weightGrams.isAcceptableOrUnknown(
          data['weight_grams']!,
          _weightGramsMeta,
        ),
      );
    }
    if (data.containsKey('reps')) {
      context.handle(
        _repsMeta,
        reps.isAcceptableOrUnknown(data['reps']!, _repsMeta),
      );
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    }
    if (data.containsKey('distance_mm')) {
      context.handle(
        _distanceMmMeta,
        distanceMm.isAcceptableOrUnknown(data['distance_mm']!, _distanceMmMeta),
      );
    }
    if (data.containsKey('rpe_tenths')) {
      context.handle(
        _rpeTenthsMeta,
        rpeTenths.isAcceptableOrUnknown(data['rpe_tenths']!, _rpeTenthsMeta),
      );
    }
    if (data.containsKey('is_completed')) {
      context.handle(
        _isCompletedMeta,
        isCompleted.isAcceptableOrUnknown(
          data['is_completed']!,
          _isCompletedMeta,
        ),
      );
    }
    if (data.containsKey('completed_at_ms')) {
      context.handle(
        _completedAtMsMeta,
        completedAtMs.isAcceptableOrUnknown(
          data['completed_at_ms']!,
          _completedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      workoutExerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_exercise_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      setType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_type'],
      )!,
      weightGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight_grams'],
      ),
      reps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reps'],
      ),
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      ),
      distanceMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}distance_mm'],
      ),
      rpeTenths: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rpe_tenths'],
      ),
      isCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_completed'],
      )!,
      completedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at_ms'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
    );
  }

  @override
  $WorkoutSetsTable createAlias(String alias) {
    return $WorkoutSetsTable(attachedDatabase, alias);
  }
}

class WorkoutSet extends DataClass implements Insertable<WorkoutSet> {
  final String id;
  final String workoutExerciseId;
  final int sortOrder;
  final String setType;
  final int? weightGrams;
  final int? reps;
  final int? durationSeconds;
  final int? distanceMm;
  final int? rpeTenths;
  final bool isCompleted;
  final int? completedAtMs;
  final String notes;
  const WorkoutSet({
    required this.id,
    required this.workoutExerciseId,
    required this.sortOrder,
    required this.setType,
    this.weightGrams,
    this.reps,
    this.durationSeconds,
    this.distanceMm,
    this.rpeTenths,
    required this.isCompleted,
    this.completedAtMs,
    required this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['workout_exercise_id'] = Variable<String>(workoutExerciseId);
    map['sort_order'] = Variable<int>(sortOrder);
    map['set_type'] = Variable<String>(setType);
    if (!nullToAbsent || weightGrams != null) {
      map['weight_grams'] = Variable<int>(weightGrams);
    }
    if (!nullToAbsent || reps != null) {
      map['reps'] = Variable<int>(reps);
    }
    if (!nullToAbsent || durationSeconds != null) {
      map['duration_seconds'] = Variable<int>(durationSeconds);
    }
    if (!nullToAbsent || distanceMm != null) {
      map['distance_mm'] = Variable<int>(distanceMm);
    }
    if (!nullToAbsent || rpeTenths != null) {
      map['rpe_tenths'] = Variable<int>(rpeTenths);
    }
    map['is_completed'] = Variable<bool>(isCompleted);
    if (!nullToAbsent || completedAtMs != null) {
      map['completed_at_ms'] = Variable<int>(completedAtMs);
    }
    map['notes'] = Variable<String>(notes);
    return map;
  }

  WorkoutSetsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSetsCompanion(
      id: Value(id),
      workoutExerciseId: Value(workoutExerciseId),
      sortOrder: Value(sortOrder),
      setType: Value(setType),
      weightGrams: weightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(weightGrams),
      reps: reps == null && nullToAbsent ? const Value.absent() : Value(reps),
      durationSeconds: durationSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(durationSeconds),
      distanceMm: distanceMm == null && nullToAbsent
          ? const Value.absent()
          : Value(distanceMm),
      rpeTenths: rpeTenths == null && nullToAbsent
          ? const Value.absent()
          : Value(rpeTenths),
      isCompleted: Value(isCompleted),
      completedAtMs: completedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAtMs),
      notes: Value(notes),
    );
  }

  factory WorkoutSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSet(
      id: serializer.fromJson<String>(json['id']),
      workoutExerciseId: serializer.fromJson<String>(json['workoutExerciseId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      setType: serializer.fromJson<String>(json['setType']),
      weightGrams: serializer.fromJson<int?>(json['weightGrams']),
      reps: serializer.fromJson<int?>(json['reps']),
      durationSeconds: serializer.fromJson<int?>(json['durationSeconds']),
      distanceMm: serializer.fromJson<int?>(json['distanceMm']),
      rpeTenths: serializer.fromJson<int?>(json['rpeTenths']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
      completedAtMs: serializer.fromJson<int?>(json['completedAtMs']),
      notes: serializer.fromJson<String>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'workoutExerciseId': serializer.toJson<String>(workoutExerciseId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'setType': serializer.toJson<String>(setType),
      'weightGrams': serializer.toJson<int?>(weightGrams),
      'reps': serializer.toJson<int?>(reps),
      'durationSeconds': serializer.toJson<int?>(durationSeconds),
      'distanceMm': serializer.toJson<int?>(distanceMm),
      'rpeTenths': serializer.toJson<int?>(rpeTenths),
      'isCompleted': serializer.toJson<bool>(isCompleted),
      'completedAtMs': serializer.toJson<int?>(completedAtMs),
      'notes': serializer.toJson<String>(notes),
    };
  }

  WorkoutSet copyWith({
    String? id,
    String? workoutExerciseId,
    int? sortOrder,
    String? setType,
    Value<int?> weightGrams = const Value.absent(),
    Value<int?> reps = const Value.absent(),
    Value<int?> durationSeconds = const Value.absent(),
    Value<int?> distanceMm = const Value.absent(),
    Value<int?> rpeTenths = const Value.absent(),
    bool? isCompleted,
    Value<int?> completedAtMs = const Value.absent(),
    String? notes,
  }) => WorkoutSet(
    id: id ?? this.id,
    workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
    sortOrder: sortOrder ?? this.sortOrder,
    setType: setType ?? this.setType,
    weightGrams: weightGrams.present ? weightGrams.value : this.weightGrams,
    reps: reps.present ? reps.value : this.reps,
    durationSeconds: durationSeconds.present
        ? durationSeconds.value
        : this.durationSeconds,
    distanceMm: distanceMm.present ? distanceMm.value : this.distanceMm,
    rpeTenths: rpeTenths.present ? rpeTenths.value : this.rpeTenths,
    isCompleted: isCompleted ?? this.isCompleted,
    completedAtMs: completedAtMs.present
        ? completedAtMs.value
        : this.completedAtMs,
    notes: notes ?? this.notes,
  );
  WorkoutSet copyWithCompanion(WorkoutSetsCompanion data) {
    return WorkoutSet(
      id: data.id.present ? data.id.value : this.id,
      workoutExerciseId: data.workoutExerciseId.present
          ? data.workoutExerciseId.value
          : this.workoutExerciseId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      setType: data.setType.present ? data.setType.value : this.setType,
      weightGrams: data.weightGrams.present
          ? data.weightGrams.value
          : this.weightGrams,
      reps: data.reps.present ? data.reps.value : this.reps,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      distanceMm: data.distanceMm.present
          ? data.distanceMm.value
          : this.distanceMm,
      rpeTenths: data.rpeTenths.present ? data.rpeTenths.value : this.rpeTenths,
      isCompleted: data.isCompleted.present
          ? data.isCompleted.value
          : this.isCompleted,
      completedAtMs: data.completedAtMs.present
          ? data.completedAtMs.value
          : this.completedAtMs,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSet(')
          ..write('id: $id, ')
          ..write('workoutExerciseId: $workoutExerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('setType: $setType, ')
          ..write('weightGrams: $weightGrams, ')
          ..write('reps: $reps, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('distanceMm: $distanceMm, ')
          ..write('rpeTenths: $rpeTenths, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('completedAtMs: $completedAtMs, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    workoutExerciseId,
    sortOrder,
    setType,
    weightGrams,
    reps,
    durationSeconds,
    distanceMm,
    rpeTenths,
    isCompleted,
    completedAtMs,
    notes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSet &&
          other.id == this.id &&
          other.workoutExerciseId == this.workoutExerciseId &&
          other.sortOrder == this.sortOrder &&
          other.setType == this.setType &&
          other.weightGrams == this.weightGrams &&
          other.reps == this.reps &&
          other.durationSeconds == this.durationSeconds &&
          other.distanceMm == this.distanceMm &&
          other.rpeTenths == this.rpeTenths &&
          other.isCompleted == this.isCompleted &&
          other.completedAtMs == this.completedAtMs &&
          other.notes == this.notes);
}

class WorkoutSetsCompanion extends UpdateCompanion<WorkoutSet> {
  final Value<String> id;
  final Value<String> workoutExerciseId;
  final Value<int> sortOrder;
  final Value<String> setType;
  final Value<int?> weightGrams;
  final Value<int?> reps;
  final Value<int?> durationSeconds;
  final Value<int?> distanceMm;
  final Value<int?> rpeTenths;
  final Value<bool> isCompleted;
  final Value<int?> completedAtMs;
  final Value<String> notes;
  final Value<int> rowid;
  const WorkoutSetsCompanion({
    this.id = const Value.absent(),
    this.workoutExerciseId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.setType = const Value.absent(),
    this.weightGrams = const Value.absent(),
    this.reps = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.distanceMm = const Value.absent(),
    this.rpeTenths = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.completedAtMs = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutSetsCompanion.insert({
    required String id,
    required String workoutExerciseId,
    required int sortOrder,
    this.setType = const Value.absent(),
    this.weightGrams = const Value.absent(),
    this.reps = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.distanceMm = const Value.absent(),
    this.rpeTenths = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.completedAtMs = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       workoutExerciseId = Value(workoutExerciseId),
       sortOrder = Value(sortOrder);
  static Insertable<WorkoutSet> custom({
    Expression<String>? id,
    Expression<String>? workoutExerciseId,
    Expression<int>? sortOrder,
    Expression<String>? setType,
    Expression<int>? weightGrams,
    Expression<int>? reps,
    Expression<int>? durationSeconds,
    Expression<int>? distanceMm,
    Expression<int>? rpeTenths,
    Expression<bool>? isCompleted,
    Expression<int>? completedAtMs,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (workoutExerciseId != null) 'workout_exercise_id': workoutExerciseId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (setType != null) 'set_type': setType,
      if (weightGrams != null) 'weight_grams': weightGrams,
      if (reps != null) 'reps': reps,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (distanceMm != null) 'distance_mm': distanceMm,
      if (rpeTenths != null) 'rpe_tenths': rpeTenths,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (completedAtMs != null) 'completed_at_ms': completedAtMs,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutSetsCompanion copyWith({
    Value<String>? id,
    Value<String>? workoutExerciseId,
    Value<int>? sortOrder,
    Value<String>? setType,
    Value<int?>? weightGrams,
    Value<int?>? reps,
    Value<int?>? durationSeconds,
    Value<int?>? distanceMm,
    Value<int?>? rpeTenths,
    Value<bool>? isCompleted,
    Value<int?>? completedAtMs,
    Value<String>? notes,
    Value<int>? rowid,
  }) {
    return WorkoutSetsCompanion(
      id: id ?? this.id,
      workoutExerciseId: workoutExerciseId ?? this.workoutExerciseId,
      sortOrder: sortOrder ?? this.sortOrder,
      setType: setType ?? this.setType,
      weightGrams: weightGrams ?? this.weightGrams,
      reps: reps ?? this.reps,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      distanceMm: distanceMm ?? this.distanceMm,
      rpeTenths: rpeTenths ?? this.rpeTenths,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtMs: completedAtMs ?? this.completedAtMs,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (workoutExerciseId.present) {
      map['workout_exercise_id'] = Variable<String>(workoutExerciseId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (setType.present) {
      map['set_type'] = Variable<String>(setType.value);
    }
    if (weightGrams.present) {
      map['weight_grams'] = Variable<int>(weightGrams.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (distanceMm.present) {
      map['distance_mm'] = Variable<int>(distanceMm.value);
    }
    if (rpeTenths.present) {
      map['rpe_tenths'] = Variable<int>(rpeTenths.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (completedAtMs.present) {
      map['completed_at_ms'] = Variable<int>(completedAtMs.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSetsCompanion(')
          ..write('id: $id, ')
          ..write('workoutExerciseId: $workoutExerciseId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('setType: $setType, ')
          ..write('weightGrams: $weightGrams, ')
          ..write('reps: $reps, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('distanceMm: $distanceMm, ')
          ..write('rpeTenths: $rpeTenths, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('completedAtMs: $completedAtMs, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PersonalRecordsTable extends PersonalRecords
    with TableInfo<$PersonalRecordsTable, PersonalRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PersonalRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workouts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _workoutSetIdMeta = const VerificationMeta(
    'workoutSetId',
  );
  @override
  late final GeneratedColumn<String> workoutSetId = GeneratedColumn<String>(
    'workout_set_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workout_sets (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _recordTypeMeta = const VerificationMeta(
    'recordType',
  );
  @override
  late final GeneratedColumn<String> recordType = GeneratedColumn<String>(
    'record_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valuePrimaryMeta = const VerificationMeta(
    'valuePrimary',
  );
  @override
  late final GeneratedColumn<int> valuePrimary = GeneratedColumn<int>(
    'value_primary',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueSecondaryMeta = const VerificationMeta(
    'valueSecondary',
  );
  @override
  late final GeneratedColumn<int> valueSecondary = GeneratedColumn<int>(
    'value_secondary',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _achievedAtMsMeta = const VerificationMeta(
    'achievedAtMs',
  );
  @override
  late final GeneratedColumn<int> achievedAtMs = GeneratedColumn<int>(
    'achieved_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    exerciseId,
    workoutId,
    workoutSetId,
    recordType,
    valuePrimary,
    valueSecondary,
    achievedAtMs,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'personal_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<PersonalRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    } else if (isInserting) {
      context.missing(_workoutIdMeta);
    }
    if (data.containsKey('workout_set_id')) {
      context.handle(
        _workoutSetIdMeta,
        workoutSetId.isAcceptableOrUnknown(
          data['workout_set_id']!,
          _workoutSetIdMeta,
        ),
      );
    }
    if (data.containsKey('record_type')) {
      context.handle(
        _recordTypeMeta,
        recordType.isAcceptableOrUnknown(data['record_type']!, _recordTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_recordTypeMeta);
    }
    if (data.containsKey('value_primary')) {
      context.handle(
        _valuePrimaryMeta,
        valuePrimary.isAcceptableOrUnknown(
          data['value_primary']!,
          _valuePrimaryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_valuePrimaryMeta);
    }
    if (data.containsKey('value_secondary')) {
      context.handle(
        _valueSecondaryMeta,
        valueSecondary.isAcceptableOrUnknown(
          data['value_secondary']!,
          _valueSecondaryMeta,
        ),
      );
    }
    if (data.containsKey('achieved_at_ms')) {
      context.handle(
        _achievedAtMsMeta,
        achievedAtMs.isAcceptableOrUnknown(
          data['achieved_at_ms']!,
          _achievedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_achievedAtMsMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PersonalRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PersonalRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      )!,
      workoutSetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_set_id'],
      ),
      recordType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_type'],
      )!,
      valuePrimary: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value_primary'],
      )!,
      valueSecondary: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value_secondary'],
      ),
      achievedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}achieved_at_ms'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $PersonalRecordsTable createAlias(String alias) {
    return $PersonalRecordsTable(attachedDatabase, alias);
  }
}

class PersonalRecord extends DataClass implements Insertable<PersonalRecord> {
  final String id;
  final String exerciseId;
  final String workoutId;
  final String? workoutSetId;
  final String recordType;
  final int valuePrimary;
  final int? valueSecondary;
  final int achievedAtMs;
  final int createdAtMs;
  const PersonalRecord({
    required this.id,
    required this.exerciseId,
    required this.workoutId,
    this.workoutSetId,
    required this.recordType,
    required this.valuePrimary,
    this.valueSecondary,
    required this.achievedAtMs,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['workout_id'] = Variable<String>(workoutId);
    if (!nullToAbsent || workoutSetId != null) {
      map['workout_set_id'] = Variable<String>(workoutSetId);
    }
    map['record_type'] = Variable<String>(recordType);
    map['value_primary'] = Variable<int>(valuePrimary);
    if (!nullToAbsent || valueSecondary != null) {
      map['value_secondary'] = Variable<int>(valueSecondary);
    }
    map['achieved_at_ms'] = Variable<int>(achievedAtMs);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  PersonalRecordsCompanion toCompanion(bool nullToAbsent) {
    return PersonalRecordsCompanion(
      id: Value(id),
      exerciseId: Value(exerciseId),
      workoutId: Value(workoutId),
      workoutSetId: workoutSetId == null && nullToAbsent
          ? const Value.absent()
          : Value(workoutSetId),
      recordType: Value(recordType),
      valuePrimary: Value(valuePrimary),
      valueSecondary: valueSecondary == null && nullToAbsent
          ? const Value.absent()
          : Value(valueSecondary),
      achievedAtMs: Value(achievedAtMs),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory PersonalRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PersonalRecord(
      id: serializer.fromJson<String>(json['id']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      workoutId: serializer.fromJson<String>(json['workoutId']),
      workoutSetId: serializer.fromJson<String?>(json['workoutSetId']),
      recordType: serializer.fromJson<String>(json['recordType']),
      valuePrimary: serializer.fromJson<int>(json['valuePrimary']),
      valueSecondary: serializer.fromJson<int?>(json['valueSecondary']),
      achievedAtMs: serializer.fromJson<int>(json['achievedAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'workoutId': serializer.toJson<String>(workoutId),
      'workoutSetId': serializer.toJson<String?>(workoutSetId),
      'recordType': serializer.toJson<String>(recordType),
      'valuePrimary': serializer.toJson<int>(valuePrimary),
      'valueSecondary': serializer.toJson<int?>(valueSecondary),
      'achievedAtMs': serializer.toJson<int>(achievedAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  PersonalRecord copyWith({
    String? id,
    String? exerciseId,
    String? workoutId,
    Value<String?> workoutSetId = const Value.absent(),
    String? recordType,
    int? valuePrimary,
    Value<int?> valueSecondary = const Value.absent(),
    int? achievedAtMs,
    int? createdAtMs,
  }) => PersonalRecord(
    id: id ?? this.id,
    exerciseId: exerciseId ?? this.exerciseId,
    workoutId: workoutId ?? this.workoutId,
    workoutSetId: workoutSetId.present ? workoutSetId.value : this.workoutSetId,
    recordType: recordType ?? this.recordType,
    valuePrimary: valuePrimary ?? this.valuePrimary,
    valueSecondary: valueSecondary.present
        ? valueSecondary.value
        : this.valueSecondary,
    achievedAtMs: achievedAtMs ?? this.achievedAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  PersonalRecord copyWithCompanion(PersonalRecordsCompanion data) {
    return PersonalRecord(
      id: data.id.present ? data.id.value : this.id,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      workoutSetId: data.workoutSetId.present
          ? data.workoutSetId.value
          : this.workoutSetId,
      recordType: data.recordType.present
          ? data.recordType.value
          : this.recordType,
      valuePrimary: data.valuePrimary.present
          ? data.valuePrimary.value
          : this.valuePrimary,
      valueSecondary: data.valueSecondary.present
          ? data.valueSecondary.value
          : this.valueSecondary,
      achievedAtMs: data.achievedAtMs.present
          ? data.achievedAtMs.value
          : this.achievedAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PersonalRecord(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('workoutId: $workoutId, ')
          ..write('workoutSetId: $workoutSetId, ')
          ..write('recordType: $recordType, ')
          ..write('valuePrimary: $valuePrimary, ')
          ..write('valueSecondary: $valueSecondary, ')
          ..write('achievedAtMs: $achievedAtMs, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    exerciseId,
    workoutId,
    workoutSetId,
    recordType,
    valuePrimary,
    valueSecondary,
    achievedAtMs,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PersonalRecord &&
          other.id == this.id &&
          other.exerciseId == this.exerciseId &&
          other.workoutId == this.workoutId &&
          other.workoutSetId == this.workoutSetId &&
          other.recordType == this.recordType &&
          other.valuePrimary == this.valuePrimary &&
          other.valueSecondary == this.valueSecondary &&
          other.achievedAtMs == this.achievedAtMs &&
          other.createdAtMs == this.createdAtMs);
}

class PersonalRecordsCompanion extends UpdateCompanion<PersonalRecord> {
  final Value<String> id;
  final Value<String> exerciseId;
  final Value<String> workoutId;
  final Value<String?> workoutSetId;
  final Value<String> recordType;
  final Value<int> valuePrimary;
  final Value<int?> valueSecondary;
  final Value<int> achievedAtMs;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const PersonalRecordsCompanion({
    this.id = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.workoutId = const Value.absent(),
    this.workoutSetId = const Value.absent(),
    this.recordType = const Value.absent(),
    this.valuePrimary = const Value.absent(),
    this.valueSecondary = const Value.absent(),
    this.achievedAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PersonalRecordsCompanion.insert({
    required String id,
    required String exerciseId,
    required String workoutId,
    this.workoutSetId = const Value.absent(),
    required String recordType,
    required int valuePrimary,
    this.valueSecondary = const Value.absent(),
    required int achievedAtMs,
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       exerciseId = Value(exerciseId),
       workoutId = Value(workoutId),
       recordType = Value(recordType),
       valuePrimary = Value(valuePrimary),
       achievedAtMs = Value(achievedAtMs),
       createdAtMs = Value(createdAtMs);
  static Insertable<PersonalRecord> custom({
    Expression<String>? id,
    Expression<String>? exerciseId,
    Expression<String>? workoutId,
    Expression<String>? workoutSetId,
    Expression<String>? recordType,
    Expression<int>? valuePrimary,
    Expression<int>? valueSecondary,
    Expression<int>? achievedAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (workoutId != null) 'workout_id': workoutId,
      if (workoutSetId != null) 'workout_set_id': workoutSetId,
      if (recordType != null) 'record_type': recordType,
      if (valuePrimary != null) 'value_primary': valuePrimary,
      if (valueSecondary != null) 'value_secondary': valueSecondary,
      if (achievedAtMs != null) 'achieved_at_ms': achievedAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PersonalRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? exerciseId,
    Value<String>? workoutId,
    Value<String?>? workoutSetId,
    Value<String>? recordType,
    Value<int>? valuePrimary,
    Value<int?>? valueSecondary,
    Value<int>? achievedAtMs,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return PersonalRecordsCompanion(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      workoutId: workoutId ?? this.workoutId,
      workoutSetId: workoutSetId ?? this.workoutSetId,
      recordType: recordType ?? this.recordType,
      valuePrimary: valuePrimary ?? this.valuePrimary,
      valueSecondary: valueSecondary ?? this.valueSecondary,
      achievedAtMs: achievedAtMs ?? this.achievedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (workoutSetId.present) {
      map['workout_set_id'] = Variable<String>(workoutSetId.value);
    }
    if (recordType.present) {
      map['record_type'] = Variable<String>(recordType.value);
    }
    if (valuePrimary.present) {
      map['value_primary'] = Variable<int>(valuePrimary.value);
    }
    if (valueSecondary.present) {
      map['value_secondary'] = Variable<int>(valueSecondary.value);
    }
    if (achievedAtMs.present) {
      map['achieved_at_ms'] = Variable<int>(achievedAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PersonalRecordsCompanion(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('workoutId: $workoutId, ')
          ..write('workoutSetId: $workoutSetId, ')
          ..write('recordType: $recordType, ')
          ..write('valuePrimary: $valuePrimary, ')
          ..write('valueSecondary: $valueSecondary, ')
          ..write('achievedAtMs: $achievedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BodyMeasurementsTable extends BodyMeasurements
    with TableInfo<$BodyMeasurementsTable, BodyMeasurement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BodyMeasurementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _measuredAtMsMeta = const VerificationMeta(
    'measuredAtMs',
  );
  @override
  late final GeneratedColumn<int> measuredAtMs = GeneratedColumn<int>(
    'measured_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyWeightGramsMeta = const VerificationMeta(
    'bodyWeightGrams',
  );
  @override
  late final GeneratedColumn<int> bodyWeightGrams = GeneratedColumn<int>(
    'body_weight_grams',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyFatBasisPointsMeta =
      const VerificationMeta('bodyFatBasisPoints');
  @override
  late final GeneratedColumn<int> bodyFatBasisPoints = GeneratedColumn<int>(
    'body_fat_basis_points',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _neckMmMeta = const VerificationMeta('neckMm');
  @override
  late final GeneratedColumn<int> neckMm = GeneratedColumn<int>(
    'neck_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _shouldersMmMeta = const VerificationMeta(
    'shouldersMm',
  );
  @override
  late final GeneratedColumn<int> shouldersMm = GeneratedColumn<int>(
    'shoulders_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _chestMmMeta = const VerificationMeta(
    'chestMm',
  );
  @override
  late final GeneratedColumn<int> chestMm = GeneratedColumn<int>(
    'chest_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _leftBicepsMmMeta = const VerificationMeta(
    'leftBicepsMm',
  );
  @override
  late final GeneratedColumn<int> leftBicepsMm = GeneratedColumn<int>(
    'left_biceps_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rightBicepsMmMeta = const VerificationMeta(
    'rightBicepsMm',
  );
  @override
  late final GeneratedColumn<int> rightBicepsMm = GeneratedColumn<int>(
    'right_biceps_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _leftForearmMmMeta = const VerificationMeta(
    'leftForearmMm',
  );
  @override
  late final GeneratedColumn<int> leftForearmMm = GeneratedColumn<int>(
    'left_forearm_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rightForearmMmMeta = const VerificationMeta(
    'rightForearmMm',
  );
  @override
  late final GeneratedColumn<int> rightForearmMm = GeneratedColumn<int>(
    'right_forearm_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _waistMmMeta = const VerificationMeta(
    'waistMm',
  );
  @override
  late final GeneratedColumn<int> waistMm = GeneratedColumn<int>(
    'waist_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _abdomenMmMeta = const VerificationMeta(
    'abdomenMm',
  );
  @override
  late final GeneratedColumn<int> abdomenMm = GeneratedColumn<int>(
    'abdomen_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hipsMmMeta = const VerificationMeta('hipsMm');
  @override
  late final GeneratedColumn<int> hipsMm = GeneratedColumn<int>(
    'hips_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _leftThighMmMeta = const VerificationMeta(
    'leftThighMm',
  );
  @override
  late final GeneratedColumn<int> leftThighMm = GeneratedColumn<int>(
    'left_thigh_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rightThighMmMeta = const VerificationMeta(
    'rightThighMm',
  );
  @override
  late final GeneratedColumn<int> rightThighMm = GeneratedColumn<int>(
    'right_thigh_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _leftCalfMmMeta = const VerificationMeta(
    'leftCalfMm',
  );
  @override
  late final GeneratedColumn<int> leftCalfMm = GeneratedColumn<int>(
    'left_calf_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rightCalfMmMeta = const VerificationMeta(
    'rightCalfMm',
  );
  @override
  late final GeneratedColumn<int> rightCalfMm = GeneratedColumn<int>(
    'right_calf_mm',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    measuredAtMs,
    bodyWeightGrams,
    bodyFatBasisPoints,
    neckMm,
    shouldersMm,
    chestMm,
    leftBicepsMm,
    rightBicepsMm,
    leftForearmMm,
    rightForearmMm,
    waistMm,
    abdomenMm,
    hipsMm,
    leftThighMm,
    rightThighMm,
    leftCalfMm,
    rightCalfMm,
    notes,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'body_measurements';
  @override
  VerificationContext validateIntegrity(
    Insertable<BodyMeasurement> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('measured_at_ms')) {
      context.handle(
        _measuredAtMsMeta,
        measuredAtMs.isAcceptableOrUnknown(
          data['measured_at_ms']!,
          _measuredAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_measuredAtMsMeta);
    }
    if (data.containsKey('body_weight_grams')) {
      context.handle(
        _bodyWeightGramsMeta,
        bodyWeightGrams.isAcceptableOrUnknown(
          data['body_weight_grams']!,
          _bodyWeightGramsMeta,
        ),
      );
    }
    if (data.containsKey('body_fat_basis_points')) {
      context.handle(
        _bodyFatBasisPointsMeta,
        bodyFatBasisPoints.isAcceptableOrUnknown(
          data['body_fat_basis_points']!,
          _bodyFatBasisPointsMeta,
        ),
      );
    }
    if (data.containsKey('neck_mm')) {
      context.handle(
        _neckMmMeta,
        neckMm.isAcceptableOrUnknown(data['neck_mm']!, _neckMmMeta),
      );
    }
    if (data.containsKey('shoulders_mm')) {
      context.handle(
        _shouldersMmMeta,
        shouldersMm.isAcceptableOrUnknown(
          data['shoulders_mm']!,
          _shouldersMmMeta,
        ),
      );
    }
    if (data.containsKey('chest_mm')) {
      context.handle(
        _chestMmMeta,
        chestMm.isAcceptableOrUnknown(data['chest_mm']!, _chestMmMeta),
      );
    }
    if (data.containsKey('left_biceps_mm')) {
      context.handle(
        _leftBicepsMmMeta,
        leftBicepsMm.isAcceptableOrUnknown(
          data['left_biceps_mm']!,
          _leftBicepsMmMeta,
        ),
      );
    }
    if (data.containsKey('right_biceps_mm')) {
      context.handle(
        _rightBicepsMmMeta,
        rightBicepsMm.isAcceptableOrUnknown(
          data['right_biceps_mm']!,
          _rightBicepsMmMeta,
        ),
      );
    }
    if (data.containsKey('left_forearm_mm')) {
      context.handle(
        _leftForearmMmMeta,
        leftForearmMm.isAcceptableOrUnknown(
          data['left_forearm_mm']!,
          _leftForearmMmMeta,
        ),
      );
    }
    if (data.containsKey('right_forearm_mm')) {
      context.handle(
        _rightForearmMmMeta,
        rightForearmMm.isAcceptableOrUnknown(
          data['right_forearm_mm']!,
          _rightForearmMmMeta,
        ),
      );
    }
    if (data.containsKey('waist_mm')) {
      context.handle(
        _waistMmMeta,
        waistMm.isAcceptableOrUnknown(data['waist_mm']!, _waistMmMeta),
      );
    }
    if (data.containsKey('abdomen_mm')) {
      context.handle(
        _abdomenMmMeta,
        abdomenMm.isAcceptableOrUnknown(data['abdomen_mm']!, _abdomenMmMeta),
      );
    }
    if (data.containsKey('hips_mm')) {
      context.handle(
        _hipsMmMeta,
        hipsMm.isAcceptableOrUnknown(data['hips_mm']!, _hipsMmMeta),
      );
    }
    if (data.containsKey('left_thigh_mm')) {
      context.handle(
        _leftThighMmMeta,
        leftThighMm.isAcceptableOrUnknown(
          data['left_thigh_mm']!,
          _leftThighMmMeta,
        ),
      );
    }
    if (data.containsKey('right_thigh_mm')) {
      context.handle(
        _rightThighMmMeta,
        rightThighMm.isAcceptableOrUnknown(
          data['right_thigh_mm']!,
          _rightThighMmMeta,
        ),
      );
    }
    if (data.containsKey('left_calf_mm')) {
      context.handle(
        _leftCalfMmMeta,
        leftCalfMm.isAcceptableOrUnknown(
          data['left_calf_mm']!,
          _leftCalfMmMeta,
        ),
      );
    }
    if (data.containsKey('right_calf_mm')) {
      context.handle(
        _rightCalfMmMeta,
        rightCalfMm.isAcceptableOrUnknown(
          data['right_calf_mm']!,
          _rightCalfMmMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BodyMeasurement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BodyMeasurement(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      measuredAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}measured_at_ms'],
      )!,
      bodyWeightGrams: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}body_weight_grams'],
      ),
      bodyFatBasisPoints: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}body_fat_basis_points'],
      ),
      neckMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}neck_mm'],
      ),
      shouldersMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shoulders_mm'],
      ),
      chestMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chest_mm'],
      ),
      leftBicepsMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}left_biceps_mm'],
      ),
      rightBicepsMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}right_biceps_mm'],
      ),
      leftForearmMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}left_forearm_mm'],
      ),
      rightForearmMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}right_forearm_mm'],
      ),
      waistMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}waist_mm'],
      ),
      abdomenMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}abdomen_mm'],
      ),
      hipsMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hips_mm'],
      ),
      leftThighMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}left_thigh_mm'],
      ),
      rightThighMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}right_thigh_mm'],
      ),
      leftCalfMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}left_calf_mm'],
      ),
      rightCalfMm: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}right_calf_mm'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $BodyMeasurementsTable createAlias(String alias) {
    return $BodyMeasurementsTable(attachedDatabase, alias);
  }
}

class BodyMeasurement extends DataClass implements Insertable<BodyMeasurement> {
  final String id;
  final int measuredAtMs;
  final int? bodyWeightGrams;
  final int? bodyFatBasisPoints;
  final int? neckMm;
  final int? shouldersMm;
  final int? chestMm;
  final int? leftBicepsMm;
  final int? rightBicepsMm;
  final int? leftForearmMm;
  final int? rightForearmMm;
  final int? waistMm;
  final int? abdomenMm;
  final int? hipsMm;
  final int? leftThighMm;
  final int? rightThighMm;
  final int? leftCalfMm;
  final int? rightCalfMm;
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;
  const BodyMeasurement({
    required this.id,
    required this.measuredAtMs,
    this.bodyWeightGrams,
    this.bodyFatBasisPoints,
    this.neckMm,
    this.shouldersMm,
    this.chestMm,
    this.leftBicepsMm,
    this.rightBicepsMm,
    this.leftForearmMm,
    this.rightForearmMm,
    this.waistMm,
    this.abdomenMm,
    this.hipsMm,
    this.leftThighMm,
    this.rightThighMm,
    this.leftCalfMm,
    this.rightCalfMm,
    required this.notes,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['measured_at_ms'] = Variable<int>(measuredAtMs);
    if (!nullToAbsent || bodyWeightGrams != null) {
      map['body_weight_grams'] = Variable<int>(bodyWeightGrams);
    }
    if (!nullToAbsent || bodyFatBasisPoints != null) {
      map['body_fat_basis_points'] = Variable<int>(bodyFatBasisPoints);
    }
    if (!nullToAbsent || neckMm != null) {
      map['neck_mm'] = Variable<int>(neckMm);
    }
    if (!nullToAbsent || shouldersMm != null) {
      map['shoulders_mm'] = Variable<int>(shouldersMm);
    }
    if (!nullToAbsent || chestMm != null) {
      map['chest_mm'] = Variable<int>(chestMm);
    }
    if (!nullToAbsent || leftBicepsMm != null) {
      map['left_biceps_mm'] = Variable<int>(leftBicepsMm);
    }
    if (!nullToAbsent || rightBicepsMm != null) {
      map['right_biceps_mm'] = Variable<int>(rightBicepsMm);
    }
    if (!nullToAbsent || leftForearmMm != null) {
      map['left_forearm_mm'] = Variable<int>(leftForearmMm);
    }
    if (!nullToAbsent || rightForearmMm != null) {
      map['right_forearm_mm'] = Variable<int>(rightForearmMm);
    }
    if (!nullToAbsent || waistMm != null) {
      map['waist_mm'] = Variable<int>(waistMm);
    }
    if (!nullToAbsent || abdomenMm != null) {
      map['abdomen_mm'] = Variable<int>(abdomenMm);
    }
    if (!nullToAbsent || hipsMm != null) {
      map['hips_mm'] = Variable<int>(hipsMm);
    }
    if (!nullToAbsent || leftThighMm != null) {
      map['left_thigh_mm'] = Variable<int>(leftThighMm);
    }
    if (!nullToAbsent || rightThighMm != null) {
      map['right_thigh_mm'] = Variable<int>(rightThighMm);
    }
    if (!nullToAbsent || leftCalfMm != null) {
      map['left_calf_mm'] = Variable<int>(leftCalfMm);
    }
    if (!nullToAbsent || rightCalfMm != null) {
      map['right_calf_mm'] = Variable<int>(rightCalfMm);
    }
    map['notes'] = Variable<String>(notes);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  BodyMeasurementsCompanion toCompanion(bool nullToAbsent) {
    return BodyMeasurementsCompanion(
      id: Value(id),
      measuredAtMs: Value(measuredAtMs),
      bodyWeightGrams: bodyWeightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyWeightGrams),
      bodyFatBasisPoints: bodyFatBasisPoints == null && nullToAbsent
          ? const Value.absent()
          : Value(bodyFatBasisPoints),
      neckMm: neckMm == null && nullToAbsent
          ? const Value.absent()
          : Value(neckMm),
      shouldersMm: shouldersMm == null && nullToAbsent
          ? const Value.absent()
          : Value(shouldersMm),
      chestMm: chestMm == null && nullToAbsent
          ? const Value.absent()
          : Value(chestMm),
      leftBicepsMm: leftBicepsMm == null && nullToAbsent
          ? const Value.absent()
          : Value(leftBicepsMm),
      rightBicepsMm: rightBicepsMm == null && nullToAbsent
          ? const Value.absent()
          : Value(rightBicepsMm),
      leftForearmMm: leftForearmMm == null && nullToAbsent
          ? const Value.absent()
          : Value(leftForearmMm),
      rightForearmMm: rightForearmMm == null && nullToAbsent
          ? const Value.absent()
          : Value(rightForearmMm),
      waistMm: waistMm == null && nullToAbsent
          ? const Value.absent()
          : Value(waistMm),
      abdomenMm: abdomenMm == null && nullToAbsent
          ? const Value.absent()
          : Value(abdomenMm),
      hipsMm: hipsMm == null && nullToAbsent
          ? const Value.absent()
          : Value(hipsMm),
      leftThighMm: leftThighMm == null && nullToAbsent
          ? const Value.absent()
          : Value(leftThighMm),
      rightThighMm: rightThighMm == null && nullToAbsent
          ? const Value.absent()
          : Value(rightThighMm),
      leftCalfMm: leftCalfMm == null && nullToAbsent
          ? const Value.absent()
          : Value(leftCalfMm),
      rightCalfMm: rightCalfMm == null && nullToAbsent
          ? const Value.absent()
          : Value(rightCalfMm),
      notes: Value(notes),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory BodyMeasurement.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BodyMeasurement(
      id: serializer.fromJson<String>(json['id']),
      measuredAtMs: serializer.fromJson<int>(json['measuredAtMs']),
      bodyWeightGrams: serializer.fromJson<int?>(json['bodyWeightGrams']),
      bodyFatBasisPoints: serializer.fromJson<int?>(json['bodyFatBasisPoints']),
      neckMm: serializer.fromJson<int?>(json['neckMm']),
      shouldersMm: serializer.fromJson<int?>(json['shouldersMm']),
      chestMm: serializer.fromJson<int?>(json['chestMm']),
      leftBicepsMm: serializer.fromJson<int?>(json['leftBicepsMm']),
      rightBicepsMm: serializer.fromJson<int?>(json['rightBicepsMm']),
      leftForearmMm: serializer.fromJson<int?>(json['leftForearmMm']),
      rightForearmMm: serializer.fromJson<int?>(json['rightForearmMm']),
      waistMm: serializer.fromJson<int?>(json['waistMm']),
      abdomenMm: serializer.fromJson<int?>(json['abdomenMm']),
      hipsMm: serializer.fromJson<int?>(json['hipsMm']),
      leftThighMm: serializer.fromJson<int?>(json['leftThighMm']),
      rightThighMm: serializer.fromJson<int?>(json['rightThighMm']),
      leftCalfMm: serializer.fromJson<int?>(json['leftCalfMm']),
      rightCalfMm: serializer.fromJson<int?>(json['rightCalfMm']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'measuredAtMs': serializer.toJson<int>(measuredAtMs),
      'bodyWeightGrams': serializer.toJson<int?>(bodyWeightGrams),
      'bodyFatBasisPoints': serializer.toJson<int?>(bodyFatBasisPoints),
      'neckMm': serializer.toJson<int?>(neckMm),
      'shouldersMm': serializer.toJson<int?>(shouldersMm),
      'chestMm': serializer.toJson<int?>(chestMm),
      'leftBicepsMm': serializer.toJson<int?>(leftBicepsMm),
      'rightBicepsMm': serializer.toJson<int?>(rightBicepsMm),
      'leftForearmMm': serializer.toJson<int?>(leftForearmMm),
      'rightForearmMm': serializer.toJson<int?>(rightForearmMm),
      'waistMm': serializer.toJson<int?>(waistMm),
      'abdomenMm': serializer.toJson<int?>(abdomenMm),
      'hipsMm': serializer.toJson<int?>(hipsMm),
      'leftThighMm': serializer.toJson<int?>(leftThighMm),
      'rightThighMm': serializer.toJson<int?>(rightThighMm),
      'leftCalfMm': serializer.toJson<int?>(leftCalfMm),
      'rightCalfMm': serializer.toJson<int?>(rightCalfMm),
      'notes': serializer.toJson<String>(notes),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  BodyMeasurement copyWith({
    String? id,
    int? measuredAtMs,
    Value<int?> bodyWeightGrams = const Value.absent(),
    Value<int?> bodyFatBasisPoints = const Value.absent(),
    Value<int?> neckMm = const Value.absent(),
    Value<int?> shouldersMm = const Value.absent(),
    Value<int?> chestMm = const Value.absent(),
    Value<int?> leftBicepsMm = const Value.absent(),
    Value<int?> rightBicepsMm = const Value.absent(),
    Value<int?> leftForearmMm = const Value.absent(),
    Value<int?> rightForearmMm = const Value.absent(),
    Value<int?> waistMm = const Value.absent(),
    Value<int?> abdomenMm = const Value.absent(),
    Value<int?> hipsMm = const Value.absent(),
    Value<int?> leftThighMm = const Value.absent(),
    Value<int?> rightThighMm = const Value.absent(),
    Value<int?> leftCalfMm = const Value.absent(),
    Value<int?> rightCalfMm = const Value.absent(),
    String? notes,
    int? createdAtMs,
    int? updatedAtMs,
  }) => BodyMeasurement(
    id: id ?? this.id,
    measuredAtMs: measuredAtMs ?? this.measuredAtMs,
    bodyWeightGrams: bodyWeightGrams.present
        ? bodyWeightGrams.value
        : this.bodyWeightGrams,
    bodyFatBasisPoints: bodyFatBasisPoints.present
        ? bodyFatBasisPoints.value
        : this.bodyFatBasisPoints,
    neckMm: neckMm.present ? neckMm.value : this.neckMm,
    shouldersMm: shouldersMm.present ? shouldersMm.value : this.shouldersMm,
    chestMm: chestMm.present ? chestMm.value : this.chestMm,
    leftBicepsMm: leftBicepsMm.present ? leftBicepsMm.value : this.leftBicepsMm,
    rightBicepsMm: rightBicepsMm.present
        ? rightBicepsMm.value
        : this.rightBicepsMm,
    leftForearmMm: leftForearmMm.present
        ? leftForearmMm.value
        : this.leftForearmMm,
    rightForearmMm: rightForearmMm.present
        ? rightForearmMm.value
        : this.rightForearmMm,
    waistMm: waistMm.present ? waistMm.value : this.waistMm,
    abdomenMm: abdomenMm.present ? abdomenMm.value : this.abdomenMm,
    hipsMm: hipsMm.present ? hipsMm.value : this.hipsMm,
    leftThighMm: leftThighMm.present ? leftThighMm.value : this.leftThighMm,
    rightThighMm: rightThighMm.present ? rightThighMm.value : this.rightThighMm,
    leftCalfMm: leftCalfMm.present ? leftCalfMm.value : this.leftCalfMm,
    rightCalfMm: rightCalfMm.present ? rightCalfMm.value : this.rightCalfMm,
    notes: notes ?? this.notes,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  BodyMeasurement copyWithCompanion(BodyMeasurementsCompanion data) {
    return BodyMeasurement(
      id: data.id.present ? data.id.value : this.id,
      measuredAtMs: data.measuredAtMs.present
          ? data.measuredAtMs.value
          : this.measuredAtMs,
      bodyWeightGrams: data.bodyWeightGrams.present
          ? data.bodyWeightGrams.value
          : this.bodyWeightGrams,
      bodyFatBasisPoints: data.bodyFatBasisPoints.present
          ? data.bodyFatBasisPoints.value
          : this.bodyFatBasisPoints,
      neckMm: data.neckMm.present ? data.neckMm.value : this.neckMm,
      shouldersMm: data.shouldersMm.present
          ? data.shouldersMm.value
          : this.shouldersMm,
      chestMm: data.chestMm.present ? data.chestMm.value : this.chestMm,
      leftBicepsMm: data.leftBicepsMm.present
          ? data.leftBicepsMm.value
          : this.leftBicepsMm,
      rightBicepsMm: data.rightBicepsMm.present
          ? data.rightBicepsMm.value
          : this.rightBicepsMm,
      leftForearmMm: data.leftForearmMm.present
          ? data.leftForearmMm.value
          : this.leftForearmMm,
      rightForearmMm: data.rightForearmMm.present
          ? data.rightForearmMm.value
          : this.rightForearmMm,
      waistMm: data.waistMm.present ? data.waistMm.value : this.waistMm,
      abdomenMm: data.abdomenMm.present ? data.abdomenMm.value : this.abdomenMm,
      hipsMm: data.hipsMm.present ? data.hipsMm.value : this.hipsMm,
      leftThighMm: data.leftThighMm.present
          ? data.leftThighMm.value
          : this.leftThighMm,
      rightThighMm: data.rightThighMm.present
          ? data.rightThighMm.value
          : this.rightThighMm,
      leftCalfMm: data.leftCalfMm.present
          ? data.leftCalfMm.value
          : this.leftCalfMm,
      rightCalfMm: data.rightCalfMm.present
          ? data.rightCalfMm.value
          : this.rightCalfMm,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BodyMeasurement(')
          ..write('id: $id, ')
          ..write('measuredAtMs: $measuredAtMs, ')
          ..write('bodyWeightGrams: $bodyWeightGrams, ')
          ..write('bodyFatBasisPoints: $bodyFatBasisPoints, ')
          ..write('neckMm: $neckMm, ')
          ..write('shouldersMm: $shouldersMm, ')
          ..write('chestMm: $chestMm, ')
          ..write('leftBicepsMm: $leftBicepsMm, ')
          ..write('rightBicepsMm: $rightBicepsMm, ')
          ..write('leftForearmMm: $leftForearmMm, ')
          ..write('rightForearmMm: $rightForearmMm, ')
          ..write('waistMm: $waistMm, ')
          ..write('abdomenMm: $abdomenMm, ')
          ..write('hipsMm: $hipsMm, ')
          ..write('leftThighMm: $leftThighMm, ')
          ..write('rightThighMm: $rightThighMm, ')
          ..write('leftCalfMm: $leftCalfMm, ')
          ..write('rightCalfMm: $rightCalfMm, ')
          ..write('notes: $notes, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    measuredAtMs,
    bodyWeightGrams,
    bodyFatBasisPoints,
    neckMm,
    shouldersMm,
    chestMm,
    leftBicepsMm,
    rightBicepsMm,
    leftForearmMm,
    rightForearmMm,
    waistMm,
    abdomenMm,
    hipsMm,
    leftThighMm,
    rightThighMm,
    leftCalfMm,
    rightCalfMm,
    notes,
    createdAtMs,
    updatedAtMs,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BodyMeasurement &&
          other.id == this.id &&
          other.measuredAtMs == this.measuredAtMs &&
          other.bodyWeightGrams == this.bodyWeightGrams &&
          other.bodyFatBasisPoints == this.bodyFatBasisPoints &&
          other.neckMm == this.neckMm &&
          other.shouldersMm == this.shouldersMm &&
          other.chestMm == this.chestMm &&
          other.leftBicepsMm == this.leftBicepsMm &&
          other.rightBicepsMm == this.rightBicepsMm &&
          other.leftForearmMm == this.leftForearmMm &&
          other.rightForearmMm == this.rightForearmMm &&
          other.waistMm == this.waistMm &&
          other.abdomenMm == this.abdomenMm &&
          other.hipsMm == this.hipsMm &&
          other.leftThighMm == this.leftThighMm &&
          other.rightThighMm == this.rightThighMm &&
          other.leftCalfMm == this.leftCalfMm &&
          other.rightCalfMm == this.rightCalfMm &&
          other.notes == this.notes &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class BodyMeasurementsCompanion extends UpdateCompanion<BodyMeasurement> {
  final Value<String> id;
  final Value<int> measuredAtMs;
  final Value<int?> bodyWeightGrams;
  final Value<int?> bodyFatBasisPoints;
  final Value<int?> neckMm;
  final Value<int?> shouldersMm;
  final Value<int?> chestMm;
  final Value<int?> leftBicepsMm;
  final Value<int?> rightBicepsMm;
  final Value<int?> leftForearmMm;
  final Value<int?> rightForearmMm;
  final Value<int?> waistMm;
  final Value<int?> abdomenMm;
  final Value<int?> hipsMm;
  final Value<int?> leftThighMm;
  final Value<int?> rightThighMm;
  final Value<int?> leftCalfMm;
  final Value<int?> rightCalfMm;
  final Value<String> notes;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const BodyMeasurementsCompanion({
    this.id = const Value.absent(),
    this.measuredAtMs = const Value.absent(),
    this.bodyWeightGrams = const Value.absent(),
    this.bodyFatBasisPoints = const Value.absent(),
    this.neckMm = const Value.absent(),
    this.shouldersMm = const Value.absent(),
    this.chestMm = const Value.absent(),
    this.leftBicepsMm = const Value.absent(),
    this.rightBicepsMm = const Value.absent(),
    this.leftForearmMm = const Value.absent(),
    this.rightForearmMm = const Value.absent(),
    this.waistMm = const Value.absent(),
    this.abdomenMm = const Value.absent(),
    this.hipsMm = const Value.absent(),
    this.leftThighMm = const Value.absent(),
    this.rightThighMm = const Value.absent(),
    this.leftCalfMm = const Value.absent(),
    this.rightCalfMm = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BodyMeasurementsCompanion.insert({
    required String id,
    required int measuredAtMs,
    this.bodyWeightGrams = const Value.absent(),
    this.bodyFatBasisPoints = const Value.absent(),
    this.neckMm = const Value.absent(),
    this.shouldersMm = const Value.absent(),
    this.chestMm = const Value.absent(),
    this.leftBicepsMm = const Value.absent(),
    this.rightBicepsMm = const Value.absent(),
    this.leftForearmMm = const Value.absent(),
    this.rightForearmMm = const Value.absent(),
    this.waistMm = const Value.absent(),
    this.abdomenMm = const Value.absent(),
    this.hipsMm = const Value.absent(),
    this.leftThighMm = const Value.absent(),
    this.rightThighMm = const Value.absent(),
    this.leftCalfMm = const Value.absent(),
    this.rightCalfMm = const Value.absent(),
    this.notes = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       measuredAtMs = Value(measuredAtMs),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<BodyMeasurement> custom({
    Expression<String>? id,
    Expression<int>? measuredAtMs,
    Expression<int>? bodyWeightGrams,
    Expression<int>? bodyFatBasisPoints,
    Expression<int>? neckMm,
    Expression<int>? shouldersMm,
    Expression<int>? chestMm,
    Expression<int>? leftBicepsMm,
    Expression<int>? rightBicepsMm,
    Expression<int>? leftForearmMm,
    Expression<int>? rightForearmMm,
    Expression<int>? waistMm,
    Expression<int>? abdomenMm,
    Expression<int>? hipsMm,
    Expression<int>? leftThighMm,
    Expression<int>? rightThighMm,
    Expression<int>? leftCalfMm,
    Expression<int>? rightCalfMm,
    Expression<String>? notes,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (measuredAtMs != null) 'measured_at_ms': measuredAtMs,
      if (bodyWeightGrams != null) 'body_weight_grams': bodyWeightGrams,
      if (bodyFatBasisPoints != null)
        'body_fat_basis_points': bodyFatBasisPoints,
      if (neckMm != null) 'neck_mm': neckMm,
      if (shouldersMm != null) 'shoulders_mm': shouldersMm,
      if (chestMm != null) 'chest_mm': chestMm,
      if (leftBicepsMm != null) 'left_biceps_mm': leftBicepsMm,
      if (rightBicepsMm != null) 'right_biceps_mm': rightBicepsMm,
      if (leftForearmMm != null) 'left_forearm_mm': leftForearmMm,
      if (rightForearmMm != null) 'right_forearm_mm': rightForearmMm,
      if (waistMm != null) 'waist_mm': waistMm,
      if (abdomenMm != null) 'abdomen_mm': abdomenMm,
      if (hipsMm != null) 'hips_mm': hipsMm,
      if (leftThighMm != null) 'left_thigh_mm': leftThighMm,
      if (rightThighMm != null) 'right_thigh_mm': rightThighMm,
      if (leftCalfMm != null) 'left_calf_mm': leftCalfMm,
      if (rightCalfMm != null) 'right_calf_mm': rightCalfMm,
      if (notes != null) 'notes': notes,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BodyMeasurementsCompanion copyWith({
    Value<String>? id,
    Value<int>? measuredAtMs,
    Value<int?>? bodyWeightGrams,
    Value<int?>? bodyFatBasisPoints,
    Value<int?>? neckMm,
    Value<int?>? shouldersMm,
    Value<int?>? chestMm,
    Value<int?>? leftBicepsMm,
    Value<int?>? rightBicepsMm,
    Value<int?>? leftForearmMm,
    Value<int?>? rightForearmMm,
    Value<int?>? waistMm,
    Value<int?>? abdomenMm,
    Value<int?>? hipsMm,
    Value<int?>? leftThighMm,
    Value<int?>? rightThighMm,
    Value<int?>? leftCalfMm,
    Value<int?>? rightCalfMm,
    Value<String>? notes,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return BodyMeasurementsCompanion(
      id: id ?? this.id,
      measuredAtMs: measuredAtMs ?? this.measuredAtMs,
      bodyWeightGrams: bodyWeightGrams ?? this.bodyWeightGrams,
      bodyFatBasisPoints: bodyFatBasisPoints ?? this.bodyFatBasisPoints,
      neckMm: neckMm ?? this.neckMm,
      shouldersMm: shouldersMm ?? this.shouldersMm,
      chestMm: chestMm ?? this.chestMm,
      leftBicepsMm: leftBicepsMm ?? this.leftBicepsMm,
      rightBicepsMm: rightBicepsMm ?? this.rightBicepsMm,
      leftForearmMm: leftForearmMm ?? this.leftForearmMm,
      rightForearmMm: rightForearmMm ?? this.rightForearmMm,
      waistMm: waistMm ?? this.waistMm,
      abdomenMm: abdomenMm ?? this.abdomenMm,
      hipsMm: hipsMm ?? this.hipsMm,
      leftThighMm: leftThighMm ?? this.leftThighMm,
      rightThighMm: rightThighMm ?? this.rightThighMm,
      leftCalfMm: leftCalfMm ?? this.leftCalfMm,
      rightCalfMm: rightCalfMm ?? this.rightCalfMm,
      notes: notes ?? this.notes,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (measuredAtMs.present) {
      map['measured_at_ms'] = Variable<int>(measuredAtMs.value);
    }
    if (bodyWeightGrams.present) {
      map['body_weight_grams'] = Variable<int>(bodyWeightGrams.value);
    }
    if (bodyFatBasisPoints.present) {
      map['body_fat_basis_points'] = Variable<int>(bodyFatBasisPoints.value);
    }
    if (neckMm.present) {
      map['neck_mm'] = Variable<int>(neckMm.value);
    }
    if (shouldersMm.present) {
      map['shoulders_mm'] = Variable<int>(shouldersMm.value);
    }
    if (chestMm.present) {
      map['chest_mm'] = Variable<int>(chestMm.value);
    }
    if (leftBicepsMm.present) {
      map['left_biceps_mm'] = Variable<int>(leftBicepsMm.value);
    }
    if (rightBicepsMm.present) {
      map['right_biceps_mm'] = Variable<int>(rightBicepsMm.value);
    }
    if (leftForearmMm.present) {
      map['left_forearm_mm'] = Variable<int>(leftForearmMm.value);
    }
    if (rightForearmMm.present) {
      map['right_forearm_mm'] = Variable<int>(rightForearmMm.value);
    }
    if (waistMm.present) {
      map['waist_mm'] = Variable<int>(waistMm.value);
    }
    if (abdomenMm.present) {
      map['abdomen_mm'] = Variable<int>(abdomenMm.value);
    }
    if (hipsMm.present) {
      map['hips_mm'] = Variable<int>(hipsMm.value);
    }
    if (leftThighMm.present) {
      map['left_thigh_mm'] = Variable<int>(leftThighMm.value);
    }
    if (rightThighMm.present) {
      map['right_thigh_mm'] = Variable<int>(rightThighMm.value);
    }
    if (leftCalfMm.present) {
      map['left_calf_mm'] = Variable<int>(leftCalfMm.value);
    }
    if (rightCalfMm.present) {
      map['right_calf_mm'] = Variable<int>(rightCalfMm.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BodyMeasurementsCompanion(')
          ..write('id: $id, ')
          ..write('measuredAtMs: $measuredAtMs, ')
          ..write('bodyWeightGrams: $bodyWeightGrams, ')
          ..write('bodyFatBasisPoints: $bodyFatBasisPoints, ')
          ..write('neckMm: $neckMm, ')
          ..write('shouldersMm: $shouldersMm, ')
          ..write('chestMm: $chestMm, ')
          ..write('leftBicepsMm: $leftBicepsMm, ')
          ..write('rightBicepsMm: $rightBicepsMm, ')
          ..write('leftForearmMm: $leftForearmMm, ')
          ..write('rightForearmMm: $rightForearmMm, ')
          ..write('waistMm: $waistMm, ')
          ..write('abdomenMm: $abdomenMm, ')
          ..write('hipsMm: $hipsMm, ')
          ..write('leftThighMm: $leftThighMm, ')
          ..write('rightThighMm: $rightThighMm, ')
          ..write('leftCalfMm: $leftCalfMm, ')
          ..write('rightCalfMm: $rightCalfMm, ')
          ..write('notes: $notes, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProgressPhotosTable extends ProgressPhotos
    with TableInfo<$ProgressPhotosTable, ProgressPhoto> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressPhotosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _measurementIdMeta = const VerificationMeta(
    'measurementId',
  );
  @override
  late final GeneratedColumn<String> measurementId = GeneratedColumn<String>(
    'measurement_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES body_measurements (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _takenAtMsMeta = const VerificationMeta(
    'takenAtMs',
  );
  @override
  late final GeneratedColumn<int> takenAtMs = GeneratedColumn<int>(
    'taken_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _poseCategoryMeta = const VerificationMeta(
    'poseCategory',
  );
  @override
  late final GeneratedColumn<String> poseCategory = GeneratedColumn<String>(
    'pose_category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('front'),
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    measurementId,
    takenAtMs,
    poseCategory,
    filePath,
    notes,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress_photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProgressPhoto> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('measurement_id')) {
      context.handle(
        _measurementIdMeta,
        measurementId.isAcceptableOrUnknown(
          data['measurement_id']!,
          _measurementIdMeta,
        ),
      );
    }
    if (data.containsKey('taken_at_ms')) {
      context.handle(
        _takenAtMsMeta,
        takenAtMs.isAcceptableOrUnknown(data['taken_at_ms']!, _takenAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_takenAtMsMeta);
    }
    if (data.containsKey('pose_category')) {
      context.handle(
        _poseCategoryMeta,
        poseCategory.isAcceptableOrUnknown(
          data['pose_category']!,
          _poseCategoryMeta,
        ),
      );
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ProgressPhoto map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressPhoto(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      measurementId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}measurement_id'],
      ),
      takenAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}taken_at_ms'],
      )!,
      poseCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pose_category'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $ProgressPhotosTable createAlias(String alias) {
    return $ProgressPhotosTable(attachedDatabase, alias);
  }
}

class ProgressPhoto extends DataClass implements Insertable<ProgressPhoto> {
  final String id;
  final String? measurementId;
  final int takenAtMs;
  final String poseCategory;
  final String filePath;
  final String notes;
  final int createdAtMs;
  final int updatedAtMs;
  const ProgressPhoto({
    required this.id,
    this.measurementId,
    required this.takenAtMs,
    required this.poseCategory,
    required this.filePath,
    required this.notes,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || measurementId != null) {
      map['measurement_id'] = Variable<String>(measurementId);
    }
    map['taken_at_ms'] = Variable<int>(takenAtMs);
    map['pose_category'] = Variable<String>(poseCategory);
    map['file_path'] = Variable<String>(filePath);
    map['notes'] = Variable<String>(notes);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  ProgressPhotosCompanion toCompanion(bool nullToAbsent) {
    return ProgressPhotosCompanion(
      id: Value(id),
      measurementId: measurementId == null && nullToAbsent
          ? const Value.absent()
          : Value(measurementId),
      takenAtMs: Value(takenAtMs),
      poseCategory: Value(poseCategory),
      filePath: Value(filePath),
      notes: Value(notes),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory ProgressPhoto.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressPhoto(
      id: serializer.fromJson<String>(json['id']),
      measurementId: serializer.fromJson<String?>(json['measurementId']),
      takenAtMs: serializer.fromJson<int>(json['takenAtMs']),
      poseCategory: serializer.fromJson<String>(json['poseCategory']),
      filePath: serializer.fromJson<String>(json['filePath']),
      notes: serializer.fromJson<String>(json['notes']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'measurementId': serializer.toJson<String?>(measurementId),
      'takenAtMs': serializer.toJson<int>(takenAtMs),
      'poseCategory': serializer.toJson<String>(poseCategory),
      'filePath': serializer.toJson<String>(filePath),
      'notes': serializer.toJson<String>(notes),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  ProgressPhoto copyWith({
    String? id,
    Value<String?> measurementId = const Value.absent(),
    int? takenAtMs,
    String? poseCategory,
    String? filePath,
    String? notes,
    int? createdAtMs,
    int? updatedAtMs,
  }) => ProgressPhoto(
    id: id ?? this.id,
    measurementId: measurementId.present
        ? measurementId.value
        : this.measurementId,
    takenAtMs: takenAtMs ?? this.takenAtMs,
    poseCategory: poseCategory ?? this.poseCategory,
    filePath: filePath ?? this.filePath,
    notes: notes ?? this.notes,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  ProgressPhoto copyWithCompanion(ProgressPhotosCompanion data) {
    return ProgressPhoto(
      id: data.id.present ? data.id.value : this.id,
      measurementId: data.measurementId.present
          ? data.measurementId.value
          : this.measurementId,
      takenAtMs: data.takenAtMs.present ? data.takenAtMs.value : this.takenAtMs,
      poseCategory: data.poseCategory.present
          ? data.poseCategory.value
          : this.poseCategory,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressPhoto(')
          ..write('id: $id, ')
          ..write('measurementId: $measurementId, ')
          ..write('takenAtMs: $takenAtMs, ')
          ..write('poseCategory: $poseCategory, ')
          ..write('filePath: $filePath, ')
          ..write('notes: $notes, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    measurementId,
    takenAtMs,
    poseCategory,
    filePath,
    notes,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressPhoto &&
          other.id == this.id &&
          other.measurementId == this.measurementId &&
          other.takenAtMs == this.takenAtMs &&
          other.poseCategory == this.poseCategory &&
          other.filePath == this.filePath &&
          other.notes == this.notes &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class ProgressPhotosCompanion extends UpdateCompanion<ProgressPhoto> {
  final Value<String> id;
  final Value<String?> measurementId;
  final Value<int> takenAtMs;
  final Value<String> poseCategory;
  final Value<String> filePath;
  final Value<String> notes;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const ProgressPhotosCompanion({
    this.id = const Value.absent(),
    this.measurementId = const Value.absent(),
    this.takenAtMs = const Value.absent(),
    this.poseCategory = const Value.absent(),
    this.filePath = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProgressPhotosCompanion.insert({
    required String id,
    this.measurementId = const Value.absent(),
    required int takenAtMs,
    this.poseCategory = const Value.absent(),
    required String filePath,
    this.notes = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       takenAtMs = Value(takenAtMs),
       filePath = Value(filePath),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<ProgressPhoto> custom({
    Expression<String>? id,
    Expression<String>? measurementId,
    Expression<int>? takenAtMs,
    Expression<String>? poseCategory,
    Expression<String>? filePath,
    Expression<String>? notes,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (measurementId != null) 'measurement_id': measurementId,
      if (takenAtMs != null) 'taken_at_ms': takenAtMs,
      if (poseCategory != null) 'pose_category': poseCategory,
      if (filePath != null) 'file_path': filePath,
      if (notes != null) 'notes': notes,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProgressPhotosCompanion copyWith({
    Value<String>? id,
    Value<String?>? measurementId,
    Value<int>? takenAtMs,
    Value<String>? poseCategory,
    Value<String>? filePath,
    Value<String>? notes,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return ProgressPhotosCompanion(
      id: id ?? this.id,
      measurementId: measurementId ?? this.measurementId,
      takenAtMs: takenAtMs ?? this.takenAtMs,
      poseCategory: poseCategory ?? this.poseCategory,
      filePath: filePath ?? this.filePath,
      notes: notes ?? this.notes,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (measurementId.present) {
      map['measurement_id'] = Variable<String>(measurementId.value);
    }
    if (takenAtMs.present) {
      map['taken_at_ms'] = Variable<int>(takenAtMs.value);
    }
    if (poseCategory.present) {
      map['pose_category'] = Variable<String>(poseCategory.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressPhotosCompanion(')
          ..write('id: $id, ')
          ..write('measurementId: $measurementId, ')
          ..write('takenAtMs: $takenAtMs, ')
          ..write('poseCategory: $poseCategory, ')
          ..write('filePath: $filePath, ')
          ..write('notes: $notes, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutTagsTable extends WorkoutTags
    with TableInfo<$WorkoutTagsTable, WorkoutTag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorHexMeta = const VerificationMeta(
    'colorHex',
  );
  @override
  late final GeneratedColumn<String> colorHex = GeneratedColumn<String>(
    'color_hex',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('#FF5A2C'),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, colorHex, createdAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutTag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color_hex')) {
      context.handle(
        _colorHexMeta,
        colorHex.isAcceptableOrUnknown(data['color_hex']!, _colorHexMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutTag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutTag(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      colorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_hex'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $WorkoutTagsTable createAlias(String alias) {
    return $WorkoutTagsTable(attachedDatabase, alias);
  }
}

class WorkoutTag extends DataClass implements Insertable<WorkoutTag> {
  final String id;
  final String name;
  final String colorHex;
  final int createdAtMs;
  const WorkoutTag({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['color_hex'] = Variable<String>(colorHex);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  WorkoutTagsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutTagsCompanion(
      id: Value(id),
      name: Value(name),
      colorHex: Value(colorHex),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory WorkoutTag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutTag(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      colorHex: serializer.fromJson<String>(json['colorHex']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'colorHex': serializer.toJson<String>(colorHex),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  WorkoutTag copyWith({
    String? id,
    String? name,
    String? colorHex,
    int? createdAtMs,
  }) => WorkoutTag(
    id: id ?? this.id,
    name: name ?? this.name,
    colorHex: colorHex ?? this.colorHex,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  WorkoutTag copyWithCompanion(WorkoutTagsCompanion data) {
    return WorkoutTag(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      colorHex: data.colorHex.present ? data.colorHex.value : this.colorHex,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTag(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorHex: $colorHex, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, colorHex, createdAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutTag &&
          other.id == this.id &&
          other.name == this.name &&
          other.colorHex == this.colorHex &&
          other.createdAtMs == this.createdAtMs);
}

class WorkoutTagsCompanion extends UpdateCompanion<WorkoutTag> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> colorHex;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const WorkoutTagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.colorHex = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutTagsCompanion.insert({
    required String id,
    required String name,
    this.colorHex = const Value.absent(),
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAtMs = Value(createdAtMs);
  static Insertable<WorkoutTag> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? colorHex,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (colorHex != null) 'color_hex': colorHex,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutTagsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? colorHex,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return WorkoutTagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (colorHex.present) {
      map['color_hex'] = Variable<String>(colorHex.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorHex: $colorHex, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutTagLinksTable extends WorkoutTagLinks
    with TableInfo<$WorkoutTagLinksTable, WorkoutTagLink> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutTagLinksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workouts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<String> tagId = GeneratedColumn<String>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workout_tags (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [workoutId, tagId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_tag_links';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutTagLink> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    } else if (isInserting) {
      context.missing(_workoutIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {workoutId, tagId};
  @override
  WorkoutTagLink map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutTagLink(
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_id'],
      )!,
    );
  }

  @override
  $WorkoutTagLinksTable createAlias(String alias) {
    return $WorkoutTagLinksTable(attachedDatabase, alias);
  }
}

class WorkoutTagLink extends DataClass implements Insertable<WorkoutTagLink> {
  final String workoutId;
  final String tagId;
  const WorkoutTagLink({required this.workoutId, required this.tagId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['workout_id'] = Variable<String>(workoutId);
    map['tag_id'] = Variable<String>(tagId);
    return map;
  }

  WorkoutTagLinksCompanion toCompanion(bool nullToAbsent) {
    return WorkoutTagLinksCompanion(
      workoutId: Value(workoutId),
      tagId: Value(tagId),
    );
  }

  factory WorkoutTagLink.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutTagLink(
      workoutId: serializer.fromJson<String>(json['workoutId']),
      tagId: serializer.fromJson<String>(json['tagId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'workoutId': serializer.toJson<String>(workoutId),
      'tagId': serializer.toJson<String>(tagId),
    };
  }

  WorkoutTagLink copyWith({String? workoutId, String? tagId}) => WorkoutTagLink(
    workoutId: workoutId ?? this.workoutId,
    tagId: tagId ?? this.tagId,
  );
  WorkoutTagLink copyWithCompanion(WorkoutTagLinksCompanion data) {
    return WorkoutTagLink(
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTagLink(')
          ..write('workoutId: $workoutId, ')
          ..write('tagId: $tagId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(workoutId, tagId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutTagLink &&
          other.workoutId == this.workoutId &&
          other.tagId == this.tagId);
}

class WorkoutTagLinksCompanion extends UpdateCompanion<WorkoutTagLink> {
  final Value<String> workoutId;
  final Value<String> tagId;
  final Value<int> rowid;
  const WorkoutTagLinksCompanion({
    this.workoutId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutTagLinksCompanion.insert({
    required String workoutId,
    required String tagId,
    this.rowid = const Value.absent(),
  }) : workoutId = Value(workoutId),
       tagId = Value(tagId);
  static Insertable<WorkoutTagLink> custom({
    Expression<String>? workoutId,
    Expression<String>? tagId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (workoutId != null) 'workout_id': workoutId,
      if (tagId != null) 'tag_id': tagId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutTagLinksCompanion copyWith({
    Value<String>? workoutId,
    Value<String>? tagId,
    Value<int>? rowid,
  }) {
    return WorkoutTagLinksCompanion(
      workoutId: workoutId ?? this.workoutId,
      tagId: tagId ?? this.tagId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<String>(tagId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutTagLinksCompanion(')
          ..write('workoutId: $workoutId, ')
          ..write('tagId: $tagId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkoutEventsTable extends WorkoutEvents
    with TableInfo<$WorkoutEventsTable, WorkoutEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workoutIdMeta = const VerificationMeta(
    'workoutId',
  );
  @override
  late final GeneratedColumn<String> workoutId = GeneratedColumn<String>(
    'workout_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES workouts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _eventTypeMeta = const VerificationMeta(
    'eventType',
  );
  @override
  late final GeneratedColumn<String> eventType = GeneratedColumn<String>(
    'event_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _occurredAtMsMeta = const VerificationMeta(
    'occurredAtMs',
  );
  @override
  late final GeneratedColumn<int> occurredAtMs = GeneratedColumn<int>(
    'occurred_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    workoutId,
    eventType,
    payloadJson,
    occurredAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('workout_id')) {
      context.handle(
        _workoutIdMeta,
        workoutId.isAcceptableOrUnknown(data['workout_id']!, _workoutIdMeta),
      );
    } else if (isInserting) {
      context.missing(_workoutIdMeta);
    }
    if (data.containsKey('event_type')) {
      context.handle(
        _eventTypeMeta,
        eventType.isAcceptableOrUnknown(data['event_type']!, _eventTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_eventTypeMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    }
    if (data.containsKey('occurred_at_ms')) {
      context.handle(
        _occurredAtMsMeta,
        occurredAtMs.isAcceptableOrUnknown(
          data['occurred_at_ms']!,
          _occurredAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      workoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workout_id'],
      )!,
      eventType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_type'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      occurredAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at_ms'],
      )!,
    );
  }

  @override
  $WorkoutEventsTable createAlias(String alias) {
    return $WorkoutEventsTable(attachedDatabase, alias);
  }
}

class WorkoutEvent extends DataClass implements Insertable<WorkoutEvent> {
  final String id;
  final String workoutId;
  final String eventType;
  final String payloadJson;
  final int occurredAtMs;
  const WorkoutEvent({
    required this.id,
    required this.workoutId,
    required this.eventType,
    required this.payloadJson,
    required this.occurredAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['workout_id'] = Variable<String>(workoutId);
    map['event_type'] = Variable<String>(eventType);
    map['payload_json'] = Variable<String>(payloadJson);
    map['occurred_at_ms'] = Variable<int>(occurredAtMs);
    return map;
  }

  WorkoutEventsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutEventsCompanion(
      id: Value(id),
      workoutId: Value(workoutId),
      eventType: Value(eventType),
      payloadJson: Value(payloadJson),
      occurredAtMs: Value(occurredAtMs),
    );
  }

  factory WorkoutEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutEvent(
      id: serializer.fromJson<String>(json['id']),
      workoutId: serializer.fromJson<String>(json['workoutId']),
      eventType: serializer.fromJson<String>(json['eventType']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      occurredAtMs: serializer.fromJson<int>(json['occurredAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'workoutId': serializer.toJson<String>(workoutId),
      'eventType': serializer.toJson<String>(eventType),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'occurredAtMs': serializer.toJson<int>(occurredAtMs),
    };
  }

  WorkoutEvent copyWith({
    String? id,
    String? workoutId,
    String? eventType,
    String? payloadJson,
    int? occurredAtMs,
  }) => WorkoutEvent(
    id: id ?? this.id,
    workoutId: workoutId ?? this.workoutId,
    eventType: eventType ?? this.eventType,
    payloadJson: payloadJson ?? this.payloadJson,
    occurredAtMs: occurredAtMs ?? this.occurredAtMs,
  );
  WorkoutEvent copyWithCompanion(WorkoutEventsCompanion data) {
    return WorkoutEvent(
      id: data.id.present ? data.id.value : this.id,
      workoutId: data.workoutId.present ? data.workoutId.value : this.workoutId,
      eventType: data.eventType.present ? data.eventType.value : this.eventType,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      occurredAtMs: data.occurredAtMs.present
          ? data.occurredAtMs.value
          : this.occurredAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutEvent(')
          ..write('id: $id, ')
          ..write('workoutId: $workoutId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('occurredAtMs: $occurredAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, workoutId, eventType, payloadJson, occurredAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutEvent &&
          other.id == this.id &&
          other.workoutId == this.workoutId &&
          other.eventType == this.eventType &&
          other.payloadJson == this.payloadJson &&
          other.occurredAtMs == this.occurredAtMs);
}

class WorkoutEventsCompanion extends UpdateCompanion<WorkoutEvent> {
  final Value<String> id;
  final Value<String> workoutId;
  final Value<String> eventType;
  final Value<String> payloadJson;
  final Value<int> occurredAtMs;
  final Value<int> rowid;
  const WorkoutEventsCompanion({
    this.id = const Value.absent(),
    this.workoutId = const Value.absent(),
    this.eventType = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.occurredAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkoutEventsCompanion.insert({
    required String id,
    required String workoutId,
    required String eventType,
    this.payloadJson = const Value.absent(),
    required int occurredAtMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       workoutId = Value(workoutId),
       eventType = Value(eventType),
       occurredAtMs = Value(occurredAtMs);
  static Insertable<WorkoutEvent> custom({
    Expression<String>? id,
    Expression<String>? workoutId,
    Expression<String>? eventType,
    Expression<String>? payloadJson,
    Expression<int>? occurredAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (workoutId != null) 'workout_id': workoutId,
      if (eventType != null) 'event_type': eventType,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (occurredAtMs != null) 'occurred_at_ms': occurredAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkoutEventsCompanion copyWith({
    Value<String>? id,
    Value<String>? workoutId,
    Value<String>? eventType,
    Value<String>? payloadJson,
    Value<int>? occurredAtMs,
    Value<int>? rowid,
  }) {
    return WorkoutEventsCompanion(
      id: id ?? this.id,
      workoutId: workoutId ?? this.workoutId,
      eventType: eventType ?? this.eventType,
      payloadJson: payloadJson ?? this.payloadJson,
      occurredAtMs: occurredAtMs ?? this.occurredAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (workoutId.present) {
      map['workout_id'] = Variable<String>(workoutId.value);
    }
    if (eventType.present) {
      map['event_type'] = Variable<String>(eventType.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (occurredAtMs.present) {
      map['occurred_at_ms'] = Variable<int>(occurredAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutEventsCompanion(')
          ..write('id: $id, ')
          ..write('workoutId: $workoutId, ')
          ..write('eventType: $eventType, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('occurredAtMs: $occurredAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BackupMetadataTable extends BackupMetadata
    with TableInfo<$BackupMetadataTable, BackupMetadataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackupMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backupVersionMeta = const VerificationMeta(
    'backupVersion',
  );
  @override
  late final GeneratedColumn<int> backupVersion = GeneratedColumn<int>(
    'backup_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _exportedAtMsMeta = const VerificationMeta(
    'exportedAtMs',
  );
  @override
  late final GeneratedColumn<int> exportedAtMs = GeneratedColumn<int>(
    'exported_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourcePlatformMeta = const VerificationMeta(
    'sourcePlatform',
  );
  @override
  late final GeneratedColumn<String> sourcePlatform = GeneratedColumn<String>(
    'source_platform',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('android'),
  );
  static const VerificationMeta _recordCountsJsonMeta = const VerificationMeta(
    'recordCountsJson',
  );
  @override
  late final GeneratedColumn<String> recordCountsJson = GeneratedColumn<String>(
    'record_counts_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    backupVersion,
    exportedAtMs,
    sourcePlatform,
    recordCountsJson,
    checksum,
    notes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'backup_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<BackupMetadataData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('backup_version')) {
      context.handle(
        _backupVersionMeta,
        backupVersion.isAcceptableOrUnknown(
          data['backup_version']!,
          _backupVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_backupVersionMeta);
    }
    if (data.containsKey('exported_at_ms')) {
      context.handle(
        _exportedAtMsMeta,
        exportedAtMs.isAcceptableOrUnknown(
          data['exported_at_ms']!,
          _exportedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_exportedAtMsMeta);
    }
    if (data.containsKey('source_platform')) {
      context.handle(
        _sourcePlatformMeta,
        sourcePlatform.isAcceptableOrUnknown(
          data['source_platform']!,
          _sourcePlatformMeta,
        ),
      );
    }
    if (data.containsKey('record_counts_json')) {
      context.handle(
        _recordCountsJsonMeta,
        recordCountsJson.isAcceptableOrUnknown(
          data['record_counts_json']!,
          _recordCountsJsonMeta,
        ),
      );
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BackupMetadataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackupMetadataData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      backupVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}backup_version'],
      )!,
      exportedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}exported_at_ms'],
      )!,
      sourcePlatform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_platform'],
      )!,
      recordCountsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_counts_json'],
      )!,
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
    );
  }

  @override
  $BackupMetadataTable createAlias(String alias) {
    return $BackupMetadataTable(attachedDatabase, alias);
  }
}

class BackupMetadataData extends DataClass
    implements Insertable<BackupMetadataData> {
  final String id;
  final int backupVersion;
  final int exportedAtMs;
  final String sourcePlatform;
  final String recordCountsJson;
  final String checksum;
  final String notes;
  const BackupMetadataData({
    required this.id,
    required this.backupVersion,
    required this.exportedAtMs,
    required this.sourcePlatform,
    required this.recordCountsJson,
    required this.checksum,
    required this.notes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['backup_version'] = Variable<int>(backupVersion);
    map['exported_at_ms'] = Variable<int>(exportedAtMs);
    map['source_platform'] = Variable<String>(sourcePlatform);
    map['record_counts_json'] = Variable<String>(recordCountsJson);
    map['checksum'] = Variable<String>(checksum);
    map['notes'] = Variable<String>(notes);
    return map;
  }

  BackupMetadataCompanion toCompanion(bool nullToAbsent) {
    return BackupMetadataCompanion(
      id: Value(id),
      backupVersion: Value(backupVersion),
      exportedAtMs: Value(exportedAtMs),
      sourcePlatform: Value(sourcePlatform),
      recordCountsJson: Value(recordCountsJson),
      checksum: Value(checksum),
      notes: Value(notes),
    );
  }

  factory BackupMetadataData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackupMetadataData(
      id: serializer.fromJson<String>(json['id']),
      backupVersion: serializer.fromJson<int>(json['backupVersion']),
      exportedAtMs: serializer.fromJson<int>(json['exportedAtMs']),
      sourcePlatform: serializer.fromJson<String>(json['sourcePlatform']),
      recordCountsJson: serializer.fromJson<String>(json['recordCountsJson']),
      checksum: serializer.fromJson<String>(json['checksum']),
      notes: serializer.fromJson<String>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'backupVersion': serializer.toJson<int>(backupVersion),
      'exportedAtMs': serializer.toJson<int>(exportedAtMs),
      'sourcePlatform': serializer.toJson<String>(sourcePlatform),
      'recordCountsJson': serializer.toJson<String>(recordCountsJson),
      'checksum': serializer.toJson<String>(checksum),
      'notes': serializer.toJson<String>(notes),
    };
  }

  BackupMetadataData copyWith({
    String? id,
    int? backupVersion,
    int? exportedAtMs,
    String? sourcePlatform,
    String? recordCountsJson,
    String? checksum,
    String? notes,
  }) => BackupMetadataData(
    id: id ?? this.id,
    backupVersion: backupVersion ?? this.backupVersion,
    exportedAtMs: exportedAtMs ?? this.exportedAtMs,
    sourcePlatform: sourcePlatform ?? this.sourcePlatform,
    recordCountsJson: recordCountsJson ?? this.recordCountsJson,
    checksum: checksum ?? this.checksum,
    notes: notes ?? this.notes,
  );
  BackupMetadataData copyWithCompanion(BackupMetadataCompanion data) {
    return BackupMetadataData(
      id: data.id.present ? data.id.value : this.id,
      backupVersion: data.backupVersion.present
          ? data.backupVersion.value
          : this.backupVersion,
      exportedAtMs: data.exportedAtMs.present
          ? data.exportedAtMs.value
          : this.exportedAtMs,
      sourcePlatform: data.sourcePlatform.present
          ? data.sourcePlatform.value
          : this.sourcePlatform,
      recordCountsJson: data.recordCountsJson.present
          ? data.recordCountsJson.value
          : this.recordCountsJson,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackupMetadataData(')
          ..write('id: $id, ')
          ..write('backupVersion: $backupVersion, ')
          ..write('exportedAtMs: $exportedAtMs, ')
          ..write('sourcePlatform: $sourcePlatform, ')
          ..write('recordCountsJson: $recordCountsJson, ')
          ..write('checksum: $checksum, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    backupVersion,
    exportedAtMs,
    sourcePlatform,
    recordCountsJson,
    checksum,
    notes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackupMetadataData &&
          other.id == this.id &&
          other.backupVersion == this.backupVersion &&
          other.exportedAtMs == this.exportedAtMs &&
          other.sourcePlatform == this.sourcePlatform &&
          other.recordCountsJson == this.recordCountsJson &&
          other.checksum == this.checksum &&
          other.notes == this.notes);
}

class BackupMetadataCompanion extends UpdateCompanion<BackupMetadataData> {
  final Value<String> id;
  final Value<int> backupVersion;
  final Value<int> exportedAtMs;
  final Value<String> sourcePlatform;
  final Value<String> recordCountsJson;
  final Value<String> checksum;
  final Value<String> notes;
  final Value<int> rowid;
  const BackupMetadataCompanion({
    this.id = const Value.absent(),
    this.backupVersion = const Value.absent(),
    this.exportedAtMs = const Value.absent(),
    this.sourcePlatform = const Value.absent(),
    this.recordCountsJson = const Value.absent(),
    this.checksum = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackupMetadataCompanion.insert({
    required String id,
    required int backupVersion,
    required int exportedAtMs,
    this.sourcePlatform = const Value.absent(),
    this.recordCountsJson = const Value.absent(),
    this.checksum = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       backupVersion = Value(backupVersion),
       exportedAtMs = Value(exportedAtMs);
  static Insertable<BackupMetadataData> custom({
    Expression<String>? id,
    Expression<int>? backupVersion,
    Expression<int>? exportedAtMs,
    Expression<String>? sourcePlatform,
    Expression<String>? recordCountsJson,
    Expression<String>? checksum,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (backupVersion != null) 'backup_version': backupVersion,
      if (exportedAtMs != null) 'exported_at_ms': exportedAtMs,
      if (sourcePlatform != null) 'source_platform': sourcePlatform,
      if (recordCountsJson != null) 'record_counts_json': recordCountsJson,
      if (checksum != null) 'checksum': checksum,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackupMetadataCompanion copyWith({
    Value<String>? id,
    Value<int>? backupVersion,
    Value<int>? exportedAtMs,
    Value<String>? sourcePlatform,
    Value<String>? recordCountsJson,
    Value<String>? checksum,
    Value<String>? notes,
    Value<int>? rowid,
  }) {
    return BackupMetadataCompanion(
      id: id ?? this.id,
      backupVersion: backupVersion ?? this.backupVersion,
      exportedAtMs: exportedAtMs ?? this.exportedAtMs,
      sourcePlatform: sourcePlatform ?? this.sourcePlatform,
      recordCountsJson: recordCountsJson ?? this.recordCountsJson,
      checksum: checksum ?? this.checksum,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (backupVersion.present) {
      map['backup_version'] = Variable<int>(backupVersion.value);
    }
    if (exportedAtMs.present) {
      map['exported_at_ms'] = Variable<int>(exportedAtMs.value);
    }
    if (sourcePlatform.present) {
      map['source_platform'] = Variable<String>(sourcePlatform.value);
    }
    if (recordCountsJson.present) {
      map['record_counts_json'] = Variable<String>(recordCountsJson.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackupMetadataCompanion(')
          ..write('id: $id, ')
          ..write('backupVersion: $backupVersion, ')
          ..write('exportedAtMs: $exportedAtMs, ')
          ..write('sourcePlatform: $sourcePlatform, ')
          ..write('recordCountsJson: $recordCountsJson, ')
          ..write('checksum: $checksum, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $UserProfilesTable userProfiles = $UserProfilesTable(this);
  late final $UserSettingsTable userSettings = $UserSettingsTable(this);
  late final $MuscleGroupsTable muscleGroups = $MuscleGroupsTable(this);
  late final $ExercisesTable exercises = $ExercisesTable(this);
  late final $ExerciseMusclesTable exerciseMuscles = $ExerciseMusclesTable(
    this,
  );
  late final $ExerciseMediaTable exerciseMedia = $ExerciseMediaTable(this);
  late final $ExerciseNotesTable exerciseNotes = $ExerciseNotesTable(this);
  late final $RoutineFoldersTable routineFolders = $RoutineFoldersTable(this);
  late final $RoutinesTable routines = $RoutinesTable(this);
  late final $RoutineExercisesTable routineExercises = $RoutineExercisesTable(
    this,
  );
  late final $RoutineSetsTable routineSets = $RoutineSetsTable(this);
  late final $WorkoutsTable workouts = $WorkoutsTable(this);
  late final $WorkoutExercisesTable workoutExercises = $WorkoutExercisesTable(
    this,
  );
  late final $WorkoutSetsTable workoutSets = $WorkoutSetsTable(this);
  late final $PersonalRecordsTable personalRecords = $PersonalRecordsTable(
    this,
  );
  late final $BodyMeasurementsTable bodyMeasurements = $BodyMeasurementsTable(
    this,
  );
  late final $ProgressPhotosTable progressPhotos = $ProgressPhotosTable(this);
  late final $WorkoutTagsTable workoutTags = $WorkoutTagsTable(this);
  late final $WorkoutTagLinksTable workoutTagLinks = $WorkoutTagLinksTable(
    this,
  );
  late final $WorkoutEventsTable workoutEvents = $WorkoutEventsTable(this);
  late final $BackupMetadataTable backupMetadata = $BackupMetadataTable(this);
  late final Index idxMuscleGroupsSlug = Index(
    'idx_muscle_groups_slug',
    'CREATE UNIQUE INDEX idx_muscle_groups_slug ON muscle_groups (slug)',
  );
  late final Index idxExercisesName = Index(
    'idx_exercises_name',
    'CREATE INDEX idx_exercises_name ON exercises (name)',
  );
  late final Index idxExercisesPrimaryMuscle = Index(
    'idx_exercises_primary_muscle',
    'CREATE INDEX idx_exercises_primary_muscle ON exercises (primary_muscle_id)',
  );
  late final Index idxExercisesEquipment = Index(
    'idx_exercises_equipment',
    'CREATE INDEX idx_exercises_equipment ON exercises (equipment)',
  );
  late final Index idxExercisesType = Index(
    'idx_exercises_type',
    'CREATE INDEX idx_exercises_type ON exercises (exercise_type)',
  );
  late final Index idxExerciseMediaExercise = Index(
    'idx_exercise_media_exercise',
    'CREATE INDEX idx_exercise_media_exercise ON exercise_media (exercise_id)',
  );
  late final Index idxExerciseNotesExercise = Index(
    'idx_exercise_notes_exercise',
    'CREATE INDEX idx_exercise_notes_exercise ON exercise_notes (exercise_id)',
  );
  late final Index idxRoutinesFolder = Index(
    'idx_routines_folder',
    'CREATE INDEX idx_routines_folder ON routines (folder_id)',
  );
  late final Index idxRoutineExercisesRoutine = Index(
    'idx_routine_exercises_routine',
    'CREATE INDEX idx_routine_exercises_routine ON routine_exercises (routine_id)',
  );
  late final Index idxRoutineSetsExercise = Index(
    'idx_routine_sets_exercise',
    'CREATE INDEX idx_routine_sets_exercise ON routine_sets (routine_exercise_id)',
  );
  late final Index idxWorkoutsStatus = Index(
    'idx_workouts_status',
    'CREATE INDEX idx_workouts_status ON workouts (status)',
  );
  late final Index idxWorkoutsStarted = Index(
    'idx_workouts_started',
    'CREATE INDEX idx_workouts_started ON workouts (started_at_ms)',
  );
  late final Index idxWorkoutsRoutine = Index(
    'idx_workouts_routine',
    'CREATE INDEX idx_workouts_routine ON workouts (routine_id)',
  );
  late final Index idxWorkoutExercisesWorkout = Index(
    'idx_workout_exercises_workout',
    'CREATE INDEX idx_workout_exercises_workout ON workout_exercises (workout_id)',
  );
  late final Index idxWorkoutExercisesExercise = Index(
    'idx_workout_exercises_exercise',
    'CREATE INDEX idx_workout_exercises_exercise ON workout_exercises (exercise_id)',
  );
  late final Index idxWorkoutSetsExercise = Index(
    'idx_workout_sets_exercise',
    'CREATE INDEX idx_workout_sets_exercise ON workout_sets (workout_exercise_id)',
  );
  late final Index idxWorkoutSetsCompleted = Index(
    'idx_workout_sets_completed',
    'CREATE INDEX idx_workout_sets_completed ON workout_sets (is_completed)',
  );
  late final Index idxPrExerciseType = Index(
    'idx_pr_exercise_type',
    'CREATE INDEX idx_pr_exercise_type ON personal_records (exercise_id, record_type)',
  );
  late final Index idxPrWorkout = Index(
    'idx_pr_workout',
    'CREATE INDEX idx_pr_workout ON personal_records (workout_id)',
  );
  late final Index idxMeasurementsDate = Index(
    'idx_measurements_date',
    'CREATE INDEX idx_measurements_date ON body_measurements (measured_at_ms)',
  );
  late final Index idxProgressPhotosDate = Index(
    'idx_progress_photos_date',
    'CREATE INDEX idx_progress_photos_date ON progress_photos (taken_at_ms)',
  );
  late final Index idxWorkoutTagsName = Index(
    'idx_workout_tags_name',
    'CREATE UNIQUE INDEX idx_workout_tags_name ON workout_tags (name)',
  );
  late final Index idxWorkoutEventsWorkout = Index(
    'idx_workout_events_workout',
    'CREATE INDEX idx_workout_events_workout ON workout_events (workout_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    userProfiles,
    userSettings,
    muscleGroups,
    exercises,
    exerciseMuscles,
    exerciseMedia,
    exerciseNotes,
    routineFolders,
    routines,
    routineExercises,
    routineSets,
    workouts,
    workoutExercises,
    workoutSets,
    personalRecords,
    bodyMeasurements,
    progressPhotos,
    workoutTags,
    workoutTagLinks,
    workoutEvents,
    backupMetadata,
    idxMuscleGroupsSlug,
    idxExercisesName,
    idxExercisesPrimaryMuscle,
    idxExercisesEquipment,
    idxExercisesType,
    idxExerciseMediaExercise,
    idxExerciseNotesExercise,
    idxRoutinesFolder,
    idxRoutineExercisesRoutine,
    idxRoutineSetsExercise,
    idxWorkoutsStatus,
    idxWorkoutsStarted,
    idxWorkoutsRoutine,
    idxWorkoutExercisesWorkout,
    idxWorkoutExercisesExercise,
    idxWorkoutSetsExercise,
    idxWorkoutSetsCompleted,
    idxPrExerciseType,
    idxPrWorkout,
    idxMeasurementsDate,
    idxProgressPhotosDate,
    idxWorkoutTagsName,
    idxWorkoutEventsWorkout,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exercise_muscles', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'muscle_groups',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exercise_muscles', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exercise_media', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exercise_notes', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'routine_folders',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('routines', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'routines',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('routine_exercises', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'routine_exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('routine_sets', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'routines',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workouts', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workouts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_exercises', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workout_exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_sets', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('personal_records', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workouts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('personal_records', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workout_sets',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('personal_records', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'body_measurements',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('progress_photos', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workouts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_tag_links', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workout_tags',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_tag_links', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'workouts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_events', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$UserProfilesTableCreateCompanionBuilder =
    UserProfilesCompanion Function({
      required String id,
      required String displayName,
      Value<int?> heightMm,
      Value<int?> targetWeightGrams,
      Value<int> weeklyWorkoutGoal,
      Value<bool> onboardingCompleted,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$UserProfilesTableUpdateCompanionBuilder =
    UserProfilesCompanion Function({
      Value<String> id,
      Value<String> displayName,
      Value<int?> heightMm,
      Value<int?> targetWeightGrams,
      Value<int> weeklyWorkoutGoal,
      Value<bool> onboardingCompleted,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$UserProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $UserProfilesTable> {
  $$UserProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get heightMm => $composableBuilder(
    column: $table.heightMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weeklyWorkoutGoal => $composableBuilder(
    column: $table.weeklyWorkoutGoal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $UserProfilesTable> {
  $$UserProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get heightMm => $composableBuilder(
    column: $table.heightMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weeklyWorkoutGoal => $composableBuilder(
    column: $table.weeklyWorkoutGoal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserProfilesTable> {
  $$UserProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get heightMm =>
      $composableBuilder(column: $table.heightMm, builder: (column) => column);

  GeneratedColumn<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weeklyWorkoutGoal => $composableBuilder(
    column: $table.weeklyWorkoutGoal,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get onboardingCompleted => $composableBuilder(
    column: $table.onboardingCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$UserProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserProfilesTable,
          UserProfile,
          $$UserProfilesTableFilterComposer,
          $$UserProfilesTableOrderingComposer,
          $$UserProfilesTableAnnotationComposer,
          $$UserProfilesTableCreateCompanionBuilder,
          $$UserProfilesTableUpdateCompanionBuilder,
          (
            UserProfile,
            BaseReferences<_$AppDatabase, $UserProfilesTable, UserProfile>,
          ),
          UserProfile,
          PrefetchHooks Function()
        > {
  $$UserProfilesTableTableManager(_$AppDatabase db, $UserProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<int?> heightMm = const Value.absent(),
                Value<int?> targetWeightGrams = const Value.absent(),
                Value<int> weeklyWorkoutGoal = const Value.absent(),
                Value<bool> onboardingCompleted = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserProfilesCompanion(
                id: id,
                displayName: displayName,
                heightMm: heightMm,
                targetWeightGrams: targetWeightGrams,
                weeklyWorkoutGoal: weeklyWorkoutGoal,
                onboardingCompleted: onboardingCompleted,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String displayName,
                Value<int?> heightMm = const Value.absent(),
                Value<int?> targetWeightGrams = const Value.absent(),
                Value<int> weeklyWorkoutGoal = const Value.absent(),
                Value<bool> onboardingCompleted = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => UserProfilesCompanion.insert(
                id: id,
                displayName: displayName,
                heightMm: heightMm,
                targetWeightGrams: targetWeightGrams,
                weeklyWorkoutGoal: weeklyWorkoutGoal,
                onboardingCompleted: onboardingCompleted,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserProfilesTable, UserProfile>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $UserProfilesTable,
                    UserProfile
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserProfilesTable,
      UserProfile,
      $$UserProfilesTableFilterComposer,
      $$UserProfilesTableOrderingComposer,
      $$UserProfilesTableAnnotationComposer,
      $$UserProfilesTableCreateCompanionBuilder,
      $$UserProfilesTableUpdateCompanionBuilder,
      (
        UserProfile,
        BaseReferences<_$AppDatabase, $UserProfilesTable, UserProfile>,
      ),
      UserProfile,
      PrefetchHooks Function()
    >;
typedef $$UserSettingsTableCreateCompanionBuilder =
    UserSettingsCompanion Function({
      required String id,
      Value<String> themeMode,
      Value<String> themeVariant,
      Value<String> weightUnit,
      Value<String> distanceUnit,
      Value<String> measurementUnit,
      Value<int> weekStartDay,
      Value<int> defaultRestSeconds,
      Value<bool> timerSoundEnabled,
      Value<String> timerSoundKey,
      Value<int> timerVolume,
      Value<bool> showRpe,
      Value<String> previousValueMode,
      Value<bool> keepScreenAwake,
      Value<bool> smartSupersetScrolling,
      Value<bool> hapticFeedback,
      Value<bool> prNotifications,
      Value<bool> includeWarmupsInPr,
      Value<bool> restTimerEnabled,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$UserSettingsTableUpdateCompanionBuilder =
    UserSettingsCompanion Function({
      Value<String> id,
      Value<String> themeMode,
      Value<String> themeVariant,
      Value<String> weightUnit,
      Value<String> distanceUnit,
      Value<String> measurementUnit,
      Value<int> weekStartDay,
      Value<int> defaultRestSeconds,
      Value<bool> timerSoundEnabled,
      Value<String> timerSoundKey,
      Value<int> timerVolume,
      Value<bool> showRpe,
      Value<String> previousValueMode,
      Value<bool> keepScreenAwake,
      Value<bool> smartSupersetScrolling,
      Value<bool> hapticFeedback,
      Value<bool> prNotifications,
      Value<bool> includeWarmupsInPr,
      Value<bool> restTimerEnabled,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$UserSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeVariant => $composableBuilder(
    column: $table.themeVariant,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get distanceUnit => $composableBuilder(
    column: $table.distanceUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get measurementUnit => $composableBuilder(
    column: $table.measurementUnit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weekStartDay => $composableBuilder(
    column: $table.weekStartDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get defaultRestSeconds => $composableBuilder(
    column: $table.defaultRestSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get timerSoundEnabled => $composableBuilder(
    column: $table.timerSoundEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timerSoundKey => $composableBuilder(
    column: $table.timerSoundKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timerVolume => $composableBuilder(
    column: $table.timerVolume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showRpe => $composableBuilder(
    column: $table.showRpe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get previousValueMode => $composableBuilder(
    column: $table.previousValueMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get keepScreenAwake => $composableBuilder(
    column: $table.keepScreenAwake,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get smartSupersetScrolling => $composableBuilder(
    column: $table.smartSupersetScrolling,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hapticFeedback => $composableBuilder(
    column: $table.hapticFeedback,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get prNotifications => $composableBuilder(
    column: $table.prNotifications,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get includeWarmupsInPr => $composableBuilder(
    column: $table.includeWarmupsInPr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get restTimerEnabled => $composableBuilder(
    column: $table.restTimerEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeVariant => $composableBuilder(
    column: $table.themeVariant,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get distanceUnit => $composableBuilder(
    column: $table.distanceUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get measurementUnit => $composableBuilder(
    column: $table.measurementUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weekStartDay => $composableBuilder(
    column: $table.weekStartDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get defaultRestSeconds => $composableBuilder(
    column: $table.defaultRestSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get timerSoundEnabled => $composableBuilder(
    column: $table.timerSoundEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timerSoundKey => $composableBuilder(
    column: $table.timerSoundKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timerVolume => $composableBuilder(
    column: $table.timerVolume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showRpe => $composableBuilder(
    column: $table.showRpe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get previousValueMode => $composableBuilder(
    column: $table.previousValueMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get keepScreenAwake => $composableBuilder(
    column: $table.keepScreenAwake,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get smartSupersetScrolling => $composableBuilder(
    column: $table.smartSupersetScrolling,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hapticFeedback => $composableBuilder(
    column: $table.hapticFeedback,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get prNotifications => $composableBuilder(
    column: $table.prNotifications,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get includeWarmupsInPr => $composableBuilder(
    column: $table.includeWarmupsInPr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get restTimerEnabled => $composableBuilder(
    column: $table.restTimerEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get themeMode =>
      $composableBuilder(column: $table.themeMode, builder: (column) => column);

  GeneratedColumn<String> get themeVariant => $composableBuilder(
    column: $table.themeVariant,
    builder: (column) => column,
  );

  GeneratedColumn<String> get weightUnit => $composableBuilder(
    column: $table.weightUnit,
    builder: (column) => column,
  );

  GeneratedColumn<String> get distanceUnit => $composableBuilder(
    column: $table.distanceUnit,
    builder: (column) => column,
  );

  GeneratedColumn<String> get measurementUnit => $composableBuilder(
    column: $table.measurementUnit,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weekStartDay => $composableBuilder(
    column: $table.weekStartDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get defaultRestSeconds => $composableBuilder(
    column: $table.defaultRestSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get timerSoundEnabled => $composableBuilder(
    column: $table.timerSoundEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timerSoundKey => $composableBuilder(
    column: $table.timerSoundKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timerVolume => $composableBuilder(
    column: $table.timerVolume,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showRpe =>
      $composableBuilder(column: $table.showRpe, builder: (column) => column);

  GeneratedColumn<String> get previousValueMode => $composableBuilder(
    column: $table.previousValueMode,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get keepScreenAwake => $composableBuilder(
    column: $table.keepScreenAwake,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get smartSupersetScrolling => $composableBuilder(
    column: $table.smartSupersetScrolling,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hapticFeedback => $composableBuilder(
    column: $table.hapticFeedback,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get prNotifications => $composableBuilder(
    column: $table.prNotifications,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get includeWarmupsInPr => $composableBuilder(
    column: $table.includeWarmupsInPr,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get restTimerEnabled => $composableBuilder(
    column: $table.restTimerEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$UserSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserSettingsTable,
          UserSetting,
          $$UserSettingsTableFilterComposer,
          $$UserSettingsTableOrderingComposer,
          $$UserSettingsTableAnnotationComposer,
          $$UserSettingsTableCreateCompanionBuilder,
          $$UserSettingsTableUpdateCompanionBuilder,
          (
            UserSetting,
            BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
          ),
          UserSetting,
          PrefetchHooks Function()
        > {
  $$UserSettingsTableTableManager(_$AppDatabase db, $UserSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<String> themeVariant = const Value.absent(),
                Value<String> weightUnit = const Value.absent(),
                Value<String> distanceUnit = const Value.absent(),
                Value<String> measurementUnit = const Value.absent(),
                Value<int> weekStartDay = const Value.absent(),
                Value<int> defaultRestSeconds = const Value.absent(),
                Value<bool> timerSoundEnabled = const Value.absent(),
                Value<String> timerSoundKey = const Value.absent(),
                Value<int> timerVolume = const Value.absent(),
                Value<bool> showRpe = const Value.absent(),
                Value<String> previousValueMode = const Value.absent(),
                Value<bool> keepScreenAwake = const Value.absent(),
                Value<bool> smartSupersetScrolling = const Value.absent(),
                Value<bool> hapticFeedback = const Value.absent(),
                Value<bool> prNotifications = const Value.absent(),
                Value<bool> includeWarmupsInPr = const Value.absent(),
                Value<bool> restTimerEnabled = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion(
                id: id,
                themeMode: themeMode,
                themeVariant: themeVariant,
                weightUnit: weightUnit,
                distanceUnit: distanceUnit,
                measurementUnit: measurementUnit,
                weekStartDay: weekStartDay,
                defaultRestSeconds: defaultRestSeconds,
                timerSoundEnabled: timerSoundEnabled,
                timerSoundKey: timerSoundKey,
                timerVolume: timerVolume,
                showRpe: showRpe,
                previousValueMode: previousValueMode,
                keepScreenAwake: keepScreenAwake,
                smartSupersetScrolling: smartSupersetScrolling,
                hapticFeedback: hapticFeedback,
                prNotifications: prNotifications,
                includeWarmupsInPr: includeWarmupsInPr,
                restTimerEnabled: restTimerEnabled,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> themeMode = const Value.absent(),
                Value<String> themeVariant = const Value.absent(),
                Value<String> weightUnit = const Value.absent(),
                Value<String> distanceUnit = const Value.absent(),
                Value<String> measurementUnit = const Value.absent(),
                Value<int> weekStartDay = const Value.absent(),
                Value<int> defaultRestSeconds = const Value.absent(),
                Value<bool> timerSoundEnabled = const Value.absent(),
                Value<String> timerSoundKey = const Value.absent(),
                Value<int> timerVolume = const Value.absent(),
                Value<bool> showRpe = const Value.absent(),
                Value<String> previousValueMode = const Value.absent(),
                Value<bool> keepScreenAwake = const Value.absent(),
                Value<bool> smartSupersetScrolling = const Value.absent(),
                Value<bool> hapticFeedback = const Value.absent(),
                Value<bool> prNotifications = const Value.absent(),
                Value<bool> includeWarmupsInPr = const Value.absent(),
                Value<bool> restTimerEnabled = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion.insert(
                id: id,
                themeMode: themeMode,
                themeVariant: themeVariant,
                weightUnit: weightUnit,
                distanceUnit: distanceUnit,
                measurementUnit: measurementUnit,
                weekStartDay: weekStartDay,
                defaultRestSeconds: defaultRestSeconds,
                timerSoundEnabled: timerSoundEnabled,
                timerSoundKey: timerSoundKey,
                timerVolume: timerVolume,
                showRpe: showRpe,
                previousValueMode: previousValueMode,
                keepScreenAwake: keepScreenAwake,
                smartSupersetScrolling: smartSupersetScrolling,
                hapticFeedback: hapticFeedback,
                prNotifications: prNotifications,
                includeWarmupsInPr: includeWarmupsInPr,
                restTimerEnabled: restTimerEnabled,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserSettingsTable, UserSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $UserSettingsTable,
                    UserSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserSettingsTable,
      UserSetting,
      $$UserSettingsTableFilterComposer,
      $$UserSettingsTableOrderingComposer,
      $$UserSettingsTableAnnotationComposer,
      $$UserSettingsTableCreateCompanionBuilder,
      $$UserSettingsTableUpdateCompanionBuilder,
      (
        UserSetting,
        BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
      ),
      UserSetting,
      PrefetchHooks Function()
    >;
typedef $$MuscleGroupsTableCreateCompanionBuilder =
    MuscleGroupsCompanion Function({
      required String id,
      required String slug,
      required String name,
      required String bodyRegion,
      required int sortOrder,
      Value<int> rowid,
    });
typedef $$MuscleGroupsTableUpdateCompanionBuilder =
    MuscleGroupsCompanion Function({
      Value<String> id,
      Value<String> slug,
      Value<String> name,
      Value<String> bodyRegion,
      Value<int> sortOrder,
      Value<int> rowid,
    });

final class $$MuscleGroupsTableReferences
    extends BaseReferences<_$AppDatabase, $MuscleGroupsTable, MuscleGroup> {
  $$MuscleGroupsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ExercisesTable, List<Exercise>>
  _exercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exercises,
    aliasName: 'muscle_groups__id__exercises__primary_muscle_id',
  );

  $$ExercisesTableProcessedTableManager get exercisesRefs {
    final manager = $$ExercisesTableTableManager($_db, $_db.exercises).filter(
      (f) => f.primaryMuscleId.id.sqlEquals($_itemColumn<String>('id')!),
    );

    final cache = $_typedResult.readTableOrNull(_exercisesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExerciseMusclesTable, List<ExerciseMuscle>>
  _exerciseMusclesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exerciseMuscles,
    aliasName: 'muscle_groups__id__exercise_muscles__muscle_group_id',
  );

  $$ExerciseMusclesTableProcessedTableManager get exerciseMusclesRefs {
    final manager = $$ExerciseMusclesTableTableManager(
      $_db,
      $_db.exerciseMuscles,
    ).filter((f) => f.muscleGroupId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _exerciseMusclesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MuscleGroupsTableFilterComposer
    extends Composer<_$AppDatabase, $MuscleGroupsTable> {
  $$MuscleGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slug => $composableBuilder(
    column: $table.slug,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyRegion => $composableBuilder(
    column: $table.bodyRegion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> exercisesRefs(
    Expression<bool> Function($$ExercisesTableFilterComposer f) f,
  ) {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.primaryMuscleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> exerciseMusclesRefs(
    Expression<bool> Function($$ExerciseMusclesTableFilterComposer f) f,
  ) {
    final $$ExerciseMusclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMuscles,
      getReferencedColumn: (t) => t.muscleGroupId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMusclesTableFilterComposer(
            $db: $db,
            $table: $db.exerciseMuscles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MuscleGroupsTableOrderingComposer
    extends Composer<_$AppDatabase, $MuscleGroupsTable> {
  $$MuscleGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slug => $composableBuilder(
    column: $table.slug,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyRegion => $composableBuilder(
    column: $table.bodyRegion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MuscleGroupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MuscleGroupsTable> {
  $$MuscleGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get slug =>
      $composableBuilder(column: $table.slug, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get bodyRegion => $composableBuilder(
    column: $table.bodyRegion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> exercisesRefs<T extends Object>(
    Expression<T> Function($$ExercisesTableAnnotationComposer a) f,
  ) {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.primaryMuscleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> exerciseMusclesRefs<T extends Object>(
    Expression<T> Function($$ExerciseMusclesTableAnnotationComposer a) f,
  ) {
    final $$ExerciseMusclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMuscles,
      getReferencedColumn: (t) => t.muscleGroupId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMusclesTableAnnotationComposer(
            $db: $db,
            $table: $db.exerciseMuscles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MuscleGroupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MuscleGroupsTable,
          MuscleGroup,
          $$MuscleGroupsTableFilterComposer,
          $$MuscleGroupsTableOrderingComposer,
          $$MuscleGroupsTableAnnotationComposer,
          $$MuscleGroupsTableCreateCompanionBuilder,
          $$MuscleGroupsTableUpdateCompanionBuilder,
          (MuscleGroup, $$MuscleGroupsTableReferences),
          MuscleGroup,
          PrefetchHooks Function({bool exercisesRefs, bool exerciseMusclesRefs})
        > {
  $$MuscleGroupsTableTableManager(_$AppDatabase db, $MuscleGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MuscleGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MuscleGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MuscleGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> slug = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> bodyRegion = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MuscleGroupsCompanion(
                id: id,
                slug: slug,
                name: name,
                bodyRegion: bodyRegion,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String slug,
                required String name,
                required String bodyRegion,
                required int sortOrder,
                Value<int> rowid = const Value.absent(),
              }) => MuscleGroupsCompanion.insert(
                id: id,
                slug: slug,
                name: name,
                bodyRegion: bodyRegion,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MuscleGroupsTable, MuscleGroup>(table),
                  $$MuscleGroupsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({exercisesRefs = false, exerciseMusclesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (exercisesRefs) db.exercises,
                    if (exerciseMusclesRefs) db.exerciseMuscles,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (exercisesRefs)
                        await $_getPrefetchedDataByColumns<
                          MuscleGroup,
                          $MuscleGroupsTable,
                          Exercise,
                          $ExercisesTable
                        >(
                          currentTable: table,
                          referencedTable: $$MuscleGroupsTableReferences
                              ._exercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MuscleGroupsTableReferences(
                                db,
                                table,
                                p0,
                              ).exercisesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'primary_muscle_id',
                          typedResults: items,
                        ),
                      if (exerciseMusclesRefs)
                        await $_getPrefetchedDataByColumns<
                          MuscleGroup,
                          $MuscleGroupsTable,
                          ExerciseMuscle,
                          $ExerciseMusclesTable
                        >(
                          currentTable: table,
                          referencedTable: $$MuscleGroupsTableReferences
                              ._exerciseMusclesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$MuscleGroupsTableReferences(
                                db,
                                table,
                                p0,
                              ).exerciseMusclesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'muscle_group_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$MuscleGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MuscleGroupsTable,
      MuscleGroup,
      $$MuscleGroupsTableFilterComposer,
      $$MuscleGroupsTableOrderingComposer,
      $$MuscleGroupsTableAnnotationComposer,
      $$MuscleGroupsTableCreateCompanionBuilder,
      $$MuscleGroupsTableUpdateCompanionBuilder,
      (MuscleGroup, $$MuscleGroupsTableReferences),
      MuscleGroup,
      PrefetchHooks Function({bool exercisesRefs, bool exerciseMusclesRefs})
    >;
typedef $$ExercisesTableCreateCompanionBuilder = ExercisesCompanion Function({
  required String id,
  required String name,
  Value<String> description,
  required String equipment,
  required String primaryMuscleId,
  required String exerciseType,
  Value<String> instructions,
  Value<int> defaultIncrementGrams,
  Value<bool> isCustom,
  Value<bool> isFavorite,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int?> archivedAtMs,
  Value<int> rowid,
});
typedef $$ExercisesTableUpdateCompanionBuilder = ExercisesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> description,
  Value<String> equipment,
  Value<String> primaryMuscleId,
  Value<String> exerciseType,
  Value<String> instructions,
  Value<int> defaultIncrementGrams,
  Value<bool> isCustom,
  Value<bool> isFavorite,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int?> archivedAtMs,
  Value<int> rowid,
});

final class $$ExercisesTableReferences
    extends BaseReferences<_$AppDatabase, $ExercisesTable, Exercise> {
  $$ExercisesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MuscleGroupsTable _primaryMuscleIdTable(_$AppDatabase db) => db
      .muscleGroups
      .createAlias('exercises__primary_muscle_id__muscle_groups__id');

  $$MuscleGroupsTableProcessedTableManager get primaryMuscleId {
    final $_column = $_itemColumn<String>('primary_muscle_id')!;

    final manager = $$MuscleGroupsTableTableManager(
      $_db,
      $_db.muscleGroups,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_primaryMuscleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ExerciseMusclesTable, List<ExerciseMuscle>>
  _exerciseMusclesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exerciseMuscles,
    aliasName: 'exercises__id__exercise_muscles__exercise_id',
  );

  $$ExerciseMusclesTableProcessedTableManager get exerciseMusclesRefs {
    final manager = $$ExerciseMusclesTableTableManager(
      $_db,
      $_db.exerciseMuscles,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _exerciseMusclesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExerciseMediaTable, List<ExerciseMediaData>>
  _exerciseMediaRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exerciseMedia,
    aliasName: 'exercises__id__exercise_media__exercise_id',
  );

  $$ExerciseMediaTableProcessedTableManager get exerciseMediaRefs {
    final manager = $$ExerciseMediaTableTableManager(
      $_db,
      $_db.exerciseMedia,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_exerciseMediaRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExerciseNotesTable, List<ExerciseNote>>
  _exerciseNotesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exerciseNotes,
    aliasName: 'exercises__id__exercise_notes__exercise_id',
  );

  $$ExerciseNotesTableProcessedTableManager get exerciseNotesRefs {
    final manager = $$ExerciseNotesTableTableManager(
      $_db,
      $_db.exerciseNotes,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_exerciseNotesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RoutineExercisesTable, List<RoutineExercise>>
  _routineExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.routineExercises,
    aliasName: 'exercises__id__routine_exercises__exercise_id',
  );

  $$RoutineExercisesTableProcessedTableManager get routineExercisesRefs {
    final manager = $$RoutineExercisesTableTableManager(
      $_db,
      $_db.routineExercises,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _routineExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WorkoutExercisesTable, List<WorkoutExercise>>
  _workoutExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutExercises,
    aliasName: 'exercises__id__workout_exercises__exercise_id',
  );

  $$WorkoutExercisesTableProcessedTableManager get workoutExercisesRefs {
    final manager = $$WorkoutExercisesTableTableManager(
      $_db,
      $_db.workoutExercises,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _workoutExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PersonalRecordsTable, List<PersonalRecord>>
  _personalRecordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.personalRecords,
    aliasName: 'exercises__id__personal_records__exercise_id',
  );

  $$PersonalRecordsTableProcessedTableManager get personalRecordsRefs {
    final manager = $$PersonalRecordsTableTableManager(
      $_db,
      $_db.personalRecords,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _personalRecordsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseType => $composableBuilder(
    column: $table.exerciseType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get defaultIncrementGrams => $composableBuilder(
    column: $table.defaultIncrementGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get archivedAtMs => $composableBuilder(
    column: $table.archivedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$MuscleGroupsTableFilterComposer get primaryMuscleId {
    final $$MuscleGroupsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.primaryMuscleId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableFilterComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> exerciseMusclesRefs(
    Expression<bool> Function($$ExerciseMusclesTableFilterComposer f) f,
  ) {
    final $$ExerciseMusclesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMuscles,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMusclesTableFilterComposer(
            $db: $db,
            $table: $db.exerciseMuscles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> exerciseMediaRefs(
    Expression<bool> Function($$ExerciseMediaTableFilterComposer f) f,
  ) {
    final $$ExerciseMediaTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMedia,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMediaTableFilterComposer(
            $db: $db,
            $table: $db.exerciseMedia,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> exerciseNotesRefs(
    Expression<bool> Function($$ExerciseNotesTableFilterComposer f) f,
  ) {
    final $$ExerciseNotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseNotes,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseNotesTableFilterComposer(
            $db: $db,
            $table: $db.exerciseNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> routineExercisesRefs(
    Expression<bool> Function($$RoutineExercisesTableFilterComposer f) f,
  ) {
    final $$RoutineExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableFilterComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> workoutExercisesRefs(
    Expression<bool> Function($$WorkoutExercisesTableFilterComposer f) f,
  ) {
    final $$WorkoutExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableFilterComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> personalRecordsRefs(
    Expression<bool> Function($$PersonalRecordsTableFilterComposer f) f,
  ) {
    final $$PersonalRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableFilterComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseType => $composableBuilder(
    column: $table.exerciseType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get defaultIncrementGrams => $composableBuilder(
    column: $table.defaultIncrementGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get archivedAtMs => $composableBuilder(
    column: $table.archivedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$MuscleGroupsTableOrderingComposer get primaryMuscleId {
    final $$MuscleGroupsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.primaryMuscleId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableOrderingComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equipment =>
      $composableBuilder(column: $table.equipment, builder: (column) => column);

  GeneratedColumn<String> get exerciseType => $composableBuilder(
    column: $table.exerciseType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get defaultIncrementGrams => $composableBuilder(
    column: $table.defaultIncrementGrams,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCustom =>
      $composableBuilder(column: $table.isCustom, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get archivedAtMs => $composableBuilder(
    column: $table.archivedAtMs,
    builder: (column) => column,
  );

  $$MuscleGroupsTableAnnotationComposer get primaryMuscleId {
    final $$MuscleGroupsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.primaryMuscleId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableAnnotationComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> exerciseMusclesRefs<T extends Object>(
    Expression<T> Function($$ExerciseMusclesTableAnnotationComposer a) f,
  ) {
    final $$ExerciseMusclesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMuscles,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMusclesTableAnnotationComposer(
            $db: $db,
            $table: $db.exerciseMuscles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> exerciseMediaRefs<T extends Object>(
    Expression<T> Function($$ExerciseMediaTableAnnotationComposer a) f,
  ) {
    final $$ExerciseMediaTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseMedia,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseMediaTableAnnotationComposer(
            $db: $db,
            $table: $db.exerciseMedia,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> exerciseNotesRefs<T extends Object>(
    Expression<T> Function($$ExerciseNotesTableAnnotationComposer a) f,
  ) {
    final $$ExerciseNotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exerciseNotes,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExerciseNotesTableAnnotationComposer(
            $db: $db,
            $table: $db.exerciseNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> routineExercisesRefs<T extends Object>(
    Expression<T> Function($$RoutineExercisesTableAnnotationComposer a) f,
  ) {
    final $$RoutineExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> workoutExercisesRefs<T extends Object>(
    Expression<T> Function($$WorkoutExercisesTableAnnotationComposer a) f,
  ) {
    final $$WorkoutExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> personalRecordsRefs<T extends Object>(
    Expression<T> Function($$PersonalRecordsTableAnnotationComposer a) f,
  ) {
    final $$PersonalRecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExercisesTable,
          Exercise,
          $$ExercisesTableFilterComposer,
          $$ExercisesTableOrderingComposer,
          $$ExercisesTableAnnotationComposer,
          $$ExercisesTableCreateCompanionBuilder,
          $$ExercisesTableUpdateCompanionBuilder,
          (Exercise, $$ExercisesTableReferences),
          Exercise,
          PrefetchHooks Function({
            bool primaryMuscleId,
            bool exerciseMusclesRefs,
            bool exerciseMediaRefs,
            bool exerciseNotesRefs,
            bool routineExercisesRefs,
            bool workoutExercisesRefs,
            bool personalRecordsRefs,
          })
        > {
  $$ExercisesTableTableManager(_$AppDatabase db, $ExercisesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> equipment = const Value.absent(),
                Value<String> primaryMuscleId = const Value.absent(),
                Value<String> exerciseType = const Value.absent(),
                Value<String> instructions = const Value.absent(),
                Value<int> defaultIncrementGrams = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int?> archivedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion(
                id: id,
                name: name,
                description: description,
                equipment: equipment,
                primaryMuscleId: primaryMuscleId,
                exerciseType: exerciseType,
                instructions: instructions,
                defaultIncrementGrams: defaultIncrementGrams,
                isCustom: isCustom,
                isFavorite: isFavorite,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                archivedAtMs: archivedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> description = const Value.absent(),
                required String equipment,
                required String primaryMuscleId,
                required String exerciseType,
                Value<String> instructions = const Value.absent(),
                Value<int> defaultIncrementGrams = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int?> archivedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion.insert(
                id: id,
                name: name,
                description: description,
                equipment: equipment,
                primaryMuscleId: primaryMuscleId,
                exerciseType: exerciseType,
                instructions: instructions,
                defaultIncrementGrams: defaultIncrementGrams,
                isCustom: isCustom,
                isFavorite: isFavorite,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                archivedAtMs: archivedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExercisesTable, Exercise>(table),
                  $$ExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                primaryMuscleId = false,
                exerciseMusclesRefs = false,
                exerciseMediaRefs = false,
                exerciseNotesRefs = false,
                routineExercisesRefs = false,
                workoutExercisesRefs = false,
                personalRecordsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (exerciseMusclesRefs) db.exerciseMuscles,
                    if (exerciseMediaRefs) db.exerciseMedia,
                    if (exerciseNotesRefs) db.exerciseNotes,
                    if (routineExercisesRefs) db.routineExercises,
                    if (workoutExercisesRefs) db.workoutExercises,
                    if (personalRecordsRefs) db.personalRecords,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (primaryMuscleId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.primaryMuscleId,
                            referencedTable: $$ExercisesTableReferences
                                ._primaryMuscleIdTable(db),
                            referencedColumn: $$ExercisesTableReferences
                                ._primaryMuscleIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (exerciseMusclesRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          ExerciseMuscle,
                          $ExerciseMusclesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._exerciseMusclesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).exerciseMusclesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                      if (exerciseMediaRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          ExerciseMediaData,
                          $ExerciseMediaTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._exerciseMediaRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).exerciseMediaRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                      if (exerciseNotesRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          ExerciseNote,
                          $ExerciseNotesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._exerciseNotesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).exerciseNotesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                      if (routineExercisesRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          RoutineExercise,
                          $RoutineExercisesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._routineExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).routineExercisesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                      if (workoutExercisesRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          WorkoutExercise,
                          $WorkoutExercisesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._workoutExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutExercisesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                      if (personalRecordsRefs)
                        await $_getPrefetchedDataByColumns<
                          Exercise,
                          $ExercisesTable,
                          PersonalRecord,
                          $PersonalRecordsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._personalRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).personalRecordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'exercise_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExercisesTable,
      Exercise,
      $$ExercisesTableFilterComposer,
      $$ExercisesTableOrderingComposer,
      $$ExercisesTableAnnotationComposer,
      $$ExercisesTableCreateCompanionBuilder,
      $$ExercisesTableUpdateCompanionBuilder,
      (Exercise, $$ExercisesTableReferences),
      Exercise,
      PrefetchHooks Function({
        bool primaryMuscleId,
        bool exerciseMusclesRefs,
        bool exerciseMediaRefs,
        bool exerciseNotesRefs,
        bool routineExercisesRefs,
        bool workoutExercisesRefs,
        bool personalRecordsRefs,
      })
    >;
typedef $$ExerciseMusclesTableCreateCompanionBuilder =
    ExerciseMusclesCompanion Function({
      required String exerciseId,
      required String muscleGroupId,
      Value<String> role,
      Value<int> rowid,
    });
typedef $$ExerciseMusclesTableUpdateCompanionBuilder =
    ExerciseMusclesCompanion Function({
      Value<String> exerciseId,
      Value<String> muscleGroupId,
      Value<String> role,
      Value<int> rowid,
    });

final class $$ExerciseMusclesTableReferences
    extends
        BaseReferences<_$AppDatabase, $ExerciseMusclesTable, ExerciseMuscle> {
  $$ExerciseMusclesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('exercise_muscles__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $MuscleGroupsTable _muscleGroupIdTable(_$AppDatabase db) => db
      .muscleGroups
      .createAlias('exercise_muscles__muscle_group_id__muscle_groups__id');

  $$MuscleGroupsTableProcessedTableManager get muscleGroupId {
    final $_column = $_itemColumn<String>('muscle_group_id')!;

    final manager = $$MuscleGroupsTableTableManager(
      $_db,
      $_db.muscleGroups,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_muscleGroupIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExerciseMusclesTableFilterComposer
    extends Composer<_$AppDatabase, $ExerciseMusclesTable> {
  $$ExerciseMusclesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MuscleGroupsTableFilterComposer get muscleGroupId {
    final $$MuscleGroupsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.muscleGroupId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableFilterComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMusclesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExerciseMusclesTable> {
  $$ExerciseMusclesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MuscleGroupsTableOrderingComposer get muscleGroupId {
    final $$MuscleGroupsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.muscleGroupId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableOrderingComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMusclesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExerciseMusclesTable> {
  $$ExerciseMusclesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$MuscleGroupsTableAnnotationComposer get muscleGroupId {
    final $$MuscleGroupsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.muscleGroupId,
      referencedTable: $db.muscleGroups,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MuscleGroupsTableAnnotationComposer(
            $db: $db,
            $table: $db.muscleGroups,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMusclesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExerciseMusclesTable,
          ExerciseMuscle,
          $$ExerciseMusclesTableFilterComposer,
          $$ExerciseMusclesTableOrderingComposer,
          $$ExerciseMusclesTableAnnotationComposer,
          $$ExerciseMusclesTableCreateCompanionBuilder,
          $$ExerciseMusclesTableUpdateCompanionBuilder,
          (ExerciseMuscle, $$ExerciseMusclesTableReferences),
          ExerciseMuscle,
          PrefetchHooks Function({bool exerciseId, bool muscleGroupId})
        > {
  $$ExerciseMusclesTableTableManager(
    _$AppDatabase db,
    $ExerciseMusclesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExerciseMusclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExerciseMusclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExerciseMusclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> exerciseId = const Value.absent(),
                Value<String> muscleGroupId = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseMusclesCompanion(
                exerciseId: exerciseId,
                muscleGroupId: muscleGroupId,
                role: role,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String exerciseId,
                required String muscleGroupId,
                Value<String> role = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseMusclesCompanion.insert(
                exerciseId: exerciseId,
                muscleGroupId: muscleGroupId,
                role: role,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExerciseMusclesTable, ExerciseMuscle>(table),
                  $$ExerciseMusclesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({exerciseId = false, muscleGroupId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (exerciseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.exerciseId,
                        referencedTable: $$ExerciseMusclesTableReferences
                            ._exerciseIdTable(db),
                        referencedColumn: $$ExerciseMusclesTableReferences
                            ._exerciseIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (muscleGroupId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.muscleGroupId,
                        referencedTable: $$ExerciseMusclesTableReferences
                            ._muscleGroupIdTable(db),
                        referencedColumn: $$ExerciseMusclesTableReferences
                            ._muscleGroupIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ExerciseMusclesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExerciseMusclesTable,
      ExerciseMuscle,
      $$ExerciseMusclesTableFilterComposer,
      $$ExerciseMusclesTableOrderingComposer,
      $$ExerciseMusclesTableAnnotationComposer,
      $$ExerciseMusclesTableCreateCompanionBuilder,
      $$ExerciseMusclesTableUpdateCompanionBuilder,
      (ExerciseMuscle, $$ExerciseMusclesTableReferences),
      ExerciseMuscle,
      PrefetchHooks Function({bool exerciseId, bool muscleGroupId})
    >;
typedef $$ExerciseMediaTableCreateCompanionBuilder =
    ExerciseMediaCompanion Function({
      required String id,
      required String exerciseId,
      required String mediaType,
      required String assetPath,
      Value<String> caption,
      Value<int> sortOrder,
      Value<int> rowid,
    });
typedef $$ExerciseMediaTableUpdateCompanionBuilder =
    ExerciseMediaCompanion Function({
      Value<String> id,
      Value<String> exerciseId,
      Value<String> mediaType,
      Value<String> assetPath,
      Value<String> caption,
      Value<int> sortOrder,
      Value<int> rowid,
    });

final class $$ExerciseMediaTableReferences
    extends
        BaseReferences<_$AppDatabase, $ExerciseMediaTable, ExerciseMediaData> {
  $$ExerciseMediaTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('exercise_media__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExerciseMediaTableFilterComposer
    extends Composer<_$AppDatabase, $ExerciseMediaTable> {
  $$ExerciseMediaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get assetPath => $composableBuilder(
    column: $table.assetPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get caption => $composableBuilder(
    column: $table.caption,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMediaTableOrderingComposer
    extends Composer<_$AppDatabase, $ExerciseMediaTable> {
  $$ExerciseMediaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get assetPath => $composableBuilder(
    column: $table.assetPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get caption => $composableBuilder(
    column: $table.caption,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMediaTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExerciseMediaTable> {
  $$ExerciseMediaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<String> get assetPath =>
      $composableBuilder(column: $table.assetPath, builder: (column) => column);

  GeneratedColumn<String> get caption =>
      $composableBuilder(column: $table.caption, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseMediaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExerciseMediaTable,
          ExerciseMediaData,
          $$ExerciseMediaTableFilterComposer,
          $$ExerciseMediaTableOrderingComposer,
          $$ExerciseMediaTableAnnotationComposer,
          $$ExerciseMediaTableCreateCompanionBuilder,
          $$ExerciseMediaTableUpdateCompanionBuilder,
          (ExerciseMediaData, $$ExerciseMediaTableReferences),
          ExerciseMediaData,
          PrefetchHooks Function({bool exerciseId})
        > {
  $$ExerciseMediaTableTableManager(_$AppDatabase db, $ExerciseMediaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExerciseMediaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExerciseMediaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExerciseMediaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<String> mediaType = const Value.absent(),
                Value<String> assetPath = const Value.absent(),
                Value<String> caption = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseMediaCompanion(
                id: id,
                exerciseId: exerciseId,
                mediaType: mediaType,
                assetPath: assetPath,
                caption: caption,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String exerciseId,
                required String mediaType,
                required String assetPath,
                Value<String> caption = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseMediaCompanion.insert(
                id: id,
                exerciseId: exerciseId,
                mediaType: mediaType,
                assetPath: assetPath,
                caption: caption,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExerciseMediaTable, ExerciseMediaData>(table),
                  $$ExerciseMediaTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({exerciseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (exerciseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.exerciseId,
                        referencedTable: $$ExerciseMediaTableReferences
                            ._exerciseIdTable(db),
                        referencedColumn: $$ExerciseMediaTableReferences
                            ._exerciseIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ExerciseMediaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExerciseMediaTable,
      ExerciseMediaData,
      $$ExerciseMediaTableFilterComposer,
      $$ExerciseMediaTableOrderingComposer,
      $$ExerciseMediaTableAnnotationComposer,
      $$ExerciseMediaTableCreateCompanionBuilder,
      $$ExerciseMediaTableUpdateCompanionBuilder,
      (ExerciseMediaData, $$ExerciseMediaTableReferences),
      ExerciseMediaData,
      PrefetchHooks Function({bool exerciseId})
    >;
typedef $$ExerciseNotesTableCreateCompanionBuilder =
    ExerciseNotesCompanion Function({
      required String id,
      required String exerciseId,
      required String note,
      Value<bool> isPinned,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$ExerciseNotesTableUpdateCompanionBuilder =
    ExerciseNotesCompanion Function({
      Value<String> id,
      Value<String> exerciseId,
      Value<String> note,
      Value<bool> isPinned,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

final class $$ExerciseNotesTableReferences
    extends BaseReferences<_$AppDatabase, $ExerciseNotesTable, ExerciseNote> {
  $$ExerciseNotesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('exercise_notes__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExerciseNotesTableFilterComposer
    extends Composer<_$AppDatabase, $ExerciseNotesTable> {
  $$ExerciseNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExerciseNotesTable> {
  $$ExerciseNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExerciseNotesTable> {
  $$ExerciseNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExerciseNotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExerciseNotesTable,
          ExerciseNote,
          $$ExerciseNotesTableFilterComposer,
          $$ExerciseNotesTableOrderingComposer,
          $$ExerciseNotesTableAnnotationComposer,
          $$ExerciseNotesTableCreateCompanionBuilder,
          $$ExerciseNotesTableUpdateCompanionBuilder,
          (ExerciseNote, $$ExerciseNotesTableReferences),
          ExerciseNote,
          PrefetchHooks Function({bool exerciseId})
        > {
  $$ExerciseNotesTableTableManager(_$AppDatabase db, $ExerciseNotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExerciseNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExerciseNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExerciseNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExerciseNotesCompanion(
                id: id,
                exerciseId: exerciseId,
                note: note,
                isPinned: isPinned,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String exerciseId,
                required String note,
                Value<bool> isPinned = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => ExerciseNotesCompanion.insert(
                id: id,
                exerciseId: exerciseId,
                note: note,
                isPinned: isPinned,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExerciseNotesTable, ExerciseNote>(table),
                  $$ExerciseNotesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({exerciseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (exerciseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.exerciseId,
                        referencedTable: $$ExerciseNotesTableReferences
                            ._exerciseIdTable(db),
                        referencedColumn: $$ExerciseNotesTableReferences
                            ._exerciseIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ExerciseNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExerciseNotesTable,
      ExerciseNote,
      $$ExerciseNotesTableFilterComposer,
      $$ExerciseNotesTableOrderingComposer,
      $$ExerciseNotesTableAnnotationComposer,
      $$ExerciseNotesTableCreateCompanionBuilder,
      $$ExerciseNotesTableUpdateCompanionBuilder,
      (ExerciseNote, $$ExerciseNotesTableReferences),
      ExerciseNote,
      PrefetchHooks Function({bool exerciseId})
    >;
typedef $$RoutineFoldersTableCreateCompanionBuilder =
    RoutineFoldersCompanion Function({
      required String id,
      required String name,
      required int sortOrder,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$RoutineFoldersTableUpdateCompanionBuilder =
    RoutineFoldersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> sortOrder,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

final class $$RoutineFoldersTableReferences
    extends BaseReferences<_$AppDatabase, $RoutineFoldersTable, RoutineFolder> {
  $$RoutineFoldersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$RoutinesTable, List<Routine>> _routinesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.routines,
    aliasName: 'routine_folders__id__routines__folder_id',
  );

  $$RoutinesTableProcessedTableManager get routinesRefs {
    final manager = $$RoutinesTableTableManager(
      $_db,
      $_db.routines,
    ).filter((f) => f.folderId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_routinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RoutineFoldersTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineFoldersTable> {
  $$RoutineFoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> routinesRefs(
    Expression<bool> Function($$RoutinesTableFilterComposer f) f,
  ) {
    final $$RoutinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableFilterComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutineFoldersTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineFoldersTable> {
  $$RoutineFoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutineFoldersTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineFoldersTable> {
  $$RoutineFoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  Expression<T> routinesRefs<T extends Object>(
    Expression<T> Function($$RoutinesTableAnnotationComposer a) f,
  ) {
    final $$RoutinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.folderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableAnnotationComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutineFoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutineFoldersTable,
          RoutineFolder,
          $$RoutineFoldersTableFilterComposer,
          $$RoutineFoldersTableOrderingComposer,
          $$RoutineFoldersTableAnnotationComposer,
          $$RoutineFoldersTableCreateCompanionBuilder,
          $$RoutineFoldersTableUpdateCompanionBuilder,
          (RoutineFolder, $$RoutineFoldersTableReferences),
          RoutineFolder,
          PrefetchHooks Function({bool routinesRefs})
        > {
  $$RoutineFoldersTableTableManager(
    _$AppDatabase db,
    $RoutineFoldersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineFoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineFoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineFoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineFoldersCompanion(
                id: id,
                name: name,
                sortOrder: sortOrder,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required int sortOrder,
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => RoutineFoldersCompanion.insert(
                id: id,
                name: name,
                sortOrder: sortOrder,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutineFoldersTable, RoutineFolder>(table),
                  $$RoutineFoldersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routinesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (routinesRefs) db.routines],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (routinesRefs)
                    await $_getPrefetchedDataByColumns<
                      RoutineFolder,
                      $RoutineFoldersTable,
                      Routine,
                      $RoutinesTable
                    >(
                      currentTable: table,
                      referencedTable: $$RoutineFoldersTableReferences
                          ._routinesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$RoutineFoldersTableReferences(
                            db,
                            table,
                            p0,
                          ).routinesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'folder_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$RoutineFoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutineFoldersTable,
      RoutineFolder,
      $$RoutineFoldersTableFilterComposer,
      $$RoutineFoldersTableOrderingComposer,
      $$RoutineFoldersTableAnnotationComposer,
      $$RoutineFoldersTableCreateCompanionBuilder,
      $$RoutineFoldersTableUpdateCompanionBuilder,
      (RoutineFolder, $$RoutineFoldersTableReferences),
      RoutineFolder,
      PrefetchHooks Function({bool routinesRefs})
    >;
typedef $$RoutinesTableCreateCompanionBuilder = RoutinesCompanion Function({
  required String id,
  Value<String?> folderId,
  required String name,
  Value<String> notes,
  required int sortOrder,
  Value<bool> isArchived,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> rowid,
});
typedef $$RoutinesTableUpdateCompanionBuilder = RoutinesCompanion Function({
  Value<String> id,
  Value<String?> folderId,
  Value<String> name,
  Value<String> notes,
  Value<int> sortOrder,
  Value<bool> isArchived,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> rowid,
});

final class $$RoutinesTableReferences
    extends BaseReferences<_$AppDatabase, $RoutinesTable, Routine> {
  $$RoutinesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RoutineFoldersTable _folderIdTable(_$AppDatabase db) =>
      db.routineFolders.createAlias('routines__folder_id__routine_folders__id');

  $$RoutineFoldersTableProcessedTableManager? get folderId {
    final $_column = $_itemColumn<String>('folder_id');
    if ($_column == null) return null;
    final manager = $$RoutineFoldersTableTableManager(
      $_db,
      $_db.routineFolders,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_folderIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$RoutineExercisesTable, List<RoutineExercise>>
  _routineExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.routineExercises,
    aliasName: 'routines__id__routine_exercises__routine_id',
  );

  $$RoutineExercisesTableProcessedTableManager get routineExercisesRefs {
    final manager = $$RoutineExercisesTableTableManager(
      $_db,
      $_db.routineExercises,
    ).filter((f) => f.routineId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _routineExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WorkoutsTable, List<Workout>> _workoutsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.workouts,
    aliasName: 'routines__id__workouts__routine_id',
  );

  $$WorkoutsTableProcessedTableManager get workoutsRefs {
    final manager = $$WorkoutsTableTableManager(
      $_db,
      $_db.workouts,
    ).filter((f) => f.routineId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_workoutsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RoutinesTableFilterComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$RoutineFoldersTableFilterComposer get folderId {
    final $$RoutineFoldersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.routineFolders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineFoldersTableFilterComposer(
            $db: $db,
            $table: $db.routineFolders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> routineExercisesRefs(
    Expression<bool> Function($$RoutineExercisesTableFilterComposer f) f,
  ) {
    final $$RoutineExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableFilterComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> workoutsRefs(
    Expression<bool> Function($$WorkoutsTableFilterComposer f) f,
  ) {
    final $$WorkoutsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableFilterComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutinesTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoutineFoldersTableOrderingComposer get folderId {
    final $$RoutineFoldersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.routineFolders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineFoldersTableOrderingComposer(
            $db: $db,
            $table: $db.routineFolders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  $$RoutineFoldersTableAnnotationComposer get folderId {
    final $$RoutineFoldersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.folderId,
      referencedTable: $db.routineFolders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineFoldersTableAnnotationComposer(
            $db: $db,
            $table: $db.routineFolders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> routineExercisesRefs<T extends Object>(
    Expression<T> Function($$RoutineExercisesTableAnnotationComposer a) f,
  ) {
    final $$RoutineExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> workoutsRefs<T extends Object>(
    Expression<T> Function($$WorkoutsTableAnnotationComposer a) f,
  ) {
    final $$WorkoutsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableAnnotationComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutinesTable,
          Routine,
          $$RoutinesTableFilterComposer,
          $$RoutinesTableOrderingComposer,
          $$RoutinesTableAnnotationComposer,
          $$RoutinesTableCreateCompanionBuilder,
          $$RoutinesTableUpdateCompanionBuilder,
          (Routine, $$RoutinesTableReferences),
          Routine,
          PrefetchHooks Function({
            bool folderId,
            bool routineExercisesRefs,
            bool workoutsRefs,
          })
        > {
  $$RoutinesTableTableManager(_$AppDatabase db, $RoutinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutinesCompanion(
                id: id,
                folderId: folderId,
                name: name,
                notes: notes,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> folderId = const Value.absent(),
                required String name,
                Value<String> notes = const Value.absent(),
                required int sortOrder,
                Value<bool> isArchived = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => RoutinesCompanion.insert(
                id: id,
                folderId: folderId,
                name: name,
                notes: notes,
                sortOrder: sortOrder,
                isArchived: isArchived,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutinesTable, Routine>(table),
                  $$RoutinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                folderId = false,
                routineExercisesRefs = false,
                workoutsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (routineExercisesRefs) db.routineExercises,
                    if (workoutsRefs) db.workouts,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (folderId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.folderId,
                            referencedTable: $$RoutinesTableReferences
                                ._folderIdTable(db),
                            referencedColumn: $$RoutinesTableReferences
                                ._folderIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (routineExercisesRefs)
                        await $_getPrefetchedDataByColumns<
                          Routine,
                          $RoutinesTable,
                          RoutineExercise,
                          $RoutineExercisesTable
                        >(
                          currentTable: table,
                          referencedTable: $$RoutinesTableReferences
                              ._routineExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RoutinesTableReferences(
                                db,
                                table,
                                p0,
                              ).routineExercisesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'routine_id',
                          typedResults: items,
                        ),
                      if (workoutsRefs)
                        await $_getPrefetchedDataByColumns<
                          Routine,
                          $RoutinesTable,
                          Workout,
                          $WorkoutsTable
                        >(
                          currentTable: table,
                          referencedTable: $$RoutinesTableReferences
                              ._workoutsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RoutinesTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'routine_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RoutinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutinesTable,
      Routine,
      $$RoutinesTableFilterComposer,
      $$RoutinesTableOrderingComposer,
      $$RoutinesTableAnnotationComposer,
      $$RoutinesTableCreateCompanionBuilder,
      $$RoutinesTableUpdateCompanionBuilder,
      (Routine, $$RoutinesTableReferences),
      Routine,
      PrefetchHooks Function({
        bool folderId,
        bool routineExercisesRefs,
        bool workoutsRefs,
      })
    >;
typedef $$RoutineExercisesTableCreateCompanionBuilder =
    RoutineExercisesCompanion Function({
      required String id,
      required String routineId,
      required String exerciseId,
      required int sortOrder,
      Value<String?> supersetGroupId,
      Value<int?> supersetOrder,
      Value<int> restSeconds,
      Value<String> notes,
      Value<int?> targetIncrementGrams,
      Value<int> rowid,
    });
typedef $$RoutineExercisesTableUpdateCompanionBuilder =
    RoutineExercisesCompanion Function({
      Value<String> id,
      Value<String> routineId,
      Value<String> exerciseId,
      Value<int> sortOrder,
      Value<String?> supersetGroupId,
      Value<int?> supersetOrder,
      Value<int> restSeconds,
      Value<String> notes,
      Value<int?> targetIncrementGrams,
      Value<int> rowid,
    });

final class $$RoutineExercisesTableReferences
    extends
        BaseReferences<_$AppDatabase, $RoutineExercisesTable, RoutineExercise> {
  $$RoutineExercisesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RoutinesTable _routineIdTable(_$AppDatabase db) =>
      db.routines.createAlias('routine_exercises__routine_id__routines__id');

  $$RoutinesTableProcessedTableManager get routineId {
    final $_column = $_itemColumn<String>('routine_id')!;

    final manager = $$RoutinesTableTableManager(
      $_db,
      $_db.routines,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routineIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('routine_exercises__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$RoutineSetsTable, List<RoutineSet>>
  _routineSetsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.routineSets,
    aliasName: 'routine_exercises__id__routine_sets__routine_exercise_id',
  );

  $$RoutineSetsTableProcessedTableManager get routineSetsRefs {
    final manager = $$RoutineSetsTableTableManager($_db, $_db.routineSets)
        .filter(
          (f) => f.routineExerciseId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(_routineSetsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RoutineExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetIncrementGrams => $composableBuilder(
    column: $table.targetIncrementGrams,
    builder: (column) => ColumnFilters(column),
  );

  $$RoutinesTableFilterComposer get routineId {
    final $$RoutinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableFilterComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> routineSetsRefs(
    Expression<bool> Function($$RoutineSetsTableFilterComposer f) f,
  ) {
    final $$RoutineSetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineSets,
      getReferencedColumn: (t) => t.routineExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineSetsTableFilterComposer(
            $db: $db,
            $table: $db.routineSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutineExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetIncrementGrams => $composableBuilder(
    column: $table.targetIncrementGrams,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoutinesTableOrderingComposer get routineId {
    final $$RoutinesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableOrderingComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get targetIncrementGrams => $composableBuilder(
    column: $table.targetIncrementGrams,
    builder: (column) => column,
  );

  $$RoutinesTableAnnotationComposer get routineId {
    final $$RoutinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableAnnotationComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> routineSetsRefs<T extends Object>(
    Expression<T> Function($$RoutineSetsTableAnnotationComposer a) f,
  ) {
    final $$RoutineSetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineSets,
      getReferencedColumn: (t) => t.routineExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineSetsTableAnnotationComposer(
            $db: $db,
            $table: $db.routineSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutineExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutineExercisesTable,
          RoutineExercise,
          $$RoutineExercisesTableFilterComposer,
          $$RoutineExercisesTableOrderingComposer,
          $$RoutineExercisesTableAnnotationComposer,
          $$RoutineExercisesTableCreateCompanionBuilder,
          $$RoutineExercisesTableUpdateCompanionBuilder,
          (RoutineExercise, $$RoutineExercisesTableReferences),
          RoutineExercise,
          PrefetchHooks Function({
            bool routineId,
            bool exerciseId,
            bool routineSetsRefs,
          })
        > {
  $$RoutineExercisesTableTableManager(
    _$AppDatabase db,
    $RoutineExercisesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> routineId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> supersetGroupId = const Value.absent(),
                Value<int?> supersetOrder = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> targetIncrementGrams = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineExercisesCompanion(
                id: id,
                routineId: routineId,
                exerciseId: exerciseId,
                sortOrder: sortOrder,
                supersetGroupId: supersetGroupId,
                supersetOrder: supersetOrder,
                restSeconds: restSeconds,
                notes: notes,
                targetIncrementGrams: targetIncrementGrams,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String routineId,
                required String exerciseId,
                required int sortOrder,
                Value<String?> supersetGroupId = const Value.absent(),
                Value<int?> supersetOrder = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> targetIncrementGrams = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineExercisesCompanion.insert(
                id: id,
                routineId: routineId,
                exerciseId: exerciseId,
                sortOrder: sortOrder,
                supersetGroupId: supersetGroupId,
                supersetOrder: supersetOrder,
                restSeconds: restSeconds,
                notes: notes,
                targetIncrementGrams: targetIncrementGrams,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutineExercisesTable, RoutineExercise>(table),
                  $$RoutineExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                routineId = false,
                exerciseId = false,
                routineSetsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (routineSetsRefs) db.routineSets,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (routineId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.routineId,
                            referencedTable: $$RoutineExercisesTableReferences
                                ._routineIdTable(db),
                            referencedColumn: $$RoutineExercisesTableReferences
                                ._routineIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (exerciseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.exerciseId,
                            referencedTable: $$RoutineExercisesTableReferences
                                ._exerciseIdTable(db),
                            referencedColumn: $$RoutineExercisesTableReferences
                                ._exerciseIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (routineSetsRefs)
                        await $_getPrefetchedDataByColumns<
                          RoutineExercise,
                          $RoutineExercisesTable,
                          RoutineSet,
                          $RoutineSetsTable
                        >(
                          currentTable: table,
                          referencedTable: $$RoutineExercisesTableReferences
                              ._routineSetsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RoutineExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).routineSetsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'routine_exercise_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RoutineExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutineExercisesTable,
      RoutineExercise,
      $$RoutineExercisesTableFilterComposer,
      $$RoutineExercisesTableOrderingComposer,
      $$RoutineExercisesTableAnnotationComposer,
      $$RoutineExercisesTableCreateCompanionBuilder,
      $$RoutineExercisesTableUpdateCompanionBuilder,
      (RoutineExercise, $$RoutineExercisesTableReferences),
      RoutineExercise,
      PrefetchHooks Function({
        bool routineId,
        bool exerciseId,
        bool routineSetsRefs,
      })
    >;
typedef $$RoutineSetsTableCreateCompanionBuilder =
    RoutineSetsCompanion Function({
      required String id,
      required String routineExerciseId,
      required int sortOrder,
      Value<String> setType,
      Value<int?> targetWeightGrams,
      Value<int?> targetReps,
      Value<int?> minReps,
      Value<int?> maxReps,
      Value<int?> targetDurationSeconds,
      Value<int?> targetDistanceMm,
      Value<int?> restSeconds,
      Value<int> rowid,
    });
typedef $$RoutineSetsTableUpdateCompanionBuilder =
    RoutineSetsCompanion Function({
      Value<String> id,
      Value<String> routineExerciseId,
      Value<int> sortOrder,
      Value<String> setType,
      Value<int?> targetWeightGrams,
      Value<int?> targetReps,
      Value<int?> minReps,
      Value<int?> maxReps,
      Value<int?> targetDurationSeconds,
      Value<int?> targetDistanceMm,
      Value<int?> restSeconds,
      Value<int> rowid,
    });

final class $$RoutineSetsTableReferences
    extends BaseReferences<_$AppDatabase, $RoutineSetsTable, RoutineSet> {
  $$RoutineSetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RoutineExercisesTable _routineExerciseIdTable(_$AppDatabase db) => db
      .routineExercises
      .createAlias('routine_sets__routine_exercise_id__routine_exercises__id');

  $$RoutineExercisesTableProcessedTableManager get routineExerciseId {
    final $_column = $_itemColumn<String>('routine_exercise_id')!;

    final manager = $$RoutineExercisesTableTableManager(
      $_db,
      $_db.routineExercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routineExerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RoutineSetsTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineSetsTable> {
  $$RoutineSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetReps => $composableBuilder(
    column: $table.targetReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minReps => $composableBuilder(
    column: $table.minReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get maxReps => $composableBuilder(
    column: $table.maxReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetDurationSeconds => $composableBuilder(
    column: $table.targetDurationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetDistanceMm => $composableBuilder(
    column: $table.targetDistanceMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  $$RoutineExercisesTableFilterComposer get routineExerciseId {
    final $$RoutineExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineExerciseId,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableFilterComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineSetsTable> {
  $$RoutineSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetReps => $composableBuilder(
    column: $table.targetReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minReps => $composableBuilder(
    column: $table.minReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get maxReps => $composableBuilder(
    column: $table.maxReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetDurationSeconds => $composableBuilder(
    column: $table.targetDurationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetDistanceMm => $composableBuilder(
    column: $table.targetDistanceMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoutineExercisesTableOrderingComposer get routineExerciseId {
    final $$RoutineExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineExerciseId,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineSetsTable> {
  $$RoutineSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get setType =>
      $composableBuilder(column: $table.setType, builder: (column) => column);

  GeneratedColumn<int> get targetWeightGrams => $composableBuilder(
    column: $table.targetWeightGrams,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetReps => $composableBuilder(
    column: $table.targetReps,
    builder: (column) => column,
  );

  GeneratedColumn<int> get minReps =>
      $composableBuilder(column: $table.minReps, builder: (column) => column);

  GeneratedColumn<int> get maxReps =>
      $composableBuilder(column: $table.maxReps, builder: (column) => column);

  GeneratedColumn<int> get targetDurationSeconds => $composableBuilder(
    column: $table.targetDurationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetDistanceMm => $composableBuilder(
    column: $table.targetDistanceMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  $$RoutineExercisesTableAnnotationComposer get routineExerciseId {
    final $$RoutineExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineExerciseId,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutineSetsTable,
          RoutineSet,
          $$RoutineSetsTableFilterComposer,
          $$RoutineSetsTableOrderingComposer,
          $$RoutineSetsTableAnnotationComposer,
          $$RoutineSetsTableCreateCompanionBuilder,
          $$RoutineSetsTableUpdateCompanionBuilder,
          (RoutineSet, $$RoutineSetsTableReferences),
          RoutineSet,
          PrefetchHooks Function({bool routineExerciseId})
        > {
  $$RoutineSetsTableTableManager(_$AppDatabase db, $RoutineSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> routineExerciseId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> setType = const Value.absent(),
                Value<int?> targetWeightGrams = const Value.absent(),
                Value<int?> targetReps = const Value.absent(),
                Value<int?> minReps = const Value.absent(),
                Value<int?> maxReps = const Value.absent(),
                Value<int?> targetDurationSeconds = const Value.absent(),
                Value<int?> targetDistanceMm = const Value.absent(),
                Value<int?> restSeconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineSetsCompanion(
                id: id,
                routineExerciseId: routineExerciseId,
                sortOrder: sortOrder,
                setType: setType,
                targetWeightGrams: targetWeightGrams,
                targetReps: targetReps,
                minReps: minReps,
                maxReps: maxReps,
                targetDurationSeconds: targetDurationSeconds,
                targetDistanceMm: targetDistanceMm,
                restSeconds: restSeconds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String routineExerciseId,
                required int sortOrder,
                Value<String> setType = const Value.absent(),
                Value<int?> targetWeightGrams = const Value.absent(),
                Value<int?> targetReps = const Value.absent(),
                Value<int?> minReps = const Value.absent(),
                Value<int?> maxReps = const Value.absent(),
                Value<int?> targetDurationSeconds = const Value.absent(),
                Value<int?> targetDistanceMm = const Value.absent(),
                Value<int?> restSeconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RoutineSetsCompanion.insert(
                id: id,
                routineExerciseId: routineExerciseId,
                sortOrder: sortOrder,
                setType: setType,
                targetWeightGrams: targetWeightGrams,
                targetReps: targetReps,
                minReps: minReps,
                maxReps: maxReps,
                targetDurationSeconds: targetDurationSeconds,
                targetDistanceMm: targetDistanceMm,
                restSeconds: restSeconds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutineSetsTable, RoutineSet>(table),
                  $$RoutineSetsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routineExerciseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (routineExerciseId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.routineExerciseId,
                        referencedTable: $$RoutineSetsTableReferences
                            ._routineExerciseIdTable(db),
                        referencedColumn: $$RoutineSetsTableReferences
                            ._routineExerciseIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RoutineSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutineSetsTable,
      RoutineSet,
      $$RoutineSetsTableFilterComposer,
      $$RoutineSetsTableOrderingComposer,
      $$RoutineSetsTableAnnotationComposer,
      $$RoutineSetsTableCreateCompanionBuilder,
      $$RoutineSetsTableUpdateCompanionBuilder,
      (RoutineSet, $$RoutineSetsTableReferences),
      RoutineSet,
      PrefetchHooks Function({bool routineExerciseId})
    >;
typedef $$WorkoutsTableCreateCompanionBuilder = WorkoutsCompanion Function({
  required String id,
  Value<String?> routineId,
  required String name,
  required int startedAtMs,
  Value<int?> endedAtMs,
  Value<int?> pausedAtMs,
  Value<int> accumulatedPausedMs,
  Value<int> durationSeconds,
  Value<String> status,
  Value<String> notes,
  Value<int?> activeTimerStartedAtMs,
  Value<int?> activeTimerDurationSeconds,
  Value<int?> activeTimerRemainingSeconds,
  Value<bool> activeTimerPaused,
  Value<String?> activeTimerExerciseId,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> rowid,
});
typedef $$WorkoutsTableUpdateCompanionBuilder = WorkoutsCompanion Function({
  Value<String> id,
  Value<String?> routineId,
  Value<String> name,
  Value<int> startedAtMs,
  Value<int?> endedAtMs,
  Value<int?> pausedAtMs,
  Value<int> accumulatedPausedMs,
  Value<int> durationSeconds,
  Value<String> status,
  Value<String> notes,
  Value<int?> activeTimerStartedAtMs,
  Value<int?> activeTimerDurationSeconds,
  Value<int?> activeTimerRemainingSeconds,
  Value<bool> activeTimerPaused,
  Value<String?> activeTimerExerciseId,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> rowid,
});

final class $$WorkoutsTableReferences
    extends BaseReferences<_$AppDatabase, $WorkoutsTable, Workout> {
  $$WorkoutsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RoutinesTable _routineIdTable(_$AppDatabase db) =>
      db.routines.createAlias('workouts__routine_id__routines__id');

  $$RoutinesTableProcessedTableManager? get routineId {
    final $_column = $_itemColumn<String>('routine_id');
    if ($_column == null) return null;
    final manager = $$RoutinesTableTableManager(
      $_db,
      $_db.routines,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routineIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$WorkoutExercisesTable, List<WorkoutExercise>>
  _workoutExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutExercises,
    aliasName: 'workouts__id__workout_exercises__workout_id',
  );

  $$WorkoutExercisesTableProcessedTableManager get workoutExercisesRefs {
    final manager = $$WorkoutExercisesTableTableManager(
      $_db,
      $_db.workoutExercises,
    ).filter((f) => f.workoutId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _workoutExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PersonalRecordsTable, List<PersonalRecord>>
  _personalRecordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.personalRecords,
    aliasName: 'workouts__id__personal_records__workout_id',
  );

  $$PersonalRecordsTableProcessedTableManager get personalRecordsRefs {
    final manager = $$PersonalRecordsTableTableManager(
      $_db,
      $_db.personalRecords,
    ).filter((f) => f.workoutId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _personalRecordsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WorkoutTagLinksTable, List<WorkoutTagLink>>
  _workoutTagLinksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutTagLinks,
    aliasName: 'workouts__id__workout_tag_links__workout_id',
  );

  $$WorkoutTagLinksTableProcessedTableManager get workoutTagLinksRefs {
    final manager = $$WorkoutTagLinksTableTableManager(
      $_db,
      $_db.workoutTagLinks,
    ).filter((f) => f.workoutId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _workoutTagLinksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WorkoutEventsTable, List<WorkoutEvent>>
  _workoutEventsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutEvents,
    aliasName: 'workouts__id__workout_events__workout_id',
  );

  $$WorkoutEventsTableProcessedTableManager get workoutEventsRefs {
    final manager = $$WorkoutEventsTableTableManager(
      $_db,
      $_db.workoutEvents,
    ).filter((f) => f.workoutId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_workoutEventsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$WorkoutsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutsTable> {
  $$WorkoutsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get accumulatedPausedMs => $composableBuilder(
    column: $table.accumulatedPausedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeTimerStartedAtMs => $composableBuilder(
    column: $table.activeTimerStartedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeTimerDurationSeconds => $composableBuilder(
    column: $table.activeTimerDurationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get activeTimerRemainingSeconds => $composableBuilder(
    column: $table.activeTimerRemainingSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get activeTimerPaused => $composableBuilder(
    column: $table.activeTimerPaused,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeTimerExerciseId => $composableBuilder(
    column: $table.activeTimerExerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$RoutinesTableFilterComposer get routineId {
    final $$RoutinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableFilterComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> workoutExercisesRefs(
    Expression<bool> Function($$WorkoutExercisesTableFilterComposer f) f,
  ) {
    final $$WorkoutExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableFilterComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> personalRecordsRefs(
    Expression<bool> Function($$PersonalRecordsTableFilterComposer f) f,
  ) {
    final $$PersonalRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableFilterComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> workoutTagLinksRefs(
    Expression<bool> Function($$WorkoutTagLinksTableFilterComposer f) f,
  ) {
    final $$WorkoutTagLinksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutTagLinks,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagLinksTableFilterComposer(
            $db: $db,
            $table: $db.workoutTagLinks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> workoutEventsRefs(
    Expression<bool> Function($$WorkoutEventsTableFilterComposer f) f,
  ) {
    final $$WorkoutEventsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutEvents,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutEventsTableFilterComposer(
            $db: $db,
            $table: $db.workoutEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutsTable> {
  $$WorkoutsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAtMs => $composableBuilder(
    column: $table.endedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get accumulatedPausedMs => $composableBuilder(
    column: $table.accumulatedPausedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeTimerStartedAtMs => $composableBuilder(
    column: $table.activeTimerStartedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeTimerDurationSeconds => $composableBuilder(
    column: $table.activeTimerDurationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get activeTimerRemainingSeconds => $composableBuilder(
    column: $table.activeTimerRemainingSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get activeTimerPaused => $composableBuilder(
    column: $table.activeTimerPaused,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeTimerExerciseId => $composableBuilder(
    column: $table.activeTimerExerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoutinesTableOrderingComposer get routineId {
    final $$RoutinesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableOrderingComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutsTable> {
  $$WorkoutsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get startedAtMs => $composableBuilder(
    column: $table.startedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get endedAtMs =>
      $composableBuilder(column: $table.endedAtMs, builder: (column) => column);

  GeneratedColumn<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get accumulatedPausedMs => $composableBuilder(
    column: $table.accumulatedPausedMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get activeTimerStartedAtMs => $composableBuilder(
    column: $table.activeTimerStartedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeTimerDurationSeconds => $composableBuilder(
    column: $table.activeTimerDurationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get activeTimerRemainingSeconds => $composableBuilder(
    column: $table.activeTimerRemainingSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get activeTimerPaused => $composableBuilder(
    column: $table.activeTimerPaused,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeTimerExerciseId => $composableBuilder(
    column: $table.activeTimerExerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  $$RoutinesTableAnnotationComposer get routineId {
    final $$RoutinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableAnnotationComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> workoutExercisesRefs<T extends Object>(
    Expression<T> Function($$WorkoutExercisesTableAnnotationComposer a) f,
  ) {
    final $$WorkoutExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> personalRecordsRefs<T extends Object>(
    Expression<T> Function($$PersonalRecordsTableAnnotationComposer a) f,
  ) {
    final $$PersonalRecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> workoutTagLinksRefs<T extends Object>(
    Expression<T> Function($$WorkoutTagLinksTableAnnotationComposer a) f,
  ) {
    final $$WorkoutTagLinksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutTagLinks,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagLinksTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutTagLinks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> workoutEventsRefs<T extends Object>(
    Expression<T> Function($$WorkoutEventsTableAnnotationComposer a) f,
  ) {
    final $$WorkoutEventsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutEvents,
      getReferencedColumn: (t) => t.workoutId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutEventsTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutsTable,
          Workout,
          $$WorkoutsTableFilterComposer,
          $$WorkoutsTableOrderingComposer,
          $$WorkoutsTableAnnotationComposer,
          $$WorkoutsTableCreateCompanionBuilder,
          $$WorkoutsTableUpdateCompanionBuilder,
          (Workout, $$WorkoutsTableReferences),
          Workout,
          PrefetchHooks Function({
            bool routineId,
            bool workoutExercisesRefs,
            bool personalRecordsRefs,
            bool workoutTagLinksRefs,
            bool workoutEventsRefs,
          })
        > {
  $$WorkoutsTableTableManager(_$AppDatabase db, $WorkoutsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> routineId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> startedAtMs = const Value.absent(),
                Value<int?> endedAtMs = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<int> accumulatedPausedMs = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> activeTimerStartedAtMs = const Value.absent(),
                Value<int?> activeTimerDurationSeconds = const Value.absent(),
                Value<int?> activeTimerRemainingSeconds = const Value.absent(),
                Value<bool> activeTimerPaused = const Value.absent(),
                Value<String?> activeTimerExerciseId = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutsCompanion(
                id: id,
                routineId: routineId,
                name: name,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                pausedAtMs: pausedAtMs,
                accumulatedPausedMs: accumulatedPausedMs,
                durationSeconds: durationSeconds,
                status: status,
                notes: notes,
                activeTimerStartedAtMs: activeTimerStartedAtMs,
                activeTimerDurationSeconds: activeTimerDurationSeconds,
                activeTimerRemainingSeconds: activeTimerRemainingSeconds,
                activeTimerPaused: activeTimerPaused,
                activeTimerExerciseId: activeTimerExerciseId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> routineId = const Value.absent(),
                required String name,
                required int startedAtMs,
                Value<int?> endedAtMs = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<int> accumulatedPausedMs = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> activeTimerStartedAtMs = const Value.absent(),
                Value<int?> activeTimerDurationSeconds = const Value.absent(),
                Value<int?> activeTimerRemainingSeconds = const Value.absent(),
                Value<bool> activeTimerPaused = const Value.absent(),
                Value<String?> activeTimerExerciseId = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => WorkoutsCompanion.insert(
                id: id,
                routineId: routineId,
                name: name,
                startedAtMs: startedAtMs,
                endedAtMs: endedAtMs,
                pausedAtMs: pausedAtMs,
                accumulatedPausedMs: accumulatedPausedMs,
                durationSeconds: durationSeconds,
                status: status,
                notes: notes,
                activeTimerStartedAtMs: activeTimerStartedAtMs,
                activeTimerDurationSeconds: activeTimerDurationSeconds,
                activeTimerRemainingSeconds: activeTimerRemainingSeconds,
                activeTimerPaused: activeTimerPaused,
                activeTimerExerciseId: activeTimerExerciseId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutsTable, Workout>(table),
                  $$WorkoutsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                routineId = false,
                workoutExercisesRefs = false,
                personalRecordsRefs = false,
                workoutTagLinksRefs = false,
                workoutEventsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (workoutExercisesRefs) db.workoutExercises,
                    if (personalRecordsRefs) db.personalRecords,
                    if (workoutTagLinksRefs) db.workoutTagLinks,
                    if (workoutEventsRefs) db.workoutEvents,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (routineId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.routineId,
                            referencedTable: $$WorkoutsTableReferences
                                ._routineIdTable(db),
                            referencedColumn: $$WorkoutsTableReferences
                                ._routineIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (workoutExercisesRefs)
                        await $_getPrefetchedDataByColumns<
                          Workout,
                          $WorkoutsTable,
                          WorkoutExercise,
                          $WorkoutExercisesTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutsTableReferences
                              ._workoutExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutsTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutExercisesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_id',
                          typedResults: items,
                        ),
                      if (personalRecordsRefs)
                        await $_getPrefetchedDataByColumns<
                          Workout,
                          $WorkoutsTable,
                          PersonalRecord,
                          $PersonalRecordsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutsTableReferences
                              ._personalRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutsTableReferences(
                                db,
                                table,
                                p0,
                              ).personalRecordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_id',
                          typedResults: items,
                        ),
                      if (workoutTagLinksRefs)
                        await $_getPrefetchedDataByColumns<
                          Workout,
                          $WorkoutsTable,
                          WorkoutTagLink,
                          $WorkoutTagLinksTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutsTableReferences
                              ._workoutTagLinksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutsTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutTagLinksRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_id',
                          typedResults: items,
                        ),
                      if (workoutEventsRefs)
                        await $_getPrefetchedDataByColumns<
                          Workout,
                          $WorkoutsTable,
                          WorkoutEvent,
                          $WorkoutEventsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutsTableReferences
                              ._workoutEventsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutsTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutEventsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$WorkoutsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutsTable,
      Workout,
      $$WorkoutsTableFilterComposer,
      $$WorkoutsTableOrderingComposer,
      $$WorkoutsTableAnnotationComposer,
      $$WorkoutsTableCreateCompanionBuilder,
      $$WorkoutsTableUpdateCompanionBuilder,
      (Workout, $$WorkoutsTableReferences),
      Workout,
      PrefetchHooks Function({
        bool routineId,
        bool workoutExercisesRefs,
        bool personalRecordsRefs,
        bool workoutTagLinksRefs,
        bool workoutEventsRefs,
      })
    >;
typedef $$WorkoutExercisesTableCreateCompanionBuilder =
    WorkoutExercisesCompanion Function({
      required String id,
      required String workoutId,
      required String exerciseId,
      required String exerciseNameSnapshot,
      required String exerciseTypeSnapshot,
      required String equipmentSnapshot,
      required String primaryMuscleIdSnapshot,
      required int sortOrder,
      Value<String?> supersetGroupId,
      Value<int?> supersetOrder,
      Value<int> restSeconds,
      Value<String> notes,
      Value<int> rowid,
    });
typedef $$WorkoutExercisesTableUpdateCompanionBuilder =
    WorkoutExercisesCompanion Function({
      Value<String> id,
      Value<String> workoutId,
      Value<String> exerciseId,
      Value<String> exerciseNameSnapshot,
      Value<String> exerciseTypeSnapshot,
      Value<String> equipmentSnapshot,
      Value<String> primaryMuscleIdSnapshot,
      Value<int> sortOrder,
      Value<String?> supersetGroupId,
      Value<int?> supersetOrder,
      Value<int> restSeconds,
      Value<String> notes,
      Value<int> rowid,
    });

final class $$WorkoutExercisesTableReferences
    extends
        BaseReferences<_$AppDatabase, $WorkoutExercisesTable, WorkoutExercise> {
  $$WorkoutExercisesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $WorkoutsTable _workoutIdTable(_$AppDatabase db) =>
      db.workouts.createAlias('workout_exercises__workout_id__workouts__id');

  $$WorkoutsTableProcessedTableManager get workoutId {
    final $_column = $_itemColumn<String>('workout_id')!;

    final manager = $$WorkoutsTableTableManager(
      $_db,
      $_db.workouts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('workout_exercises__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$WorkoutSetsTable, List<WorkoutSet>>
  _workoutSetsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutSets,
    aliasName: 'workout_exercises__id__workout_sets__workout_exercise_id',
  );

  $$WorkoutSetsTableProcessedTableManager get workoutSetsRefs {
    final manager = $$WorkoutSetsTableTableManager($_db, $_db.workoutSets)
        .filter(
          (f) => f.workoutExerciseId.id.sqlEquals($_itemColumn<String>('id')!),
        );

    final cache = $_typedResult.readTableOrNull(_workoutSetsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$WorkoutExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutExercisesTable> {
  $$WorkoutExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseNameSnapshot => $composableBuilder(
    column: $table.exerciseNameSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseTypeSnapshot => $composableBuilder(
    column: $table.exerciseTypeSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentSnapshot => $composableBuilder(
    column: $table.equipmentSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryMuscleIdSnapshot => $composableBuilder(
    column: $table.primaryMuscleIdSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  $$WorkoutsTableFilterComposer get workoutId {
    final $$WorkoutsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableFilterComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> workoutSetsRefs(
    Expression<bool> Function($$WorkoutSetsTableFilterComposer f) f,
  ) {
    final $$WorkoutSetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.workoutExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableFilterComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutExercisesTable> {
  $$WorkoutExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseNameSnapshot => $composableBuilder(
    column: $table.exerciseNameSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseTypeSnapshot => $composableBuilder(
    column: $table.exerciseTypeSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentSnapshot => $composableBuilder(
    column: $table.equipmentSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryMuscleIdSnapshot => $composableBuilder(
    column: $table.primaryMuscleIdSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  $$WorkoutsTableOrderingComposer get workoutId {
    final $$WorkoutsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableOrderingComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutExercisesTable> {
  $$WorkoutExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get exerciseNameSnapshot => $composableBuilder(
    column: $table.exerciseNameSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get exerciseTypeSnapshot => $composableBuilder(
    column: $table.exerciseTypeSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equipmentSnapshot => $composableBuilder(
    column: $table.equipmentSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get primaryMuscleIdSnapshot => $composableBuilder(
    column: $table.primaryMuscleIdSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get supersetGroupId => $composableBuilder(
    column: $table.supersetGroupId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get supersetOrder => $composableBuilder(
    column: $table.supersetOrder,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  $$WorkoutsTableAnnotationComposer get workoutId {
    final $$WorkoutsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableAnnotationComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> workoutSetsRefs<T extends Object>(
    Expression<T> Function($$WorkoutSetsTableAnnotationComposer a) f,
  ) {
    final $$WorkoutSetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.workoutExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutExercisesTable,
          WorkoutExercise,
          $$WorkoutExercisesTableFilterComposer,
          $$WorkoutExercisesTableOrderingComposer,
          $$WorkoutExercisesTableAnnotationComposer,
          $$WorkoutExercisesTableCreateCompanionBuilder,
          $$WorkoutExercisesTableUpdateCompanionBuilder,
          (WorkoutExercise, $$WorkoutExercisesTableReferences),
          WorkoutExercise,
          PrefetchHooks Function({
            bool workoutId,
            bool exerciseId,
            bool workoutSetsRefs,
          })
        > {
  $$WorkoutExercisesTableTableManager(
    _$AppDatabase db,
    $WorkoutExercisesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> workoutId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<String> exerciseNameSnapshot = const Value.absent(),
                Value<String> exerciseTypeSnapshot = const Value.absent(),
                Value<String> equipmentSnapshot = const Value.absent(),
                Value<String> primaryMuscleIdSnapshot = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> supersetGroupId = const Value.absent(),
                Value<int?> supersetOrder = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutExercisesCompanion(
                id: id,
                workoutId: workoutId,
                exerciseId: exerciseId,
                exerciseNameSnapshot: exerciseNameSnapshot,
                exerciseTypeSnapshot: exerciseTypeSnapshot,
                equipmentSnapshot: equipmentSnapshot,
                primaryMuscleIdSnapshot: primaryMuscleIdSnapshot,
                sortOrder: sortOrder,
                supersetGroupId: supersetGroupId,
                supersetOrder: supersetOrder,
                restSeconds: restSeconds,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String workoutId,
                required String exerciseId,
                required String exerciseNameSnapshot,
                required String exerciseTypeSnapshot,
                required String equipmentSnapshot,
                required String primaryMuscleIdSnapshot,
                required int sortOrder,
                Value<String?> supersetGroupId = const Value.absent(),
                Value<int?> supersetOrder = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutExercisesCompanion.insert(
                id: id,
                workoutId: workoutId,
                exerciseId: exerciseId,
                exerciseNameSnapshot: exerciseNameSnapshot,
                exerciseTypeSnapshot: exerciseTypeSnapshot,
                equipmentSnapshot: equipmentSnapshot,
                primaryMuscleIdSnapshot: primaryMuscleIdSnapshot,
                sortOrder: sortOrder,
                supersetGroupId: supersetGroupId,
                supersetOrder: supersetOrder,
                restSeconds: restSeconds,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutExercisesTable, WorkoutExercise>(table),
                  $$WorkoutExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                workoutId = false,
                exerciseId = false,
                workoutSetsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (workoutSetsRefs) db.workoutSets,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (workoutId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.workoutId,
                            referencedTable: $$WorkoutExercisesTableReferences
                                ._workoutIdTable(db),
                            referencedColumn: $$WorkoutExercisesTableReferences
                                ._workoutIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (exerciseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.exerciseId,
                            referencedTable: $$WorkoutExercisesTableReferences
                                ._exerciseIdTable(db),
                            referencedColumn: $$WorkoutExercisesTableReferences
                                ._exerciseIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (workoutSetsRefs)
                        await $_getPrefetchedDataByColumns<
                          WorkoutExercise,
                          $WorkoutExercisesTable,
                          WorkoutSet,
                          $WorkoutSetsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutExercisesTableReferences
                              ._workoutSetsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutSetsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_exercise_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$WorkoutExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutExercisesTable,
      WorkoutExercise,
      $$WorkoutExercisesTableFilterComposer,
      $$WorkoutExercisesTableOrderingComposer,
      $$WorkoutExercisesTableAnnotationComposer,
      $$WorkoutExercisesTableCreateCompanionBuilder,
      $$WorkoutExercisesTableUpdateCompanionBuilder,
      (WorkoutExercise, $$WorkoutExercisesTableReferences),
      WorkoutExercise,
      PrefetchHooks Function({
        bool workoutId,
        bool exerciseId,
        bool workoutSetsRefs,
      })
    >;
typedef $$WorkoutSetsTableCreateCompanionBuilder =
    WorkoutSetsCompanion Function({
      required String id,
      required String workoutExerciseId,
      required int sortOrder,
      Value<String> setType,
      Value<int?> weightGrams,
      Value<int?> reps,
      Value<int?> durationSeconds,
      Value<int?> distanceMm,
      Value<int?> rpeTenths,
      Value<bool> isCompleted,
      Value<int?> completedAtMs,
      Value<String> notes,
      Value<int> rowid,
    });
typedef $$WorkoutSetsTableUpdateCompanionBuilder =
    WorkoutSetsCompanion Function({
      Value<String> id,
      Value<String> workoutExerciseId,
      Value<int> sortOrder,
      Value<String> setType,
      Value<int?> weightGrams,
      Value<int?> reps,
      Value<int?> durationSeconds,
      Value<int?> distanceMm,
      Value<int?> rpeTenths,
      Value<bool> isCompleted,
      Value<int?> completedAtMs,
      Value<String> notes,
      Value<int> rowid,
    });

final class $$WorkoutSetsTableReferences
    extends BaseReferences<_$AppDatabase, $WorkoutSetsTable, WorkoutSet> {
  $$WorkoutSetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $WorkoutExercisesTable _workoutExerciseIdTable(_$AppDatabase db) => db
      .workoutExercises
      .createAlias('workout_sets__workout_exercise_id__workout_exercises__id');

  $$WorkoutExercisesTableProcessedTableManager get workoutExerciseId {
    final $_column = $_itemColumn<String>('workout_exercise_id')!;

    final manager = $$WorkoutExercisesTableTableManager(
      $_db,
      $_db.workoutExercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutExerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PersonalRecordsTable, List<PersonalRecord>>
  _personalRecordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.personalRecords,
    aliasName: 'workout_sets__id__personal_records__workout_set_id',
  );

  $$PersonalRecordsTableProcessedTableManager get personalRecordsRefs {
    final manager = $$PersonalRecordsTableTableManager(
      $_db,
      $_db.personalRecords,
    ).filter((f) => f.workoutSetId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _personalRecordsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$WorkoutSetsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weightGrams => $composableBuilder(
    column: $table.weightGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get distanceMm => $composableBuilder(
    column: $table.distanceMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rpeTenths => $composableBuilder(
    column: $table.rpeTenths,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  $$WorkoutExercisesTableFilterComposer get workoutExerciseId {
    final $$WorkoutExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutExerciseId,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableFilterComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> personalRecordsRefs(
    Expression<bool> Function($$PersonalRecordsTableFilterComposer f) f,
  ) {
    final $$PersonalRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.workoutSetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableFilterComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weightGrams => $composableBuilder(
    column: $table.weightGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get distanceMm => $composableBuilder(
    column: $table.distanceMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rpeTenths => $composableBuilder(
    column: $table.rpeTenths,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  $$WorkoutExercisesTableOrderingComposer get workoutExerciseId {
    final $$WorkoutExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutExerciseId,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get setType =>
      $composableBuilder(column: $table.setType, builder: (column) => column);

  GeneratedColumn<int> get weightGrams => $composableBuilder(
    column: $table.weightGrams,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get distanceMm => $composableBuilder(
    column: $table.distanceMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rpeTenths =>
      $composableBuilder(column: $table.rpeTenths, builder: (column) => column);

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  $$WorkoutExercisesTableAnnotationComposer get workoutExerciseId {
    final $$WorkoutExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutExerciseId,
      referencedTable: $db.workoutExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> personalRecordsRefs<T extends Object>(
    Expression<T> Function($$PersonalRecordsTableAnnotationComposer a) f,
  ) {
    final $$PersonalRecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.personalRecords,
      getReferencedColumn: (t) => t.workoutSetId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PersonalRecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.personalRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutSetsTable,
          WorkoutSet,
          $$WorkoutSetsTableFilterComposer,
          $$WorkoutSetsTableOrderingComposer,
          $$WorkoutSetsTableAnnotationComposer,
          $$WorkoutSetsTableCreateCompanionBuilder,
          $$WorkoutSetsTableUpdateCompanionBuilder,
          (WorkoutSet, $$WorkoutSetsTableReferences),
          WorkoutSet,
          PrefetchHooks Function({
            bool workoutExerciseId,
            bool personalRecordsRefs,
          })
        > {
  $$WorkoutSetsTableTableManager(_$AppDatabase db, $WorkoutSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> workoutExerciseId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> setType = const Value.absent(),
                Value<int?> weightGrams = const Value.absent(),
                Value<int?> reps = const Value.absent(),
                Value<int?> durationSeconds = const Value.absent(),
                Value<int?> distanceMm = const Value.absent(),
                Value<int?> rpeTenths = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int?> completedAtMs = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSetsCompanion(
                id: id,
                workoutExerciseId: workoutExerciseId,
                sortOrder: sortOrder,
                setType: setType,
                weightGrams: weightGrams,
                reps: reps,
                durationSeconds: durationSeconds,
                distanceMm: distanceMm,
                rpeTenths: rpeTenths,
                isCompleted: isCompleted,
                completedAtMs: completedAtMs,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String workoutExerciseId,
                required int sortOrder,
                Value<String> setType = const Value.absent(),
                Value<int?> weightGrams = const Value.absent(),
                Value<int?> reps = const Value.absent(),
                Value<int?> durationSeconds = const Value.absent(),
                Value<int?> distanceMm = const Value.absent(),
                Value<int?> rpeTenths = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int?> completedAtMs = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutSetsCompanion.insert(
                id: id,
                workoutExerciseId: workoutExerciseId,
                sortOrder: sortOrder,
                setType: setType,
                weightGrams: weightGrams,
                reps: reps,
                durationSeconds: durationSeconds,
                distanceMm: distanceMm,
                rpeTenths: rpeTenths,
                isCompleted: isCompleted,
                completedAtMs: completedAtMs,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutSetsTable, WorkoutSet>(table),
                  $$WorkoutSetsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({workoutExerciseId = false, personalRecordsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (personalRecordsRefs) db.personalRecords,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (workoutExerciseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.workoutExerciseId,
                            referencedTable: $$WorkoutSetsTableReferences
                                ._workoutExerciseIdTable(db),
                            referencedColumn: $$WorkoutSetsTableReferences
                                ._workoutExerciseIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (personalRecordsRefs)
                        await $_getPrefetchedDataByColumns<
                          WorkoutSet,
                          $WorkoutSetsTable,
                          PersonalRecord,
                          $PersonalRecordsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WorkoutSetsTableReferences
                              ._personalRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WorkoutSetsTableReferences(
                                db,
                                table,
                                p0,
                              ).personalRecordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'workout_set_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$WorkoutSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutSetsTable,
      WorkoutSet,
      $$WorkoutSetsTableFilterComposer,
      $$WorkoutSetsTableOrderingComposer,
      $$WorkoutSetsTableAnnotationComposer,
      $$WorkoutSetsTableCreateCompanionBuilder,
      $$WorkoutSetsTableUpdateCompanionBuilder,
      (WorkoutSet, $$WorkoutSetsTableReferences),
      WorkoutSet,
      PrefetchHooks Function({bool workoutExerciseId, bool personalRecordsRefs})
    >;
typedef $$PersonalRecordsTableCreateCompanionBuilder =
    PersonalRecordsCompanion Function({
      required String id,
      required String exerciseId,
      required String workoutId,
      Value<String?> workoutSetId,
      required String recordType,
      required int valuePrimary,
      Value<int?> valueSecondary,
      required int achievedAtMs,
      required int createdAtMs,
      Value<int> rowid,
    });
typedef $$PersonalRecordsTableUpdateCompanionBuilder =
    PersonalRecordsCompanion Function({
      Value<String> id,
      Value<String> exerciseId,
      Value<String> workoutId,
      Value<String?> workoutSetId,
      Value<String> recordType,
      Value<int> valuePrimary,
      Value<int?> valueSecondary,
      Value<int> achievedAtMs,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

final class $$PersonalRecordsTableReferences
    extends
        BaseReferences<_$AppDatabase, $PersonalRecordsTable, PersonalRecord> {
  $$PersonalRecordsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('personal_records__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $WorkoutsTable _workoutIdTable(_$AppDatabase db) =>
      db.workouts.createAlias('personal_records__workout_id__workouts__id');

  $$WorkoutsTableProcessedTableManager get workoutId {
    final $_column = $_itemColumn<String>('workout_id')!;

    final manager = $$WorkoutsTableTableManager(
      $_db,
      $_db.workouts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $WorkoutSetsTable _workoutSetIdTable(_$AppDatabase db) => db
      .workoutSets
      .createAlias('personal_records__workout_set_id__workout_sets__id');

  $$WorkoutSetsTableProcessedTableManager? get workoutSetId {
    final $_column = $_itemColumn<String>('workout_set_id');
    if ($_column == null) return null;
    final manager = $$WorkoutSetsTableTableManager(
      $_db,
      $_db.workoutSets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutSetIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PersonalRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $PersonalRecordsTable> {
  $$PersonalRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get valuePrimary => $composableBuilder(
    column: $table.valuePrimary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get valueSecondary => $composableBuilder(
    column: $table.valueSecondary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get achievedAtMs => $composableBuilder(
    column: $table.achievedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutsTableFilterComposer get workoutId {
    final $$WorkoutsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableFilterComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutSetsTableFilterComposer get workoutSetId {
    final $$WorkoutSetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutSetId,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableFilterComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PersonalRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $PersonalRecordsTable> {
  $$PersonalRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get valuePrimary => $composableBuilder(
    column: $table.valuePrimary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get valueSecondary => $composableBuilder(
    column: $table.valueSecondary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get achievedAtMs => $composableBuilder(
    column: $table.achievedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutsTableOrderingComposer get workoutId {
    final $$WorkoutsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableOrderingComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutSetsTableOrderingComposer get workoutSetId {
    final $$WorkoutSetsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutSetId,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableOrderingComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PersonalRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PersonalRecordsTable> {
  $$PersonalRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get valuePrimary => $composableBuilder(
    column: $table.valuePrimary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get valueSecondary => $composableBuilder(
    column: $table.valueSecondary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get achievedAtMs => $composableBuilder(
    column: $table.achievedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutsTableAnnotationComposer get workoutId {
    final $$WorkoutsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableAnnotationComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutSetsTableAnnotationComposer get workoutSetId {
    final $$WorkoutSetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutSetId,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PersonalRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PersonalRecordsTable,
          PersonalRecord,
          $$PersonalRecordsTableFilterComposer,
          $$PersonalRecordsTableOrderingComposer,
          $$PersonalRecordsTableAnnotationComposer,
          $$PersonalRecordsTableCreateCompanionBuilder,
          $$PersonalRecordsTableUpdateCompanionBuilder,
          (PersonalRecord, $$PersonalRecordsTableReferences),
          PersonalRecord,
          PrefetchHooks Function({
            bool exerciseId,
            bool workoutId,
            bool workoutSetId,
          })
        > {
  $$PersonalRecordsTableTableManager(
    _$AppDatabase db,
    $PersonalRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PersonalRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PersonalRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PersonalRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<String> workoutId = const Value.absent(),
                Value<String?> workoutSetId = const Value.absent(),
                Value<String> recordType = const Value.absent(),
                Value<int> valuePrimary = const Value.absent(),
                Value<int?> valueSecondary = const Value.absent(),
                Value<int> achievedAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PersonalRecordsCompanion(
                id: id,
                exerciseId: exerciseId,
                workoutId: workoutId,
                workoutSetId: workoutSetId,
                recordType: recordType,
                valuePrimary: valuePrimary,
                valueSecondary: valueSecondary,
                achievedAtMs: achievedAtMs,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String exerciseId,
                required String workoutId,
                Value<String?> workoutSetId = const Value.absent(),
                required String recordType,
                required int valuePrimary,
                Value<int?> valueSecondary = const Value.absent(),
                required int achievedAtMs,
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => PersonalRecordsCompanion.insert(
                id: id,
                exerciseId: exerciseId,
                workoutId: workoutId,
                workoutSetId: workoutSetId,
                recordType: recordType,
                valuePrimary: valuePrimary,
                valueSecondary: valueSecondary,
                achievedAtMs: achievedAtMs,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PersonalRecordsTable, PersonalRecord>(table),
                  $$PersonalRecordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({exerciseId = false, workoutId = false, workoutSetId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (exerciseId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.exerciseId,
                            referencedTable: $$PersonalRecordsTableReferences
                                ._exerciseIdTable(db),
                            referencedColumn: $$PersonalRecordsTableReferences
                                ._exerciseIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (workoutId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.workoutId,
                            referencedTable: $$PersonalRecordsTableReferences
                                ._workoutIdTable(db),
                            referencedColumn: $$PersonalRecordsTableReferences
                                ._workoutIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (workoutSetId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.workoutSetId,
                            referencedTable: $$PersonalRecordsTableReferences
                                ._workoutSetIdTable(db),
                            referencedColumn: $$PersonalRecordsTableReferences
                                ._workoutSetIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$PersonalRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PersonalRecordsTable,
      PersonalRecord,
      $$PersonalRecordsTableFilterComposer,
      $$PersonalRecordsTableOrderingComposer,
      $$PersonalRecordsTableAnnotationComposer,
      $$PersonalRecordsTableCreateCompanionBuilder,
      $$PersonalRecordsTableUpdateCompanionBuilder,
      (PersonalRecord, $$PersonalRecordsTableReferences),
      PersonalRecord,
      PrefetchHooks Function({
        bool exerciseId,
        bool workoutId,
        bool workoutSetId,
      })
    >;
typedef $$BodyMeasurementsTableCreateCompanionBuilder =
    BodyMeasurementsCompanion Function({
      required String id,
      required int measuredAtMs,
      Value<int?> bodyWeightGrams,
      Value<int?> bodyFatBasisPoints,
      Value<int?> neckMm,
      Value<int?> shouldersMm,
      Value<int?> chestMm,
      Value<int?> leftBicepsMm,
      Value<int?> rightBicepsMm,
      Value<int?> leftForearmMm,
      Value<int?> rightForearmMm,
      Value<int?> waistMm,
      Value<int?> abdomenMm,
      Value<int?> hipsMm,
      Value<int?> leftThighMm,
      Value<int?> rightThighMm,
      Value<int?> leftCalfMm,
      Value<int?> rightCalfMm,
      Value<String> notes,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$BodyMeasurementsTableUpdateCompanionBuilder =
    BodyMeasurementsCompanion Function({
      Value<String> id,
      Value<int> measuredAtMs,
      Value<int?> bodyWeightGrams,
      Value<int?> bodyFatBasisPoints,
      Value<int?> neckMm,
      Value<int?> shouldersMm,
      Value<int?> chestMm,
      Value<int?> leftBicepsMm,
      Value<int?> rightBicepsMm,
      Value<int?> leftForearmMm,
      Value<int?> rightForearmMm,
      Value<int?> waistMm,
      Value<int?> abdomenMm,
      Value<int?> hipsMm,
      Value<int?> leftThighMm,
      Value<int?> rightThighMm,
      Value<int?> leftCalfMm,
      Value<int?> rightCalfMm,
      Value<String> notes,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

final class $$BodyMeasurementsTableReferences
    extends
        BaseReferences<_$AppDatabase, $BodyMeasurementsTable, BodyMeasurement> {
  $$BodyMeasurementsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ProgressPhotosTable, List<ProgressPhoto>>
  _progressPhotosRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.progressPhotos,
    aliasName: 'body_measurements__id__progress_photos__measurement_id',
  );

  $$ProgressPhotosTableProcessedTableManager get progressPhotosRefs {
    final manager = $$ProgressPhotosTableTableManager(
      $_db,
      $_db.progressPhotos,
    ).filter((f) => f.measurementId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_progressPhotosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BodyMeasurementsTableFilterComposer
    extends Composer<_$AppDatabase, $BodyMeasurementsTable> {
  $$BodyMeasurementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get measuredAtMs => $composableBuilder(
    column: $table.measuredAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bodyWeightGrams => $composableBuilder(
    column: $table.bodyWeightGrams,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bodyFatBasisPoints => $composableBuilder(
    column: $table.bodyFatBasisPoints,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get neckMm => $composableBuilder(
    column: $table.neckMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shouldersMm => $composableBuilder(
    column: $table.shouldersMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chestMm => $composableBuilder(
    column: $table.chestMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leftBicepsMm => $composableBuilder(
    column: $table.leftBicepsMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rightBicepsMm => $composableBuilder(
    column: $table.rightBicepsMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leftForearmMm => $composableBuilder(
    column: $table.leftForearmMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rightForearmMm => $composableBuilder(
    column: $table.rightForearmMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get waistMm => $composableBuilder(
    column: $table.waistMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get abdomenMm => $composableBuilder(
    column: $table.abdomenMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hipsMm => $composableBuilder(
    column: $table.hipsMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leftThighMm => $composableBuilder(
    column: $table.leftThighMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rightThighMm => $composableBuilder(
    column: $table.rightThighMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leftCalfMm => $composableBuilder(
    column: $table.leftCalfMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rightCalfMm => $composableBuilder(
    column: $table.rightCalfMm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> progressPhotosRefs(
    Expression<bool> Function($$ProgressPhotosTableFilterComposer f) f,
  ) {
    final $$ProgressPhotosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.progressPhotos,
      getReferencedColumn: (t) => t.measurementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProgressPhotosTableFilterComposer(
            $db: $db,
            $table: $db.progressPhotos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BodyMeasurementsTableOrderingComposer
    extends Composer<_$AppDatabase, $BodyMeasurementsTable> {
  $$BodyMeasurementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get measuredAtMs => $composableBuilder(
    column: $table.measuredAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bodyWeightGrams => $composableBuilder(
    column: $table.bodyWeightGrams,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bodyFatBasisPoints => $composableBuilder(
    column: $table.bodyFatBasisPoints,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get neckMm => $composableBuilder(
    column: $table.neckMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shouldersMm => $composableBuilder(
    column: $table.shouldersMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chestMm => $composableBuilder(
    column: $table.chestMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leftBicepsMm => $composableBuilder(
    column: $table.leftBicepsMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rightBicepsMm => $composableBuilder(
    column: $table.rightBicepsMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leftForearmMm => $composableBuilder(
    column: $table.leftForearmMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rightForearmMm => $composableBuilder(
    column: $table.rightForearmMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get waistMm => $composableBuilder(
    column: $table.waistMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get abdomenMm => $composableBuilder(
    column: $table.abdomenMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hipsMm => $composableBuilder(
    column: $table.hipsMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leftThighMm => $composableBuilder(
    column: $table.leftThighMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rightThighMm => $composableBuilder(
    column: $table.rightThighMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leftCalfMm => $composableBuilder(
    column: $table.leftCalfMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rightCalfMm => $composableBuilder(
    column: $table.rightCalfMm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BodyMeasurementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BodyMeasurementsTable> {
  $$BodyMeasurementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get measuredAtMs => $composableBuilder(
    column: $table.measuredAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bodyWeightGrams => $composableBuilder(
    column: $table.bodyWeightGrams,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bodyFatBasisPoints => $composableBuilder(
    column: $table.bodyFatBasisPoints,
    builder: (column) => column,
  );

  GeneratedColumn<int> get neckMm =>
      $composableBuilder(column: $table.neckMm, builder: (column) => column);

  GeneratedColumn<int> get shouldersMm => $composableBuilder(
    column: $table.shouldersMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chestMm =>
      $composableBuilder(column: $table.chestMm, builder: (column) => column);

  GeneratedColumn<int> get leftBicepsMm => $composableBuilder(
    column: $table.leftBicepsMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rightBicepsMm => $composableBuilder(
    column: $table.rightBicepsMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get leftForearmMm => $composableBuilder(
    column: $table.leftForearmMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rightForearmMm => $composableBuilder(
    column: $table.rightForearmMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get waistMm =>
      $composableBuilder(column: $table.waistMm, builder: (column) => column);

  GeneratedColumn<int> get abdomenMm =>
      $composableBuilder(column: $table.abdomenMm, builder: (column) => column);

  GeneratedColumn<int> get hipsMm =>
      $composableBuilder(column: $table.hipsMm, builder: (column) => column);

  GeneratedColumn<int> get leftThighMm => $composableBuilder(
    column: $table.leftThighMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rightThighMm => $composableBuilder(
    column: $table.rightThighMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get leftCalfMm => $composableBuilder(
    column: $table.leftCalfMm,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rightCalfMm => $composableBuilder(
    column: $table.rightCalfMm,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  Expression<T> progressPhotosRefs<T extends Object>(
    Expression<T> Function($$ProgressPhotosTableAnnotationComposer a) f,
  ) {
    final $$ProgressPhotosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.progressPhotos,
      getReferencedColumn: (t) => t.measurementId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProgressPhotosTableAnnotationComposer(
            $db: $db,
            $table: $db.progressPhotos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BodyMeasurementsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BodyMeasurementsTable,
          BodyMeasurement,
          $$BodyMeasurementsTableFilterComposer,
          $$BodyMeasurementsTableOrderingComposer,
          $$BodyMeasurementsTableAnnotationComposer,
          $$BodyMeasurementsTableCreateCompanionBuilder,
          $$BodyMeasurementsTableUpdateCompanionBuilder,
          (BodyMeasurement, $$BodyMeasurementsTableReferences),
          BodyMeasurement,
          PrefetchHooks Function({bool progressPhotosRefs})
        > {
  $$BodyMeasurementsTableTableManager(
    _$AppDatabase db,
    $BodyMeasurementsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BodyMeasurementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BodyMeasurementsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BodyMeasurementsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> measuredAtMs = const Value.absent(),
                Value<int?> bodyWeightGrams = const Value.absent(),
                Value<int?> bodyFatBasisPoints = const Value.absent(),
                Value<int?> neckMm = const Value.absent(),
                Value<int?> shouldersMm = const Value.absent(),
                Value<int?> chestMm = const Value.absent(),
                Value<int?> leftBicepsMm = const Value.absent(),
                Value<int?> rightBicepsMm = const Value.absent(),
                Value<int?> leftForearmMm = const Value.absent(),
                Value<int?> rightForearmMm = const Value.absent(),
                Value<int?> waistMm = const Value.absent(),
                Value<int?> abdomenMm = const Value.absent(),
                Value<int?> hipsMm = const Value.absent(),
                Value<int?> leftThighMm = const Value.absent(),
                Value<int?> rightThighMm = const Value.absent(),
                Value<int?> leftCalfMm = const Value.absent(),
                Value<int?> rightCalfMm = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BodyMeasurementsCompanion(
                id: id,
                measuredAtMs: measuredAtMs,
                bodyWeightGrams: bodyWeightGrams,
                bodyFatBasisPoints: bodyFatBasisPoints,
                neckMm: neckMm,
                shouldersMm: shouldersMm,
                chestMm: chestMm,
                leftBicepsMm: leftBicepsMm,
                rightBicepsMm: rightBicepsMm,
                leftForearmMm: leftForearmMm,
                rightForearmMm: rightForearmMm,
                waistMm: waistMm,
                abdomenMm: abdomenMm,
                hipsMm: hipsMm,
                leftThighMm: leftThighMm,
                rightThighMm: rightThighMm,
                leftCalfMm: leftCalfMm,
                rightCalfMm: rightCalfMm,
                notes: notes,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int measuredAtMs,
                Value<int?> bodyWeightGrams = const Value.absent(),
                Value<int?> bodyFatBasisPoints = const Value.absent(),
                Value<int?> neckMm = const Value.absent(),
                Value<int?> shouldersMm = const Value.absent(),
                Value<int?> chestMm = const Value.absent(),
                Value<int?> leftBicepsMm = const Value.absent(),
                Value<int?> rightBicepsMm = const Value.absent(),
                Value<int?> leftForearmMm = const Value.absent(),
                Value<int?> rightForearmMm = const Value.absent(),
                Value<int?> waistMm = const Value.absent(),
                Value<int?> abdomenMm = const Value.absent(),
                Value<int?> hipsMm = const Value.absent(),
                Value<int?> leftThighMm = const Value.absent(),
                Value<int?> rightThighMm = const Value.absent(),
                Value<int?> leftCalfMm = const Value.absent(),
                Value<int?> rightCalfMm = const Value.absent(),
                Value<String> notes = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => BodyMeasurementsCompanion.insert(
                id: id,
                measuredAtMs: measuredAtMs,
                bodyWeightGrams: bodyWeightGrams,
                bodyFatBasisPoints: bodyFatBasisPoints,
                neckMm: neckMm,
                shouldersMm: shouldersMm,
                chestMm: chestMm,
                leftBicepsMm: leftBicepsMm,
                rightBicepsMm: rightBicepsMm,
                leftForearmMm: leftForearmMm,
                rightForearmMm: rightForearmMm,
                waistMm: waistMm,
                abdomenMm: abdomenMm,
                hipsMm: hipsMm,
                leftThighMm: leftThighMm,
                rightThighMm: rightThighMm,
                leftCalfMm: leftCalfMm,
                rightCalfMm: rightCalfMm,
                notes: notes,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BodyMeasurementsTable, BodyMeasurement>(table),
                  $$BodyMeasurementsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({progressPhotosRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (progressPhotosRefs) db.progressPhotos,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (progressPhotosRefs)
                    await $_getPrefetchedDataByColumns<
                      BodyMeasurement,
                      $BodyMeasurementsTable,
                      ProgressPhoto,
                      $ProgressPhotosTable
                    >(
                      currentTable: table,
                      referencedTable: $$BodyMeasurementsTableReferences
                          ._progressPhotosRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$BodyMeasurementsTableReferences(
                            db,
                            table,
                            p0,
                          ).progressPhotosRefs,
                      currentColumn: 'id',
                      referencedColumn: 'measurement_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$BodyMeasurementsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BodyMeasurementsTable,
      BodyMeasurement,
      $$BodyMeasurementsTableFilterComposer,
      $$BodyMeasurementsTableOrderingComposer,
      $$BodyMeasurementsTableAnnotationComposer,
      $$BodyMeasurementsTableCreateCompanionBuilder,
      $$BodyMeasurementsTableUpdateCompanionBuilder,
      (BodyMeasurement, $$BodyMeasurementsTableReferences),
      BodyMeasurement,
      PrefetchHooks Function({bool progressPhotosRefs})
    >;
typedef $$ProgressPhotosTableCreateCompanionBuilder =
    ProgressPhotosCompanion Function({
      required String id,
      Value<String?> measurementId,
      required int takenAtMs,
      Value<String> poseCategory,
      required String filePath,
      Value<String> notes,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$ProgressPhotosTableUpdateCompanionBuilder =
    ProgressPhotosCompanion Function({
      Value<String> id,
      Value<String?> measurementId,
      Value<int> takenAtMs,
      Value<String> poseCategory,
      Value<String> filePath,
      Value<String> notes,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

final class $$ProgressPhotosTableReferences
    extends BaseReferences<_$AppDatabase, $ProgressPhotosTable, ProgressPhoto> {
  $$ProgressPhotosTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BodyMeasurementsTable _measurementIdTable(_$AppDatabase db) => db
      .bodyMeasurements
      .createAlias('progress_photos__measurement_id__body_measurements__id');

  $$BodyMeasurementsTableProcessedTableManager? get measurementId {
    final $_column = $_itemColumn<String>('measurement_id');
    if ($_column == null) return null;
    final manager = $$BodyMeasurementsTableTableManager(
      $_db,
      $_db.bodyMeasurements,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_measurementIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ProgressPhotosTableFilterComposer
    extends Composer<_$AppDatabase, $ProgressPhotosTable> {
  $$ProgressPhotosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get takenAtMs => $composableBuilder(
    column: $table.takenAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get poseCategory => $composableBuilder(
    column: $table.poseCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$BodyMeasurementsTableFilterComposer get measurementId {
    final $$BodyMeasurementsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.measurementId,
      referencedTable: $db.bodyMeasurements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BodyMeasurementsTableFilterComposer(
            $db: $db,
            $table: $db.bodyMeasurements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProgressPhotosTableOrderingComposer
    extends Composer<_$AppDatabase, $ProgressPhotosTable> {
  $$ProgressPhotosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get takenAtMs => $composableBuilder(
    column: $table.takenAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get poseCategory => $composableBuilder(
    column: $table.poseCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$BodyMeasurementsTableOrderingComposer get measurementId {
    final $$BodyMeasurementsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.measurementId,
      referencedTable: $db.bodyMeasurements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BodyMeasurementsTableOrderingComposer(
            $db: $db,
            $table: $db.bodyMeasurements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProgressPhotosTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProgressPhotosTable> {
  $$ProgressPhotosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get takenAtMs =>
      $composableBuilder(column: $table.takenAtMs, builder: (column) => column);

  GeneratedColumn<String> get poseCategory => $composableBuilder(
    column: $table.poseCategory,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  $$BodyMeasurementsTableAnnotationComposer get measurementId {
    final $$BodyMeasurementsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.measurementId,
      referencedTable: $db.bodyMeasurements,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BodyMeasurementsTableAnnotationComposer(
            $db: $db,
            $table: $db.bodyMeasurements,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProgressPhotosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProgressPhotosTable,
          ProgressPhoto,
          $$ProgressPhotosTableFilterComposer,
          $$ProgressPhotosTableOrderingComposer,
          $$ProgressPhotosTableAnnotationComposer,
          $$ProgressPhotosTableCreateCompanionBuilder,
          $$ProgressPhotosTableUpdateCompanionBuilder,
          (ProgressPhoto, $$ProgressPhotosTableReferences),
          ProgressPhoto,
          PrefetchHooks Function({bool measurementId})
        > {
  $$ProgressPhotosTableTableManager(
    _$AppDatabase db,
    $ProgressPhotosTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressPhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressPhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressPhotosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> measurementId = const Value.absent(),
                Value<int> takenAtMs = const Value.absent(),
                Value<String> poseCategory = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProgressPhotosCompanion(
                id: id,
                measurementId: measurementId,
                takenAtMs: takenAtMs,
                poseCategory: poseCategory,
                filePath: filePath,
                notes: notes,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> measurementId = const Value.absent(),
                required int takenAtMs,
                Value<String> poseCategory = const Value.absent(),
                required String filePath,
                Value<String> notes = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => ProgressPhotosCompanion.insert(
                id: id,
                measurementId: measurementId,
                takenAtMs: takenAtMs,
                poseCategory: poseCategory,
                filePath: filePath,
                notes: notes,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProgressPhotosTable, ProgressPhoto>(table),
                  $$ProgressPhotosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({measurementId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (measurementId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.measurementId,
                        referencedTable: $$ProgressPhotosTableReferences
                            ._measurementIdTable(db),
                        referencedColumn: $$ProgressPhotosTableReferences
                            ._measurementIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ProgressPhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProgressPhotosTable,
      ProgressPhoto,
      $$ProgressPhotosTableFilterComposer,
      $$ProgressPhotosTableOrderingComposer,
      $$ProgressPhotosTableAnnotationComposer,
      $$ProgressPhotosTableCreateCompanionBuilder,
      $$ProgressPhotosTableUpdateCompanionBuilder,
      (ProgressPhoto, $$ProgressPhotosTableReferences),
      ProgressPhoto,
      PrefetchHooks Function({bool measurementId})
    >;
typedef $$WorkoutTagsTableCreateCompanionBuilder =
    WorkoutTagsCompanion Function({
      required String id,
      required String name,
      Value<String> colorHex,
      required int createdAtMs,
      Value<int> rowid,
    });
typedef $$WorkoutTagsTableUpdateCompanionBuilder =
    WorkoutTagsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> colorHex,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

final class $$WorkoutTagsTableReferences
    extends BaseReferences<_$AppDatabase, $WorkoutTagsTable, WorkoutTag> {
  $$WorkoutTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$WorkoutTagLinksTable, List<WorkoutTagLink>>
  _workoutTagLinksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutTagLinks,
    aliasName: 'workout_tags__id__workout_tag_links__tag_id',
  );

  $$WorkoutTagLinksTableProcessedTableManager get workoutTagLinksRefs {
    final manager = $$WorkoutTagLinksTableTableManager(
      $_db,
      $_db.workoutTagLinks,
    ).filter((f) => f.tagId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _workoutTagLinksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$WorkoutTagsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutTagsTable> {
  $$WorkoutTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> workoutTagLinksRefs(
    Expression<bool> Function($$WorkoutTagLinksTableFilterComposer f) f,
  ) {
    final $$WorkoutTagLinksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutTagLinks,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagLinksTableFilterComposer(
            $db: $db,
            $table: $db.workoutTagLinks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutTagsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutTagsTable> {
  $$WorkoutTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkoutTagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutTagsTable> {
  $$WorkoutTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get colorHex =>
      $composableBuilder(column: $table.colorHex, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  Expression<T> workoutTagLinksRefs<T extends Object>(
    Expression<T> Function($$WorkoutTagLinksTableAnnotationComposer a) f,
  ) {
    final $$WorkoutTagLinksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutTagLinks,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagLinksTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutTagLinks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WorkoutTagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutTagsTable,
          WorkoutTag,
          $$WorkoutTagsTableFilterComposer,
          $$WorkoutTagsTableOrderingComposer,
          $$WorkoutTagsTableAnnotationComposer,
          $$WorkoutTagsTableCreateCompanionBuilder,
          $$WorkoutTagsTableUpdateCompanionBuilder,
          (WorkoutTag, $$WorkoutTagsTableReferences),
          WorkoutTag,
          PrefetchHooks Function({bool workoutTagLinksRefs})
        > {
  $$WorkoutTagsTableTableManager(_$AppDatabase db, $WorkoutTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> colorHex = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTagsCompanion(
                id: id,
                name: name,
                colorHex: colorHex,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> colorHex = const Value.absent(),
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTagsCompanion.insert(
                id: id,
                name: name,
                colorHex: colorHex,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutTagsTable, WorkoutTag>(table),
                  $$WorkoutTagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({workoutTagLinksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (workoutTagLinksRefs) db.workoutTagLinks,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (workoutTagLinksRefs)
                    await $_getPrefetchedDataByColumns<
                      WorkoutTag,
                      $WorkoutTagsTable,
                      WorkoutTagLink,
                      $WorkoutTagLinksTable
                    >(
                      currentTable: table,
                      referencedTable: $$WorkoutTagsTableReferences
                          ._workoutTagLinksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$WorkoutTagsTableReferences(
                            db,
                            table,
                            p0,
                          ).workoutTagLinksRefs,
                      currentColumn: 'id',
                      referencedColumn: 'tag_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$WorkoutTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutTagsTable,
      WorkoutTag,
      $$WorkoutTagsTableFilterComposer,
      $$WorkoutTagsTableOrderingComposer,
      $$WorkoutTagsTableAnnotationComposer,
      $$WorkoutTagsTableCreateCompanionBuilder,
      $$WorkoutTagsTableUpdateCompanionBuilder,
      (WorkoutTag, $$WorkoutTagsTableReferences),
      WorkoutTag,
      PrefetchHooks Function({bool workoutTagLinksRefs})
    >;
typedef $$WorkoutTagLinksTableCreateCompanionBuilder =
    WorkoutTagLinksCompanion Function({
      required String workoutId,
      required String tagId,
      Value<int> rowid,
    });
typedef $$WorkoutTagLinksTableUpdateCompanionBuilder =
    WorkoutTagLinksCompanion Function({
      Value<String> workoutId,
      Value<String> tagId,
      Value<int> rowid,
    });

final class $$WorkoutTagLinksTableReferences
    extends
        BaseReferences<_$AppDatabase, $WorkoutTagLinksTable, WorkoutTagLink> {
  $$WorkoutTagLinksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $WorkoutsTable _workoutIdTable(_$AppDatabase db) =>
      db.workouts.createAlias('workout_tag_links__workout_id__workouts__id');

  $$WorkoutsTableProcessedTableManager get workoutId {
    final $_column = $_itemColumn<String>('workout_id')!;

    final manager = $$WorkoutsTableTableManager(
      $_db,
      $_db.workouts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $WorkoutTagsTable _tagIdTable(_$AppDatabase db) =>
      db.workoutTags.createAlias('workout_tag_links__tag_id__workout_tags__id');

  $$WorkoutTagsTableProcessedTableManager get tagId {
    final $_column = $_itemColumn<String>('tag_id')!;

    final manager = $$WorkoutTagsTableTableManager(
      $_db,
      $_db.workoutTags,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_tagIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WorkoutTagLinksTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutTagLinksTable> {
  $$WorkoutTagLinksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$WorkoutsTableFilterComposer get workoutId {
    final $$WorkoutsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableFilterComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutTagsTableFilterComposer get tagId {
    final $$WorkoutTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.workoutTags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagsTableFilterComposer(
            $db: $db,
            $table: $db.workoutTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutTagLinksTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutTagLinksTable> {
  $$WorkoutTagLinksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$WorkoutsTableOrderingComposer get workoutId {
    final $$WorkoutsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableOrderingComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutTagsTableOrderingComposer get tagId {
    final $$WorkoutTagsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.workoutTags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagsTableOrderingComposer(
            $db: $db,
            $table: $db.workoutTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutTagLinksTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutTagLinksTable> {
  $$WorkoutTagLinksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$WorkoutsTableAnnotationComposer get workoutId {
    final $$WorkoutsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableAnnotationComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WorkoutTagsTableAnnotationComposer get tagId {
    final $$WorkoutTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.workoutTags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutTagLinksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutTagLinksTable,
          WorkoutTagLink,
          $$WorkoutTagLinksTableFilterComposer,
          $$WorkoutTagLinksTableOrderingComposer,
          $$WorkoutTagLinksTableAnnotationComposer,
          $$WorkoutTagLinksTableCreateCompanionBuilder,
          $$WorkoutTagLinksTableUpdateCompanionBuilder,
          (WorkoutTagLink, $$WorkoutTagLinksTableReferences),
          WorkoutTagLink,
          PrefetchHooks Function({bool workoutId, bool tagId})
        > {
  $$WorkoutTagLinksTableTableManager(
    _$AppDatabase db,
    $WorkoutTagLinksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutTagLinksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutTagLinksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutTagLinksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> workoutId = const Value.absent(),
                Value<String> tagId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTagLinksCompanion(
                workoutId: workoutId,
                tagId: tagId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String workoutId,
                required String tagId,
                Value<int> rowid = const Value.absent(),
              }) => WorkoutTagLinksCompanion.insert(
                workoutId: workoutId,
                tagId: tagId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutTagLinksTable, WorkoutTagLink>(table),
                  $$WorkoutTagLinksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({workoutId = false, tagId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (workoutId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.workoutId,
                        referencedTable: $$WorkoutTagLinksTableReferences
                            ._workoutIdTable(db),
                        referencedColumn: $$WorkoutTagLinksTableReferences
                            ._workoutIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (tagId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.tagId,
                        referencedTable: $$WorkoutTagLinksTableReferences
                            ._tagIdTable(db),
                        referencedColumn: $$WorkoutTagLinksTableReferences
                            ._tagIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$WorkoutTagLinksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutTagLinksTable,
      WorkoutTagLink,
      $$WorkoutTagLinksTableFilterComposer,
      $$WorkoutTagLinksTableOrderingComposer,
      $$WorkoutTagLinksTableAnnotationComposer,
      $$WorkoutTagLinksTableCreateCompanionBuilder,
      $$WorkoutTagLinksTableUpdateCompanionBuilder,
      (WorkoutTagLink, $$WorkoutTagLinksTableReferences),
      WorkoutTagLink,
      PrefetchHooks Function({bool workoutId, bool tagId})
    >;
typedef $$WorkoutEventsTableCreateCompanionBuilder =
    WorkoutEventsCompanion Function({
      required String id,
      required String workoutId,
      required String eventType,
      Value<String> payloadJson,
      required int occurredAtMs,
      Value<int> rowid,
    });
typedef $$WorkoutEventsTableUpdateCompanionBuilder =
    WorkoutEventsCompanion Function({
      Value<String> id,
      Value<String> workoutId,
      Value<String> eventType,
      Value<String> payloadJson,
      Value<int> occurredAtMs,
      Value<int> rowid,
    });

final class $$WorkoutEventsTableReferences
    extends BaseReferences<_$AppDatabase, $WorkoutEventsTable, WorkoutEvent> {
  $$WorkoutEventsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $WorkoutsTable _workoutIdTable(_$AppDatabase db) =>
      db.workouts.createAlias('workout_events__workout_id__workouts__id');

  $$WorkoutsTableProcessedTableManager get workoutId {
    final $_column = $_itemColumn<String>('workout_id')!;

    final manager = $$WorkoutsTableTableManager(
      $_db,
      $_db.workouts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_workoutIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WorkoutEventsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutEventsTable> {
  $$WorkoutEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$WorkoutsTableFilterComposer get workoutId {
    final $$WorkoutsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableFilterComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutEventsTable> {
  $$WorkoutEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventType => $composableBuilder(
    column: $table.eventType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$WorkoutsTableOrderingComposer get workoutId {
    final $$WorkoutsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableOrderingComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutEventsTable> {
  $$WorkoutEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get eventType =>
      $composableBuilder(column: $table.eventType, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => column,
  );

  $$WorkoutsTableAnnotationComposer get workoutId {
    final $$WorkoutsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.workoutId,
      referencedTable: $db.workouts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutsTableAnnotationComposer(
            $db: $db,
            $table: $db.workouts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutEventsTable,
          WorkoutEvent,
          $$WorkoutEventsTableFilterComposer,
          $$WorkoutEventsTableOrderingComposer,
          $$WorkoutEventsTableAnnotationComposer,
          $$WorkoutEventsTableCreateCompanionBuilder,
          $$WorkoutEventsTableUpdateCompanionBuilder,
          (WorkoutEvent, $$WorkoutEventsTableReferences),
          WorkoutEvent,
          PrefetchHooks Function({bool workoutId})
        > {
  $$WorkoutEventsTableTableManager(_$AppDatabase db, $WorkoutEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> workoutId = const Value.absent(),
                Value<String> eventType = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> occurredAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkoutEventsCompanion(
                id: id,
                workoutId: workoutId,
                eventType: eventType,
                payloadJson: payloadJson,
                occurredAtMs: occurredAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String workoutId,
                required String eventType,
                Value<String> payloadJson = const Value.absent(),
                required int occurredAtMs,
                Value<int> rowid = const Value.absent(),
              }) => WorkoutEventsCompanion.insert(
                id: id,
                workoutId: workoutId,
                eventType: eventType,
                payloadJson: payloadJson,
                occurredAtMs: occurredAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutEventsTable, WorkoutEvent>(table),
                  $$WorkoutEventsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({workoutId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (workoutId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.workoutId,
                        referencedTable: $$WorkoutEventsTableReferences
                            ._workoutIdTable(db),
                        referencedColumn: $$WorkoutEventsTableReferences
                            ._workoutIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$WorkoutEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutEventsTable,
      WorkoutEvent,
      $$WorkoutEventsTableFilterComposer,
      $$WorkoutEventsTableOrderingComposer,
      $$WorkoutEventsTableAnnotationComposer,
      $$WorkoutEventsTableCreateCompanionBuilder,
      $$WorkoutEventsTableUpdateCompanionBuilder,
      (WorkoutEvent, $$WorkoutEventsTableReferences),
      WorkoutEvent,
      PrefetchHooks Function({bool workoutId})
    >;
typedef $$BackupMetadataTableCreateCompanionBuilder =
    BackupMetadataCompanion Function({
      required String id,
      required int backupVersion,
      required int exportedAtMs,
      Value<String> sourcePlatform,
      Value<String> recordCountsJson,
      Value<String> checksum,
      Value<String> notes,
      Value<int> rowid,
    });
typedef $$BackupMetadataTableUpdateCompanionBuilder =
    BackupMetadataCompanion Function({
      Value<String> id,
      Value<int> backupVersion,
      Value<int> exportedAtMs,
      Value<String> sourcePlatform,
      Value<String> recordCountsJson,
      Value<String> checksum,
      Value<String> notes,
      Value<int> rowid,
    });

class $$BackupMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $BackupMetadataTable> {
  $$BackupMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get backupVersion => $composableBuilder(
    column: $table.backupVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get exportedAtMs => $composableBuilder(
    column: $table.exportedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourcePlatform => $composableBuilder(
    column: $table.sourcePlatform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordCountsJson => $composableBuilder(
    column: $table.recordCountsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BackupMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $BackupMetadataTable> {
  $$BackupMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get backupVersion => $composableBuilder(
    column: $table.backupVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get exportedAtMs => $composableBuilder(
    column: $table.exportedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourcePlatform => $composableBuilder(
    column: $table.sourcePlatform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordCountsJson => $composableBuilder(
    column: $table.recordCountsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BackupMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $BackupMetadataTable> {
  $$BackupMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get backupVersion => $composableBuilder(
    column: $table.backupVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get exportedAtMs => $composableBuilder(
    column: $table.exportedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourcePlatform => $composableBuilder(
    column: $table.sourcePlatform,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recordCountsJson => $composableBuilder(
    column: $table.recordCountsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);
}

class $$BackupMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BackupMetadataTable,
          BackupMetadataData,
          $$BackupMetadataTableFilterComposer,
          $$BackupMetadataTableOrderingComposer,
          $$BackupMetadataTableAnnotationComposer,
          $$BackupMetadataTableCreateCompanionBuilder,
          $$BackupMetadataTableUpdateCompanionBuilder,
          (
            BackupMetadataData,
            BaseReferences<
              _$AppDatabase,
              $BackupMetadataTable,
              BackupMetadataData
            >,
          ),
          BackupMetadataData,
          PrefetchHooks Function()
        > {
  $$BackupMetadataTableTableManager(
    _$AppDatabase db,
    $BackupMetadataTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackupMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackupMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackupMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> backupVersion = const Value.absent(),
                Value<int> exportedAtMs = const Value.absent(),
                Value<String> sourcePlatform = const Value.absent(),
                Value<String> recordCountsJson = const Value.absent(),
                Value<String> checksum = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupMetadataCompanion(
                id: id,
                backupVersion: backupVersion,
                exportedAtMs: exportedAtMs,
                sourcePlatform: sourcePlatform,
                recordCountsJson: recordCountsJson,
                checksum: checksum,
                notes: notes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int backupVersion,
                required int exportedAtMs,
                Value<String> sourcePlatform = const Value.absent(),
                Value<String> recordCountsJson = const Value.absent(),
                Value<String> checksum = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupMetadataCompanion.insert(
                id: id,
                backupVersion: backupVersion,
                exportedAtMs: exportedAtMs,
                sourcePlatform: sourcePlatform,
                recordCountsJson: recordCountsJson,
                checksum: checksum,
                notes: notes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BackupMetadataTable, BackupMetadataData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BackupMetadataTable,
                    BackupMetadataData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BackupMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BackupMetadataTable,
      BackupMetadataData,
      $$BackupMetadataTableFilterComposer,
      $$BackupMetadataTableOrderingComposer,
      $$BackupMetadataTableAnnotationComposer,
      $$BackupMetadataTableCreateCompanionBuilder,
      $$BackupMetadataTableUpdateCompanionBuilder,
      (
        BackupMetadataData,
        BaseReferences<_$AppDatabase, $BackupMetadataTable, BackupMetadataData>,
      ),
      BackupMetadataData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$UserProfilesTableTableManager get userProfiles =>
      $$UserProfilesTableTableManager(_db, _db.userProfiles);
  $$UserSettingsTableTableManager get userSettings =>
      $$UserSettingsTableTableManager(_db, _db.userSettings);
  $$MuscleGroupsTableTableManager get muscleGroups =>
      $$MuscleGroupsTableTableManager(_db, _db.muscleGroups);
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db, _db.exercises);
  $$ExerciseMusclesTableTableManager get exerciseMuscles =>
      $$ExerciseMusclesTableTableManager(_db, _db.exerciseMuscles);
  $$ExerciseMediaTableTableManager get exerciseMedia =>
      $$ExerciseMediaTableTableManager(_db, _db.exerciseMedia);
  $$ExerciseNotesTableTableManager get exerciseNotes =>
      $$ExerciseNotesTableTableManager(_db, _db.exerciseNotes);
  $$RoutineFoldersTableTableManager get routineFolders =>
      $$RoutineFoldersTableTableManager(_db, _db.routineFolders);
  $$RoutinesTableTableManager get routines =>
      $$RoutinesTableTableManager(_db, _db.routines);
  $$RoutineExercisesTableTableManager get routineExercises =>
      $$RoutineExercisesTableTableManager(_db, _db.routineExercises);
  $$RoutineSetsTableTableManager get routineSets =>
      $$RoutineSetsTableTableManager(_db, _db.routineSets);
  $$WorkoutsTableTableManager get workouts =>
      $$WorkoutsTableTableManager(_db, _db.workouts);
  $$WorkoutExercisesTableTableManager get workoutExercises =>
      $$WorkoutExercisesTableTableManager(_db, _db.workoutExercises);
  $$WorkoutSetsTableTableManager get workoutSets =>
      $$WorkoutSetsTableTableManager(_db, _db.workoutSets);
  $$PersonalRecordsTableTableManager get personalRecords =>
      $$PersonalRecordsTableTableManager(_db, _db.personalRecords);
  $$BodyMeasurementsTableTableManager get bodyMeasurements =>
      $$BodyMeasurementsTableTableManager(_db, _db.bodyMeasurements);
  $$ProgressPhotosTableTableManager get progressPhotos =>
      $$ProgressPhotosTableTableManager(_db, _db.progressPhotos);
  $$WorkoutTagsTableTableManager get workoutTags =>
      $$WorkoutTagsTableTableManager(_db, _db.workoutTags);
  $$WorkoutTagLinksTableTableManager get workoutTagLinks =>
      $$WorkoutTagLinksTableTableManager(_db, _db.workoutTagLinks);
  $$WorkoutEventsTableTableManager get workoutEvents =>
      $$WorkoutEventsTableTableManager(_db, _db.workoutEvents);
  $$BackupMetadataTableTableManager get backupMetadata =>
      $$BackupMetadataTableTableManager(_db, _db.backupMetadata);
}
