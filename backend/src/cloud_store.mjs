import crypto from 'node:crypto';
import dns from 'node:dns';
import { MongoClient } from 'mongodb';
import { sha256Hex } from './security.mjs';
import { computeAnatomyProfile, inferExerciseMuscles, subMuscleWeightsForExercise } from './muscle_map.mjs';

function toDateKeyUtc(ms) {
  const d = new Date(ms);
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

/** Value from payload when the client sent the key (even null, so fields can be cleared), else existing. */
function pick(payload, key, existing) {
  return Object.prototype.hasOwnProperty.call(payload, key) ? payload[key] : existing;
}

/** Finite number from payload, else existing, else fallback (0 is a valid value). */
function pickNum(payload, key, existing, fallback) {
  if (Object.prototype.hasOwnProperty.call(payload, key)) {
    const n = Number(payload[key]);
    if (payload[key] !== null && payload[key] !== '' && Number.isFinite(n)) return n;
  }
  return existing ?? fallback;
}

/** Every user-settings field the IronLog app stores locally (all are synced). */
const USER_SETTINGS_KEYS = [
  'themeMode', 'themeVariant', 'weightUnit', 'distanceUnit', 'measurementUnit', 'weekStartDay',
  'defaultRestSeconds', 'betweenExercisesRestSeconds', 'timerSoundEnabled', 'timerSoundKey', 'timerVolume',
  'showRpe', 'previousValueMode', 'keepScreenAwake', 'smartSupersetScrolling', 'hapticFeedback',
  'prNotifications', 'prSoundKey', 'prSoundEnabled', 'prSoundVolume', 'includeWarmupsInPr',
  'restTimerEnabled', 'restTimerMode', 'bodyModel', 'restCompletionNotification', 'vibrationPattern',
  'activeSplitId', 'activeSplitFolderId',
];

// Foods that were saved when the meals still had names keep their place in the day, as in the app.
const NAMED_MEALS = { breakfast: 1, lunch: 2, evening_snacks: 3, snacks: 3, dinner: 4 };

function mealLabel(category) {
  const text = String(category || '').toLowerCase().trim();
  const number = /^meal_\d+$/.test(text) ? Number(text.slice(5)) : NAMED_MEALS[text];
  return `Meal ${number || 1}`;
}

function round1(v) {
  return Math.round((Number(v) || 0) * 10) / 10;
}

function clampPageLimit(page, limit) {
  const p = Math.max(1, Math.min(10000, Math.floor(Number(page) || 1)));
  const l = Math.max(1, Math.min(100, Math.floor(Number(limit) || 20)));
  return { page: p, limit: l, skip: (p - 1) * l };
}

const SEED_MUSCLE_ID_TO_SLUG = Object.freeze({
  '00000000-0000-4000-8000-000000000001': 'chest',
  '00000000-0000-4000-8000-000000000002': 'back',
  '00000000-0000-4000-8000-000000000003': 'shoulders',
  '00000000-0000-4000-8000-000000000004': 'biceps',
  '00000000-0000-4000-8000-000000000005': 'triceps',
  '00000000-0000-4000-8000-000000000006': 'forearms',
  '00000000-0000-4000-8000-000000000007': 'quadriceps',
  '00000000-0000-4000-8000-000000000008': 'hamstrings',
  '00000000-0000-4000-8000-000000000009': 'glutes',
  '00000000-0000-4000-8000-000000000010': 'calves',
  '00000000-0000-4000-8000-000000000011': 'core',
  '00000000-0000-4000-8000-000000000012': 'cardio',
});

function resolveMuscleSlugFromIdOrSlug(rawSlug, rawId) {
  const cleanSlug = String(rawSlug || '').trim();
  if (cleanSlug) return cleanSlug;
  const cleanId = String(rawId || '').trim();
  return SEED_MUSCLE_ID_TO_SLUG[cleanId] || cleanId;
}

function resolveExerciseMuscleMetadata({
  exerciseName = '',
  primaryMuscleSlug = '',
  primaryMuscleId = '',
  secondaryMuscleSlugs = [],
  secondaryMuscleIds = [],
  customEx = null,
} = {}) {
  const resolvedPrimary = resolveMuscleSlugFromIdOrSlug(
    primaryMuscleSlug || customEx?.primaryMuscleSlug,
    primaryMuscleId || customEx?.primaryMuscleId,
  );
  const rawSecondaries = Array.isArray(secondaryMuscleSlugs) && secondaryMuscleSlugs.length > 0
    ? secondaryMuscleSlugs
    : (Array.isArray(secondaryMuscleIds) ? secondaryMuscleIds : []);
  const mappedSecondaries = rawSecondaries
    .map((item) => SEED_MUSCLE_ID_TO_SLUG[String(item || '').trim()] || String(item || '').trim())
    .filter(Boolean);
  return inferExerciseMuscles({
    exerciseName: exerciseName || customEx?.name || '',
    primaryMuscleSlug: resolvedPrimary,
    secondaryMuscleSlugs: mappedSecondaries,
  });
}

function estimateOneRepMaxKg(weightKg, reps) {
  const w = Number(weightKg) || 0;
  const r = Number(reps) || 0;
  if (w <= 0 || r <= 0) return 0;
  if (r === 1) return round1(w);
  const effectiveReps = Math.min(r, 12);
  return round1(w * (1 + effectiveReps / 30));
}

function startOfWeekKeyUtc(ms, weekStartDay = 1) {
  const dt = new Date(ms);
  const startDow = Number(weekStartDay) === 7 ? 0 : 1;
  const curDow = dt.getUTCDay();
  const diffDays = (curDow - startDow + 7) % 7;
  const weekMs = Date.UTC(dt.getUTCFullYear(), dt.getUTCMonth(), dt.getUTCDate() - diffDays);
  return { weekStartMs: weekMs, weekKey: toDateKeyUtc(weekMs) };
}

function computeSetWorkloads(setDoc, exerciseType = 'weighted_reps', fallbackBwGrams = 0) {
  const isCompleted = Boolean(setDoc.isCompleted);
  if (!isCompleted || setDoc.deleted) {
    return { weightedVol: 0, bwReps: 0, timedSec: 0 };
  }
  const type = String(exerciseType || setDoc.exerciseType || 'weighted_reps').toLowerCase();
  const reps = Number(setDoc.reps) || 0;
  const weightGrams = Number(setDoc.weightGrams) || 0;
  const effGrams = Number(setDoc.effectiveLoadGrams || setDoc.manualEffectiveLoadGrams) || 0;
  const durSec = Number(setDoc.durationSeconds) || 0;

  if (type === 'duration') {
    return { weightedVol: 0, bwReps: 0, timedSec: Math.max(0, durSec) };
  }
  if (type === 'bodyweight_reps' || type === 'assisted_bodyweight') {
    const loadPerRep = effGrams > 0 ? effGrams : (weightGrams > 0 ? weightGrams : fallbackBwGrams * 0.65);
    return {
      weightedVol: Math.max(0, Math.round(loadPerRep * reps)),
      bwReps: Math.max(0, reps),
      timedSec: 0,
    };
  }
  if (type === 'cardio' || type === 'distance') {
    return { weightedVol: 0, bwReps: 0, timedSec: Math.max(0, durSec) };
  }
  const load = effGrams > 0 ? effGrams : weightGrams;
  return {
    weightedVol: Math.max(0, Math.round(load * reps)),
    bwReps: 0,
    timedSec: 0,
  };
}

const VALID_PR_SOUND_KEYS = new Set(['victory', 'power_up', 'beast_mode', 'champion']);

function sanitizeAdminPreferences(raw = {}, adminEmail = 'admin') {
  const keyRaw = String(raw.prSoundKey || '').trim().toLowerCase();
  const prSoundKey = VALID_PR_SOUND_KEYS.has(keyRaw) ? keyRaw : 'champion';
  const prSoundEnabled = raw.prSoundEnabled !== undefined ? Boolean(raw.prSoundEnabled) : true;
  const volNum = Number(raw.prSoundVolume);
  const prSoundVolume = Number.isFinite(volNum) ? Math.max(0, Math.min(100, Math.round(volNum))) : 70;
  return {
    adminEmail: String(adminEmail || 'admin').trim().toLowerCase(),
    prSoundKey,
    prSoundEnabled,
    prSoundVolume,
    updatedAtMs: Number(raw.updatedAtMs) || Date.now(),
  };
}

/**
 * Resolves chronological PR breakthroughs and earned milestones from real DB records.
 */
function buildChronologicalUserPrsAndMilestones({ workouts = [], setsByWorkout = new Map(), user = null } = {}) {
  const chrono = [...workouts]
    .filter((w) => !w.deleted && w.status === 'completed')
    .sort((a, b) => (a.startedAtMs || 0) - (b.startedAtMs || 0));

  const prBest = new Map();
  const prEvents = [];
  let cumulativeVolumeKg = 0;

  for (const w of chrono) {
    const wSets = setsByWorkout.get(w.id) || [];
    const dk = w.localDateKey || toDateKeyUtc(w.startedAtMs || 0);
    for (const s of wSets) {
      if (!s.isCompleted || s.deleted) continue;
      const resolvedName = String(s.exerciseName || s.exerciseId || 'Workout Exercise').trim();
      const resolvedType = String(s.exerciseType || 'weighted_reps');
      const wl = computeSetWorkloads(s, resolvedType, w.bodyweightGramsSnapshot || 0);
      cumulativeVolumeKg += wl.weightedVol / 1000;
      const topWeightKg = round1((Number(s.effectiveLoadGrams || s.weightGrams) || 0) / 1000);
      const repsVal = Number(s.reps) || 0;
      const prev = prBest.get(resolvedName) || { maxWeightKg: 0, maxReps: 0, maxDur: 0 };

      if (resolvedType === 'duration' && wl.timedSec > prev.maxDur) {
        prev.maxDur = wl.timedSec;
        prEvents.push({
          id: `pr_${w.id}_${prEvents.length}`,
          type: 'pr',
          userId: w.userId,
          userName: user?.displayName || 'Athlete',
          dateKey: dk,
          startedAtMs: w.startedAtMs,
          timestampMs: w.startedAtMs,
          exerciseName: resolvedName,
          recordType: 'longest_duration',
          valueLabel: `${wl.timedSec}s`,
          valueNumeric: wl.timedSec,
          title: `New PR! ${wl.timedSec}s ${resolvedName}`,
          subtitle: `${user?.displayName || 'Athlete'} · Timed Hold`,
        });
      } else if (topWeightKg > prev.maxWeightKg && repsVal > 0) {
        prev.maxWeightKg = topWeightKg;
        prEvents.push({
          id: `pr_${w.id}_${prEvents.length}`,
          type: 'pr',
          userId: w.userId,
          userName: user?.displayName || 'Athlete',
          dateKey: dk,
          startedAtMs: w.startedAtMs,
          timestampMs: w.startedAtMs,
          exerciseName: resolvedName,
          recordType: 'heaviest_weight',
          valueLabel: `${topWeightKg} kg × ${repsVal}`,
          valueNumeric: topWeightKg,
          title: `New PR! ${topWeightKg} kg ${resolvedName}`,
          subtitle: `${user?.displayName || 'Athlete'} · ${repsVal} reps`,
        });
      } else if (resolvedType === 'bodyweight_reps' && repsVal > prev.maxReps) {
        prev.maxReps = repsVal;
        prEvents.push({
          id: `pr_${w.id}_${prEvents.length}`,
          type: 'pr',
          userId: w.userId,
          userName: user?.displayName || 'Athlete',
          dateKey: dk,
          startedAtMs: w.startedAtMs,
          timestampMs: w.startedAtMs,
          exerciseName: resolvedName,
          recordType: 'most_reps',
          valueLabel: `${repsVal} reps`,
          valueNumeric: repsVal,
          title: `New PR! ${repsVal} reps ${resolvedName}`,
          subtitle: `${user?.displayName || 'Athlete'} · Bodyweight`,
        });
      }
      prBest.set(resolvedName, prev);
    }
  }

  const milestones = [];
  const sessionThresholds = [
    { count: 1, title: 'First Workout Logged', badge: 'first_session' },
    { count: 5, title: '5 Workouts Completed', badge: 'sessions_5' },
    { count: 10, title: '10 Workouts Milestone', badge: 'sessions_10' },
    { count: 25, title: '25 Workouts Veteran', badge: 'sessions_25' },
    { count: 50, title: '50 Workouts Elite', badge: 'sessions_50' },
  ];
  for (const th of sessionThresholds) {
    if (chrono.length >= th.count) {
      const targetW = chrono[th.count - 1];
      milestones.push({
        id: `ms_${th.badge}_${user?.userId || targetW.userId}`,
        type: 'milestone',
        badge: th.badge,
        userId: user?.userId || targetW.userId,
        userName: user?.displayName || 'Athlete',
        title: th.title,
        subtitle: targetW.name || 'Completed Workout',
        timestampMs: targetW.startedAtMs,
        dateKey: targetW.localDateKey || toDateKeyUtc(targetW.startedAtMs || 0),
      });
    }
  }
  const volumeMilestones = [1000, 10000, 50000, 100000];
  for (const volKg of volumeMilestones) {
    if (cumulativeVolumeKg >= volKg) {
      const latestW = chrono[chrono.length - 1];
      milestones.push({
        id: `ms_vol_${volKg}_${user?.userId || latestW?.userId || 'u'}`,
        type: 'milestone',
        badge: `volume_${volKg}`,
        userId: user?.userId || latestW?.userId || '',
        userName: user?.displayName || 'Athlete',
        title: `${volKg.toLocaleString()} kg Total Volume`,
        subtitle: `Cumulative strength output`,
        timestampMs: latestW?.startedAtMs || Date.now(),
        dateKey: latestW?.localDateKey || toDateKeyUtc(Date.now()),
      });
    }
  }

  return {
    prEvents,
    milestones,
  };
}

/** Tombstones without the copy of the deleted record they keep. */
const WITHOUT_SNAPSHOT = { projection: { snapshot: 0 } };

/** Collections a sync batch reads and writes, with their per-user key. */
const SYNC_BATCH_COLLECTIONS = [
  ['workouts', ['id']],
  ['exercises', ['id']],
  ['workout_sets', ['id']],
  ['daily_activities', ['dateKey']],
  ['body_measurements', ['id']],
  ['food_entries', ['id']],
  ['nutrition_summaries', ['dateKey']],
  ['deleted_tombstones', ['id'], WITHOUT_SNAPSHOT],
  ['user_records', ['id']],
];

/**
 * Collections users delete records from, with the entity type of their tombstones
 * (`user_records` hold several types and name their own).
 */
const DELETABLE_COLLECTIONS = {
  workouts: 'workout',
  workout_sets: 'workout_set',
  exercises: 'exercise',
  body_measurements: 'body_measurement',
  food_entries: 'food_entry',
  user_records: null,
};

/**
 * Records stored as the app sends them, one document per record in `user_records`.
 * The server needs nothing from them except owner, id, version and deletion.
 */
const GENERIC_ENTITY_TYPES = new Set([
  'activity',
  'custom_food',
  'exercise_note',
  'exercise_pref',
  'progress_photo',
  'routine',
  'routine_folder',
  'workout_split',
]);
const MAX_GENERIC_PAYLOAD_BYTES = 512 * 1024;

/**
 * Achievements come from an app build whose source is lost, so the exact name of their
 * type is not known. They are kept as sent; an app that does not know them skips them.
 */
const isStoredAsSent = (type) => GENERIC_ENTITY_TYPES.has(type) || /^([a-z]+_)*achievements?(_[a-z]+)*$/.test(type);

/** What an activity can have since the app stores it with `date_only`. */
const ACTIVITY_DETAILS = ['date_only', 'elevation_gain_mm', 'pool_length_mm', 'laps', 'cadence_per_minute', 'max_heart_rate_bpm'];
const ACTIVITY_VALUES = ['distance_meters', 'steps', 'calories_kcal', 'avg_heart_rate_bpm'];
/** The activities every app version knows; an older one saves all others as "Other". */
const FIRST_ACTIVITY_TYPES = new Set([
  'running', 'jogging', 'walking', 'treadmill_running', 'treadmill_walking', 'cycling', 'swimming', 'rowing',
  'elliptical', 'stair_climbing', 'jump_rope', 'hiking', 'other_cardio',
  'badminton', 'football', 'basketball', 'tennis', 'cricket', 'volleyball', 'table_tennis', 'other_sport',
]);

/**
 * A phone sends the whole row of an activity. One that does not know all of its details
 * (an older app, or a row from before the update that was edited before the next sync)
 * cannot have changed them: what is stored stays.
 */
function keepActivityDetails(stored, data) {
  if (!stored || data.date_only != null) return data;
  const next = { ...data };
  const keep = (key) => {
    if (next[key] == null && stored[key] != null) next[key] = stored[key];
  };
  ACTIVITY_DETAILS.forEach(keep);
  if (!('date_only' in data) && stored.date_only != null) {
    // An older app sends null for a value it does not offer for this activity.
    ACTIVITY_VALUES.forEach(keep);
    if (String(data.activity_type).startsWith('other_') && !FIRST_ACTIVITY_TYPES.has(stored.activity_type)) {
      next.activity_type = stored.activity_type;
    }
  }
  return next;
}
export const MAX_PHOTO_BYTES = 12 * 1024 * 1024;

/** Pulls reach back this far so a write that was in flight during the last pull is never missed. */
const PULL_OVERLAP_MS = 2 * 60 * 1000;

/** Server time of a document's last change; older documents only have the device's. */
const changedAt = (d) => d.syncedAtMs || d.updatedAtMs || d.deletedAtMs || 0;

/** Keeps the warm-up or cool-down activities of a workout, in order and without duplicates. */
function cleanPhaseActivities(raw, previous) {
  if (!Array.isArray(raw)) return previous || [];
  const byId = new Map();
  for (const a of raw) {
    if (!a || typeof a !== 'object' || !a.id) continue;
    byId.set(String(a.id), {
      id: String(a.id),
      name: String(a.name || 'Activity').slice(0, 120),
      durationSeconds: Math.max(0, Number(a.durationSeconds) || 0),
      distanceMm: a.distanceMm ?? null,
      notes: String(a.notes || '').slice(0, 2000),
      sortOrder: Number(a.sortOrder) || 0,
    });
  }
  return [...byId.values()].sort((a, b) => a.sortOrder - b.sortOrder);
}

/**
 * One user's documents held in memory while a sync batch is applied. Reads see
 * earlier writes of the same batch; `flush` stores all changes in one bulk write.
 */
class BufferedCollection {
  constructor(base, keyFields, docs) {
    this.base = base;
    this.keyFields = keyFields;
    this.rows = new Map(docs.map((d) => [this._key(d), d]));
    this.dirty = new Map();
    /** Id of the record being applied, so a failed write is reported against it. */
    this.owner = null;
  }

  _key(d) {
    return this.keyFields.map((k) => d[k]).join('|');
  }

  async findOne(filter) {
    return this.rows.get(this._key(filter)) ?? null;
  }

  async findMany(filter) {
    const conds = Object.entries(filter);
    // Key order, as the database's (userId, key) index returns them: PR counting depends on it.
    return [...this.rows.entries()]
      .filter(([, d]) => conds.every(([k, v]) => d[k] === v))
      .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
      .map(([, d]) => d);
  }

  async upsertOne(filter, doc) {
    const key = this._key(filter);
    if (doc.deleted) {
      // A deletion only flags what is stored, so the copy its tombstone keeps is the
      // record as it was. For a record that is not stored the tombstone is enough.
      if (!this.rows.has(key)) return;
      doc = { deleted: true, updatedAtMs: doc.updatedAtMs };
    }
    // Stamped with server time: incremental pulls must not depend on phone clocks.
    doc = { ...doc, syncedAtMs: Date.now() };
    this.rows.set(key, { ...this.rows.get(key), ...doc });
    const op = this.dirty.get(key) || { filter, doc: {}, owners: new Set() };
    op.doc = { ...op.doc, ...doc };
    if (this.owner) op.owners.add(this.owner);
    this.dirty.set(key, op);
  }

  /** Returns [ownerId, error] for every record whose document could not be stored. */
  async flush() {
    const ops = [...this.dirty.values()];
    if (ops.length === 0) return [];
    const errors = await this.base.bulkUpsert(ops);
    // A derived document (daily summary) has no owner: fail the push so it is retried.
    const unowned = errors.find(({ index }) => ops[index].owners.size === 0);
    if (unowned) throw new Error(`Could not store a daily summary: ${unowned.error}`);
    return errors.flatMap(({ index, error }) => [...ops[index].owners].map((id) => [id, error]));
  }
}

/**
 * Shared analytics & sync aggregation logic parameterized over either
 * MongoDB collections or in-memory collection wrappers.
 */
class BaseCloudStore {
  constructor(collections, { isMongo = false, closeFn = async () => {} } = {}) {
    this.c = collections;
    this.isMongo = isMongo;
    this._closeFn = closeFn;
    this._adminCache = new Map();
    this._adminInflight = new Map();
    this._syncLocks = new Map();
    this._adminCacheTtlMs = 30000;
  }

  _invalidateAdminCache() {
    this._adminCache.clear();
  }

  async _withAdminCache(key, computeFn, ttlMs = this._adminCacheTtlMs) {
    const now = Date.now();
    const hit = this._adminCache.get(key);
    if (hit && hit.expiresAt > now) {
      return hit.value;
    }
    if (this._adminInflight.has(key)) {
      return this._adminInflight.get(key);
    }
    const promise = (async () => {
      try {
        const value = await computeFn();
        this._adminCache.set(key, {
          value,
          expiresAt: Date.now() + ttlMs,
        });
        if (this._adminCache.size > 160) {
          const cutoff = Date.now();
          for (const [k, v] of this._adminCache.entries()) {
            if (v.expiresAt <= cutoff) this._adminCache.delete(k);
          }
        }
        return value;
      } finally {
        this._adminInflight.delete(key);
      }
    })();
    this._adminInflight.set(key, promise);
    return promise;
  }

  async prewarmAdminCaches() {
    try {
      await Promise.all([
        this.getAdminOverview({}),
        this.listAdminUsers({ limit: 12, page: 1 }),
        this.listAdminUsers({ sortBy: 'lastActive', sortDir: 'desc', limit: 8, page: 1 }),
      ]);
    } catch {
      // Non-fatal background prewarm
    }
  }

  async close() {
    await this._closeFn();
  }

  async registerUser({ email, passwordHash, displayName }) {
    const normEmail = String(email || '').trim().toLowerCase();
    const existing = await this.c.users.findOne({ email: normEmail });
    if (existing) {
      const err = new Error('An account with this email already exists.');
      err.statusCode = 409;
      err.code = 'EMAIL_ALREADY_EXISTS';
      throw err;
    }

    const now = Date.now();
    const userId = `usr_${crypto.randomUUID()}`;
    const safeName =
      typeof displayName === 'string' && displayName.trim()
        ? displayName.trim().slice(0, 80)
        : normEmail.split('@')[0] || 'Athlete';

    const created = {
      userId,
      email: normEmail,
      passwordHash,
      displayName: safeName,
      displayNameEdited: Boolean(displayName && String(displayName).trim()),
      photoUrl: null,
      role: 'user',
      accountStatus: 'active',
      sessionVersion: 1,
      fitnessProfile: {},
      nutritionTargets: {
        caloriesKcal: 2200,
        proteinGrams: 140,
        carbsGrams: 240,
        fatGrams: 70,
        fiberGrams: 30,
      },
      stats: {
        totalWorkouts: 0,
        totalPrs: 0,
        totalFoodEntries: 0,
        totalWeightedVolumeGramReps: 0,
        totalRepsWorkload: 0,
        totalTimedDurationSeconds: 0,
        lastWorkoutName: null,
        lastWorkoutAtMs: null,
        lastSyncAtMs: null,
        lastActivityAtMs: now,
      },
      registeredAtMs: now,
      lastLoginAtMs: now,
      updatedAtMs: now,
    };
    await this.c.users.upsertOne({ userId }, created);
    this._invalidateAdminCache();
    return created;
  }

  async findUserByEmail(email) {
    const normEmail = String(email || '').trim().toLowerCase();
    if (!normEmail) return null;
    return this.c.users.findOne({ email: normEmail });
  }

  async findUserByEmailOrId(identifier) {
    const raw = String(identifier || '').trim();
    if (!raw) return null;
    const byEmail = await this.findUserByEmail(raw);
    if (byEmail) return byEmail;
    return this.c.users.findOne({ userId: raw });
  }

  async touchUserLogin(userId) {
    const user = await this.getUserById(userId);
    if (!user) return null;
    const now = Date.now();
    const updated = { ...user, lastLoginAtMs: now, updatedAtMs: now };
    await this.c.users.upsertOne({ userId }, updated);
    this._invalidateAdminCache();
    return updated;
  }

  async getUserById(userId) {
    return this.c.users.findOne({ userId });
  }

  async resetUserPassword({ userId, newPasswordHash }) {
    const user = await this.getUserById(userId);
    if (!user) return null;
    const now = Date.now();
    const updated = {
      ...user,
      passwordHash: newPasswordHash,
      sessionVersion: (Number(user.sessionVersion) || 1) + 1,
      passwordUpdatedAtMs: now,
      updatedAtMs: now,
    };
    await this.c.users.upsertOne({ userId }, updated);
    await this.revokeAllUserRefreshTokens(userId);
    return updated;
  }

  async recordPasswordResetLog(entry) {
    const id = `pwr_${crypto.randomUUID()}`;
    await this.c.password_reset_logs.upsertOne(
      { id },
      { id, ...entry, createdAtMs: entry.createdAtMs || Date.now() },
    );
  }

  async issueAdminResetToken({ adminEmail, ip = 'unknown', ttlSeconds = 600 }) {
    const rawToken = `rst_${crypto.randomBytes(32).toString('base64url')}`;
    const tokenHash = sha256Hex(rawToken);
    const now = Date.now();
    const expiresAtMs = now + ttlSeconds * 1000;
    await this.c.password_reset_tokens.upsertOne(
      { tokenHash },
      {
        tokenHash,
        adminEmail: String(adminEmail || '').trim().toLowerCase(),
        ip: String(ip || 'unknown'),
        createdAtMs: now,
        expiresAtMs,
      },
    );
    return { verificationToken: rawToken, expiresAtMs };
  }

  async consumeAdminResetToken(rawToken) {
    if (!rawToken || typeof rawToken !== 'string') return null;
    const tokenHash = sha256Hex(rawToken.trim());
    const doc = await this.c.password_reset_tokens.findOneAndDelete({ tokenHash });
    if (!doc || (doc.expiresAtMs || 0) <= Date.now()) {
      return null;
    }
    return doc;
  }

  async issueRefreshToken(userId, ttlDays = 3650) {
    const rawToken = `irf_${crypto.randomBytes(36).toString('base64url')}`;
    const tokenHash = sha256Hex(rawToken);
    const now = Date.now();
    await this.c.refresh_tokens.upsertOne(
      { tokenHash },
      {
        tokenHash,
        userId,
        createdAtMs: now,
        expiresAtMs: now + ttlDays * 86400 * 1000,
        revoked: false,
        explicitlyRevoked: false,
      },
    );
    return rawToken;
  }

  async rotateRefreshToken(rawToken) {
    if (!rawToken) return null;
    const tokenHash = sha256Hex(rawToken);
    const record = await this.c.refresh_tokens.findOne({ tokenHash });
    const now = Date.now();
    if (!record || record.revoked || record.explicitlyRevoked || record.expiresAtMs <= now) {
      return null;
    }
    await this.c.refresh_tokens.upsertOne(
      { tokenHash },
      { ...record, revoked: true, rotatedAtMs: now },
    );
    const user = await this.getUserById(record.userId);
    if (!user || user.accountStatus === 'disabled') return null;
    const nextRefreshToken = await this.issueRefreshToken(user.userId);
    return { user, nextRefreshToken };
  }

  async revokeRefreshToken(rawToken) {
    if (!rawToken) return;
    const tokenHash = sha256Hex(rawToken);
    const record = await this.c.refresh_tokens.findOne({ tokenHash });
    if (record) {
      await this.c.refresh_tokens.upsertOne(
        { tokenHash },
        { ...record, revoked: true, explicitlyRevoked: true, revokedAtMs: Date.now() },
      );
    }
  }

  async revokeAllUserRefreshTokens(userId) {
    const list = await this.c.refresh_tokens.findMany({ userId });
    const now = Date.now();
    for (const r of list) {
      if (!r.revoked || !r.explicitlyRevoked) {
        await this.c.refresh_tokens.upsertOne(
          { tokenHash: r.tokenHash },
          { ...r, revoked: true, explicitlyRevoked: true, revokedAtMs: now },
        );
      }
    }
  }

  async issueAdminRefreshToken(adminEmail, ttlDays = 365) {
    const rawToken = `iar_${crypto.randomBytes(36).toString('base64url')}`;
    const tokenHash = sha256Hex(rawToken);
    const now = Date.now();
    await this.c.admin_refresh_tokens.upsertOne(
      { tokenHash },
      {
        tokenHash,
        adminEmail: String(adminEmail || '').trim().toLowerCase(),
        createdAtMs: now,
        expiresAtMs: now + ttlDays * 86400 * 1000,
        revoked: false,
        explicitlyRevoked: false,
      },
    );
    return rawToken;
  }

  async rotateAdminRefreshToken(rawToken) {
    if (!rawToken) return null;
    const tokenHash = sha256Hex(rawToken);
    const record = await this.c.admin_refresh_tokens.findOne({ tokenHash });
    const now = Date.now();
    if (!record || record.revoked || record.explicitlyRevoked || record.expiresAtMs <= now) {
      return null;
    }
    await this.c.admin_refresh_tokens.upsertOne(
      { tokenHash },
      { ...record, revoked: true, rotatedAtMs: now },
    );
    const nextRefreshToken = await this.issueAdminRefreshToken(record.adminEmail);
    return { adminEmail: record.adminEmail, nextRefreshToken };
  }

  async revokeAdminRefreshToken(rawToken) {
    if (!rawToken) return;
    const tokenHash = sha256Hex(rawToken);
    const record = await this.c.admin_refresh_tokens.findOne({ tokenHash });
    if (record) {
      await this.c.admin_refresh_tokens.upsertOne(
        { tokenHash },
        { ...record, revoked: true, explicitlyRevoked: true, revokedAtMs: Date.now() },
      );
    }
  }

  /** Pushes for one user run one at a time: each reads, applies, then writes. */
  async _withUserSyncLock(userId, fn) {
    const prev = this._syncLocks.get(userId) || Promise.resolve();
    const run = prev.then(fn);
    const settled = run.catch(() => {});
    this._syncLocks.set(userId, settled);
    try {
      return await run;
    } finally {
      if (this._syncLocks.get(userId) === settled) this._syncLocks.delete(userId);
    }
  }

  async _recordTombstone(tombstones, userId, entityType, entityId, deletedAtMs) {
    const key = `${entityType}::${entityId}`;
    const known = await tombstones.findOne({ userId, id: key });
    await tombstones.upsertOne(
      { userId, id: key },
      {
        userId,
        id: key,
        entityType,
        entityId,
        // A late, older deletion must not reopen the door to edits in between.
        deletedAtMs: Math.max(deletedAtMs, Number(known?.deletedAtMs) || 0),
      },
    );
  }

  /**
   * Takes records flagged as deleted out of their collection. The tombstone, which tells
   * the user's other phones about the deletion, first gets a full copy, so a mistake can
   * still be undone. Interrupted halfway, the next push or start finishes the job.
   */
  async _removeDeleted(name, docs) {
    if (docs.length === 0) return 0;
    const now = Date.now();
    const errors = await this.c.deleted_tombstones.bulkUpsert(docs.map((d) => {
      const entityType = d.entityType || DELETABLE_COLLECTIONS[name];
      const entityId = d.entityId || d.id;
      const id = `${entityType}::${entityId}`;
      return {
        filter: { userId: d.userId, id },
        doc: { userId: d.userId, id, entityType, entityId, deletedAtMs: d.updatedAtMs || now, snapshot: d, syncedAtMs: now },
      };
    }));
    const notCopied = new Set(errors.map((e) => e.index));
    return this.c[name].bulkDelete(
      docs.filter((_, i) => !notCopied.has(i)).map((d) => ({ userId: d.userId, id: d.id, deleted: true })),
    );
  }

  /** Earlier versions flagged deleted records but left them in place: removes those. */
  async removeDeletedRecords() {
    let removed = 0;
    for (const name of Object.keys(DELETABLE_COLLECTIONS)) {
      removed += await this._removeDeleted(name, await this.c[name].findMany({ deleted: true }));
    }
    return removed;
  }

  /** The app copies a weigh-in into its day's summary: a deleted one leaves there too. */
  async _clearDayWeight(buf, userId, measurement) {
    const { id, bodyWeightGrams, notes, measuredAtMs } = measurement;
    // The phone's date is at most half a day from the UTC one.
    const days = new Set([-12, 0, 14].map((h) => toDateKeyUtc(measuredAtMs + h * 3600_000)));
    const same = (d) => d.bodyWeightGrams === bodyWeightGrams && (d.notes || '') === (notes || '');
    const others = await buf.body_measurements.findMany({ userId });
    if (others.some((m) => m.id !== id && !m.deleted && same(m) && days.has(toDateKeyUtc(m.measuredAtMs)))) return;
    for (const day of await buf.daily_activities.findMany({ userId })) {
      if (!days.has(day.dateKey) || !same(day)) continue;
      await buf.daily_activities.upsertOne({ userId, dateKey: day.dateKey }, { ...day, bodyWeightGrams: null, notes: '' });
    }
  }

  /**
   * Idempotently applies a batch of offline-first SQLite outbox records for a user.
   */
  async pushSyncBatch(batch) {
    return this._withUserSyncLock(batch.userId, () => this._applySyncBatch(batch));
  }

  async _applySyncBatch({
    userId,
    syncBatchId,
    records = [],
    timezone = 'UTC',
    triggerSource = 'manual',
  }) {
    // One parallel round trip loads everything the batch needs. Records are then
    // applied in memory and written back with one bulk write per collection, so
    // the time a push takes no longer grows with the number of records and sets.
    const [existingLog, user, ...loaded] = await Promise.all([
      this.c.sync_logs.findOne({ userId, syncBatchId }),
      this.getUserById(userId),
      ...SYNC_BATCH_COLLECTIONS.map(([name, , options]) => this.c[name].findMany({ userId }, options)),
    ]);
    if (existingLog) {
      return {
        deduplicated: true,
        syncBatchId,
        processedCount: existingLog.processedCount,
        ackedIds: existingLog.ackedIds || [],
        syncedAtMs: existingLog.syncedAtMs,
      };
    }

    if (!user) {
      const err = new Error('Authenticated user record not found.');
      err.statusCode = 404;
      err.code = 'USER_NOT_FOUND';
      throw err;
    }

    const buf = {};
    SYNC_BATCH_COLLECTIONS.forEach(([name, keyFields], i) => {
      buf[name] = new BufferedCollection(this.c[name], keyFields, loaded[i]);
    });

    const now = Date.now();
    let ackedIds = [];
    const affectedDates = new Set();
    const customExList = await buf.exercises.findMany({ userId });
    const customExById = new Map(customExList.map((e) => [e.id, e]));

    const failed = [];
    /** A record deleted at/after this change must not come back. */
    const isTombstoned = (type, id, updatedAtMs) =>
      Number(buf.deleted_tombstones.rows.get(`${type}::${id}`)?.deletedAtMs ?? -1) >= updatedAtMs;
    user.syncClock = { ...(user.syncClock || {}) };

    for (const rec of records) {
     for (const col of Object.values(buf)) col.owner = rec?.queueId || `${rec?.entityType}:${rec?.entityId}`;
     try {
      if (!rec || typeof rec !== 'object') continue;
      const entityType = String(rec.entityType || '').trim();
      const entityId = String(rec.entityId || '').trim();
      const operation = rec.operation === 'delete' ? 'delete' : 'upsert';
      const updatedAtMs = Number(rec.updatedAtMs) || now;
      const payload = rec.payload && typeof rec.payload === 'object' ? rec.payload : {};

      if (!entityType || !entityId) continue;

      if (isStoredAsSent(entityType)) {
        const ackId = rec.queueId || `${entityType}:${entityId}`;
        const id = `${entityType}::${entityId}`;
        const existing = await buf.user_records.findOne({ userId, id });
        const isDel = operation === 'delete';
        if ((existing && (existing.updatedAtMs || 0) > updatedAtMs) || (!isDel && isTombstoned(entityType, entityId, updatedAtMs))) {
          ackedIds.push(ackId);
          continue;
        }
        const { mappedUserId: _owner, ...sent } = payload;
        const data = entityType === 'activity' && !isDel ? keepActivityDetails(existing?.payload, sent) : sent;
        if (JSON.stringify(data).length > MAX_GENERIC_PAYLOAD_BYTES) throw new Error('Record is too large to store.');
        if (isDel) await this._recordTombstone(buf.deleted_tombstones, userId, entityType, entityId, updatedAtMs);
        await buf.user_records.upsertOne(
          { userId, id },
          {
            userId, id, entityType, entityId,
            payload: isDel ? (existing?.payload ?? data) : data,
            deleted: isDel,
            createdAtMs: existing?.createdAtMs ?? updatedAtMs,
            updatedAtMs,
          },
        );
        ackedIds.push(ackId);
        continue;
      }

      if (entityType === 'profile') {
        // Last write wins: a stale queued profile (e.g. defaults from a new device) never overwrites newer data.
        if ((user.syncClock.profile || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        user.syncClock.profile = updatedAtMs;
        const nextName = typeof payload.displayName === 'string' && payload.displayName.trim()
          ? payload.displayName.trim()
          : user.displayName;
        user.displayName = nextName;
        user.displayNameEdited = true;
        const fp = user.fitnessProfile || {};
        user.fitnessProfile = {
          ...fp,
          gender: pick(payload, 'gender', fp.gender),
          dobMs: pick(payload, 'dobMs', fp.dobMs),
          heightMm: pick(payload, 'heightMm', fp.heightMm),
          currentWeightGrams: pick(payload, 'currentWeightGrams', fp.currentWeightGrams),
          targetWeightGrams: pick(payload, 'targetWeightGrams', fp.targetWeightGrams),
          weeklyWorkoutGoal: pick(payload, 'weeklyWorkoutGoal', fp.weeklyWorkoutGoal),
          onboardingCompleted: pick(payload, 'onboardingCompleted', fp.onboardingCompleted),
          createdAtMs: fp.createdAtMs ?? pick(payload, 'createdAtMs', null),
        };
        user.updatedAtMs = now;
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'nutrition_targets') {
        if ((user.syncClock.nutrition_targets || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        user.syncClock.nutrition_targets = updatedAtMs;
        const nt = user.nutritionTargets || {};
        user.nutritionTargets = {
          caloriesKcal: pickNum(payload, 'caloriesKcal', nt.caloriesKcal, 2200),
          proteinGrams: pickNum(payload, 'proteinGrams', nt.proteinGrams, 140),
          carbsGrams: pickNum(payload, 'carbsGrams', nt.carbsGrams, 240),
          fatGrams: pickNum(payload, 'fatGrams', nt.fatGrams, 70),
          fiberGrams: pickNum(payload, 'fiberGrams', nt.fiberGrams, 30),
          updatedAtMs,
        };
        user.updatedAtMs = now;
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'user_settings') {
        if ((user.syncClock.user_settings || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        user.syncClock.user_settings = updatedAtMs;
        // Store every setting the app sends (previously only 8 of 27 were kept,
        // so signing in again reset the rest to hard-coded values).
        const prev = user.settings || {};
        const next = { ...prev };
        for (const key of USER_SETTINGS_KEYS) {
          if (Object.prototype.hasOwnProperty.call(payload, key)) next[key] = payload[key];
        }
        if (!next.weightUnit) next.weightUnit = 'kg';
        if (!next.measurementUnit) next.measurementUnit = 'cm';
        next.updatedAtMs = updatedAtMs;
        user.settings = next;
        user.updatedAtMs = now;
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'body_measurement') {
        const existingMeas = await buf.body_measurements.findOne({ userId, id: entityId });
        if ((existingMeas && (existingMeas.updatedAtMs || 0) > updatedAtMs) ||
            (operation !== 'delete' && isTombstoned('body_measurement', entityId, updatedAtMs))) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const isDel = operation === 'delete';
        if (isDel) {
          await this._recordTombstone(buf.deleted_tombstones, userId, 'body_measurement', entityId, updatedAtMs);
          if (existingMeas) await this._clearDayWeight(buf, userId, existingMeas);
        }
        await buf.body_measurements.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            measuredAtMs: Number(payload.measuredAtMs) || existingMeas?.measuredAtMs || updatedAtMs,
            bodyWeightGrams: pick(payload, 'bodyWeightGrams', existingMeas?.bodyWeightGrams ?? null),
            bodyFatBasisPoints: pick(payload, 'bodyFatBasisPoints', existingMeas?.bodyFatBasisPoints ?? null),
            neckMm: pick(payload, 'neckMm', existingMeas?.neckMm ?? null),
            shouldersMm: pick(payload, 'shouldersMm', existingMeas?.shouldersMm ?? null),
            chestMm: pick(payload, 'chestMm', existingMeas?.chestMm ?? null),
            leftBicepsMm: pick(payload, 'leftBicepsMm', existingMeas?.leftBicepsMm ?? null),
            rightBicepsMm: pick(payload, 'rightBicepsMm', existingMeas?.rightBicepsMm ?? null),
            leftForearmMm: pick(payload, 'leftForearmMm', existingMeas?.leftForearmMm ?? null),
            rightForearmMm: pick(payload, 'rightForearmMm', existingMeas?.rightForearmMm ?? null),
            waistMm: pick(payload, 'waistMm', existingMeas?.waistMm ?? null),
            abdomenMm: pick(payload, 'abdomenMm', existingMeas?.abdomenMm ?? null),
            hipsMm: pick(payload, 'hipsMm', existingMeas?.hipsMm ?? null),
            leftThighMm: pick(payload, 'leftThighMm', existingMeas?.leftThighMm ?? null),
            rightThighMm: pick(payload, 'rightThighMm', existingMeas?.rightThighMm ?? null),
            leftCalfMm: pick(payload, 'leftCalfMm', existingMeas?.leftCalfMm ?? null),
            rightCalfMm: pick(payload, 'rightCalfMm', existingMeas?.rightCalfMm ?? null),
            notes: String(payload.notes ?? existingMeas?.notes ?? ''),
            createdAtMs: existingMeas?.createdAtMs ?? (Number(payload.createdAtMs) || updatedAtMs),
            deleted: isDel,
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'exercise') {
        const existingEx = await buf.exercises.findOne({ userId, id: entityId });
        if ((existingEx && (existingEx.updatedAtMs || 0) > updatedAtMs) ||
            (operation !== 'delete' && isTombstoned('exercise', entityId, updatedAtMs))) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const isDel = operation === 'delete';
        if (isDel) await this._recordTombstone(buf.deleted_tombstones, userId, 'exercise', entityId, updatedAtMs);
        await buf.exercises.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            name: String(payload.name || 'Custom Exercise'),
            exerciseType: String(payload.exerciseType || 'weighted_reps'),
            equipment: String(payload.equipment || 'other'),
            primaryMuscleId: String(payload.primaryMuscleId || ''),
            primaryMuscleSlug: String(payload.primaryMuscleSlug || existingEx?.primaryMuscleSlug || ''),
            secondaryMuscleIds: Array.isArray(payload.secondaryMuscleIds) ? payload.secondaryMuscleIds : (existingEx?.secondaryMuscleIds || []),
            config: payload.config && typeof payload.config === 'object' ? payload.config : (existingEx?.config ?? null),
            isCustom: Boolean(payload.isCustom ?? true),
            // The full definition, so signing in on a new phone restores all of it.
            details: payload.details && typeof payload.details === 'object' ? payload.details : (existingEx?.details ?? null),
            deleted: isDel,
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'workout') {
        const existingWorkout = await buf.workouts.findOne({ userId, id: entityId });
        if ((existingWorkout && (existingWorkout.updatedAtMs || 0) > updatedAtMs) ||
            (operation !== 'delete' && isTombstoned('workout', entityId, updatedAtMs))) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const isWorkoutDel = operation === 'delete';
        if (isWorkoutDel) {
          await this._recordTombstone(buf.deleted_tombstones, userId, 'workout', entityId, updatedAtMs);
        }
        const startedAtMs = Number(payload.startedAtMs) || existingWorkout?.startedAtMs || now;
        const dateKey = String(payload.localDateKey || existingWorkout?.localDateKey || toDateKeyUtc(startedAtMs));
        affectedDates.add(dateKey);

        // Enforce server-side tombstones on nested sets so deleted sets never resurrect.
        const existingUserTombstones = await buf.deleted_tombstones.findMany({ userId });
        const deletedSetIds = new Set(
          existingUserTombstones
            .filter((t) => t.entityType === 'workout_set' && (t.deletedAtMs || 0) >= updatedAtMs)
            .map((t) => t.entityId),
        );

        const rawExercises = Array.isArray(payload.exercises)
          ? payload.exercises
          : (existingWorkout?.exercises || []);
        const cleanedExercises = rawExercises.map((ex) => {
          const customEx = customExById.get(ex.exerciseId) || null;
          const muscles = resolveExerciseMuscleMetadata({
            exerciseName: ex.exerciseName,
            primaryMuscleSlug: ex.primaryMuscleSlug,
            primaryMuscleId: ex.primaryMuscleId,
            secondaryMuscleSlugs: ex.secondaryMuscleSlugs,
            secondaryMuscleIds: ex.secondaryMuscleIds,
            customEx,
          });
          const sets = Array.isArray(ex.sets)
            ? ex.sets.filter((s) => s?.id && !deletedSetIds.has(s.id))
            : [];
          return {
            ...ex,
            primaryMuscleSlug: muscles.primaryMuscleSlug,
            secondaryMuscleSlugs: muscles.secondaryMuscleSlugs,
            sets,
          };
        });

        const workoutDoc = {
          userId,
          id: entityId,
          routineId: payload.routineId ?? existingWorkout?.routineId ?? null,
          name: String(payload.name || existingWorkout?.name || 'Workout'),
          notes: String(payload.notes ?? existingWorkout?.notes ?? ''),
          status: String(payload.status || existingWorkout?.status || 'completed'),
          startedAtMs,
          endedAtMs: pick(payload, 'endedAtMs', existingWorkout?.endedAtMs ?? null),
          createdAtMs: existingWorkout?.createdAtMs ?? (Number(payload.createdAtMs) || startedAtMs),
          durationSeconds: Number(payload.durationSeconds) || 0,
          warmupMinutes: payload.warmupMinutes ?? existingWorkout?.warmupMinutes ?? 0,
          cooldownMinutes: payload.cooldownMinutes ?? existingWorkout?.cooldownMinutes ?? 0,
          // Missing (an older app version) keeps what is stored; an empty list clears it.
          warmupActivities: cleanPhaseActivities(payload.warmupActivities, existingWorkout?.warmupActivities),
          cooldownActivities: cleanPhaseActivities(payload.cooldownActivities, existingWorkout?.cooldownActivities),
          tagIds: Array.isArray(payload.tagIds) ? payload.tagIds.map(String) : (existingWorkout?.tagIds || []),
          bodyweightGramsSnapshot: pick(payload, 'bodyweightGramsSnapshot', existingWorkout?.bodyweightGramsSnapshot ?? null),
          localDateKey: dateKey,
          exercises: cleanedExercises,
          deleted: isWorkoutDel,
          updatedAtMs,
          syncedAtMs: now,
        };
        await buf.workouts.upsertOne({ userId, id: entityId }, workoutDoc);

        const priorSets = await buf.workout_sets.findMany({ userId, workoutId: entityId });
        if (isWorkoutDel) {
          for (const s of priorSets) {
            await buf.workout_sets.upsertOne({ userId, id: s.id }, { ...s, deleted: true, updatedAtMs });
            await this._recordTombstone(buf.deleted_tombstones, userId, 'workout_set', s.id, updatedAtMs);
          }
        } else {
          const incomingSetIds = new Set();
          for (const ex of cleanedExercises) {
            for (const s of ex.sets) {
              incomingSetIds.add(s.id);
              await buf.workout_sets.upsertOne(
                { userId, id: s.id },
                {
                  userId,
                  id: s.id,
                  workoutId: entityId,
                  workoutExerciseId: ex.id || s.workoutExerciseId || '',
                  exerciseId: ex.exerciseId || '',
                  exerciseName: ex.exerciseName || '',
                  exerciseType: ex.exerciseType || 'weighted_reps',
                  primaryMuscleSlug: ex.primaryMuscleSlug || '',
                  secondaryMuscleSlugs: ex.secondaryMuscleSlugs || [],
                  sortOrder: Number(s.sortOrder) || 0,
                  setType: String(s.setType || 'normal'),
                  weightGrams: s.weightGrams ?? null,
                  effectiveLoadGrams: s.effectiveLoadGrams ?? s.manualEffectiveLoadGrams ?? null,
                  reps: s.reps ?? null,
                  durationSeconds: s.durationSeconds ?? null,
                  distanceMm: s.distanceMm ?? null,
                  isCompleted: Boolean(s.isCompleted),
                  completedAtMs: s.completedAtMs ?? null,
                  deleted: false,
                  updatedAtMs,
                },
              );
            }
          }
          // Any previously synced set absent from this authoritative workout snapshot is marked deleted.
          for (const prior of priorSets) {
            if (!prior.deleted && !incomingSetIds.has(prior.id) && (prior.updatedAtMs || 0) <= updatedAtMs) {
              await buf.workout_sets.upsertOne({ userId, id: prior.id }, { ...prior, deleted: true, updatedAtMs });
              await this._recordTombstone(buf.deleted_tombstones, userId, 'workout_set', prior.id, updatedAtMs);
            }
          }
        }
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'workout_set') {
        const existingSet = await buf.workout_sets.findOne({ userId, id: entityId });
        if ((existingSet && (existingSet.updatedAtMs || 0) > updatedAtMs) ||
            (operation !== 'delete' &&
              (isTombstoned('workout_set', entityId, updatedAtMs) || isTombstoned('workout', payload.workoutId, updatedAtMs)))) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const isDel = operation === 'delete';
        if (isDel) {
          await this._recordTombstone(buf.deleted_tombstones, userId, 'workout_set', entityId, updatedAtMs);
        }
        const wId = payload.workoutId || existingSet?.workoutId || '';
        const resolvedSetMuscles = resolveExerciseMuscleMetadata({
          exerciseName: payload.exerciseName || existingSet?.exerciseName || '',
          primaryMuscleSlug: payload.primaryMuscleSlug || existingSet?.primaryMuscleSlug || '',
          primaryMuscleId: payload.primaryMuscleId || '',
          secondaryMuscleSlugs: payload.secondaryMuscleSlugs || existingSet?.secondaryMuscleSlugs || [],
          secondaryMuscleIds: payload.secondaryMuscleIds || [],
          customEx: customExById.get(payload.exerciseId || existingSet?.exerciseId || '') || null,
        });
        await buf.workout_sets.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            workoutId: wId,
            workoutExerciseId: payload.workoutExerciseId || existingSet?.workoutExerciseId || '',
            exerciseId: payload.exerciseId || existingSet?.exerciseId || '',
            exerciseName: payload.exerciseName || existingSet?.exerciseName || '',
            exerciseType: payload.exerciseType || existingSet?.exerciseType || 'weighted_reps',
            primaryMuscleSlug: resolvedSetMuscles.primaryMuscleSlug || '',
            secondaryMuscleSlugs: resolvedSetMuscles.secondaryMuscleSlugs || [],
            sortOrder: Number.isFinite(Number(payload.sortOrder)) && payload.sortOrder !== null && payload.sortOrder !== undefined
              ? Number(payload.sortOrder)
              : (existingSet?.sortOrder ?? 0),
            setType: String(payload.setType || existingSet?.setType || 'normal'),
            weightGrams: payload.weightGrams ?? existingSet?.weightGrams ?? null,
            effectiveLoadGrams: payload.effectiveLoadGrams ?? existingSet?.effectiveLoadGrams ?? null,
            reps: payload.reps ?? existingSet?.reps ?? null,
            durationSeconds: payload.durationSeconds ?? existingSet?.durationSeconds ?? null,
            distanceMm: payload.distanceMm ?? existingSet?.distanceMm ?? null,
            isCompleted: Boolean(payload.isCompleted),
            completedAtMs: payload.completedAtMs ?? null,
            deleted: isDel,
            updatedAtMs,
          },
        );
        if (wId) {
          const parentWorkout = await buf.workouts.findOne({ userId, id: wId });
          if (parentWorkout) {
            if (parentWorkout.localDateKey) affectedDates.add(parentWorkout.localDateKey);
            if (isDel && Array.isArray(parentWorkout.exercises)) {
              const filteredExercises = parentWorkout.exercises.map((ex) => ({
                ...ex,
                sets: Array.isArray(ex.sets)
                  ? ex.sets.filter((s) => s.id !== entityId).map((s, idx) => ({ ...s, sortOrder: idx }))
                  : [],
              }));
              await buf.workouts.upsertOne(
                { userId, id: wId },
                { ...parentWorkout, exercises: filteredExercises, updatedAtMs: Math.max(parentWorkout.updatedAtMs || 0, updatedAtMs) },
              );
            }
          }
        }
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'food_entry') {
        const existingFood = await buf.food_entries.findOne({ userId, id: entityId });
        if ((existingFood && (existingFood.updatedAtMs || 0) > updatedAtMs) ||
            (operation !== 'delete' && isTombstoned('food_entry', entityId, updatedAtMs))) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const isDel = operation === 'delete';
        if (isDel) {
          await this._recordTombstone(buf.deleted_tombstones, userId, 'food_entry', entityId, updatedAtMs);
        }
        const loggedDateKey = String(
          payload.loggedDateKey || existingFood?.loggedDateKey || toDateKeyUtc(payload.loggedAtMs || now),
        );
        affectedDates.add(loggedDateKey);
        await buf.food_entries.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            loggedDateKey,
            loggedAtMs: Number(payload.loggedAtMs) || existingFood?.loggedAtMs || now,
            mealCategory: String(payload.mealCategory || existingFood?.mealCategory || 'meal_1'),
            foodId: pick(payload, 'foodId', existingFood?.foodId ?? null),
            foodName: String(payload.foodName || existingFood?.foodName || 'Food'),
            quantity: pickNum(payload, 'quantity', existingFood?.quantity, 1),
            unit: String(payload.unit || 'serving'),
            estimatedGrams: payload.estimatedGrams ?? null,
            caloriesKcal: Number(payload.caloriesKcal) || 0,
            proteinGrams: Number(payload.proteinGrams) || 0,
            carbsGrams: Number(payload.carbsGrams) || 0,
            fatGrams: Number(payload.fatGrams) || 0,
            fiberGrams: payload.fiberGrams ?? null,
            source: String(payload.source || 'manual_custom'),
            isEstimated: Boolean(payload.isEstimated),
            notes: String(payload.notes || ''),
            confidenceLevel: pick(payload, 'confidenceLevel', existingFood?.confidenceLevel ?? null),
            uncertaintyNote: pick(payload, 'uncertaintyNote', existingFood?.uncertaintyNote ?? null),
            aiRequestKey: pick(payload, 'aiRequestKey', existingFood?.aiRequestKey ?? null),
            createdAtMs: existingFood?.createdAtMs ?? (Number(payload.createdAtMs) || updatedAtMs),
            deleted: isDel,
            updatedAtMs,
            syncedAtMs: now,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'daily_activity') {
        const dk = String(payload.dateKey || entityId);
        const prevDay = await buf.daily_activities.findOne({ userId, dateKey: dk });
        if (prevDay && (prevDay.updatedAtMs || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        affectedDates.add(dk);
        // The day keeps its workout and meal totals: a deletion clears what was entered.
        const entered = operation === 'delete' ? {} : payload;
        await buf.daily_activities.upsertOne(
          { userId, dateKey: dk },
          {
            userId,
            dateKey: dk,
            steps: entered.steps ?? null,
            activeMinutes: entered.activeMinutes ?? null,
            bodyWeightGrams: entered.bodyWeightGrams ?? null,
            notes: String(entered.notes || ''),
            deleted: false,
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }
      // Say so instead of dropping it silently: the phone keeps the record and shows it as failed.
      throw new Error(`Record type "${entityType}" is not supported by this server.`);
     } catch (err) {
       // One bad record never blocks the rest: it is reported, not acknowledged,
       // so the device keeps it and retries.
       failed.push({ queueId: rec?.queueId ?? null, entityType: rec?.entityType ?? null, entityId: rec?.entityId ?? null, error: String(err?.message || err).slice(0, 300) });
     }
    }

    // Recompute affected daily nutrition_summaries & daily_activities
    for (const col of Object.values(buf)) col.owner = null;
    const allWorkouts = (await buf.workouts.findMany({ userId })).filter((w) => !w.deleted);
    const allSets = (await buf.workout_sets.findMany({ userId })).filter((s) => !s.deleted);
    const allFoods = (await buf.food_entries.findMany({ userId })).filter((f) => !f.deleted);

    for (const dk of affectedDates) {
      const dayFoods = allFoods.filter((f) => f.loggedDateKey === dk);
      const nutSummary = {
        userId,
        dateKey: dk,
        totalCaloriesKcal: Math.round(dayFoods.reduce((s, f) => s + (Number(f.caloriesKcal) || 0), 0)),
        totalProteinGrams: round1(dayFoods.reduce((s, f) => s + (Number(f.proteinGrams) || 0), 0)),
        totalCarbsGrams: round1(dayFoods.reduce((s, f) => s + (Number(f.carbsGrams) || 0), 0)),
        totalFatGrams: round1(dayFoods.reduce((s, f) => s + (Number(f.fatGrams) || 0), 0)),
        totalFiberGrams: round1(dayFoods.reduce((s, f) => s + (Number(f.fiberGrams) || 0), 0)),
        entryCount: dayFoods.length,
        targetCaloriesKcal: user.nutritionTargets?.caloriesKcal || 2200,
        updatedAtMs: now,
      };
      await buf.nutrition_summaries.upsertOne({ userId, dateKey: dk }, nutSummary);

      const dayWorkouts = allWorkouts.filter(
        (w) => w.localDateKey === dk && w.status === 'completed',
      );
      const dayWorkoutIds = new Set(dayWorkouts.map((w) => w.id));
      const daySets = allSets.filter((s) => dayWorkoutIds.has(s.workoutId));
      const bwMap = new Map(
        dayWorkouts.map((w) => [w.id, Number(w.bodyweightGramsSnapshot) || 0]),
      );

      let weightedVol = 0;
      let bwReps = 0;
      let timedSec = 0;
      for (const s of daySets) {
        const wl = computeSetWorkloads(s, s.exerciseType, bwMap.get(s.workoutId) || 0);
        weightedVol += wl.weightedVol;
        bwReps += wl.bwReps;
        timedSec += wl.timedSec;
      }

      const prevAct = await buf.daily_activities.findOne({ userId, dateKey: dk });
      await buf.daily_activities.upsertOne(
        { userId, dateKey: dk },
        {
          ...(prevAct || {}),
          userId,
          dateKey: dk,
          workoutCount: dayWorkouts.length,
          totalWeightedVolumeGramReps: weightedVol,
          totalRepsWorkload: bwReps,
          totalTimedDurationSeconds: timedSec,
          caloriesConsumed: nutSummary.totalCaloriesKcal,
          proteinGrams: nutSummary.totalProteinGrams,
          carbsGrams: nutSummary.totalCarbsGrams,
          fatGrams: nutSummary.totalFatGrams,
          foodEntryCount: nutSummary.entryCount,
          deleted: false,
          updatedAtMs: now,
        },
      );
    }

    // Recompute aggregate user.stats accurately (including totalPrs & lastWorkoutName for O(1) admin lists)
    const completedWorkouts = allWorkouts.filter((w) => w.status === 'completed');
    const completedIds = new Set(completedWorkouts.map((w) => w.id));
    const bwByWorkout = new Map(
      completedWorkouts.map((w) => [w.id, Number(w.bodyweightGramsSnapshot) || 0]),
    );
    const setsByWorkoutForStats = new Map();
    let totalWeightedVol = 0;
    let totalBwReps = 0;
    let totalTimedSec = 0;
    for (const s of allSets) {
      if (!completedIds.has(s.workoutId)) continue;
      if (s.isCompleted) {
        if (!setsByWorkoutForStats.has(s.workoutId)) {
          setsByWorkoutForStats.set(s.workoutId, []);
        }
        setsByWorkoutForStats.get(s.workoutId).push(s);
      }
      const wl = computeSetWorkloads(s, s.exerciseType, bwByWorkout.get(s.workoutId) || 0);
      totalWeightedVol += wl.weightedVol;
      totalBwReps += wl.bwReps;
      totalTimedSec += wl.timedSec;
    }
    const { prEvents: syncPrEvents } = buildChronologicalUserPrsAndMilestones({
      workouts: completedWorkouts,
      setsByWorkout: setsByWorkoutForStats,
      user,
    });
    const latestCompletedWorkout =
      [...completedWorkouts].sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0))[0] || null;
    const latestWorkoutMs = latestCompletedWorkout ? Number(latestCompletedWorkout.startedAtMs) || 0 : 0;
    const latestFoodMs = allFoods.reduce(
      (m, f) => Math.max(m, Number(f.loggedAtMs) || 0),
      0,
    );

    user.stats = {
      totalWorkouts: completedWorkouts.length,
      totalPrs: syncPrEvents.length,
      totalFoodEntries: allFoods.length,
      totalWeightedVolumeGramReps: totalWeightedVol,
      totalRepsWorkload: totalBwReps,
      totalTimedDurationSeconds: totalTimedSec,
      lastWorkoutName: latestCompletedWorkout ? latestCompletedWorkout.name || null : null,
      lastWorkoutAtMs: latestWorkoutMs || null,
      lastSyncAtMs: now,
      lastActivityAtMs: Math.max(user.lastLoginAtMs || 0, latestWorkoutMs, latestFoodMs, now),
    };
    user.updatedAtMs = now;
    // Write only the fields sync owns. Rewriting the whole document could restore
    // an old passwordHash/sessionVersion if a password reset happened concurrently.
    const saveUser = this.c.users.patchOne(
      { userId },
      {
        displayName: user.displayName,
        displayNameEdited: user.displayNameEdited,
        fitnessProfile: user.fitnessProfile || {},
        nutritionTargets: user.nutritionTargets || {},
        settings: user.settings || {},
        syncClock: user.syncClock || {},
        stats: user.stats,
        updatedAtMs: now,
      },
    );

    // Everything must be stored before the batch is logged or acknowledged. A lost
    // connection throws here, so the device keeps its queue and safely retries.
    const [, ...writeErrors] = await Promise.all([saveUser, ...Object.values(buf).map((col) => col.flush())]);
    await Promise.all(Object.keys(DELETABLE_COLLECTIONS).map((name) =>
      this._removeDeleted(name, [...buf[name].rows.values()].filter((d) => d.deleted))));
    const notStored = new Map(writeErrors.flat());
    if (notStored.size > 0) {
      ackedIds = ackedIds.filter((id) => !notStored.has(id));
      for (const rec of records) {
        const id = rec?.queueId || `${rec?.entityType}:${rec?.entityId}`;
        if (!notStored.has(id)) continue;
        failed.push({ queueId: rec.queueId ?? null, entityType: rec.entityType ?? null, entityId: rec.entityId ?? null, error: notStored.get(id) });
      }
    }

    if (failed.length > 0 && process.env.NODE_ENV !== 'test') {
      // The app only says that something waits; without this nobody could see why.
      const reasons = new Set(failed.map((f) => `${f.entityType}: ${f.error}`));
      console.warn(`[sync] ${failed.length} of ${records.length} records refused. ${[...reasons].slice(0, 5).join(' | ')}`);
    }

    // Deleting a progress photo removes the image too, once its deletion is stored.
    const acked = new Set(ackedIds);
    for (const rec of records) {
      if (rec?.entityType !== 'progress_photo' || rec.operation !== 'delete') continue;
      if (!acked.has(rec.queueId || `${rec.entityType}:${rec.entityId}`)) continue;
      if (buf.user_records.rows.get(`progress_photo::${rec.entityId}`)?.deleted !== false) {
        await this.c.progress_photo_files.findOneAndDelete({ userId, id: String(rec.entityId) });
      }
    }

    await this.c.sync_logs.upsertOne(
      { userId, syncBatchId },
      {
        userId,
        syncBatchId,
        processedCount: ackedIds.length,
        ackedIds,
        timezone,
        triggerSource,
        syncedAtMs: now,
      },
    );
    this._invalidateAdminCache();

    return {
      deduplicated: false,
      syncBatchId,
      processedCount: ackedIds.length,
      ackedIds,
      failed,
      syncedAtMs: now,
      userStats: user.stats,
    };
  }

  async getAdminPreferences(adminEmail = 'admin') {
    const key = String(adminEmail || 'admin').trim().toLowerCase();
    const doc = await this.c.admin_preferences.findOne({ adminEmail: key });
    return sanitizeAdminPreferences(doc || {}, key);
  }

  async saveAdminPreferences(adminEmail = 'admin', prefs = {}) {
    const key = String(adminEmail || 'admin').trim().toLowerCase();
    const clean = sanitizeAdminPreferences(prefs, key);
    await this.c.admin_preferences.upsertOne({ adminEmail: key }, clean);
    return clean;
  }

  async _loadOverviewRawSnapshot() {
    return this._withAdminCache('raw:overview', async () => {
      const [
        users,
        totalSyncBatches,
        latestSyncLogs,
        allActivitiesRaw,
        allCompletedWorkouts,
        allFoodsSummary,
        allWorkoutSets,
      ] = await Promise.all([
        this.c.users.findMany(
          {},
          {
            projection: {
              userId: 1,
              displayName: 1,
              registeredAtMs: 1,
              lastLoginAtMs: 1,
              stats: 1,
            },
          },
        ),
        this.c.sync_logs.count({}),
        this.c.sync_logs.findMany(
          {},
          {
            sort: { syncedAtMs: -1 },
            limit: 60,
            projection: { userId: 1, processedCount: 1, triggerSource: 1, syncedAtMs: 1 },
          },
        ),
        this.c.daily_activities.findMany(
          { deleted: { $ne: true } },
          {
            projection: {
              dateKey: 1,
              workoutCount: 1,
              foodEntryCount: 1,
              totalWeightedVolumeGramReps: 1,
              totalTimedDurationSeconds: 1,
              caloriesConsumed: 1,
              deleted: 1,
            },
          },
        ),
        this.c.workouts.findMany(
          { deleted: { $ne: true }, status: 'completed' },
          {
            projection: {
              id: 1,
              userId: 1,
              name: 1,
              startedAtMs: 1,
              localDateKey: 1,
              durationSeconds: 1,
              bodyweightGramsSnapshot: 1,
              status: 1,
              deleted: 1,
            },
          },
        ),
        this.c.food_entries.findMany(
          { deleted: { $ne: true } },
          {
            sort: { loggedAtMs: -1 },
            projection: { userId: 1, foodName: 1, caloriesKcal: 1, mealCategory: 1, loggedAtMs: 1, deleted: 1 },
          },
        ),
        this.c.workout_sets.findMany(
          { deleted: { $ne: true }, isCompleted: true },
          {
            projection: {
              id: 1,
              workoutId: 1,
              userId: 1,
              exerciseId: 1,
              exerciseName: 1,
              exerciseType: 1,
              primaryMuscleSlug: 1,
              reps: 1,
              weightGrams: 1,
              effectiveLoadGrams: 1,
              durationSeconds: 1,
              isCompleted: 1,
              deleted: 1,
            },
          },
        ),
      ]);
      return {
        users,
        totalSyncBatches,
        latestSyncLogs,
        allActivitiesRaw,
        allCompletedWorkouts,
        allFoodsSummary,
        allWorkoutSets,
      };
    });
  }

  async getAdminOverview({ fromMs = null, toMs = null } = {}) {
    const from = fromMs != null && fromMs !== '' ? Number(fromMs) : null;
    const to = toMs != null && toMs !== '' ? Number(toMs) : null;
    const cacheKey = `overview:${Number.isFinite(from) ? from : ''}:${Number.isFinite(to) ? to : ''}`;
    return this._withAdminCache(cacheKey, async () => {
      const inRange = (ms) => {
        if (from != null && Number.isFinite(from) && ms < from) return false;
        if (to != null && Number.isFinite(to) && ms > to) return false;
        return true;
      };

      const {
        users,
        totalSyncBatches,
        latestSyncLogs,
        allActivitiesRaw,
        allCompletedWorkouts,
        allFoodsSummary,
        allWorkoutSets,
      } = await this._loadOverviewRawSnapshot();

      const latestGlobalSyncList = latestSyncLogs.length > 0 ? [latestSyncLogs[0]] : [];
      const recentSyncLogs = latestSyncLogs
        .filter((s) => inRange(s.syncedAtMs || 0))
        .slice(0, 18);
      const foodsInRange = allFoodsSummary.filter((f) => !f.deleted && inRange(f.loggedAtMs || 0));
      const totalFoodEntriesCount = foodsInRange.length;
      const recentFoods = foodsInRange.slice(0, 18);

      const allActivities = allActivitiesRaw.filter((a) => !a.deleted);
      const workouts = allCompletedWorkouts.filter(
        (w) => !w.deleted && w.status === 'completed' && inRange(w.startedAtMs || 0),
      );
      const activities = allActivities.filter((a) => {
        if (from == null && to == null) return true;
        const ms = Date.parse(`${a.dateKey}T12:00:00Z`);
        return Number.isFinite(ms) ? inRange(ms) : true;
      });

    const now = Date.now();
    const dayMs = 86400 * 1000;
    const sevenDaysAgo = now - 7 * dayMs;
    const oneDayAgo = now - dayMs;

    let activeUsers = 0;
    let syncedLast24h = 0;
    let totalWeightedVolumeGramReps = 0;
    let totalRepsWorkload = 0;
    let totalTimedDurationSeconds = 0;

    for (const u of users) {
      const stats = u.stats || {};
      if ((stats.lastActivityAtMs || u.lastLoginAtMs || 0) >= sevenDaysAgo) {
        activeUsers++;
      }
      if ((stats.lastSyncAtMs || 0) >= oneDayAgo) {
        syncedLast24h++;
      }
      if (from == null && to == null) {
        totalWeightedVolumeGramReps += Number(stats.totalWeightedVolumeGramReps) || 0;
        totalRepsWorkload += Number(stats.totalRepsWorkload) || 0;
        totalTimedDurationSeconds += Number(stats.totalTimedDurationSeconds) || 0;
      }
    }

    // Daily activity & user growth window (defaults to 14d when unfiltered, up to 90d when filtered)
    const spanDays =
      from != null && Number.isFinite(from)
        ? Math.max(7, Math.min(90, Math.ceil(((to || now) - from) / dayMs) + 1))
        : 14;
    const windowEndMs = to != null && Number.isFinite(to) ? to : now;
    const growthMap = new Map();
    const dailyStatsMap = new Map();
    for (let i = spanDays - 1; i >= 0; i--) {
      const dk = toDateKeyUtc(windowEndMs - i * dayMs);
      growthMap.set(dk, { dateKey: dk, newUsers: 0, cumulativeUsers: 0 });
      dailyStatsMap.set(dk, {
        dateKey: dk,
        workouts: 0,
        foodEntries: 0,
        volumeKg: 0,
        timedSeconds: 0,
        caloriesConsumed: 0,
      });
    }

    for (const u of users) {
      const regDk = toDateKeyUtc(u.registeredAtMs || now);
      if (growthMap.has(regDk)) {
        growthMap.get(regDk).newUsers++;
      }
    }
    const baselineBeforeWindow = users.filter(
      (u) => (u.registeredAtMs || now) < windowEndMs - (spanDays - 1) * dayMs,
    ).length;
    let runningUsers = baselineBeforeWindow;
    for (const entry of growthMap.values()) {
      runningUsers += entry.newUsers;
      entry.cumulativeUsers = runningUsers;
    }

    for (const act of activities) {
      const bucket = dailyStatsMap.get(act.dateKey);
      if (!bucket) continue;
      bucket.workouts += Number(act.workoutCount) || 0;
      bucket.foodEntries += Number(act.foodEntryCount) || 0;
      bucket.volumeKg += Math.round((Number(act.totalWeightedVolumeGramReps) || 0) / 1000);
      bucket.timedSeconds += Number(act.totalTimedDurationSeconds) || 0;
      bucket.caloriesConsumed += Number(act.caloriesConsumed) || 0;
    }

    const userById = new Map(users.map((u) => [u.userId, u]));
    const recentWorkoutsForFeed = [...workouts]
      .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0))
      .slice(0, 18);
    const recentActivity = [
      ...recentWorkoutsForFeed.map((w) => ({
        type: 'workout',
        userId: w.userId,
        userName: userById.get(w.userId)?.displayName || 'User',
        title: w.name,
        timestampMs: w.startedAtMs,
        meta: `${Math.round((w.durationSeconds || 0) / 60)} min`,
      })),
      ...recentFoods.map((f) => ({
        type: 'food',
        userId: f.userId,
        userName: userById.get(f.userId)?.displayName || 'User',
        title: f.foodName,
        timestampMs: f.loggedAtMs,
        meta: `${Math.round(f.caloriesKcal || 0)} kcal (${mealLabel(f.mealCategory)})`,
      })),
      ...recentSyncLogs
        .filter((s) => inRange(s.syncedAtMs || 0))
        .map((s) => ({
          type: 'sync',
          userId: s.userId,
          userName: userById.get(s.userId)?.displayName || 'User',
          title: `Synced ${s.processedCount} record(s)`,
          timestampMs: s.syncedAtMs,
          meta: s.triggerSource || 'sync',
        })),
    ]
      .sort((a, b) => (b.timestampMs || 0) - (a.timestampMs || 0))
      .slice(0, 18);

    // Platform Monthly, Yearly rollups + PR/Achievement scan from projected workout_sets
    const platformMonthlyMap = new Map();
    const platformYearlyMap = new Map();
    const setsByWorkoutOverview = new Map();
    for (const s of allWorkoutSets) {
      if (s.deleted || !s.isCompleted) continue;
      if (!setsByWorkoutOverview.has(s.workoutId)) setsByWorkoutOverview.set(s.workoutId, []);
      setsByWorkoutOverview.get(s.workoutId).push(s);
    }
    const muscleGroupTotalsMap = new Map();
    const exerciseFreqMap = new Map();

    // Compute real chronological PRs and milestones per user across all completed workouts, then scope to selected range
    const workoutsByUser = new Map();
    for (const w of allCompletedWorkouts) {
      if (!workoutsByUser.has(w.userId)) workoutsByUser.set(w.userId, []);
      workoutsByUser.get(w.userId).push(w);
    }
    let totalPrsCount = 0;
    const allAchievements = [];
    for (const [uid, uWorkouts] of workoutsByUser.entries()) {
      const { prEvents, milestones } = buildChronologicalUserPrsAndMilestones({
        workouts: uWorkouts,
        setsByWorkout: setsByWorkoutOverview,
        user: userById.get(uid) || null,
      });
      for (const pr of prEvents) {
        if (inRange(pr.startedAtMs || 0)) {
          totalPrsCount++;
          allAchievements.push(pr);
        }
      }
      for (const ms of milestones) {
        if (inRange(ms.timestampMs || 0)) {
          allAchievements.push(ms);
        }
      }
    }
    const recentAchievements = allAchievements
      .sort((a, b) => (b.timestampMs || 0) - (a.timestampMs || 0))
      .slice(0, 20);

    for (const w of workouts) {
      const dk = w.localDateKey || toDateKeyUtc(w.startedAtMs || now);
      const mk = dk.slice(0, 7);
      const yk = dk.slice(0, 4);
      const wSets = setsByWorkoutOverview.get(w.id) || [];
      let wVolKg = 0;
      let wWeightedGramReps = 0;
      let wReps = 0;
      let wSetsCnt = 0;
      let wTimedSec = 0;
      for (const s of wSets) {
        const wl = computeSetWorkloads(s, s.exerciseType, w.bodyweightGramsSnapshot || 0);
        const sVolKg = wl.weightedVol / 1000;
        wVolKg += sVolKg;
        wWeightedGramReps += wl.weightedVol;
        wReps += Number(s.reps) || 0;
        wSetsCnt += 1;
        wTimedSec += wl.timedSec;
        const pSlug = s.primaryMuscleSlug || 'other';
        muscleGroupTotalsMap.set(pSlug, (muscleGroupTotalsMap.get(pSlug) || 0) + Math.round(sVolKg));
        const exName = String(s.exerciseName || s.exerciseId || 'Workout Exercise').trim();
        const prevEx = exerciseFreqMap.get(exName) || {
          exerciseName: exName,
          primaryMuscleSlug: pSlug,
          completedSets: 0,
          totalVolumeKg: 0,
          maxWeightKg: 0,
        };
        prevEx.completedSets += 1;
        prevEx.totalVolumeKg += Math.round(sVolKg);
        prevEx.maxWeightKg = Math.max(prevEx.maxWeightKg, round1((Number(s.effectiveLoadGrams || s.weightGrams) || 0) / 1000));
        exerciseFreqMap.set(exName, prevEx);
      }
      if (from != null || to != null) {
        totalWeightedVolumeGramReps += wWeightedGramReps;
        totalRepsWorkload += wReps;
        totalTimedDurationSeconds += wTimedSec;
      }
      const mb = platformMonthlyMap.get(mk) || {
        monthKey: mk,
        label: mk,
        workouts: 0,
        volumeKg: 0,
        totalSets: 0,
        totalReps: 0,
        timedSeconds: 0,
        activeDays: new Set(),
        activeUsers: new Set(),
      };
      mb.workouts += 1;
      mb.volumeKg += Math.round(wVolKg);
      mb.totalSets += wSetsCnt;
      mb.totalReps += wReps;
      mb.timedSeconds += wTimedSec;
      mb.activeDays.add(dk);
      mb.activeUsers.add(w.userId);
      platformMonthlyMap.set(mk, mb);

      const yb = platformYearlyMap.get(yk) || {
        yearKey: yk,
        label: yk,
        workouts: 0,
        volumeKg: 0,
        totalSets: 0,
        totalReps: 0,
        timedSeconds: 0,
        activeDays: new Set(),
        activeUsers: new Set(),
      };
      yb.workouts += 1;
      yb.volumeKg += Math.round(wVolKg);
      yb.totalSets += wSetsCnt;
      yb.totalReps += wReps;
      yb.timedSeconds += wTimedSec;
      yb.activeDays.add(dk);
      yb.activeUsers.add(w.userId);
      platformYearlyMap.set(yk, yb);
    }

    const monthlyReports = Array.from(platformMonthlyMap.values())
      .map((m) => ({
        monthKey: m.monthKey,
        label: m.label,
        workouts: m.workouts,
        volumeKg: m.volumeKg,
        totalSets: m.totalSets,
        totalReps: m.totalReps,
        timedSeconds: m.timedSeconds,
        activeDays: m.activeDays.size,
        activeUsers: m.activeUsers.size,
      }))
      .sort((a, b) => a.monthKey.localeCompare(b.monthKey));

    const yearlyReports = Array.from(platformYearlyMap.values())
      .map((y) => ({
        yearKey: y.yearKey,
        label: y.label,
        workouts: y.workouts,
        volumeKg: y.volumeKg,
        totalSets: y.totalSets,
        totalReps: y.totalReps,
        timedSeconds: y.timedSeconds,
        activeDays: y.activeDays.size,
        activeUsers: y.activeUsers.size,
      }))
      .sort((a, b) => a.yearKey.localeCompare(b.yearKey));

    return {
      kpis: {
        totalUsers: users.length,
        activeUsers7d: activeUsers,
        inactiveUsers: Math.max(0, users.length - activeUsers),
        totalWorkouts: workouts.length,
        totalPrs: totalPrsCount,
        totalFoodEntries: totalFoodEntriesCount,
        totalVolumeKg: Math.round(totalWeightedVolumeGramReps / 1000),
        totalRepsWorkload,
        totalTimedDurationSeconds,
      },
      syncStatus: {
        totalSyncBatches,
        usersSynced24h: syncedLast24h,
        usersNeverSynced: users.filter((u) => !u.stats?.lastSyncAtMs).length,
        lastGlobalSyncAtMs: latestGlobalSyncList[0]?.syncedAtMs || null,
      },
      userGrowth: Array.from(growthMap.values()),
      dailyActivityStats: Array.from(dailyStatsMap.values()),
      monthlyReports,
      yearlyReports,
      muscleGroupVolume: Array.from(muscleGroupTotalsMap.entries())
        .map(([muscleSlug, volumeKg]) => ({ muscleSlug, volumeKg }))
        .sort((a, b) => b.volumeKg - a.volumeKg),
      topExercises: Array.from(exerciseFreqMap.values())
        .sort((a, b) => b.totalVolumeKg - a.totalVolumeKg)
        .slice(0, 12),
      recentActivity,
      recentAchievements,
    };
    });
  }

  async listAdminUsers({
    q = '',
    status = 'all',
    sortBy = 'registered',
    sortDir = 'desc',
    fromMs = null,
    toMs = null,
    page = 1,
    limit = 20,
  } = {}) {
    const query = String(q || '').trim().toLowerCase();
    const { page: p, limit: l, skip } = clampPageLimit(page, limit);
    const cacheKey = `users:${query}:${status}:${sortBy}:${sortDir}:${fromMs ?? ''}:${toMs ?? ''}:${p}:${l}`;
    return this._withAdminCache(cacheKey, async () => {
      let list = await this.c.users.findMany(
        {},
        { projection: { passwordHash: 0, fitnessProfile: 0, settings: 0, nutritionTargets: 0 } },
      );

      const from = fromMs != null && fromMs !== '' ? Number(fromMs) : null;
      const to = toMs != null && toMs !== '' ? Number(toMs) : null;
      const now = Date.now();
      const sevenDaysAgo = now - 7 * 86400 * 1000;

      if (status && status !== 'all') {
        if (status === 'recently_active') {
          list = list.filter((u) => (u.stats?.lastActivityAtMs || u.lastLoginAtMs || 0) >= sevenDaysAgo);
        } else if (status === 'inactive') {
          list = list.filter((u) => (u.stats?.lastActivityAtMs || u.lastLoginAtMs || 0) < sevenDaysAgo);
        } else {
          list = list.filter((u) => (u.accountStatus || 'active') === status);
        }
      }
      if (from != null && Number.isFinite(from)) {
        list = list.filter((u) => (u.stats?.lastActivityAtMs || u.lastLoginAtMs || u.registeredAtMs || 0) >= from);
      }
      if (to != null && Number.isFinite(to)) {
        list = list.filter((u) => (u.registeredAtMs || 0) <= to);
      }
      if (query) {
        list = list.filter(
          (u) =>
            String(u.displayName || '').toLowerCase().includes(query) ||
            String(u.email || '').toLowerCase().includes(query) ||
            String(u.userId || '').toLowerCase().includes(query),
        );
      }

      // Fast path: rely on precomputed user.stats.totalPrs & lastWorkoutName.
      // Only query workouts/workout_sets for legacy users missing those precomputed fields, then persist backfill.
      const usersNeedingBackfill = list.filter(
        (u) =>
          typeof u.stats?.totalPrs !== 'number' ||
          ((u.stats?.totalWorkouts || 0) > 0 && !u.stats?.lastWorkoutName),
      );
      const workoutsByUser = new Map();
      const setsByWorkout = new Map();
      if (usersNeedingBackfill.length > 0) {
        const missingIds = usersNeedingBackfill.map((u) => u.userId);
        const [legacyWorkouts, legacySets] = await Promise.all([
          this.c.workouts.findMany(
            { userId: { $in: missingIds }, deleted: { $ne: true }, status: 'completed' },
            { projection: { id: 1, userId: 1, name: 1, startedAtMs: 1, localDateKey: 1, bodyweightGramsSnapshot: 1, status: 1, deleted: 1 } },
          ),
          this.c.workout_sets.findMany(
            { userId: { $in: missingIds }, deleted: { $ne: true }, isCompleted: true },
            { projection: { id: 1, workoutId: 1, userId: 1, exerciseId: 1, exerciseName: 1, exerciseType: 1, primaryMuscleSlug: 1, reps: 1, weightGrams: 1, effectiveLoadGrams: 1, durationSeconds: 1, isCompleted: 1, deleted: 1 } },
          ),
        ]);
        for (const s of legacySets) {
          if (s.deleted || !s.isCompleted) continue;
          if (!setsByWorkout.has(s.workoutId)) setsByWorkout.set(s.workoutId, []);
          setsByWorkout.get(s.workoutId).push(s);
        }
        for (const w of legacyWorkouts) {
          if (w.deleted || w.status !== 'completed') continue;
          if (!workoutsByUser.has(w.userId)) workoutsByUser.set(w.userId, []);
          workoutsByUser.get(w.userId).push(w);
        }
      }

      const enriched = await Promise.all(
        list.map(async (u) => {
          let totalPrs = u.stats?.totalPrs;
          let lastWorkoutName = u.stats?.lastWorkoutName || null;
          if (
            typeof totalPrs !== 'number' ||
            ((u.stats?.totalWorkouts || 0) > 0 && !lastWorkoutName)
          ) {
            const uWorkouts = workoutsByUser.get(u.userId) || [];
            const { prEvents } = buildChronologicalUserPrsAndMilestones({
              workouts: uWorkouts,
              setsByWorkout,
              user: u,
            });
            const latestWorkout = [...uWorkouts].sort(
              (a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0),
            )[0];
            totalPrs = prEvents.length;
            lastWorkoutName = latestWorkout?.name || null;
            if (typeof this.c.users.patchOne === 'function') {
              await this.c.users
                .patchOne(
                  { userId: u.userId },
                  {
                    'stats.totalPrs': totalPrs,
                    'stats.lastWorkoutName': lastWorkoutName,
                    'stats.lastWorkoutAtMs': latestWorkout?.startedAtMs || null,
                  },
                )
                .catch(() => {});
            }
          }

          const recentActivity = lastWorkoutName
            ? `Completed ${lastWorkoutName}`
            : (u.stats?.lastSyncAtMs ? 'Synced telemetry' : (u.lastLoginAtMs ? 'Signed in' : 'Registered'));

          return {
            userId: u.userId,
            displayName: u.displayName,
            email: u.email,
            photoUrl: u.photoUrl || null,
            accountStatus: u.accountStatus || 'active',
            isRecentlyActive: (u.stats?.lastActivityAtMs || u.lastLoginAtMs || 0) >= sevenDaysAgo,
            registeredAtMs: u.registeredAtMs,
            lastLoginAtMs: u.lastLoginAtMs,
            lastSyncAtMs: u.stats?.lastSyncAtMs || null,
            lastActivityAtMs: u.stats?.lastActivityAtMs || null,
            totalWorkouts: u.stats?.totalWorkouts || 0,
            totalPrs: Number(totalPrs) || 0,
            totalFoodEntries: u.stats?.totalFoodEntries || 0,
            totalVolumeKg: Math.round((u.stats?.totalWeightedVolumeGramReps || 0) / 1000),
            totalRepsWorkload: u.stats?.totalRepsWorkload || 0,
            totalTimedDurationSeconds: u.stats?.totalTimedDurationSeconds || 0,
            recentActivity,
          };
        }),
      );

    const dir = String(sortDir || 'desc').toLowerCase() === 'asc' ? 1 : -1;
    enriched.sort((a, b) => {
      switch (String(sortBy || 'registered')) {
        case 'name':
          return dir * String(a.displayName || '').localeCompare(String(b.displayName || ''));
        case 'lastActive':
          return dir * ((a.lastActivityAtMs || a.lastLoginAtMs || 0) - (b.lastActivityAtMs || b.lastLoginAtMs || 0));
        case 'workouts':
          return dir * ((a.totalWorkouts || 0) - (b.totalWorkouts || 0));
        case 'volume':
          return dir * ((a.totalVolumeKg || 0) - (b.totalVolumeKg || 0));
        case 'prs':
          return dir * ((a.totalPrs || 0) - (b.totalPrs || 0));
        case 'registered':
        default:
          return dir * ((a.registeredAtMs || 0) - (b.registeredAtMs || 0));
      }
    });

    const total = enriched.length;
    const sliced = enriched.slice(skip, skip + l);

    return {
      users: sliced,
      pagination: {
        page: p,
        limit: l,
        total,
        totalPages: Math.max(1, Math.ceil(total / l)),
      },
    };
    });
  }

  /**
   * Everything that belongs to one user, or with [sinceMs] (the `cursorMs` of an
   * earlier pull) only what changed after it. Deletions come as tombstones.
   */
  async pullUserSnapshot(userId, { sinceMs = 0 } = {}) {
    const cursorMs = Date.now() - PULL_OVERLAP_MS;
    const cutoff = Number(sinceMs) || 0;
    const live = async (name, options) =>
      (await this.c[name].findMany({ userId }, options)).filter((d) => !d.deleted && changedAt(d) >= cutoff);
    const [user, workouts, exercises, bodyMeasurements, foodEntries, records, tombstones] = await Promise.all([
      this.getUserById(userId),
      live('workouts'),
      live('exercises'),
      live('body_measurements'),
      live('food_entries'),
      live('user_records'),
      live('deleted_tombstones', WITHOUT_SNAPSHOT),
    ]);
    if (!user) return null;
    const newestFirst = (key) => (a, b) => (b[key] || 0) - (a[key] || 0);

    return {
      syncedAtMs: Date.now(),
      cursorMs,
      syncClock: user.syncClock || {},
      profile: {
        displayName: user.displayName,
        ...(user.fitnessProfile || {}),
      },
      nutritionTargets: user.nutritionTargets || {},
      settings: user.settings || {},
      workouts: workouts.sort(newestFirst('startedAtMs')),
      exercises,
      bodyMeasurements: bodyMeasurements.sort(newestFirst('measuredAtMs')),
      foodEntries: foodEntries.sort(newestFirst('loggedAtMs')),
      records: records.map(({ entityType, entityId, payload, updatedAtMs }) => ({ entityType, entityId, payload, updatedAtMs })),
      tombstones,
    };
  }

  /**
   * What is really stored for a user, read back from the database: the phone compares
   * it with its own records before it reports "Synced".
   */
  async getUserInventory(userId) {
    const sources = [
      ['workouts', 'workout'],
      ['exercises', 'exercise'],
      ['body_measurements', 'body_measurement'],
      ['food_entries', 'food_entry'],
    ];
    const [user, records, photos, ...lists] = await Promise.all([
      this.getUserById(userId),
      this.c.user_records.findMany({ userId }),
      this.c.progress_photo_files.findMany({ userId }, { projection: { id: 1 } }),
      ...sources.map(([name]) => this.c[name].findMany({ userId }, { projection: { id: 1, updatedAtMs: 1, deleted: 1 } })),
    ]);
    if (!user) return null;
    const items = {};
    lists.forEach((docs, i) => {
      for (const d of docs) if (!d.deleted) items[`${sources[i][1]}::${d.id}`] = d.updatedAtMs || 0;
    });
    for (const d of records) if (!d.deleted) items[d.id] = d.updatedAtMs || 0;
    return { items, photoFiles: photos.map((p) => p.id), syncClock: user.syncClock || {} };
  }

  async savePhotoFile(userId, id, data, contentType) {
    const sha256 = crypto.createHash('sha256').update(data).digest('hex');
    await this.c.progress_photo_files.upsertOne(
      { userId, id },
      { userId, id, contentType, data, sizeBytes: data.length, sha256, updatedAtMs: Date.now() },
    );
    const stored = await this.c.progress_photo_files.findOne({ userId, id });
    if (stored?.sha256 !== sha256) throw new Error('The photo was not stored.');
    return { sha256, sizeBytes: data.length };
  }

  async getPhotoFile(userId, id) {
    const doc = await this.c.progress_photo_files.findOne({ userId, id });
    if (!doc) return null;
    // The MongoDB driver returns binary data in its own wrapper.
    const bytes = doc.data?._bsontype === 'Binary' ? doc.data.buffer : doc.data;
    return { contentType: doc.contentType || 'image/jpeg', data: Buffer.from(bytes) };
  }

  async _loadUserRawSnapshot(userId) {
    return this._withAdminCache(`raw:user:${userId}`, async () => {
      const [
        user,
        rawWorkouts,
        customExList,
        tombstoneRows,
        rawSets,
        rawMeasurements,
        rawFoods,
        rawNutritionSummaries,
        rawActivities,
        syncLogs,
      ] = await Promise.all([
        this.getUserById(userId),
        this.c.workouts.findMany({ userId, deleted: { $ne: true } }),
        this.c.exercises.findMany({ userId }),
        this.c.deleted_tombstones.findMany({ userId }, WITHOUT_SNAPSHOT),
        this.c.workout_sets.findMany({ userId, deleted: { $ne: true } }),
        this.c.body_measurements.findMany({ userId, deleted: { $ne: true } }),
        this.c.food_entries.findMany({ userId, deleted: { $ne: true } }),
        this.c.nutrition_summaries.findMany({ userId }),
        this.c.daily_activities.findMany({ userId, deleted: { $ne: true } }),
        this.c.sync_logs.findMany({ userId }, { sort: { syncedAtMs: -1 }, limit: 10 }),
      ]);
      if (!user) return null;
      return {
        user,
        rawWorkouts,
        customExList,
        tombstoneRows,
        rawSets,
        rawMeasurements,
        rawFoods,
        rawNutritionSummaries,
        rawActivities,
        syncLogs,
      };
    });
  }

  async getAdminUserDetail(
    userId,
    {
      fromMs = null,
      toMs = null,
      workoutsPage = 1,
      nutritionPage = 1,
      limit = 15,
      weekStartDay = 1,
    } = {},
  ) {
    const cacheKey = `detail:${userId}:${fromMs ?? ''}:${toMs ?? ''}:${workoutsPage}:${nutritionPage}:${limit}:${weekStartDay}`;
    return this._withAdminCache(cacheKey, async () => {
      const from = fromMs != null && fromMs !== '' ? Number(fromMs) : null;
      const to = toMs != null && toMs !== '' ? Number(toMs) : null;

      const inRange = (ms) => {
        if (from != null && Number.isFinite(from) && ms < from) return false;
        if (to != null && Number.isFinite(to) && ms > to) return false;
        return true;
      };

      const rawSnapshot = await this._loadUserRawSnapshot(userId);
      if (!rawSnapshot) return null;
      const {
        user,
        rawWorkouts,
        customExList,
        tombstoneRows,
        rawSets,
        rawMeasurements,
        rawFoods,
        rawNutritionSummaries,
        rawActivities,
        syncLogs,
      } = rawSnapshot;

      const allWorkouts = rawWorkouts
        .filter((w) => !w.deleted && w.status === 'completed' && inRange(w.startedAtMs))
        .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0));

      const customExById = new Map(customExList.map((e) => [e.id, e]));
      const deletedSetTombstones = new Set(
        tombstoneRows
          .filter((t) => t.entityType === 'workout_set')
          .map((t) => t.entityId),
      );

      const allSets = rawSets.filter((s) => !s.deleted);
    const setsByWorkout = new Map();
    for (const s of allSets) {
      if (!setsByWorkout.has(s.workoutId)) setsByWorkout.set(s.workoutId, []);
      setsByWorkout.get(s.workoutId).push(s);
    }

    // Backfill sets from embedded workout.exercises when workout_sets collection has none or partial entries.
    for (const w of allWorkouts) {
      if (!Array.isArray(w.exercises) || w.exercises.length === 0) continue;
      const existing = setsByWorkout.get(w.id) || [];
      const seenSetIds = new Set(existing.map((s) => s.id));
      for (const ex of w.exercises) {
        if (!Array.isArray(ex.sets)) continue;
        for (const es of ex.sets) {
          if (!es?.id || seenSetIds.has(es.id) || deletedSetTombstones.has(es.id)) continue;
          seenSetIds.add(es.id);
          existing.push({
            ...es,
            workoutId: w.id,
            workoutExerciseId: ex.id || es.workoutExerciseId || '',
            exerciseId: ex.exerciseId || '',
            exerciseName: ex.exerciseName || customExById.get(ex.exerciseId)?.name || '',
            exerciseType: ex.exerciseType || customExById.get(ex.exerciseId)?.exerciseType || 'weighted_reps',
            primaryMuscleSlug: ex.primaryMuscleSlug || '',
            primaryMuscleId: ex.primaryMuscleId || '',
            secondaryMuscleSlugs: ex.secondaryMuscleSlugs || [],
            secondaryMuscleIds: ex.secondaryMuscleIds || [],
          });
        }
      }
      if (existing.length > 0) {
        setsByWorkout.set(w.id, existing);
      }
    }

    // Determine current calendar week boundary (Monday or Sunday start, matching mobile app).
    const nowDt = new Date();
    const { weekStartMs, weekKey: weekStartDateKey } = startOfWeekKeyUtc(nowDt.getTime(), weekStartDay);

    const volumeTrend = [];
    const exerciseProgressMap = new Map();
    const anatomyWorkloadsMap = new Map();
    const weeklyWorkloadsMap = new Map();
    const muscleSessionMap = new Map();
    const muscleExerciseMap = new Map();
    const muscleWorkoutMap = new Map();
    const subSessionMap = new Map();
    const subExerciseMap = new Map();
    const subWorkoutMap = new Map();
    const weeklyBucketsMap = new Map();
    const monthlyBucketsMap = new Map();
    const yearlyBucketsMap = new Map();
    const consistencyMap = new Map();
    const strengthSeriesMap = new Map();
    const prRecordBestMap = new Map();
    const prTimeline = [];
    let totalRangeWeightedVol = 0;
    let totalRangeReps = 0;
    let totalRangeTimedSec = 0;
    let totalRangeSets = 0;
    let totalRangeAllReps = 0;
    let currentWeekWorkouts = 0;
    let currentWeekVolumeKg = 0;

    // Traverse oldest -> newest internally to compute accurate PR breakthroughs, then build trends cleanly.
    const workoutsChronological = [...allWorkouts].sort(
      (a, b) => (a.startedAtMs || 0) - (b.startedAtMs || 0),
    );

    for (const w of workoutsChronological) {
      const wSets = setsByWorkout.get(w.id) || [];
      let wWeightedVol = 0;
      let wBwReps = 0;
      let wTimedSec = 0;
      let wCompletedSets = 0;
      const seenExercisesThisWorkout = new Set();

      const metaByExInstance = new Map();
      if (Array.isArray(w.exercises)) {
        for (const ex of w.exercises) {
          if (ex.id) metaByExInstance.set(ex.id, ex);
          if (ex.exerciseId && !metaByExInstance.has(ex.exerciseId)) metaByExInstance.set(ex.exerciseId, ex);
          if (ex.exerciseName && !metaByExInstance.has(ex.exerciseName)) metaByExInstance.set(ex.exerciseName, ex);
        }
      }

      const wDateKey = w.localDateKey || toDateKeyUtc(w.startedAtMs || Date.now());
      const isInCurrentWeek =
        (w.startedAtMs || 0) >= weekStartMs || wDateKey >= weekStartDateKey;

      for (const s of wSets) {
        const exMeta =
          metaByExInstance.get(s.workoutExerciseId) ||
          metaByExInstance.get(s.exerciseId) ||
          metaByExInstance.get(s.exerciseName) ||
          {};
        const customEx = customExById.get(s.exerciseId || exMeta.exerciseId) || null;
        const resolvedExName = String(
          s.exerciseName || exMeta.exerciseName || customEx?.name || s.exerciseId || 'Workout Exercise',
        ).trim();
        const resolvedExType = String(
          s.exerciseType || exMeta.exerciseType || customEx?.exerciseType || 'weighted_reps',
        );

        const wl = computeSetWorkloads(s, resolvedExType, w.bodyweightGramsSnapshot || 0);
        wWeightedVol += wl.weightedVol;
        wBwReps += wl.bwReps;
        wTimedSec += wl.timedSec;

        if (s.isCompleted) {
          wCompletedSets++;
          totalRangeSets++;
          totalRangeAllReps += Number(s.reps) || 0;
          const muscles = resolveExerciseMuscleMetadata({
            exerciseName: resolvedExName,
            primaryMuscleSlug: s.primaryMuscleSlug || exMeta.primaryMuscleSlug || '',
            primaryMuscleId: s.primaryMuscleId || exMeta.primaryMuscleId || '',
            secondaryMuscleSlugs:
              (s.secondaryMuscleSlugs?.length ? s.secondaryMuscleSlugs : exMeta.secondaryMuscleSlugs) || [],
            secondaryMuscleIds:
              (s.secondaryMuscleIds?.length ? s.secondaryMuscleIds : exMeta.secondaryMuscleIds) || [],
            customEx,
          });
          const pSlug = muscles.primaryMuscleSlug;
          const sSlugs = muscles.secondaryMuscleSlugs;

          const topWeightKg = round1((Number(s.effectiveLoadGrams || s.weightGrams) || 0) / 1000);
          const repsVal = Number(s.reps) || 0;
          const est1Rm = estimateOneRepMaxKg(topWeightKg, repsVal);

          if (!exerciseProgressMap.has(resolvedExName)) {
            exerciseProgressMap.set(resolvedExName, {
              exerciseName: resolvedExName,
              exerciseType: resolvedExType,
              primaryMuscleSlug: pSlug,
              sessions: 0,
              completedSets: 0,
              maxWeightKg: 0,
              estimatedOneRepMaxKg: 0,
              bestDurationSeconds: 0,
              totalReps: 0,
              totalTimedSeconds: 0,
              totalVolumeKg: 0,
            });
          }
          const ep = exerciseProgressMap.get(resolvedExName);
          if (!seenExercisesThisWorkout.has(resolvedExName)) {
            seenExercisesThisWorkout.add(resolvedExName);
            ep.sessions++;
          }
          ep.completedSets++;
          ep.maxWeightKg = Math.max(ep.maxWeightKg, topWeightKg);
          ep.estimatedOneRepMaxKg = Math.max(ep.estimatedOneRepMaxKg, est1Rm);
          ep.bestDurationSeconds = Math.max(ep.bestDurationSeconds, wl.timedSec);
          ep.totalReps += repsVal;
          ep.totalTimedSeconds += wl.timedSec;
          ep.totalVolumeKg += Math.round(wl.weightedVol / 1000);

          if (!strengthSeriesMap.has(resolvedExName)) {
            strengthSeriesMap.set(resolvedExName, new Map());
          }
          const exDayMap = strengthSeriesMap.get(resolvedExName);
          const prevDayPt = exDayMap.get(w.id) || {
            dateKey: wDateKey,
            startedAtMs: w.startedAtMs,
            topWeightKg: 0,
            estOneRepMaxKg: 0,
            volumeKg: 0,
            reps: 0,
          };
          prevDayPt.topWeightKg = Math.max(prevDayPt.topWeightKg, topWeightKg);
          prevDayPt.estOneRepMaxKg = Math.max(prevDayPt.estOneRepMaxKg, est1Rm);
          prevDayPt.volumeKg += Math.round(wl.weightedVol / 1000);
          prevDayPt.reps = Math.max(prevDayPt.reps, repsVal);
          exDayMap.set(w.id, prevDayPt);

          // Track verified PR breakthroughs chronologically
          const prevPr = prRecordBestMap.get(resolvedExName) || { maxWeightKg: 0, maxReps: 0, maxDur: 0 };
          if (resolvedExType === 'duration' && wl.timedSec > prevPr.maxDur) {
            prevPr.maxDur = wl.timedSec;
            prTimeline.push({
              dateKey: wDateKey,
              startedAtMs: w.startedAtMs,
              exerciseName: resolvedExName,
              recordType: 'longest_duration',
              valueLabel: `${wl.timedSec}s`,
              valueNumeric: wl.timedSec,
            });
          } else if (topWeightKg > prevPr.maxWeightKg && repsVal > 0) {
            prevPr.maxWeightKg = topWeightKg;
            prTimeline.push({
              dateKey: wDateKey,
              startedAtMs: w.startedAtMs,
              exerciseName: resolvedExName,
              recordType: 'heaviest_weight',
              valueLabel: `${topWeightKg} kg x ${repsVal}`,
              valueNumeric: topWeightKg,
            });
          } else if (resolvedExType === 'bodyweight_reps' && repsVal > prevPr.maxReps) {
            prevPr.maxReps = repsVal;
            prTimeline.push({
              dateKey: wDateKey,
              startedAtMs: w.startedAtMs,
              exerciseName: resolvedExName,
              recordType: 'most_reps',
              valueLabel: `${repsVal} reps`,
              valueNumeric: repsVal,
            });
          }
          prRecordBestMap.set(resolvedExName, prevPr);

          const anatKey = `${resolvedExName}::${pSlug}`;
          const prevAn = anatomyWorkloadsMap.get(anatKey) || {
            exerciseName: resolvedExName,
            primaryMuscleSlug: pSlug,
            secondaryMuscleSlugs: sSlugs,
            completedSets: 0,
            totalVolumeKg: 0,
            totalTimedSeconds: 0,
          };
          prevAn.completedSets += 1;
          prevAn.totalVolumeKg += wl.weightedVol / 1000;
          prevAn.totalTimedSeconds += wl.timedSec;
          anatomyWorkloadsMap.set(anatKey, prevAn);

          const addBucketTelemetry = (sessMap, exMap, wkMap, key, factor, role) => {
            if (!key || key === 'other') return;
            const scaledVol = Math.round((wl.weightedVol / 1000) * factor);
            if (!sessMap.has(key)) sessMap.set(key, new Map());
            const mDays = sessMap.get(key);
            const dayRow = mDays.get(wDateKey) || {
              dateKey: wDateKey,
              volumeKg: 0,
              completedSets: 0,
              timedSeconds: 0,
            };
            dayRow.volumeKg += scaledVol;
            dayRow.completedSets += 1;
            dayRow.timedSeconds += wl.timedSec;
            mDays.set(wDateKey, dayRow);

            if (!exMap.has(key)) exMap.set(key, new Map());
            const mExs = exMap.get(key);
            const exRow = mExs.get(resolvedExName) || {
              exerciseName: resolvedExName,
              role,
              completedSets: 0,
              volumeKg: 0,
              timedSeconds: 0,
              maxWeightKg: 0,
              lastDateKey: wDateKey,
            };
            exRow.completedSets += 1;
            exRow.volumeKg += scaledVol;
            exRow.timedSeconds += wl.timedSec;
            exRow.maxWeightKg = Math.max(exRow.maxWeightKg, topWeightKg);
            exRow.lastDateKey = wDateKey;
            mExs.set(resolvedExName, exRow);

            if (!wkMap.has(key)) wkMap.set(key, new Map());
            const mWks = wkMap.get(key);
            const wkRow = mWks.get(w.id) || {
              workoutId: w.id,
              name: w.name || 'Workout',
              startedAtMs: w.startedAtMs || 0,
              dateKey: wDateKey,
              volumeKg: 0,
              completedSets: 0,
              timedSeconds: 0,
            };
            wkRow.volumeKg += scaledVol;
            wkRow.completedSets += 1;
            wkRow.timedSeconds += wl.timedSec;
            mWks.set(w.id, wkRow);
          };

          addBucketTelemetry(muscleSessionMap, muscleExerciseMap, muscleWorkoutMap, pSlug, 1.0, 'primary');
          const primSubWeights = subMuscleWeightsForExercise({
            exerciseName: resolvedExName,
            muscleSlug: pSlug,
            isPrimary: true,
          });
          for (const [subKey, weight] of Object.entries(primSubWeights)) {
            addBucketTelemetry(subSessionMap, subExerciseMap, subWorkoutMap, subKey, weight, 'primary');
          }

          for (const secSlug of sSlugs) {
            if (secSlug === pSlug) continue;
            addBucketTelemetry(muscleSessionMap, muscleExerciseMap, muscleWorkoutMap, secSlug, 0.5, 'secondary');
            const secSubWeights = subMuscleWeightsForExercise({
              exerciseName: resolvedExName,
              muscleSlug: secSlug,
              isPrimary: false,
            });
            for (const [subKey, weight] of Object.entries(secSubWeights)) {
              addBucketTelemetry(subSessionMap, subExerciseMap, subWorkoutMap, subKey, weight, 'secondary');
            }
          }

          if (isInCurrentWeek) {
            const prevWk = weeklyWorkloadsMap.get(anatKey) || {
              exerciseName: resolvedExName,
              primaryMuscleSlug: pSlug,
              secondaryMuscleSlugs: sSlugs,
              completedSets: 0,
              totalVolumeKg: 0,
              totalTimedSeconds: 0,
            };
            prevWk.completedSets += 1;
            prevWk.totalVolumeKg += wl.weightedVol / 1000;
            prevWk.totalTimedSeconds += wl.timedSec;
            weeklyWorkloadsMap.set(anatKey, prevWk);
          }
        }
      }

      if (isInCurrentWeek) {
        currentWeekWorkouts++;
        currentWeekVolumeKg += Math.round(wWeightedVol / 1000);
      }

      const wVolKg = Math.round(wWeightedVol / 1000);
      totalRangeWeightedVol += wWeightedVol;
      totalRangeReps += wBwReps;
      totalRangeTimedSec += wTimedSec;
      volumeTrend.push({
        workoutId: w.id,
        dateKey: wDateKey,
        startedAtMs: w.startedAtMs,
        volumeKg: wVolKg,
        repsWorkload: wBwReps,
        timedSeconds: wTimedSec,
        completedSets: wCompletedSets,
      });

      const consEntry = consistencyMap.get(wDateKey) || {
        dateKey: wDateKey,
        workouts: 0,
        volumeKg: 0,
        repsWorkload: 0,
        timedSeconds: 0,
        completedSets: 0,
      };
      consEntry.workouts += 1;
      consEntry.volumeKg += wVolKg;
      consEntry.repsWorkload += wBwReps;
      consEntry.timedSeconds += wTimedSec;
      consEntry.completedSets += wCompletedSets;
      consistencyMap.set(wDateKey, consEntry);

      const { weekKey } = startOfWeekKeyUtc(w.startedAtMs || Date.now(), weekStartDay);
      const wb = weeklyBucketsMap.get(weekKey) || {
        weekStartKey: weekKey,
        label: weekKey.slice(5),
        workouts: 0,
        volumeKg: 0,
        repsWorkload: 0,
        timedSeconds: 0,
        completedSets: 0,
      };
      wb.workouts += 1;
      wb.volumeKg += wVolKg;
      wb.repsWorkload += wBwReps;
      wb.timedSeconds += wTimedSec;
      wb.completedSets += wCompletedSets;
      weeklyBucketsMap.set(weekKey, wb);

      const monthKey = wDateKey.slice(0, 7);
      const mb = monthlyBucketsMap.get(monthKey) || {
        monthKey,
        label: monthKey,
        workouts: 0,
        volumeKg: 0,
        repsWorkload: 0,
        timedSeconds: 0,
        completedSets: 0,
        activeDays: new Set(),
      };
      mb.workouts += 1;
      mb.volumeKg += wVolKg;
      mb.repsWorkload += wBwReps;
      mb.timedSeconds += wTimedSec;
      mb.completedSets += wCompletedSets;
      mb.activeDays.add(wDateKey);
      monthlyBucketsMap.set(monthKey, mb);

      const yearKey = wDateKey.slice(0, 4);
      const yb = yearlyBucketsMap.get(yearKey) || {
        yearKey,
        label: yearKey,
        workouts: 0,
        volumeKg: 0,
        repsWorkload: 0,
        timedSeconds: 0,
        completedSets: 0,
        activeDays: new Set(),
      };
      yb.workouts += 1;
      yb.volumeKg += wVolKg;
      yb.repsWorkload += wBwReps;
      yb.timedSeconds += wTimedSec;
      yb.completedSets += wCompletedSets;
      yb.activeDays.add(wDateKey);
      yearlyBucketsMap.set(yearKey, yb);
    }

    const anatomyProfile = computeAnatomyProfile(Array.from(anatomyWorkloadsMap.values()));
    const weeklyAnatomyProfile = computeAnatomyProfile(Array.from(weeklyWorkloadsMap.values()));

    const distVolBySlug = new Map(
      (anatomyProfile.muscleDistribution || []).map((m) => [m.muscleSlug, m.volumeKg]),
    );
    const muscleBreakdownBySlug = {};
    for (const [slug, dayMap] of muscleSessionMap.entries()) {
      const sessions = Array.from(dayMap.values()).sort((a, b) => a.dateKey.localeCompare(b.dateKey));
      const exercises = Array.from(muscleExerciseMap.get(slug)?.values() || []).sort(
        (a, b) => b.volumeKg - a.volumeKg || b.completedSets - a.completedSets,
      );
      const recentWorkouts = Array.from(muscleWorkoutMap.get(slug)?.values() || [])
        .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0))
        .slice(0, 12);
      muscleBreakdownBySlug[slug] = {
        muscleSlug: slug,
        totalVolumeKg: Math.round(
          Number(distVolBySlug.get(slug) || sessions.reduce((s, d) => s + d.volumeKg, 0)),
        ),
        completedSets: sessions.reduce((s, d) => s + d.completedSets, 0),
        timedSeconds: sessions.reduce((s, d) => s + d.timedSeconds, 0),
        sessions: sessions.slice(-24),
        recentWorkouts,
        topExercises: exercises.slice(0, 8),
      };
    }

    const muscleBreakdownBySubKey = {};
    for (const [subKey, dayMap] of subSessionMap.entries()) {
      const sessions = Array.from(dayMap.values()).sort((a, b) => a.dateKey.localeCompare(b.dateKey));
      const exercises = Array.from(subExerciseMap.get(subKey)?.values() || []).sort(
        (a, b) => b.volumeKg - a.volumeKg || b.completedSets - a.completedSets,
      );
      const recentWorkouts = Array.from(subWorkoutMap.get(subKey)?.values() || [])
        .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0))
        .slice(0, 12);
      muscleBreakdownBySubKey[subKey] = {
        subKey,
        totalVolumeKg: sessions.reduce((s, d) => s + d.volumeKg, 0),
        completedSets: sessions.reduce((s, d) => s + d.completedSets, 0),
        timedSeconds: sessions.reduce((s, d) => s + d.timedSeconds, 0),
        sessions: sessions.slice(-24),
        recentWorkouts,
        topExercises: exercises.slice(0, 8),
      };
    }

    const { milestones: userMilestones } = buildChronologicalUserPrsAndMilestones({
      workouts: allWorkouts,
      setsByWorkout,
      user,
    });

    const strengthProgression = Array.from(exerciseProgressMap.values())
      .filter((ep) => ep.maxWeightKg > 0 || ep.totalReps > 0)
      .sort((a, b) => b.completedSets - a.completedSets)
      .slice(0, 6)
      .map((ep) => ({
        exerciseName: ep.exerciseName,
        exerciseType: ep.exerciseType,
        primaryMuscleSlug: ep.primaryMuscleSlug,
        maxWeightKg: ep.maxWeightKg,
        estimatedOneRepMaxKg: ep.estimatedOneRepMaxKg,
        points: Array.from(strengthSeriesMap.get(ep.exerciseName)?.values() || []),
      }));

    let workoutsPerWeek = 0;
    if (allWorkouts.length > 0) {
      const oldestMs = allWorkouts[allWorkouts.length - 1].startedAtMs || Date.now();
      const spanWeeks = Math.max(1, (Date.now() - oldestMs) / (7 * 86400 * 1000));
      workoutsPerWeek = round1(allWorkouts.length / spanWeeks);
    }

    const bodyMeasurements = rawMeasurements
      .filter((m) => !m.deleted && inRange(m.measuredAtMs || 0))
      .sort((a, b) => (b.measuredAtMs || 0) - (a.measuredAtMs || 0))
      .slice(0, 30);

    const wPage = clampPageLimit(workoutsPage, limit);
    const pagedWorkouts = allWorkouts.slice(wPage.skip, wPage.skip + wPage.limit).map((w) => {
      const wSets = setsByWorkout.get(w.id) || [];
      let wWeightedVol = 0;
      let wTimedSec = 0;
      let wBwReps = 0;
      for (const s of wSets) {
        const wl = computeSetWorkloads(s, s.exerciseType, w.bodyweightGramsSnapshot || 0);
        wWeightedVol += wl.weightedVol;
        wBwReps += wl.bwReps;
        wTimedSec += wl.timedSec;
      }
      return {
        id: w.id,
        name: w.name,
        startedAtMs: w.startedAtMs,
        durationSeconds: w.durationSeconds,
        warmupMinutes: Number(w.warmupMinutes) || 0,
        cooldownMinutes: Number(w.cooldownMinutes) || 0,
        volumeKg: Math.round(wWeightedVol / 1000),
        repsWorkload: wBwReps,
        timedSeconds: wTimedSec,
        completedSetCount: wSets.filter((s) => s.isCompleted).length,
        exercises: w.exercises || [],
      };
    });

    const allFoods = rawFoods
      .filter((f) => !f.deleted && inRange(f.loggedAtMs))
      .sort((a, b) => (b.loggedAtMs || 0) - (a.loggedAtMs || 0));

    const nPage = clampPageLimit(nutritionPage, limit);
    const pagedFoods = allFoods.slice(nPage.skip, nPage.skip + nPage.limit);

    const nutritionSummaries = rawNutritionSummaries
      .filter((ns) => {
        const ms = Date.parse(`${ns.dateKey}T12:00:00Z`);
        return Number.isFinite(ms) ? inRange(ms) : true;
      })
      .sort((a, b) => a.dateKey.localeCompare(b.dateKey));

    const activities = rawActivities
      .filter((a) => {
        if (a.deleted) return false;
        const ms = Date.parse(`${a.dateKey}T12:00:00Z`);
        return Number.isFinite(ms) ? inRange(ms) : true;
      })
      .sort((a, b) => b.dateKey.localeCompare(a.dateKey));

    const sortedSyncLogs = [...syncLogs]
      .sort((a, b) => (b.syncedAtMs || 0) - (a.syncedAtMs || 0))
      .slice(0, 10);

    return {
      overview: {
        userId: user.userId,
        displayName: user.displayName,
        email: user.email,
        photoUrl: user.photoUrl || null,
        accountStatus: user.accountStatus || 'active',
        registeredAtMs: user.registeredAtMs,
        lastLoginAtMs: user.lastLoginAtMs,
        lastSyncAtMs: user.stats?.lastSyncAtMs || null,
        lastActivityAtMs: user.stats?.lastActivityAtMs || null,
        fitnessProfile: user.fitnessProfile || {},
        nutritionTargets: user.nutritionTargets || {},
        settings: user.settings || {},
        latestMeasurement: bodyMeasurements[0] || null,
        bodyMeasurements,
        achievements: userMilestones,
      },
      workoutAnalytics: {
        totalCompletedWorkouts: allWorkouts.length,
        totalPrs: prTimeline.length,
        workoutsPerWeek,
        currentWeekWorkouts,
        currentWeekVolumeKg,
        totalVolumeKg: Math.round(totalRangeWeightedVol / 1000),
        totalCompletedSets: totalRangeSets,
        totalRepsCount: totalRangeAllReps,
        totalRepsWorkload: totalRangeReps,
        totalTimedDurationSeconds: totalRangeTimedSec,
        volumeTrend,
        consistencyHeatmap: Array.from(consistencyMap.values()).sort((a, b) =>
          a.dateKey.localeCompare(b.dateKey),
        ),
        weeklyComparisons: Array.from(weeklyBucketsMap.values()).sort((a, b) =>
          a.weekStartKey.localeCompare(b.weekStartKey),
        ),
        monthlyComparisons: Array.from(monthlyBucketsMap.values())
          .map((m) => ({
            monthKey: m.monthKey,
            label: m.label,
            workouts: m.workouts,
            volumeKg: m.volumeKg,
            repsWorkload: m.repsWorkload,
            timedSeconds: m.timedSeconds,
            completedSets: m.completedSets,
            activeDays: m.activeDays.size,
          }))
          .sort((a, b) => a.monthKey.localeCompare(b.monthKey)),
        yearlyComparisons: Array.from(yearlyBucketsMap.values())
          .map((y) => ({
            yearKey: y.yearKey,
            label: y.label,
            workouts: y.workouts,
            volumeKg: y.volumeKg,
            repsWorkload: y.repsWorkload,
            timedSeconds: y.timedSeconds,
            completedSets: y.completedSets,
            activeDays: y.activeDays.size,
          }))
          .sort((a, b) => a.yearKey.localeCompare(b.yearKey)),
        strengthProgression,
        prTimeline: prTimeline.slice(-25).reverse(),
        exerciseBreakdown: Array.from(exerciseProgressMap.values()).sort(
          (a, b) => b.completedSets - a.completedSets,
        ),
        muscleDistribution: anatomyProfile.muscleDistribution,
        muscleBreakdownBySlug,
        muscleBreakdownBySubKey,
        anatomyProfile,
        weeklyAnatomyProfile,
        workouts: pagedWorkouts,
        pagination: {
          page: wPage.page,
          limit: wPage.limit,
          total: allWorkouts.length,
          totalPages: Math.max(1, Math.ceil(allWorkouts.length / wPage.limit)),
        },
      },
      nutritionAnalytics: {
        totalCalories: Math.round(allFoods.reduce((s, f) => s + (Number(f.caloriesKcal) || 0), 0)),
        avgDailyCalories: nutritionSummaries.length === 0
          ? 0
          : Math.round(
              nutritionSummaries.reduce((s, n) => s + (n.totalCaloriesKcal || 0), 0) /
                nutritionSummaries.length,
            ),
        totalFoodEntries: allFoods.length,
        dailyTrends: nutritionSummaries,
        entries: pagedFoods,
        pagination: {
          page: nPage.page,
          limit: nPage.limit,
          total: allFoods.length,
          totalPages: Math.max(1, Math.ceil(allFoods.length / nPage.limit)),
        },
      },
      activityAnalytics: {
        activeDaysCount: activities.filter((a) => (a.workoutCount || 0) > 0).length,
        dailyActivities: activities,
        recentSyncLogs: sortedSyncLogs,
      },
    };
    });
  }
}

class MemoryCollection {
  constructor(uniqueKeys = ['id']) {
    this.rows = new Map();
    this.uniqueKeys = uniqueKeys;
  }

  _keyOf(filter) {
    return this.uniqueKeys.map((k) => `${k}=${filter?.[k] ?? ''}`).join('|');
  }

  _matches(doc, filter = {}) {
    return Object.entries(filter).every(([k, cond]) => {
      if (cond !== null && typeof cond === 'object' && !Array.isArray(cond)) {
        if ('$ne' in cond && doc[k] === cond.$ne) return false;
        if ('$in' in cond && !cond.$in.includes(doc[k])) return false;
        if ('$gte' in cond && !(doc[k] >= cond.$gte)) return false;
        if ('$lte' in cond && !(doc[k] <= cond.$lte)) return false;
        if ('$gt' in cond && !(doc[k] > cond.$gt)) return false;
        if ('$lt' in cond && !(doc[k] < cond.$lt)) return false;
        return true;
      }
      return doc[k] === cond;
    });
  }

  _project(doc, projection) {
    if (!projection || typeof projection !== 'object') return structuredClone(doc);
    const entries = Object.entries(projection).filter(([k]) => k !== '_id');
    if (entries.length === 0) return structuredClone(doc);
    const hasInclusion = entries.some(([, v]) => Boolean(v));
    const cloned = structuredClone(doc);
    if (hasInclusion) {
      const out = {};
      for (const [k, v] of entries) {
        if (v && k in cloned) out[k] = cloned[k];
      }
      return out;
    }
    for (const [k, v] of entries) {
      if (!v) delete cloned[k];
    }
    return cloned;
  }

  async findOne(filter) {
    for (const doc of this.rows.values()) {
      if (this._matches(doc, filter)) return structuredClone(doc);
    }
    return null;
  }

  async count(filter = {}) {
    let total = 0;
    for (const doc of this.rows.values()) {
      if (this._matches(doc, filter)) total++;
    }
    return total;
  }

  async findMany(filter = {}, options = {}) {
    const matched = [];
    for (const doc of this.rows.values()) {
      if (this._matches(doc, filter)) matched.push(doc);
    }
    if (options.sort && typeof options.sort === 'object') {
      const sortEntries = Object.entries(options.sort);
      matched.sort((a, b) => {
        for (const [field, dir] of sortEntries) {
          const av = a[field] ?? 0;
          const bv = b[field] ?? 0;
          if (av < bv) return dir < 0 ? 1 : -1;
          if (av > bv) return dir < 0 ? -1 : 1;
        }
        return 0;
      });
    }
    const sliced =
      Number.isFinite(options.limit) && options.limit > 0
        ? matched.slice(0, Math.floor(options.limit))
        : matched;
    return sliced.map((d) => this._project(d, options.projection));
  }

  async patchOne(filter, setFields) {
    for (const [k, doc] of this.rows.entries()) {
      if (this._matches(doc, filter)) {
        const next = structuredClone(doc);
        for (const [path, val] of Object.entries(setFields || {})) {
          const parts = path.split('.');
          let cur = next;
          for (let i = 0; i < parts.length - 1; i++) {
            if (!cur[parts[i]] || typeof cur[parts[i]] !== 'object') cur[parts[i]] = {};
            cur = cur[parts[i]];
          }
          cur[parts[parts.length - 1]] = val;
        }
        this.rows.set(k, next);
      }
    }
  }

  /** Keeps fields [doc] does not name, as MongoDB's `$set` does. */
  async upsertOne(filter, doc) {
    const k = this._keyOf(filter);
    this.rows.set(k, { ...this.rows.get(k), ...structuredClone(doc) });
  }

  async bulkUpsert(ops) {
    return upsertEach(this, ops);
  }

  async bulkDelete(filters) {
    let removed = 0;
    for (const filter of filters) if (await this.findOneAndDelete(filter)) removed++;
    return removed;
  }

  async findOneAndDelete(filter) {
    for (const [k, doc] of this.rows.entries()) {
      if (this._matches(doc, filter)) {
        this.rows.delete(k);
        return structuredClone(doc);
      }
    }
    return null;
  }
}

async function upsertEach(collection, ops) {
  const errors = [];
  for (const [index, op] of ops.entries()) {
    try {
      await collection.upsertOne(op.filter, op.doc);
    } catch (err) {
      errors.push({ index, error: String(err?.message || err).slice(0, 300) });
    }
  }
  return errors;
}

class MongoCollectionAdapter {
  constructor(collection) {
    this.col = collection;
  }

  async findOne(filter) {
    return this.col.findOne(filter, { projection: { _id: 0 } });
  }

  async count(filter = {}) {
    return this.col.countDocuments(filter);
  }

  async findMany(filter = {}, options = {}) {
    const findOpts = {
      projection:
        options.projection && Object.keys(options.projection).length > 0
          ? { _id: 0, ...options.projection }
          : { _id: 0 },
    };
    let cursor = this.col.find(filter, findOpts);
    if (options.sort && Object.keys(options.sort).length > 0) {
      cursor = cursor.sort(options.sort);
    }
    if (Number.isFinite(options.limit) && options.limit > 0) {
      cursor = cursor.limit(Math.floor(options.limit));
    }
    return cursor.toArray();
  }

  async patchOne(filter, setFields) {
    await this.col.updateOne(filter, { $set: setFields });
  }

  async upsertOne(filter, doc) {
    const clean = { ...doc };
    delete clean._id;
    await this.col.updateOne(filter, { $set: clean }, { upsert: true });
  }

  /** Upserts many documents in one round trip; returns [{ index, error }] for any the database refused. */
  async bulkUpsert(ops, retryDuplicates = true) {
    try {
      await this.col.bulkWrite(
        ops.map(({ filter, doc }) => {
          const { _id, ...clean } = doc;
          return { updateOne: { filter, update: { $set: clean }, upsert: true } };
        }),
        { ordered: false },
      );
      return [];
    } catch (err) {
      // A document that cannot even be encoded fails the whole call: isolate it.
      if (/^BSON|^MongoInvalidArgument/.test(err?.name || '')) return upsertEach(this, ops);
      const writeErrors = [].concat(err?.writeErrors ?? []);
      if (writeErrors.length === 0 || err?.result?.getWriteConcernError?.()) throw err;
      const duplicates = retryDuplicates ? writeErrors.filter((e) => e.code === 11000) : [];
      const errors = writeErrors
        .filter((e) => !duplicates.includes(e))
        .map((e) => ({ index: e.index, error: String(e.errmsg || 'write failed').slice(0, 300) }));
      if (duplicates.length > 0) {
        // Another request inserted the same key first: it exists now, so this is an update.
        const again = await this.bulkUpsert(duplicates.map((e) => ops[e.index]), false);
        errors.push(...again.map((e) => ({ ...e, index: duplicates[e.index].index })));
      }
      return errors;
    }
  }

  async bulkDelete(filters) {
    if (filters.length === 0) return 0;
    const res = await this.col.bulkWrite(filters.map((filter) => ({ deleteOne: { filter } })), { ordered: false });
    return res.deletedCount;
  }

  async findOneAndDelete(filter) {
    const res = await this.col.findOneAndDelete(filter, { projection: { _id: 0 } });
    return res || null;
  }
}

export function createInMemoryCloudStore() {
  return new BaseCloudStore({
    users: new MemoryCollection(['userId']),
    workouts: new MemoryCollection(['userId', 'id']),
    exercises: new MemoryCollection(['userId', 'id']),
    workout_sets: new MemoryCollection(['userId', 'id']),
    daily_activities: new MemoryCollection(['userId', 'dateKey']),
    body_measurements: new MemoryCollection(['userId', 'id']),
    food_entries: new MemoryCollection(['userId', 'id']),
    nutrition_summaries: new MemoryCollection(['userId', 'dateKey']),
    sync_logs: new MemoryCollection(['userId', 'syncBatchId']),
    refresh_tokens: new MemoryCollection(['tokenHash']),
    admin_refresh_tokens: new MemoryCollection(['tokenHash']),
    deleted_tombstones: new MemoryCollection(['userId', 'id']),
    user_records: new MemoryCollection(['userId', 'id']),
    progress_photo_files: new MemoryCollection(['userId', 'id']),
    password_reset_logs: new MemoryCollection(['id']),
    password_reset_tokens: new MemoryCollection(['tokenHash']),
    admin_preferences: new MemoryCollection(['adminEmail']),
  });
}

function isTls13OrNetworkRetryableError(err) {
  if (!err) return false;
  if (typeof err.hasErrorLabel === 'function' && err.hasErrorLabel('RetryableError')) {
    return true;
  }
  const msg = `${err?.message || ''} ${err?.cause?.message || ''}`.toLowerCase();
  const code = String(err?.code || err?.cause?.code || '');
  if (
    err?.syscall === 'querySrv' ||
    code === 'ERR_SSL_TLSV1_ALERT_INTERNAL_ERROR' ||
    code === 'ECONNRESET' ||
    code === 'ETIMEDOUT' ||
    code === 'ECONNREFUSED' ||
    msg.includes('tlsv1 alert internal error') ||
    msg.includes('querysrv') ||
    msg.includes('socket closed')
  ) {
    return true;
  }
  const servers = err?.reason?.servers;
  if (servers && typeof servers.values === 'function') {
    for (const srv of servers.values()) {
      const sErr = `${srv?.error?.message || ''} ${srv?.error?.cause?.message || ''}`.toLowerCase();
      if (sErr.includes('tlsv1 alert internal error')) return true;
    }
  }
  return false;
}

export function describeMongoConnectionError(err) {
  const raw = `${err?.message || ''} ${err?.cause?.message || ''}`.toLowerCase();
  if (
    raw.includes('tlsv1 alert internal error') ||
    raw.includes('replicasetnoprimary') ||
    err?.code === 'ERR_SSL_TLSV1_ALERT_INTERNAL_ERROR'
  ) {
    return 'MongoDB Atlas TLS handshake rejected — ensure MongoDB Atlas Network Access allows 0.0.0.0/0 (for Render) and verify MONGODB_URI.';
  }
  if (raw.includes('authentication failed') || raw.includes('auth failed')) {
    return 'MongoDB authentication failed — check MONGODB_URI username/password.';
  }
  return err?.message || 'MongoDB connection unavailable.';
}

export async function connectCloudStore({
  mongoUri = process.env.MONGODB_URI || '',
  dbName = process.env.MONGODB_DB_NAME || 'ironlog',
  requireMongo = process.env.REQUIRE_MONGODB === 'true',
  maxAttempts = 4,
  serverSelectionTimeoutMS = 7000,
} = {}) {
  const trimmedUri = String(mongoUri || '').trim();
  if (!trimmedUri || trimmedUri.includes('<username>') || trimmedUri.includes('<password>')) {
    if (requireMongo) {
      throw new Error('MONGODB_URI is required when REQUIRE_MONGODB=true.');
    }
    return createInMemoryCloudStore();
  }

  if (trimmedUri.startsWith('mongodb+srv://')) {
    const currentServers = dns.getServers();
    if (
      currentServers.length === 0 ||
      currentServers.every((s) => s === '127.0.0.1' || s === '::1')
    ) {
      dns.setServers(['1.1.1.1', '8.8.8.8']);
    }
  }

  const indexSpecs = [
    ['users', { userId: 1 }, { unique: true }],
    ['users', { email: 1 }, { unique: true }],
    ['workouts', { userId: 1, id: 1 }, { unique: true }],
    ['workouts', { userId: 1, startedAtMs: -1 }, {}],
    ['workouts', { deleted: 1, status: 1, startedAtMs: -1 }, {}],
    ['exercises', { userId: 1, id: 1 }, { unique: true }],
    ['workout_sets', { userId: 1, id: 1 }, { unique: true }],
    ['workout_sets', { userId: 1, workoutId: 1 }, {}],
    ['workout_sets', { deleted: 1, isCompleted: 1 }, {}],
    ['daily_activities', { userId: 1, dateKey: 1 }, { unique: true }],
    ['body_measurements', { userId: 1, id: 1 }, { unique: true }],
    ['body_measurements', { userId: 1, measuredAtMs: -1 }, {}],
    ['food_entries', { userId: 1, id: 1 }, { unique: true }],
    ['food_entries', { userId: 1, loggedDateKey: -1 }, {}],
    ['food_entries', { deleted: 1, loggedAtMs: -1 }, {}],
    ['nutrition_summaries', { userId: 1, dateKey: 1 }, { unique: true }],
    ['sync_logs', { userId: 1, syncBatchId: 1 }, { unique: true }],
    ['sync_logs', { syncedAtMs: -1 }, {}],
    ['refresh_tokens', { tokenHash: 1 }, { unique: true }],
    ['admin_refresh_tokens', { tokenHash: 1 }, { unique: true }],
    ['deleted_tombstones', { userId: 1, id: 1 }, { unique: true }],
    ['user_records', { userId: 1, id: 1 }, { unique: true }],
    ['progress_photo_files', { userId: 1, id: 1 }, { unique: true }],
    ['password_reset_logs', { createdAtMs: -1 }, {}],
    ['password_reset_tokens', { tokenHash: 1 }, { unique: true }],
    ['password_reset_tokens', { expiresAtMs: 1 }, {}],
    ['admin_preferences', { adminEmail: 1 }, { unique: true }],
  ];

  const withTimeout = (promise, ms, label) => {
    let tid;
    return Promise.race([
      promise,
      new Promise((_, reject) => {
        tid = setTimeout(() => {
          const err = new Error(`${label} timed out after ${ms}ms`);
          err.code = 'ETIMEDOUT';
          reject(err);
        }, ms);
        if (typeof tid.unref === 'function') tid.unref();
      }),
    ]).finally(() => {
      if (tid) clearTimeout(tid);
    });
  };

  const openClient = async (extraOptions = {}) => {
    const c = new MongoClient(trimmedUri, {
      maxPoolSize: 10,
      minPoolSize: 0,
      connectTimeoutMS: serverSelectionTimeoutMS,
      socketTimeoutMS: serverSelectionTimeoutMS + 3000,
      serverSelectionTimeoutMS,
      retryWrites: true,
      retryReads: true,
      ...extraOptions,
    });
    try {
      await withTimeout(
        (async () => {
          await c.connect();
          const targetDb = c.db(dbName);
          await targetDb.command({ ping: 1 });
          for (const [colName, keys, opts] of indexSpecs) {
            await targetDb.collection(colName).createIndex(keys, opts);
          }
        })(),
        serverSelectionTimeoutMS * 2 + 4000,
        'MongoDB connect/index init',
      );
      return c;
    } catch (e) {
      await c.close(true).catch(() => {});
      throw e;
    }
  };

  const retryDelaysMs = [0, 300, 700, 1200, 1800, 2500];
  const totalAttempts = Math.max(1, Math.min(retryDelaysMs.length, Number(maxAttempts) || 4));
  let client = null;
  let lastError = null;
  for (let attempt = 0; attempt < totalAttempts; attempt++) {
    if (retryDelaysMs[attempt] > 0) {
      await new Promise((r) => setTimeout(r, retryDelaysMs[attempt]));
    }
    try {
      const useTls12Fallback = totalAttempts >= 4 && attempt === totalAttempts - 1;
      client = await openClient(
        useTls12Fallback ? { secureProtocol: 'TLSv1_2_method' } : {},
      );
      lastError = null;
      break;
    } catch (err) {
      lastError = err;
      if (trimmedUri.startsWith('mongodb+srv://') && String(err?.syscall || err?.message).toLowerCase().includes('querysrv')) {
        dns.setServers(['1.1.1.1', '8.8.8.8']);
      }
      if (!isTls13OrNetworkRetryableError(err) || attempt === totalAttempts - 1) {
        throw err;
      }
    }
  }
  if (!client) {
    throw lastError || new Error('Failed to connect to MongoDB.');
  }

  const db = client.db(dbName);

  return new BaseCloudStore(
    {
      users: new MongoCollectionAdapter(db.collection('users')),
      workouts: new MongoCollectionAdapter(db.collection('workouts')),
      exercises: new MongoCollectionAdapter(db.collection('exercises')),
      workout_sets: new MongoCollectionAdapter(db.collection('workout_sets')),
      daily_activities: new MongoCollectionAdapter(db.collection('daily_activities')),
      body_measurements: new MongoCollectionAdapter(db.collection('body_measurements')),
      food_entries: new MongoCollectionAdapter(db.collection('food_entries')),
      nutrition_summaries: new MongoCollectionAdapter(db.collection('nutrition_summaries')),
      sync_logs: new MongoCollectionAdapter(db.collection('sync_logs')),
      refresh_tokens: new MongoCollectionAdapter(db.collection('refresh_tokens')),
      admin_refresh_tokens: new MongoCollectionAdapter(db.collection('admin_refresh_tokens')),
      deleted_tombstones: new MongoCollectionAdapter(db.collection('deleted_tombstones')),
      user_records: new MongoCollectionAdapter(db.collection('user_records')),
      progress_photo_files: new MongoCollectionAdapter(db.collection('progress_photo_files')),
      password_reset_logs: new MongoCollectionAdapter(db.collection('password_reset_logs')),
      password_reset_tokens: new MongoCollectionAdapter(db.collection('password_reset_tokens')),
      admin_preferences: new MongoCollectionAdapter(db.collection('admin_preferences')),
    },
    {
      isMongo: true,
      closeFn: () => client.close(true),
    },
  );
}

/**
 * Boots the backend cleanly without blocking or crashing the HTTP listener
 * if MongoDB Atlas is slow/unreachable (e.g., pending 0.0.0.0/0 IP allowlist
 * propagation), while automatically connecting/retrying in the background.
 */
export async function createResilientCloudStore({
  connectFn = connectCloudStore,
  retryIntervalMs = 15000,
  deferInitialConnect = false,
  initialConnectOptions = { maxAttempts: 4, serverSelectionTimeoutMS: 5000 },
} = {}) {
  let activeStore = null;
  let lastError = null;
  let connectPromise = null;
  let timer = null;
  let closed = false;

  const tryConnectOnce = async () => {
    if (closed) return activeStore;
    if (activeStore) return activeStore;
    if (connectPromise) return connectPromise;
    connectPromise = (async () => {
      if (process.env.NODE_ENV !== 'test') {
        console.log('[db] Connecting to cloud store...');
      }
      try {
        const store = await connectFn(initialConnectOptions);
        activeStore = store;
        lastError = null;
        if (timer) {
          clearInterval(timer);
          timer = null;
        }
        if (process.env.NODE_ENV !== 'test') {
          console.log(`[db] Cloud store connected (mongo=${Boolean(store.isMongo)}).`);
        }
        if (typeof store.removeDeletedRecords === 'function') {
          store.removeDeletedRecords().then(
            (n) => n > 0 && console.log(`[db] Removed ${n} records that were only flagged as deleted.`),
            (err) => console.warn(`[db] Removing flagged records failed, retrying at the next start: ${err?.message}`),
          );
        }
        if (typeof store.prewarmAdminCaches === 'function') {
          void store.prewarmAdminCaches();
        }
        return store;
      } catch (err) {
        lastError = describeMongoConnectionError(err);
        if (process.env.NODE_ENV !== 'test') {
          console.warn(`[db] Connection pending: ${lastError}`);
        }
        return null;
      } finally {
        connectPromise = null;
      }
    })();
    return connectPromise;
  };

  if (deferInitialConnect) {
    void tryConnectOnce();
  } else {
    await tryConnectOnce();
  }
  if (!activeStore && !closed && retryIntervalMs > 0) {
    timer = setInterval(() => {
      void tryConnectOnce();
    }, retryIntervalMs);
    if (typeof timer.unref === 'function') {
      timer.unref();
    }
  }

  const requireStore = async () => {
    const store = activeStore || (await tryConnectOnce());
    if (!store) {
      const err = new Error(
        lastError || 'Cloud database is temporarily unavailable. Check MongoDB connection & Atlas Network Access.',
      );
      err.statusCode = 503;
      err.code = 'MONGO_UNAVAILABLE';
      throw err;
    }
    return store;
  };

  const delegatedMethods = [
    'registerUser',
    'findUserByEmail',
    'findUserByEmailOrId',
    'touchUserLogin',
    'getUserById',
    'resetUserPassword',
    'recordPasswordResetLog',
    'issueAdminResetToken',
    'consumeAdminResetToken',
    'issueRefreshToken',
    'rotateRefreshToken',
    'revokeRefreshToken',
    'revokeAllUserRefreshTokens',
    'issueAdminRefreshToken',
    'rotateAdminRefreshToken',
    'revokeAdminRefreshToken',
    'pushSyncBatch',
    'pullUserSnapshot',
    'getUserInventory',
    'savePhotoFile',
    'getPhotoFile',
    'getAdminOverview',
    'listAdminUsers',
    'getAdminUserDetail',
    'getAdminPreferences',
    'saveAdminPreferences',
  ];

  const facade = {
    get isMongo() {
      return Boolean(activeStore?.isMongo);
    },
    get lastError() {
      return lastError;
    },
    prewarmIfReady() {
      if (activeStore && typeof activeStore.prewarmAdminCaches === 'function') {
        void activeStore.prewarmAdminCaches();
      }
    },
    async close() {
      closed = true;
      if (timer) {
        clearInterval(timer);
        timer = null;
      }
      if (activeStore) {
        await activeStore.close();
        activeStore = null;
      }
    },
  };

  for (const method of delegatedMethods) {
    facade[method] = async (...args) => {
      const store = await requireStore();
      return store[method](...args);
    };
  }

  return facade;
}
