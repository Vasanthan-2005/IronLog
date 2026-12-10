import crypto from 'node:crypto';
import dns from 'node:dns';
import { MongoClient } from 'mongodb';
import { sha256Hex } from './security.mjs';

function toDateKeyUtc(ms) {
  const d = new Date(ms);
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function round1(v) {
  return Math.round((Number(v) || 0) * 10) / 10;
}

function clampPageLimit(page, limit) {
  const p = Math.max(1, Math.min(10000, Math.floor(Number(page) || 1)));
  const l = Math.max(1, Math.min(100, Math.floor(Number(limit) || 20)));
  return { page: p, limit: l, skip: (p - 1) * l };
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

/**
 * Shared analytics & sync aggregation logic parameterized over either
 * MongoDB collections or in-memory collection wrappers.
 */
class BaseCloudStore {
  constructor(collections, { isMongo = false, closeFn = async () => {} } = {}) {
    this.c = collections;
    this.isMongo = isMongo;
    this._closeFn = closeFn;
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
        totalFoodEntries: 0,
        totalWeightedVolumeGramReps: 0,
        totalRepsWorkload: 0,
        totalTimedDurationSeconds: 0,
        lastSyncAtMs: null,
        lastActivityAtMs: now,
      },
      registeredAtMs: now,
      lastLoginAtMs: now,
      updatedAtMs: now,
    };
    await this.c.users.upsertOne({ userId }, created);
    return created;
  }

  async findUserByEmail(email) {
    const normEmail = String(email || '').trim().toLowerCase();
    if (!normEmail) return null;
    return this.c.users.findOne({ email: normEmail });
  }

  async touchUserLogin(userId) {
    const user = await this.getUserById(userId);
    if (!user) return null;
    const now = Date.now();
    const updated = { ...user, lastLoginAtMs: now, updatedAtMs: now };
    await this.c.users.upsertOne({ userId }, updated);
    return updated;
  }

  async getUserById(userId) {
    return this.c.users.findOne({ userId });
  }

  async issueRefreshToken(userId, ttlDays = 45) {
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
      },
    );
    return rawToken;
  }

  async rotateRefreshToken(rawToken) {
    if (!rawToken) return null;
    const tokenHash = sha256Hex(rawToken);
    const record = await this.c.refresh_tokens.findOne({ tokenHash });
    if (!record || record.revoked || record.expiresAtMs <= Date.now()) {
      return null;
    }
    await this.c.refresh_tokens.upsertOne(
      { tokenHash },
      { ...record, revoked: true, rotatedAtMs: Date.now() },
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
        { ...record, revoked: true, revokedAtMs: Date.now() },
      );
    }
  }

  /**
   * Idempotently applies a batch of offline-first SQLite outbox records for a user.
   */
  async pushSyncBatch({
    userId,
    syncBatchId,
    records = [],
    timezone = 'UTC',
    triggerSource = 'manual',
  }) {
    const existingLog = await this.c.sync_logs.findOne({ userId, syncBatchId });
    if (existingLog) {
      return {
        deduplicated: true,
        syncBatchId,
        processedCount: existingLog.processedCount,
        ackedIds: existingLog.ackedIds || [],
        syncedAtMs: existingLog.syncedAtMs,
      };
    }

    const user = await this.getUserById(userId);
    if (!user) {
      const err = new Error('Authenticated user record not found.');
      err.statusCode = 404;
      err.code = 'USER_NOT_FOUND';
      throw err;
    }

    const now = Date.now();
    const ackedIds = [];
    const affectedDates = new Set();

    for (const rec of records) {
      if (!rec || typeof rec !== 'object') continue;
      const entityType = String(rec.entityType || '').trim();
      const entityId = String(rec.entityId || '').trim();
      const operation = rec.operation === 'delete' ? 'delete' : 'upsert';
      const updatedAtMs = Number(rec.updatedAtMs) || now;
      const payload = rec.payload && typeof rec.payload === 'object' ? rec.payload : {};

      if (!entityType || !entityId) continue;

      if (entityType === 'profile') {
        const nextName = typeof payload.displayName === 'string' && payload.displayName.trim()
          ? payload.displayName.trim()
          : user.displayName;
        user.displayName = nextName;
        user.displayNameEdited = true;
        user.fitnessProfile = {
          ...(user.fitnessProfile || {}),
          gender: payload.gender ?? user.fitnessProfile?.gender,
          dobMs: payload.dobMs ?? user.fitnessProfile?.dobMs,
          heightMm: payload.heightMm ?? user.fitnessProfile?.heightMm,
          currentWeightGrams: payload.currentWeightGrams ?? user.fitnessProfile?.currentWeightGrams,
          targetWeightGrams: payload.targetWeightGrams ?? user.fitnessProfile?.targetWeightGrams,
          weeklyWorkoutGoal: payload.weeklyWorkoutGoal ?? user.fitnessProfile?.weeklyWorkoutGoal,
        };
        user.updatedAtMs = now;
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'nutrition_targets') {
        user.nutritionTargets = {
          caloriesKcal: Number(payload.caloriesKcal) || 2200,
          proteinGrams: Number(payload.proteinGrams) || 140,
          carbsGrams: Number(payload.carbsGrams) || 240,
          fatGrams: Number(payload.fatGrams) || 70,
          fiberGrams: Number(payload.fiberGrams) || 30,
          updatedAtMs,
        };
        user.updatedAtMs = now;
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'exercise') {
        await this.c.exercises.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            name: String(payload.name || 'Custom Exercise'),
            exerciseType: String(payload.exerciseType || 'weighted_reps'),
            equipment: String(payload.equipment || 'other'),
            primaryMuscleId: String(payload.primaryMuscleId || ''),
            isCustom: Boolean(payload.isCustom ?? true),
            deleted: operation === 'delete',
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'workout') {
        const existingWorkout = await this.c.workouts.findOne({ userId, id: entityId });
        if (existingWorkout && (existingWorkout.updatedAtMs || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const startedAtMs = Number(payload.startedAtMs) || existingWorkout?.startedAtMs || now;
        const dateKey = String(payload.localDateKey || existingWorkout?.localDateKey || toDateKeyUtc(startedAtMs));
        affectedDates.add(dateKey);

        const workoutDoc = {
          userId,
          id: entityId,
          name: String(payload.name || existingWorkout?.name || 'Workout'),
          notes: String(payload.notes ?? existingWorkout?.notes ?? ''),
          status: String(payload.status || existingWorkout?.status || 'completed'),
          startedAtMs,
          endedAtMs: payload.endedAtMs ?? existingWorkout?.endedAtMs ?? null,
          durationSeconds: Number(payload.durationSeconds) || 0,
          bodyweightGramsSnapshot: payload.bodyweightGramsSnapshot ?? existingWorkout?.bodyweightGramsSnapshot ?? null,
          localDateKey: dateKey,
          exercises: Array.isArray(payload.exercises) ? payload.exercises : (existingWorkout?.exercises || []),
          deleted: operation === 'delete',
          updatedAtMs,
          syncedAtMs: now,
        };
        await this.c.workouts.upsertOne({ userId, id: entityId }, workoutDoc);

        // Also flatten sets into workout_sets collection for indexed analytics & set-level queries
        if (operation === 'delete') {
          const wSets = await this.c.workout_sets.findMany({ userId, workoutId: entityId });
          for (const s of wSets) {
            await this.c.workout_sets.upsertOne({ userId, id: s.id }, { ...s, deleted: true, updatedAtMs });
          }
        } else if (Array.isArray(payload.exercises)) {
          for (const ex of payload.exercises) {
            if (!Array.isArray(ex.sets)) continue;
            for (const s of ex.sets) {
              if (!s?.id) continue;
              await this.c.workout_sets.upsertOne(
                { userId, id: s.id },
                {
                  userId,
                  id: s.id,
                  workoutId: entityId,
                  workoutExerciseId: ex.id || s.workoutExerciseId || '',
                  exerciseId: ex.exerciseId || '',
                  exerciseName: ex.exerciseName || '',
                  exerciseType: ex.exerciseType || 'weighted_reps',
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
        }
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'workout_set') {
        const existingSet = await this.c.workout_sets.findOne({ userId, id: entityId });
        if (existingSet && (existingSet.updatedAtMs || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        await this.c.workout_sets.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            workoutId: payload.workoutId || existingSet?.workoutId || '',
            workoutExerciseId: payload.workoutExerciseId || existingSet?.workoutExerciseId || '',
            exerciseId: payload.exerciseId || existingSet?.exerciseId || '',
            exerciseName: payload.exerciseName || existingSet?.exerciseName || '',
            exerciseType: payload.exerciseType || existingSet?.exerciseType || 'weighted_reps',
            sortOrder: Number(payload.sortOrder) ?? existingSet?.sortOrder ?? 0,
            setType: String(payload.setType || existingSet?.setType || 'normal'),
            weightGrams: payload.weightGrams ?? existingSet?.weightGrams ?? null,
            effectiveLoadGrams: payload.effectiveLoadGrams ?? existingSet?.effectiveLoadGrams ?? null,
            reps: payload.reps ?? existingSet?.reps ?? null,
            durationSeconds: payload.durationSeconds ?? existingSet?.durationSeconds ?? null,
            distanceMm: payload.distanceMm ?? existingSet?.distanceMm ?? null,
            isCompleted: Boolean(payload.isCompleted),
            completedAtMs: payload.completedAtMs ?? null,
            deleted: operation === 'delete',
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'food_entry') {
        const existingFood = await this.c.food_entries.findOne({ userId, id: entityId });
        if (existingFood && (existingFood.updatedAtMs || 0) > updatedAtMs) {
          ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
          continue;
        }
        const loggedDateKey = String(
          payload.loggedDateKey || existingFood?.loggedDateKey || toDateKeyUtc(payload.loggedAtMs || now),
        );
        affectedDates.add(loggedDateKey);
        await this.c.food_entries.upsertOne(
          { userId, id: entityId },
          {
            userId,
            id: entityId,
            loggedDateKey,
            loggedAtMs: Number(payload.loggedAtMs) || existingFood?.loggedAtMs || now,
            mealCategory: String(payload.mealCategory || existingFood?.mealCategory || 'lunch'),
            foodId: payload.foodId ?? existingFood?.foodId ?? null,
            foodName: String(payload.foodName || existingFood?.foodName || 'Food'),
            quantity: Number(payload.quantity) || 1,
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
            deleted: operation === 'delete',
            updatedAtMs,
            syncedAtMs: now,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
        continue;
      }

      if (entityType === 'daily_activity') {
        const dk = String(payload.dateKey || entityId);
        affectedDates.add(dk);
        await this.c.daily_activities.upsertOne(
          { userId, dateKey: dk },
          {
            userId,
            dateKey: dk,
            steps: payload.steps ?? null,
            activeMinutes: payload.activeMinutes ?? null,
            bodyWeightGrams: payload.bodyWeightGrams ?? null,
            notes: String(payload.notes || ''),
            deleted: operation === 'delete',
            updatedAtMs,
          },
        );
        ackedIds.push(rec.queueId || `${entityType}:${entityId}`);
      }
    }

    // Recompute affected daily nutrition_summaries & daily_activities
    const allWorkouts = (await this.c.workouts.findMany({ userId })).filter((w) => !w.deleted);
    const allSets = (await this.c.workout_sets.findMany({ userId })).filter((s) => !s.deleted);
    const allFoods = (await this.c.food_entries.findMany({ userId })).filter((f) => !f.deleted);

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
      await this.c.nutrition_summaries.upsertOne({ userId, dateKey: dk }, nutSummary);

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

      const prevAct = await this.c.daily_activities.findOne({ userId, dateKey: dk });
      await this.c.daily_activities.upsertOne(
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

    // Recompute aggregate user.stats accurately
    const completedWorkouts = allWorkouts.filter((w) => w.status === 'completed');
    const completedIds = new Set(completedWorkouts.map((w) => w.id));
    const bwByWorkout = new Map(
      completedWorkouts.map((w) => [w.id, Number(w.bodyweightGramsSnapshot) || 0]),
    );
    let totalWeightedVol = 0;
    let totalBwReps = 0;
    let totalTimedSec = 0;
    for (const s of allSets) {
      if (!completedIds.has(s.workoutId)) continue;
      const wl = computeSetWorkloads(s, s.exerciseType, bwByWorkout.get(s.workoutId) || 0);
      totalWeightedVol += wl.weightedVol;
      totalBwReps += wl.bwReps;
      totalTimedSec += wl.timedSec;
    }
    const latestWorkoutMs = completedWorkouts.reduce(
      (m, w) => Math.max(m, Number(w.startedAtMs) || 0),
      0,
    );
    const latestFoodMs = allFoods.reduce(
      (m, f) => Math.max(m, Number(f.loggedAtMs) || 0),
      0,
    );

    user.stats = {
      totalWorkouts: completedWorkouts.length,
      totalFoodEntries: allFoods.length,
      totalWeightedVolumeGramReps: totalWeightedVol,
      totalRepsWorkload: totalBwReps,
      totalTimedDurationSeconds: totalTimedSec,
      lastSyncAtMs: now,
      lastActivityAtMs: Math.max(user.lastLoginAtMs || 0, latestWorkoutMs, latestFoodMs, now),
    };
    user.updatedAtMs = now;
    await this.c.users.upsertOne({ userId }, user);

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

    return {
      deduplicated: false,
      syncBatchId,
      processedCount: ackedIds.length,
      ackedIds,
      syncedAtMs: now,
      userStats: user.stats,
    };
  }

  async getAdminOverview() {
    const users = await this.c.users.findMany({});
    const syncLogs = await this.c.sync_logs.findMany({});
    const activities = (await this.c.daily_activities.findMany({})).filter((a) => !a.deleted);
    const workouts = (await this.c.workouts.findMany({})).filter((w) => !w.deleted && w.status === 'completed');
    const foods = (await this.c.food_entries.findMany({})).filter((f) => !f.deleted);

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
      totalWeightedVolumeGramReps += Number(stats.totalWeightedVolumeGramReps) || 0;
      totalRepsWorkload += Number(stats.totalRepsWorkload) || 0;
      totalTimedDurationSeconds += Number(stats.totalTimedDurationSeconds) || 0;
    }

    // 14-day daily activity & user growth buckets (UTC day keys)
    const growthMap = new Map();
    const dailyStatsMap = new Map();
    for (let i = 13; i >= 0; i--) {
      const dk = toDateKeyUtc(now - i * dayMs);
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
      (u) => (u.registeredAtMs || now) < now - 13 * dayMs,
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
    const recentActivity = [
      ...workouts.map((w) => ({
        type: 'workout',
        userId: w.userId,
        userName: userById.get(w.userId)?.displayName || 'User',
        title: w.name,
        timestampMs: w.startedAtMs,
        meta: `${Math.round((w.durationSeconds || 0) / 60)} min`,
      })),
      ...foods.map((f) => ({
        type: 'food',
        userId: f.userId,
        userName: userById.get(f.userId)?.displayName || 'User',
        title: f.foodName,
        timestampMs: f.loggedAtMs,
        meta: `${Math.round(f.caloriesKcal || 0)} kcal (${f.mealCategory})`,
      })),
      ...syncLogs.map((s) => ({
        type: 'sync',
        userId: s.userId,
        userName: userById.get(s.userId)?.displayName || 'User',
        title: `Synced ${s.processedCount} record(s)`,
        timestampMs: s.syncedAtMs,
        meta: s.triggerSource || 'sync',
      })),
    ]
      .sort((a, b) => (b.timestampMs || 0) - (a.timestampMs || 0))
      .slice(0, 15);

    return {
      kpis: {
        totalUsers: users.length,
        activeUsers7d: activeUsers,
        totalWorkouts: workouts.length,
        totalFoodEntries: foods.length,
        totalVolumeKg: Math.round(totalWeightedVolumeGramReps / 1000),
        totalRepsWorkload,
        totalTimedDurationSeconds,
      },
      syncStatus: {
        totalSyncBatches: syncLogs.length,
        usersSynced24h: syncedLast24h,
        usersNeverSynced: users.filter((u) => !u.stats?.lastSyncAtMs).length,
        lastGlobalSyncAtMs: syncLogs.reduce((m, s) => Math.max(m, s.syncedAtMs || 0), 0) || null,
      },
      userGrowth: Array.from(growthMap.values()),
      dailyActivityStats: Array.from(dailyStatsMap.values()),
      recentActivity,
    };
  }

  async listAdminUsers({ q = '', status = 'all', page = 1, limit = 20 } = {}) {
    const query = String(q || '').trim().toLowerCase();
    const { page: p, limit: l, skip } = clampPageLimit(page, limit);
    let list = await this.c.users.findMany({});

    if (status && status !== 'all') {
      list = list.filter((u) => (u.accountStatus || 'active') === status);
    }
    if (query) {
      list = list.filter(
        (u) =>
          String(u.displayName || '').toLowerCase().includes(query) ||
          String(u.email || '').toLowerCase().includes(query) ||
          String(u.userId || '').toLowerCase().includes(query),
      );
    }
    list.sort((a, b) => (b.registeredAtMs || 0) - (a.registeredAtMs || 0));

    const total = list.length;
    const sliced = list.slice(skip, skip + l).map((u) => ({
      userId: u.userId,
      displayName: u.displayName,
      email: u.email,
      photoUrl: u.photoUrl || null,
      accountStatus: u.accountStatus || 'active',
      registeredAtMs: u.registeredAtMs,
      lastLoginAtMs: u.lastLoginAtMs,
      lastSyncAtMs: u.stats?.lastSyncAtMs || null,
      lastActivityAtMs: u.stats?.lastActivityAtMs || null,
      totalWorkouts: u.stats?.totalWorkouts || 0,
      totalFoodEntries: u.stats?.totalFoodEntries || 0,
      totalVolumeKg: Math.round((u.stats?.totalWeightedVolumeGramReps || 0) / 1000),
      totalRepsWorkload: u.stats?.totalRepsWorkload || 0,
      totalTimedDurationSeconds: u.stats?.totalTimedDurationSeconds || 0,
    }));

    return {
      users: sliced,
      pagination: {
        page: p,
        limit: l,
        total,
        totalPages: Math.max(1, Math.ceil(total / l)),
      },
    };
  }

  async getAdminUserDetail(
    userId,
    {
      fromMs = null,
      toMs = null,
      workoutsPage = 1,
      nutritionPage = 1,
      limit = 15,
    } = {},
  ) {
    const user = await this.getUserById(userId);
    if (!user) return null;

    const from = fromMs != null && fromMs !== '' ? Number(fromMs) : null;
    const to = toMs != null && toMs !== '' ? Number(toMs) : null;

    const inRange = (ms) => {
      if (from != null && Number.isFinite(from) && ms < from) return false;
      if (to != null && Number.isFinite(to) && ms > to) return false;
      return true;
    };

    const allWorkouts = (await this.c.workouts.findMany({ userId }))
      .filter((w) => !w.deleted && w.status === 'completed' && inRange(w.startedAtMs))
      .sort((a, b) => (b.startedAtMs || 0) - (a.startedAtMs || 0));

    const allSets = (await this.c.workout_sets.findMany({ userId })).filter((s) => !s.deleted);
    const setsByWorkout = new Map();
    for (const s of allSets) {
      if (!setsByWorkout.has(s.workoutId)) setsByWorkout.set(s.workoutId, []);
      setsByWorkout.get(s.workoutId).push(s);
    }

    const volumeTrend = [];
    const exerciseProgressMap = new Map();
    let totalRangeWeightedVol = 0;
    let totalRangeReps = 0;
    let totalRangeTimedSec = 0;

    for (const w of allWorkouts) {
      const wSets = setsByWorkout.get(w.id) || [];
      let wWeightedVol = 0;
      let wBwReps = 0;
      let wTimedSec = 0;

      for (const s of wSets) {
        const wl = computeSetWorkloads(s, s.exerciseType, w.bodyweightGramsSnapshot || 0);
        wWeightedVol += wl.weightedVol;
        wBwReps += wl.bwReps;
        wTimedSec += wl.timedSec;

        if (s.isCompleted && s.exerciseName) {
          if (!exerciseProgressMap.has(s.exerciseName)) {
            exerciseProgressMap.set(s.exerciseName, {
              exerciseName: s.exerciseName,
              exerciseType: s.exerciseType || 'weighted_reps',
              sessions: 0,
              completedSets: 0,
              maxWeightKg: 0,
              totalReps: 0,
              totalTimedSeconds: 0,
              totalVolumeKg: 0,
            });
          }
          const ep = exerciseProgressMap.get(s.exerciseName);
          ep.completedSets++;
          ep.maxWeightKg = Math.max(
            ep.maxWeightKg,
            round1(((Number(s.effectiveLoadGrams || s.weightGrams) || 0) / 1000)),
          );
          ep.totalReps += Number(s.reps) || 0;
          ep.totalTimedSeconds += wl.timedSec;
          ep.totalVolumeKg += Math.round(wl.weightedVol / 1000);
        }
      }

      totalRangeWeightedVol += wWeightedVol;
      totalRangeReps += wBwReps;
      totalRangeTimedSec += wTimedSec;
      volumeTrend.push({
        workoutId: w.id,
        dateKey: w.localDateKey || toDateKeyUtc(w.startedAtMs),
        startedAtMs: w.startedAtMs,
        volumeKg: Math.round(wWeightedVol / 1000),
        repsWorkload: wBwReps,
        timedSeconds: wTimedSec,
      });
    }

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
        volumeKg: Math.round(wWeightedVol / 1000),
        repsWorkload: wBwReps,
        timedSeconds: wTimedSec,
        completedSetCount: wSets.filter((s) => s.isCompleted).length,
        exercises: w.exercises || [],
      };
    });

    const allFoods = (await this.c.food_entries.findMany({ userId }))
      .filter((f) => !f.deleted && inRange(f.loggedAtMs))
      .sort((a, b) => (b.loggedAtMs || 0) - (a.loggedAtMs || 0));

    const nPage = clampPageLimit(nutritionPage, limit);
    const pagedFoods = allFoods.slice(nPage.skip, nPage.skip + nPage.limit);

    const nutritionSummaries = (await this.c.nutrition_summaries.findMany({ userId }))
      .filter((ns) => {
        const ms = Date.parse(`${ns.dateKey}T12:00:00Z`);
        return Number.isFinite(ms) ? inRange(ms) : true;
      })
      .sort((a, b) => a.dateKey.localeCompare(b.dateKey));

    const activities = (await this.c.daily_activities.findMany({ userId }))
      .filter((a) => {
        if (a.deleted) return false;
        const ms = Date.parse(`${a.dateKey}T12:00:00Z`);
        return Number.isFinite(ms) ? inRange(ms) : true;
      })
      .sort((a, b) => b.dateKey.localeCompare(a.dateKey));

    const syncLogs = (await this.c.sync_logs.findMany({ userId }))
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
      },
      workoutAnalytics: {
        totalCompletedWorkouts: allWorkouts.length,
        totalVolumeKg: Math.round(totalRangeWeightedVol / 1000),
        totalRepsWorkload: totalRangeReps,
        totalTimedDurationSeconds: totalRangeTimedSec,
        volumeTrend: volumeTrend.reverse(),
        exerciseBreakdown: Array.from(exerciseProgressMap.values()).sort(
          (a, b) => b.completedSets - a.completedSets,
        ),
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
        recentSyncLogs: syncLogs,
      },
    };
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
    return Object.entries(filter).every(([k, v]) => doc[k] === v);
  }

  async findOne(filter) {
    for (const doc of this.rows.values()) {
      if (this._matches(doc, filter)) return structuredClone(doc);
    }
    return null;
  }

  async findMany(filter = {}) {
    const out = [];
    for (const doc of this.rows.values()) {
      if (this._matches(doc, filter)) out.push(structuredClone(doc));
    }
    return out;
  }

  async upsertOne(filter, doc) {
    const k = this._keyOf(filter);
    this.rows.set(k, structuredClone(doc));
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

class MongoCollectionAdapter {
  constructor(collection) {
    this.col = collection;
  }

  async findOne(filter) {
    return this.col.findOne(filter, { projection: { _id: 0 } });
  }

  async findMany(filter = {}) {
    return this.col.find(filter, { projection: { _id: 0 } }).toArray();
  }

  async upsertOne(filter, doc) {
    const clean = { ...doc };
    delete clean._id;
    await this.col.updateOne(filter, { $set: clean }, { upsert: true });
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
    food_entries: new MemoryCollection(['userId', 'id']),
    nutrition_summaries: new MemoryCollection(['userId', 'dateKey']),
    sync_logs: new MemoryCollection(['userId', 'syncBatchId']),
    refresh_tokens: new MemoryCollection(['tokenHash']),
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
    ['exercises', { userId: 1, id: 1 }, { unique: true }],
    ['workout_sets', { userId: 1, id: 1 }, { unique: true }],
    ['workout_sets', { userId: 1, workoutId: 1 }, {}],
    ['daily_activities', { userId: 1, dateKey: 1 }, { unique: true }],
    ['food_entries', { userId: 1, id: 1 }, { unique: true }],
    ['food_entries', { userId: 1, loggedDateKey: -1 }, {}],
    ['nutrition_summaries', { userId: 1, dateKey: 1 }, { unique: true }],
    ['sync_logs', { userId: 1, syncBatchId: 1 }, { unique: true }],
    ['sync_logs', { syncedAtMs: -1 }, {}],
    ['refresh_tokens', { tokenHash: 1 }, { unique: true }],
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
      food_entries: new MongoCollectionAdapter(db.collection('food_entries')),
      nutrition_summaries: new MongoCollectionAdapter(db.collection('nutrition_summaries')),
      sync_logs: new MongoCollectionAdapter(db.collection('sync_logs')),
      refresh_tokens: new MongoCollectionAdapter(db.collection('refresh_tokens')),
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
    'touchUserLogin',
    'getUserById',
    'issueRefreshToken',
    'rotateRefreshToken',
    'revokeRefreshToken',
    'pushSyncBatch',
    'getAdminOverview',
    'listAdminUsers',
    'getAdminUserDetail',
  ];

  const facade = {
    get isMongo() {
      return Boolean(activeStore?.isMongo);
    },
    get lastError() {
      return lastError;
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
